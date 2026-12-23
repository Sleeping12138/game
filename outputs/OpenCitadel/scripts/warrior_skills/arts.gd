extends RefCounted
## Single owner of action clocks, costs, target deduplication and motion.
const B=preload("book.gd")
const Motion=preload("res://data/movement.gd")
const Hit=preload("res://data/hit_reaction.gd")
const UP=Vector3.UP
const EPS=.00001
var rig
var dir_input=Vector3.ZERO
var p
var c
var d
var fx
var id=0
var t=0.
var duration=0.
var origin=Vector3.ZERO
var axis=Vector3.BACK
var stage=0
var queue=0
var buffered=0.
var queued_dir=Vector3.ZERO
var ctx={}
var wave=0
var wave_clock=0.
var serial=0
var jobs=[]
var chain=0
var perfect=0
var bonus=false
var pending=0
var airborne=false
var traveled=0.
var tip=0.
var way=0.
var back=0.
var blocked=false
var land=-1.
var air_hold=0.
var rate16=false
var milestones=[]
var previous=[]
var sword=[]
var targets=[]
var mark=0
var peak=0.
const Strokes=preload("strokes.gd")
const Pose=preload("swordplay.gd")
const Stepper=preload("res://scripts/world/stepper.gd")
# Persist gameplay, never nodes, key holds, particles, mesh instances or enemy copies.
const KEYS=["id","t","duration","origin","axis","stage","ctx","wave","wave_clock","serial",
	"jobs","chain","perfect","bonus","pending","airborne","traveled","tip","way","back","blocked",
	"land","air_hold","rate16","milestones","sword","mark","peak"]

func _init(owner):
	c=owner
	p=c.player
	d=c.d
	rig=Pose.new(p)
	fx=Strokes.new()
	c.add_child(fx)
	fx.terrain=c.world
	c.run.saving.connect(snapshot)
func detach():
	if c.run.saving.is_connected(snapshot):c.run.saving.disconnect(snapshot)
func snapshot():
	if not is_instance_valid(c) or not c.is_inside_tree() or not is_same(c.run.d,d):return
	if not id and not jobs and wave_clock<=0.:
		c.state.erase("arts")
		return
	var data={}
	for key in KEYS:data[key]=get(key)
	data.targets=[]
	for e in targets:
		if id and not e.dead:data.targets.append(e.id)
	if id:
		data.entry=rig.entry
		data.walking=rig.walking
	c.state.arts=data
func restore():
	var data=c.state.get("arts",{})
	c.state.art_invincible=false
	if data.is_empty():return
	for key in KEYS:
		if data.has(key):set(key,data[key])
	for uid in data.get("targets",[]):
		if d.enemies.has(uid) and not d.enemies[uid].dead:targets.append(d.enemies[uid])
	for shot in jobs:
		if shot.instance.serial==serial:shot.instance=ctx
	if not id:return
	if Hit.locked(c.state) or (id==16 and d.ult<=0.):
		end(false)
		return
	fx.begin(id)
	rig.start(id)
	rig.entry=data.get("entry",rig.entry)
	rig.walking=data.get("walking",0.)
	p.body.visible=id!=11 or t<.15 or t>1.087
	c.state.art_invincible=not p.body.visible
	p.pose(0.,false,-1.,false,true)
	rig.sample(self,0.)

func play(key,pitch=1.):c.skill_cue.emit(key,pitch)
func shock(k):c.skill_impact.emit(k,k>.1 and id==16)
func flat(v):return Vector3(v.x,0,v.z)
func on_land():
	return p.velocity.y<=.04 and (absf(p.position.y-c.world.ground(p.position))<=.085 or
		p.test_move(p.global_transform,Vector3.DOWN*.055))
func resources(dt):
	if rate16 and d.blood<=0.:
		rate16=false
		milestones=[]
		for moment in B.TIME[16]:
			if moment>t+EPS:milestones.append(moment)
	if wave_clock>0.:
		wave_clock-=dt
		if wave_clock<=EPS:wave=0
	buffered=maxf(0.,buffered-dt)
	if queue and buffered<=EPS:clear_queue()
func reject(reason):
	c.run.message=reason
	return false
func allowed(sid):
	if c.world.is_safe(p.position):return "请先离开安全区"
	if Motion.phase(p.roll_cooldown,p.roll_period)>=0. or Hit.locked(c.state):return "先完成当前动作"
	if c.run.needs_weapon(B.IDS[sid]):return "请先拾回武器"
	if sid==16:return "怒气不足" if d.energy<B.ULT.cost else ""
	var learned=c.run._skill(B.IDS[sid])
	if not learned:return "此槽尚未学习技能"
	if sid==2 and d.blood>0.:return "血嗜生效中"
	if (learned.get("charges",B.CAP[sid])<=0 if sid in B.CAP else learned.cd>EPS):return "技能冷却中"
	if d.mp+EPS<B.COST[sid]:return "魔法不足"
	return ""
# One uncommitted follow-up, intentionally absent from KEYS and save data.
func clear_queue():
	queue=0
	buffered=0.
	queued_dir=Vector3.ZERO

# Seconds to the first safe hand-off. Movement, hits and resource grants always
# belong to the current action until that point. Use simulation time, not wall time.
func link_delay(sid):
	if id:
		if id==16 or (id==15 and pending):return INF
		if id==1 and (sid==B.BASIC or sid in B.AIR):return B.SPIN_LINK-t
		if id==3:return B.TIME[3].back()-t
		if id in [8,14] and land<0.:return INF
		return duration-t-B.RECOVERY.get(id,0.)
	var old=c.warrior.s
	if old.charging or c.warrior.heavy>=0.:return INF
	if not old.action:
		if c.warrior.held:return INF
		return old.landing if sid==B.BASIC else 0.
	if old.action==6:return INF
	var gate=1.
	if old.action<=4:gate=maxf(.68,c.warrior.spec.active.y+.02)
	elif sid==9:
		# Keep the heavy strike's authored window and all three tremors.
		if old.phase+EPS<c.warrior.spec.chain.x:return INF
		gate=c.warrior.spec.chain.y
	return (gate-old.phase)*c.state.period

func input_step(dt,slot,ult,dir,attack,rolling=false):
	resources(dt)
	dir_input=dir
	if rolling and not id and p.is_on_floor() and not p.in_water() and p.roll_cooldown<=0. and c.state.dash<=0.:
		clear_queue()
		rig.prepare_base()
		return false
	# A fresh legal command takes priority over an older buffered command.
	if ult:request(B.U)
	elif slot>=0:
		if slot>=d.skills.size():reject("此槽尚未学习技能，请找武功大师")
		else:request(B.IDS.find(d.skills[slot].id))
	elif attack:
		if id or c.warrior.s.action==5 or c.warrior.s.landing>0.:request(B.BASIC)
		else:clear_queue()
	if queue and link_delay(queue)<=EPS:
		var next=queue
		var aim=queued_dir
		clear_queue()
		request(next,false,aim)
	rig.prepare_base(not id and (attack or c.warrior.pressed))
	return id!=0

func request(sid,fresh=true,aim=Vector3.ZERO):
	var basic=sid==B.BASIC
	if (not basic and (sid<1 or sid>16)) or d.hp<=0.:return false
	if id==15 and sid==15:
		if not fresh or chain>=3 or pending>0:return false
		var left=duration-t
		if left>.25+EPS:return reject("等剑柄闪光再按")
		clear_queue()
		pending=2 if left<=.10+EPS else 1
		c.run.message=("完美接剑" if pending==2 else "衔接已输入")
		return true
	if basic:
		if c.run.disarmed() or Hit.locked(c.state) or c.warrior.s.used:return false
	else:
		var why=allowed(sid)
		if why!="":return reject(why)
	var old=c.warrior.s
	var left=link_delay(sid)
	if left>EPS:
		var heavy_link=old.action==5 and sid==9 and left<INF
		if not fresh or (left>B.BUFFER+EPS and not heavy_link):
			return false if basic else reject("动作尚未结束")
		if not basic and not on_land() and sid not in B.AIR:return reject("这一招需要落地")
		if old.action:
			# Do not let a pending normal attack consume a later skill input.
			c.warrior.cancel_input()
			c.warrior.ignore_hold=true
		queue=sid
		queued_dir=dir_input
		buffered=left+.07
		return true
	if not basic and not on_land() and sid not in B.AIR:return reject("这一招需要落地")
	# Check cost and cooldown again at execution, before ending the previous move.
	if not basic:
		if sid==B.U:
			if not c.run.activate():return false
			c.state.knock=Vector3.ZERO
		else:
			var slot=d.skills.find(c.run._skill(B.IDS[sid]))
			if not c.run.cast(slot):return false
	var linked=id!=0 or old.action!=0 or not fresh
	if id:end()
	if old.action:c.warrior.finish()
	clear_queue()
	# Face the newest explicit direction only at a hand-off, never mid-swing.
	var intent=flat(dir_input) if dir_input.length_squared()>.04 else flat(aim)
	if (linked or sid==9) and intent.length_squared()>.02:p.face=intent.normalized()
	if basic:
		c.warrior.pressed=true
		return true
	id=sid
	c.warrior.cancel_input()
	old.landing=0.
	old.clip=""
	old.combo=0
	old.timer=0.
	c.warrior.vfx.cut()
	serial+=1
	origin=p.position
	axis=p.face.normalized()
	stage=0
	t=0.
	peak=0.
	airborne=not on_land()
	pending=0
	perfect=0
	bonus=false
	chain=1
	rate16=id==16 and d.blood>0. and B.POLICY.accelerate
	milestones=(B.FAST if rate16 else B.TIME[id]).duplicate()
	duration=B.DURATION[id]
	way=B.REACH[id]
	traveled=0.
	tip=0.
	back=0.
	land=-1.
	air_hold=0.
	blocked=false
	mark=0
	previous=[]
	sword=[]
	targets=[]
	if p.flip_age>=0.:p._end_flip()
	p.sprinting=false
	if id==10:
		wave=wave%3+1
		wave_clock=4.
	if id==14:
		milestones.clear()
		way=choose_landing()
		axis=p.face
	if id==15:duration=B.TRIPLE[0]
	if id==8 and airborne:p.velocity.y=0.
	if id==1 or id==14:p.velocity.y=0.
	var rank=c.run._skill(B.IDS[id]).get("level",1)
	ctx={"serial":serial,"id":id,"hits":0,"total":0.,"per":{},"units":{},"scale":1.+.10*(rank-1)}
	rig.start(id)
	play(B.SOUNDS[id])
	fx.begin(id)
	return true
func choose_landing():
	var best=-2.
	var dist=way
	var dir=axis
	for e in c.near:
		if e.dead or (e.rank==2 or e.owner=="morgas")!=d.locked:continue
		var delta=flat(e.pos-origin)
		var dot=axis.dot(delta.normalized())
		if dot<.35 or delta.length()>way or not line(origin,e.pos):continue
		if dot>best+EPS or (abs(dot-best)<EPS and delta.length()<dist):
			best=dot
			dist=delta.length()
			dir=delta.normalized()
	# Leave space for the kneeling sword and a follow-up in front.
	if best>0.:dist=maxf(0.,dist-.84)
	p.face=dir
	var legal=0.
	for i in range(1,ceili(dist/.13)+1):
		var k=minf(i*.13,dist)
		var pt=origin+dir*k
		var g=c.world.ground(pt)
		if c.world.is_safe(pt) or abs(g-origin.y)>2.35:break
		if not c.clear_line(origin+UP,pt+UP):break
		if not c.clear_line(pt+UP*.08,pt+UP*1.79):break
		legal=k
	if not c.clear_line(origin+UP*1.6,origin+UP*3.75):legal=minf(legal,1.35)
	return legal
func line(from,to):
	if c.world.is_safe(from) or c.world.is_safe(to):return false
	return c.clear_line(from+UP*.78,to+UP*.72)
func end(natural=true):
	if not id:return
	if id in [2,15]:c.run.finish_cast(B.IDS[id],natural)
	if id==16:d.ult=0.
	c.state.art_invincible=false
	if id==1:
		for e in targets:
			if c.cc.mobile(e):e.grace=.14
	if id==3:
		for e in targets:e.glide=0.
	if id in [7,9,14] and p.is_inside_tree():resolve_overlap()
	p.body.visible=true
	p.rig.transform=Transform3D.IDENTITY
	p.collision_mask=1
	if id==1:p.velocity.y=-.15
	id=0
	t=0.
	pending=0
	air_hold=0.
	fx.finish()
	rig.release()
func clear():
	end(false)
	jobs.clear()
	clear_queue()
	fx.clear_all()
	rig.prepare_base()
func shift(v,stop_enemy=false):
	if v.length_squared()<.0000001:return false
	var bounded=c.rules.bounded_position(p.position+v)-p.position
	var clipped=not bounded.is_equal_approx(v) and bounded.distance_squared_to(v)>.000001
	v=bounded
	if v.length_squared()<.0000001:return clipped
	var mask=p.collision_mask
	if stop_enemy:p.collision_mask=5
	if absf(v.y)<.001 and not p.in_water():Stepper.try_step(p,v,p.auto_step_height)
	var hit=p.move_and_collide(v,false,.002)
	p.collision_mask=mask
	if hit and hit.get_normal().y>.68 and abs(v.y)<.01:
		hit=p.move_and_collide(hit.get_remainder().slide(hit.get_normal()),false,.002)
	return hit!=null or clipped
func move_forward(goal,stop_enemy=false):
	if blocked:return
	var old=p.position
	var delta=maxf(0.,goal-traveled)
	if delta<=EPS:return
	if shift(axis*delta,stop_enemy):blocked=true
	traveled+=maxf(0.,(p.position-old).dot(axis))
func resolve_overlap():
	for j in 3:
		for e in c.near:
			if e.dead or abs(e.pos.y+e.lift-p.position.y)>1.28:continue
			var v=flat(p.position-e.pos)
			var need=c.Stats.TYPES[e.kind].r*.89+.334
			if v.length()<need:
				var dir=v.normalized() if v.length()>.01 else axis
				if shift(dir*(need-v.length())):
					shift(-dir*(need+(flat(p.position-e.pos)).length()))
func ground_move(dt,v=Vector3.ZERO):
	p.velocity.x=v.x
	p.velocity.z=v.z
	p.velocity.y-=20.*dt
	if v.length_squared()>.001 and not p.in_water():Stepper.try_step(p,v*dt,p.auto_step_height)
	p.move_and_slide()
	c.rules.restrict_player()
	if on_land():p.jumps=0
func leap(dt,prev):
	var start=.16 if id==14 else (.0 if airborne else .09)
	var flight=.62 if id==14 else .73
	if t<=start:
		ground_move(dt)
		return
	p.jumps=maxi(1,p.jumps)
	if land>=0.:
		ground_move(dt)
		return
	var u=clampf((t-start)/flight,0.,1.)
	var f=clampf((prev-start)/flight,0.,1.)
	var height=2.28 if id==14 else (1.22 if airborne else 2.72)
	var desired=origin.y+4.*height*u*(1.-u)
	if u<.57:
		if desired>p.position.y:
			if shift(UP*(desired-p.position.y)):blocked=true
		p.velocity.y=0.
	move_forward(way*smoothstep(0.,1.,u))
	if u>=.57:
		var fall=-(4.*height*(u*(1.-u)-f*(1.-f)))
		p.velocity.y=-maxf(4.,fall/dt) if u<1. else -17.
		if shift(UP*p.velocity.y*dt):
			land=t
			duration=t+(.36 if id==14 else .34)
			p.velocity.y=0.
			p.jumps=0
			p.apply_floor_snap()
	peak=maxf(peak,p.position.y-origin.y)
func motion(prev,dt,dir):
	match id:
		1:
			var y=origin.y+2.5*smoothstep(.15,.79,t)
			if y>p.position.y:shift(UP*(y-p.position.y))
			p.velocity=Vector3.ZERO
			if p.is_on_floor() and p.position.y-origin.y>.34:p.move_and_slide()
			if t>.15:p.jumps=maxi(1,p.jumps)
			peak=maxf(peak,p.position.y-origin.y)
			for e in targets:
				if not c.cc.mobile(e):continue
				var goal=p.position+e.orbit
				var r=flat(goal-e.pos).limit_length(dt*6.)
				c.cc.transport(e,r+UP*maxf(0.,p.position.y-e.pos.y-e.lift))
				e.grace=.23
		3:
			if dir.length()>.2:p.face=p.face.rotated(UP,clampf(p.face.signed_angle_to(dir.normalized(),UP),-dt,dt))
			if air_hold>0.:
				air_hold-=dt
				p.velocity.y=-.17
				shift(UP*(-.17*dt))
			else:ground_move(dt)
		7:
			var f=t if back==0. else t-back+.59
			if back==0.:
				move_forward(way*smoothstep(.10,.59,t))
				if blocked or t>=.59-EPS:
					back=t
					way=traveled
					blocked=false
					duration=back+.90
			elif back>0. and f<=1.14:
				var target=origin+axis*way*(1.-smoothstep(.60,1.1,f))
				if not blocked and shift(axis*(target-p.position).dot(axis)):blocked=true
			if back>0. and f<=1.19:
				for e in targets:
					if c.cc.mobile(e):c.cc.pull(e,p.position+axis*.96+e.offset,.04)
			ground_move(dt)
		8,14:leap(dt,prev)
		9,12:
			move_forward(way*smoothstep(.05 if id==9 else .028,.25 if id==9 else .23,t),id==12)
			ground_move(dt)
			if id==12 and (blocked or traveled>=way-EPS):duration=t
		10,16:
			var k=B.ULT.move if id==16 else .68
			if id==16 and (t<.6 or t>=4.6):k=0.
			if k and dir.length()>.01:
				p.face=p.face.rotated(UP,clampf(p.face.signed_angle_to(dir.normalized(),UP),-dt*6.,dt*6.))
			ground_move(dt,dir*c._sheet.speed*k*(.75 if c.state.get("web",0.)>0. else 1.))
		11:p.body.visible=t<.15 or t>1.087
		15:
			move_forward(.25*smoothstep(.1,.29,t))
			ground_move(dt)
		_:ground_move(dt)
func step(dt):
	var dir=dir_input
	var prev=t
	t+=dt
	air_hold=maxf(0.,air_hold)
	p.roll_cooldown=maxf(0.,p.roll_cooldown-dt)
	var before=p.position
	motion(prev,dt,dir)
	c.state.art_invincible=id==11 and not p.body.visible
	d.face=p.face
	d.roll_cd=p.roll_cooldown
	previous=sword
	p.pose(dt,dir.length()>.1 and id in [10,16],-1.,false,true)
	rig.sample(self,dt)
	var frame=p.blade_frame()
	sword=[frame.origin,frame.origin+frame.basis.y*p.avatar.blade_reach]
	if previous.is_empty():previous=sword
	var at=t
	if id==7 and back>0.:at=t-back+.59
	if id==15:
		var left=duration-t
		if left<=.25+EPS and mark==0 and chain<3:
			mark=1
			play("ready")
		if left<=.10+EPS and mark==1 and chain<3:
			mark=2
			play("charged")
		if stage<chain and t>=B.TIME[15][chain-1]-EPS:
			stage=chain
			pulse(stage,B.POWER[15][chain-1]*(1.3 if bonus else 1.))
	elif id==10:
		var emit_at=B.TIME[10][0]
		if not stage and t>=emit_at-EPS:
			stage=wave
			projectile(false,clampf((emit_at-prev)/dt,0.,1.))
	else:
		while milestones.size() and at+EPS>=milestones[0]:
			var moment=milestones.pop_front()
			stage+=1
			if id==6:projectile(true)
			elif id==16:pulse(stage,6. if moment>4.8 else (1.5 if moment<1.6 else 1.2))
			else:pulse(stage,B.POWER[id][mini(stage-1,B.POWER[id].size()-1)])
	if id==7 and stage in [1,2]:sweep(before,p.position,stage)
	if id==9 and stage:thrust(before)
	if id in [8,14] and land>=0. and prev<land:
		milestones.clear()
		stage=3 if id==8 else 1
		pulse(stage,4.5 if id==8 else 2.5)
	if id in [1,3,4,6,7,9,10,13,14,15,16] and t<duration:fx.ribbon(frame,p.avatar.blade_reach)
	if t>=duration-EPS:
		if id in [8,14] and land<0. and t<3.:return
		if id==15 and pending:
			chain+=1
			bonus=pending==2
			if bonus:perfect+=1
			pending=0
			mark=0
			traveled=0.
			duration=B.TRIPLE[chain-1]
			t=0.
		else:end()

func radius(e):
	return c.Stats.TYPES[e.kind].r
func valid(e,point,maxdiff=1.65):
	if e.dead or (e.rank==2 or e.owner=="morgas")!=d.locked or c.world.is_safe(e.pos):return false
	var v=e.pos+UP*e.lift
	if absf(point.y-v.y)>maxdiff:return false
	return line(point,v)
func blade_near(e,margin):
	var low=e.pos+UP*(e.lift+.14)
	var high=low+UP*(c.Stats.TYPES[e.kind].h-.25)
	# Sweep edge and both ends through the elapsed angle, plus authored reach.
	for pair in [sword,previous,[sword[0],previous[0]],[sword[1],previous[1]]]:
		var cp=Geometry3D.get_closest_points_between_segments(pair[0],pair[1],low,high)
		if cp[0].distance_to(cp[1])<=margin+radius(e):return true
	return false
func pulse(n,power):
	var heavy=(id==15 and n==3) or (id==16 and power>5.) or (id==8 and n==3) or id in [5,14]
	fx.burst(id,n,p.position,axis if id!=16 else p.face,heavy)
	if not (id in [7,9] and n<3):play("swing",.8 if heavy else 1.+(n%3)*.09)
	if id in [7,9] and n<3:return
	for e in c.near:
		var dv=flat(e.pos-p.position)
		var dist=dv.length()
		var forward=dv.dot(p.face)
		var side=dv.dot(p.face.cross(UP))
		var r=radius(e)
		var reach=B.REACH[id]
		var height_limit=2.82 if id==8 and n<3 else (2.42 if id in [8,16,14] else 1.74)
		if not valid(e,p.position,height_limit):continue
		match id:
			3,4,15:
				if forward<-.06 or dist>reach+r or (forward<dist*.26 and not blade_near(e,.28)):continue
				if dist>1.8 and not blade_near(e,reach-1.13) and absf(side)>1.05:continue
			11:
				if forward<dist*.45 or dist>reach+r:continue
			13:
				if forward<-.15 or dist>reach+r or (side if n==1 else -side)>.55+r:continue
			7,8,14:
				if dist>3.+r:continue
				if id==8 and n<3 and dist>2.31+r and not blade_near(e,.55):continue
			_:
				if dist>reach+(.0 if id==16 else r*.5):continue
		if apply(ctx,n,e,power):react(e,n,dv,heavy)
func apply(instance,n,e,power):
	var key=str(n)+":"+str(e.id)
	if e.dead or instance.units.has(key):return false
	instance.units[key]=true
	var hp=e.hp
	c.weapon_damage(e,power*instance.scale,false,instance.id)
	var value=hp-e.hp
	if value<=0.:return false
	var first=not instance.per.has(n)
	instance.per[n]=instance.per.get(n,0.)+value
	instance.hits+=1
	instance.total+=value
	if first:
		var fin=(instance.id==16 and power>=5.) or (instance.id in [7,8,15] and n==3) or instance.id in [5,14]
		play("impact%d"%(4 if fin else (1+(n%3))),.84 if fin else 1.)
		if fin:shock(.132)
		elif instance.id!=16:shock(.019)
	if e.dead:return true
	if c.actors.has(e.id):
		if instance.id!=16 or power>=5.:
			c.actors[e.id].model.blade_reaction(e,p.face,4 if instance.id in [1,4,14] else (n%2+1))
		e.poise=maxf(0.,e.poise-(100. if instance.id==15 and n==3 and perfect==2 else (46. if instance.id==15 and n==3 else 6.)))
		if e.poise==0.:e.guard_break=1.
	fx.hit(e.pos+UP*(e.lift+.75),instance.id)
	return true
func react(e,n,v,heavy):
	if e.dead:return
	if id==3 and not on_land():
		air_hold=.21
	if not c.cc.mobile(e):return
	var radial=v.normalized() if v.length()>.02 else axis
	var index=c.near.find(e)
	var side=axis.cross(UP)
	match id:
		1:
			if not targets.has(e):
				targets.append(e)
				e.orbit=axis*1.08+side*((index%5)-2)*.39+axis*.28*(index%2)
				c.cc.impulse(e,axis,0.,0.)
			e.grace=.26
			e.stun=.46
		3:
			if not targets.has(e):targets.append(e)
			c.cc.stagger(e,.15)
			e.grace=0.
			e.pull=0.
			if not on_land():e.glide=.215
		4:
			var move=origin-axis*3.+side*clampf(v.dot(side),-.86,.86)-e.pos
			c.cc.impulse(e,flat(move),1./1.06,10.6,.73)
		5:c.cc.impulse(e,radial,6.9,4.6,2.)
		7:c.cc.impulse(e,radial,3.2,4.1,1.2)
		8:
			if n==3:c.cc.impulse(e,radial,1.8,1.6,1.65)

		11:c.cc.stagger(e,.17)
		13:
			var k=0 if absf(v.dot(side))<.3 else (1 if v.dot(side)>0. else -1)
			if n==2 and e in targets:return
			targets.append(e)
			var slot=targets.size()-1
			var offset=(.45+float(slot%3)*.11)*k
			c.cc.pull(e,origin+axis*(1.21+.37*(slot%3))+side*offset,.188)
		14:c.cc.impulse(e,axis,0.,sqrt(80.))
		15:
			if n==1:c.cc.stagger(e,.26)
			elif n==2:c.cc.impulse(e,axis,.32,5.1)
			else:c.cc.impulse(e,axis,1.6,1.,1.5)
		16:
			if heavy:c.cc.impulse(e,radial,6.,6.,1.72)
			else:c.cc.stagger(e,.13)
# Follow the leading edge from the start of the step to the projected sword tip.
# Keep clipping in world space, since a step or fall can change the hero height.
func thrust(before):
	var extra=minf(way-traveled,3.*smoothstep(.045,.103,t))
	tip=minf(way,traveled)
	if extra>EPS:
		var chest=p.position+UP*.85
		var goal=c.rules.bounded_position(chest+axis*extra)
		var length=clampf((goal-chest).dot(axis),0.,extra)
		if length>EPS:
			var query=PhysicsRayQueryParameters3D.create(chest,chest+axis*length,1)
			var ray=c.get_world_3d().direct_space_state.intersect_ray(query)
			tip+=length if ray.is_empty() else chest.distance_to(ray.position)
	var start=flat(before)
	var finish=flat(p.position)+axis*(tip-traveled)
	var side=axis.cross(UP)
	for e in c.near:
		if e.dead:continue
		var delta=flat(e.pos-origin)
		var along=delta.dot(axis)
		var r=radius(e)
		if along<0. or along>way or along>tip+r or absf(delta.dot(side))>.43+r:continue
		var point=flat(e.pos)
		var close=Geometry3D.get_closest_point_to_segment(point,start,finish) if start.distance_squared_to(finish)>EPS else finish
		if point.distance_to(close)>r+.43 or not valid(e,p.position,1.25):continue
		if apply(ctx,1,e,B.POWER[9][0]) and c.cc.mobile(e):c.cc.stagger(e,.2)

func sweep(start,finish,n):
	for e in c.near:
		var close=Geometry3D.get_closest_point_to_segment(flat(e.pos),flat(start),flat(finish)) if flat(start).distance_squared_to(flat(finish))>.0000001 else flat(finish)
		close.y=finish.y
		var r=radius(e)+.91
		if flat(close-e.pos).length()>r or not valid(e,close):continue
		if not apply(ctx,n,e,B.POWER[id][n-1]) or not c.cc.mobile(e):continue
		if e not in targets:
			e.offset=axis.cross(UP)*clampf(flat(e.pos-origin).dot(axis.cross(UP)),-.67,.67)
			targets.append(e)
	if n==1:
		for e in targets:
			if c.cc.mobile(e):c.cc.pull(e,p.position+axis*1.01+e.offset,.038)
func projectile(grounded,fraction=1.):
	var from=p.position
	var dir=p.face
	if not grounded:
		# Launch on the crossing of the release instant, even at 30 Hz.
		var before=previous[0].lerp(previous[1],.38)
		var emit=before.lerp(sword[0].lerp(sword[1],.38),fraction)
		var wanted=emit-UP*.82
		if c.clear_line(from+UP*.82,emit):from=wanted
	var desc={"skill":id,"instance":ctx,"dir":dir,"at":from,"step":0.,"length":B.REACH[id],"speed":19. if grounded else 16.,"n":1 if grounded else wave,"ground":grounded,"w":1.5 if grounded else (1.84 if wave==3 else 1.02)}
	jobs.append(desc)
	play("swing")
func travel(dt):
	for j in jobs.duplicate():
		var budget=minf(j.speed*dt,j.length-j.step)
		var stop=false
		while budget>.00001:
			var travel_step=minf(.23,budget)
			var at=j.at+j.dir*travel_step
			var h=c.world.ground(at)
			if c.world.is_safe(at) or (j.ground and absf(h-j.at.y)>.34) or not c.clear_line(j.at+UP*.73,at+UP*.73):
				stop=true
				break
			if j.ground:at.y=h
			j.at=at
			j.step+=travel_step
			budget-=travel_step
			for e in c.near:
				var v=flat(e.pos-at)
				if absf(v.dot(j.dir))>.25+radius(e) or v.length()>j.w+radius(e) or not valid(e,at,1.38):continue
				if apply(j.instance,j.n,e,B.POWER[j.skill][j.n-1]) and j.ground and not e.dead:c.cc.impulse(e,j.dir,0.,2.25)
		fx.shot(j)
		if stop or j.step>=j.length-EPS:
			if j.ground:
				fx.impact(j.at,2.02,6)
				for e in c.near:
					if flat(e.pos-j.at).length()<2.02 and valid(e,j.at):apply(j.instance,2,e,B.POWER[6][1])
			jobs.erase(j)

