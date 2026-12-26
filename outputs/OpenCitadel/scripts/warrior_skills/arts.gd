extends RefCounted
## Single owner of action clocks, costs, target deduplication and motion.
const B=preload("book.gd")
const Motion=preload("res://data/movement.gd")
const Hit=preload("res://data/hit_reaction.gd")
const GrowthEffects=preload("growth_effects.gd")
const SPIN_BEATS=[.17,.263,.357,.45,.543,.637,.73]
const FLURRY_BEATS=[.055,.16,.265,.37,.475,.58,.685,.79,.895,1.,1.105,1.21,1.315,1.423]
const DANCE_BEATS=[.235,.344,.452,.561,.669,.778,.886,.995]
const MOON_HOLD=.85
const UP=Vector3.UP
const EPS=.00001
var rig
var dir_input=Vector3.ZERO
var _aims:={}
var attack_aim:=Vector3.ZERO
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
var ground_tap:=false
var ctx={}
var wave=0
var wave_clock=0.
var serial=0
var jobs=[]
var fields=[]
var extra=GrowthEffects.new()
var held_slot:=-1
var return_time=0.
var return_pos=Vector3.ZERO
var dash_time=0.
var plunge_again=false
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
const Strokes=preload("battle_strokes.gd")
const Pose=preload("swordplay.gd")
const Stepper=preload("res://scripts/world/stepper.gd")
# Persist gameplay, never nodes, key holds, particles, mesh instances or enemy copies.
const KEYS=["id","t","duration","origin","axis","stage","ctx","wave","wave_clock","serial",
	"jobs","chain","perfect","bonus","pending","airborne","traveled","tip","way","back","blocked",
	"land","air_hold","rate16","milestones","sword","mark","peak",
	"fields","return_time","return_pos","dash_time","plunge_again"]

func _init(owner):
	c=owner
	p=c.player
	d=c.d
	rig=Pose.new(p)
	fx=Strokes.new()
	c.add_child(fx)
	fx.terrain=c.world
	fx.attach(self)
	c.run.saving.connect(snapshot)
func detach():
	if c.run.saving.is_connected(snapshot):c.run.saving.disconnect(snapshot)
func snapshot():
	if not is_instance_valid(c) or not c.is_inside_tree() or not is_same(c.run.d,d):return
	if not id and not jobs and not fields and wave_clock<=0. and return_time<=0. and dash_time<=0. and not plunge_again:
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
	c.state.charge_guard=false
	if data.is_empty():return
	for key in KEYS:
		if data.has(key):set(key,data[key])
	for uid in data.get("targets",[]):
		if d.enemies.has(uid) and not d.enemies[uid].dead:targets.append(d.enemies[uid])
	# A save serializes repeated dictionaries separately. Merge same-cast
	# projectiles back onto one hit ledger to keep per-target deduplication.
	if ctx:ctx.merge({"rank":1,"branch":-1,"again":false})
	var casts={serial:ctx}
	for shot in jobs:
		var key=shot.instance.serial
		if casts.has(key):shot.instance=casts[key]
		else:casts[key]=shot.instance
	if not id:return
	if Hit.locked(c.state) or (id==16 and d.ult<=0.):
		end(false)
		return
	fx.begin(id,ctx.get("branch",-1))
	rig.start(id)
	rig.entry=data.get("entry",rig.entry)
	rig.walking=data.get("walking",0.)
	p.body.visible=id!=11 or t<.15 or t>1.087
	c.state.art_invincible=not p.body.visible or route(12,0)
	c.state.charge_guard=route(7,0) and not back
	p.pose(0.,false,-1.,false,true)
	rig.sample(self,0.)

func play(key,pitch=1.):c.skill_cue.emit(key,pitch)
func shock(k):c.skill_impact.emit(k,k>.1 and id==16)
func flat(v):return Vector3(v.x,0,v.z)
# Every action uses its own rank snapshot. Opening the menu mid-swing cannot
# rewrite hit counts, spending rules, or the actions of an in-flight projectile.
func route(sid:int,branch:int,rank:=2)->bool:
	return id==sid and ctx.get("branch",-1)==branch and ctx.get("rank",1)>=rank
func chain_limit()->int:
	return 2+ctx.rank if route(15,0) else 3
func perfect_window()->float:
	return .15 if route(15,1) else .10
func beats():
	if route(1,1):return SPIN_BEATS
	if route(3,0):return FLURRY_BEATS
	if route(11,0):return DANCE_BEATS
	return B.TIME[id]
func follow_up(sid:int)->bool:
	match sid:
		7:return dash_time>0.
		12:return return_time>0.
		14:return plunge_again and not on_land()
	return false
func on_land():
	return p.velocity.y<=.04 and (absf(p.position.y-c.world.ground(p.position))<=.085 or
		p.test_move(p.global_transform,Vector3.DOWN*.055))
func resources(dt):
	dash_time=maxf(0.,dash_time-dt)
	return_time=maxf(0.,return_time-dt)
	if plunge_again and on_land():plunge_again=false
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
func cooldown_left(sid):
	if sid==B.U or sid==B.BASIC or follow_up(sid):return 0.
	var learned=c.run._skill(B.IDS[sid])
	if not learned:return INF
	var cap=c.run.skill_cap(learned)
	if cap>1 and learned.get("charges",cap)>0:return 0.
	return learned.cd if cap==1 or learned.cd>EPS else INF

func allowed(sid,grace=0.):
	if c.world.is_safe(p.position):return "请先离开安全区"
	if Hit.locked(c.state):return "先完成当前动作"
	if c.run.needs_weapon(B.IDS[sid]):return "请先拾回武器"
	if sid==16:return "怒气不足" if d.energy<B.ULT.cost else ""
	var learned=c.run._skill(B.IDS[sid])
	if not learned:return "此槽尚未学习技能"
	if sid==2 and d.blood>0.:return "血嗜生效中"
	if follow_up(sid):return ""
	if cooldown_left(sid)>grace+EPS:return "技能冷却中"
	if d.mp+EPS<B.COST[sid]:return "魔法不足"
	return ""
# One uncommitted follow-up, intentionally absent from KEYS and save data.
# A wheel without a single turn never reaches its damage window. Hold
# that tap for the actual contact, only as long as this short descent.
func land_basic(flight:float):
	clear_queue()
	queue=B.BASIC
	# Physics may report contact one tick after reaching the floor. Input
	# is sampled on the following tick. Bound the grace by both ticks.
	buffered=minf(.36,flight+2./Engine.physics_ticks_per_second+EPS)
	queued_dir=dir_input if dir_input.length_squared()>.04 else attack_aim
	ground_tap=true

func clear_queue():
	ground_tap=false
	queue=0
	buffered=0.
	queued_dir=Vector3.ZERO

# Seconds to the first safe hand-off. Movement, hits and resource grants always
# belong to the current action until that point. Use simulation time, not wall time.
func link_delay(sid):
	if id:
		# Nothing interrupts the storm. Queue only for the end of its clock.
		if id==16:return INF if sid==B.U else duration-t
		if id==15 and pending:return INF
		if id==1 and (sid==B.BASIC or sid in B.AIR):return B.SPIN_LINK-t
		if id==3:
			if route(3,2,3) and sid!=8 and duration>B.DURATION[3]:return duration-t
			return B.TIME[3].back()-t
		if route(4,0,3):return .65-t
		if id==14 and plunge_again:return land+.12-t
		if id in [8,14] and land<0.:return INF
		return duration-t-B.RECOVERY.get(id,0.)
	var old=c.warrior.s
	if old.charging or c.warrior.heavy>=0.:return INF
	if not old.action:
		# Reserve the last part of a dodge without cutting its movement or
		# evasion short. The roll button's cooldown is a separate clock.
		var delay=maxf(old.landing,old.recovery) if sid==B.BASIC else 0.
		var roll=Motion.phase(p.roll_cooldown,p.roll_period)
		if roll>=0.:delay=maxf(delay,(1.-roll)*Motion.DURATION)
		return delay
	if old.action==6:return INF
	var gate=1.
	if old.action<=4:gate=maxf(.68,c.warrior.spec.active.y+.02)
	elif sid==9 or sid==B.BASIC:
		# Both follow-ups can be requested on impact. Blink still has
		# the faster hand-off. Neither may erase the last tremor.
		if old.phase+EPS<c.warrior.spec.chain.x:return INF
		gate=c.warrior.spec.chain.y if sid==9 else c.warrior.spec.basic_link
		gate=maxf(gate,c.warrior.spec.shock_phases.y)
	return (gate-old.phase)*c.state.period

# Only input checks use the shared continuous tread. Skill movement and
# impact timing still use their authored landing probes.
func grounded_for_input():
	if id:return on_land()
	return p.on_tread(p.get_physics_process_delta_time()) or (p.velocity.y==0. and on_land())

func track_buttons(pad,halted,suppress_aim=false):
	held_slot=-1
	_aims.clear()
	attack_aim=Vector3.ZERO
	if halted:return
	if not suppress_aim:
		attack_aim=pad.press_aim("attack")
		if pad.presses.has("ult"):_aims[B.U]=pad.press_aim("ult")
	for i in mini(d.skills.size(),pad.SKILL_KEYS.size()):
		var action=pad.SKILL_KEYS[i]
		if d.skills[i].id=="arc" and pad.active(action):held_slot=i
		if not suppress_aim and pad.presses.has(action):
			_aims[B.IDS.find(d.skills[i].id)]=pad.press_aim(action)

func jump_with_cast(dt,double):
	# Gravity slam owns its own leap. The other airborne skills let
	# ground_move() apply gravity and horizontal movement once this tick.
	if id in B.AIR and id!=8 and p.try_jump(dt,double,false):airborne=true

func choose_skill(slot,ult,slots):
	# Try legal commands first. An empty slot, an unavailable ultimate or
	# a cooling skill must never hide another usable button in the chord.
	var choices=[]
	if ult:choices.append(B.U)
	if slot>=0:
		for index in (slots if slots else [slot]):
			if index<d.skills.size():choices.append(B.IDS.find(d.skills[index].id))
	if not choices:return reject("此槽尚未学习技能，请找武功大师")
	if choices.size()>1:
		for sid in choices:
			if request(sid,true,_aims.get(sid,Vector3.ZERO),false):return true
	for sid in choices:
		if request(sid,true,_aims.get(sid,Vector3.ZERO)):return true
	return false

func input_step(dt,slot,ult,dir,attack,rolling=false,slots=[]):
	resources(dt)
	dir_input=dir
	if rolling and not id and p.roll_ready(dt) and not p.in_water() and c.state.dash<=0.:
		clear_queue()
		rig.prepare_base()
		return false
	var chosen=(ult or slot>=0) and choose_skill(slot,ult,slots)
	if not chosen and attack:
		var old=c.warrior.s
		if id or old.action in [5,6] or old.landing>0. or old.recovery>0. or Motion.phase(p.roll_cooldown,p.roll_period)>=0.:
			request(B.BASIC,true,attack_aim)
		else:clear_queue()
	if queue and link_delay(queue)<=EPS and cooldown_left(queue)<=EPS:
		if (queue==B.BASIC and not ground_tap) or queue in B.AIR or follow_up(queue) or grounded_for_input():
			var next=queue
			var aim=queued_dir
			clear_queue()
			request(next,false,aim)
	rig.prepare_base(not id and (attack or c.warrior.pressed))
	return id!=0

func request(sid,fresh=true,aim=Vector3.ZERO,allow_wait=true):
	if p.in_water():return false
	var basic=sid==B.BASIC
	if (not basic and (sid<1 or sid>16)) or d.hp<=0.:return false
	if id==15 and sid==15:
		if not fresh or chain>=chain_limit() or pending>0:return false
		var left=duration-t
		if left>.25+EPS:return reject("等剑柄闪光再按")
		clear_queue()
		pending=2 if left<=perfect_window()+EPS else 1
		c.run.message=("完美接剑" if pending==2 else "衔接已输入")
		return true
	var old=c.warrior.s
	var grace=Motion.INPUT_BUFFER if fresh and allow_wait else 0.
	var wheel=old.action==6
	if basic:
		if c.run.disarmed() or Hit.locked(c.state) or (old.used and not wheel):return false
	else:
		var why=allowed(sid,grace)
		if why!="":return reject(why)
	var again=follow_up(sid)
	var ground_only=not basic and sid not in B.AIR and not (again and sid==14)
	var landing=wheel or (ground_only and not grounded_for_input())
	if landing and (grace<=0. or p.velocity.y>=0.):
		return false if basic else reject("这一招需要落地")
	var left=link_delay(sid)
	var waiting=landing or cooldown_left(sid)>EPS
	if left>EPS or waiting:
		var heavy_link=old.action==5 and (sid==9 or basic) and left<INF
		var window=c.warrior.spec.buffer if old.action in [1,2,3,4] else B.BUFFER
		if not fresh or (not wheel and left>window+EPS and not heavy_link):
			return false if basic else reject("动作尚未结束")
		if old.action and not wheel:
			# Do not let a pending normal attack consume a later skill input.
			c.warrior.cancel_input()
			c.warrior.ignore_hold=true
		ground_tap=false
		queue=sid
		queued_dir=dir_input if dir_input.length_squared()>.04 else aim
		buffered=grace+EPS if waiting else left+.07
		return true
	# Check cost and cooldown again at execution, before ending the previous move.
	if not basic and not again:
		if sid==B.U:
			if not c.run.activate():return false
			c.state.knock=Vector3.ZERO
		else:
			var slot=d.skills.find(c.run._skill(B.IDS[sid]))
			if not c.run.cast(slot):return false
	var heavy_linked=old.action==5
	if id:end()
	if old.action:c.warrior.finish()
	clear_queue()
	# Face the newest explicit direction only at a hand-off, never mid-swing.
	var intent=flat(dir_input) if dir_input.length_squared()>.04 else flat(aim)
	if intent.length_squared()>.02:p.face=intent.normalized()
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
	var learned=c.run._skill(B.IDS[id])
	var rank=learned.get("level",1)
	ctx={"serial":serial,"id":id,"hits":0,"total":0.,"per":{},"units":{},"scale":1.+.10*(rank-1),
		"rank":rank,"branch":learned.get("branch",-1),"again":again}
	c.EmberGear.on_cast(c,ctx)
	rate16=id==16 and d.blood>0. and B.POLICY.accelerate
	milestones=(B.FAST if rate16 else beats()).duplicate()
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
	if route(4,0,3):milestones.append_array([.43,.54,.65])
	if id==7:
		dash_time=0.
		c.state.charge_guard=route(7,0)
		if again and route(7,1,3):milestones.append(1.42)
	if route(9,2):ctx.draw_cut=heavy_linked and ctx.rank==3
	if id==10:
		wave=wave%3+1
		wave_clock=4.
		if route(10,2):ctx.charge=0.
	if route(11,2) or route(12,1):seek_target()
	if route(12,0):
		c.state.art_invincible=true
		if again:
			return_time=0.
			var offset=flat(return_pos-origin)
			way=offset.length()
			if way>EPS:
				axis=offset.normalized()
				p.face=axis
	if id==14:
		plunge_again=false
		milestones.clear()
		way=choose_landing()
		axis=p.face
	if id==15:duration=B.TRIPLE[0]
	if id==8 and airborne:p.velocity.y=0.
	if id==1 or id==14:p.velocity.y=0.
	rig.start(id)
	play("blade_air" if B.SOUNDS[id]=="swing" else B.SOUNDS[id])
	fx.begin(id,ctx.get("branch",-1))
	extra.start(self)
	if id in [9,12]:fx.paths.queue_beat(self,0)
	return true
func seek_target():
	var best=INF
	var facing=axis
	for e in recipients():
		var offset=flat(e.pos-origin)
		var dist=offset.length()
		if dist<EPS or dist>way+radius(e) or offset.dot(axis)<.45*dist or not valid(e,origin):continue
		var score=e.hp if id==11 else dist
		if score<best:
			best=score
			facing=offset.normalized()
			ctx.target=e.id
	axis=facing
	p.face=axis
func choose_landing():
	var best=-2.
	var dist=way
	var dir=axis
	for e in recipients():
		if e.dead or e.get("egg",false) or (e.rank==2 or e.owner in ["morgas","ember_boss"])!=d.locked:continue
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
	if natural:
		if id==2:fx.paths.queue_beat(self,1)
		if route(1,2,3) and not on_land():p.jumps=1
		if route(12,0,3) and not ctx.again:
			return_pos=origin
			return_time=1.5
		if route(12,1,3) and ctx.has("target"):
			var target=d.enemies.get(ctx.target,{})
			if target and flat(target.pos-p.position).length()<1.+radius(target) and valid(target,p.position):
				c.state.hunt_crit=true
		if route(12,2,3):
			c.state.wind_until=d.elapsed+2.
			c.state.web=0.
		if route(15,2,3) and perfect>=2:
			c.run._skill("triple").cd*=.5
	extra.finish(self,natural)
	if id==16:d.ult=0.
	if id==7:c.state.charge_guard=false
	c.state.art_invincible=false
	if id==1:
		for e in targets:
			if c.cc.mobile(e):e.grace=.14
	if id==3:
		for e in targets:e.glide=0.
	if (id in [7,9,14] or route(12,0)) and p.is_inside_tree():resolve_overlap()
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
	fields.clear()
	extra.clear()
	wave=0
	wave_clock=0.
	return_time=0.
	dash_time=0.
	plunge_again=false
	held_slot=-1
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
		for e in recipients():
			if e.dead or abs(e.pos.y+e.lift-p.position.y)>1.28:continue
			var v=flat(p.position-e.pos)
			var need=c.Stats.stats(e.kind).r*.89+.334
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
			var height=3.75 if route(1,2) else 2.5
			var y=origin.y+height*smoothstep(.15,.79,t)
			if y>p.position.y:shift(UP*(y-p.position.y))
			if route(1,2,3) and dir.length_squared()>.01:shift(flat(dir).limit_length()*dt*c._sheet.speed)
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
		4:
			if route(4,0) and t>=.32 and prev<.32:
				p.jumps=1
				p.velocity.y=10.6
			ground_move(dt)
		7:
			var f=t if back==0. else t-back+.59
			if back==0.:
				move_forward(way*smoothstep(.10,.59,t))
				if route(7,0,3) and not p.in_water():wall_impact()
				if blocked or t>=.59-EPS:
					back=t
					way=traveled
					blocked=false
					duration=back+.90
					c.state.charge_guard=false
					if route(7,1,3) and ctx.again:duration+=.19
			elif back>0. and f<=1.14:
				var target=origin+axis*way*(1.-smoothstep(.60,1.1,f))
				if not blocked and shift(axis*(target-p.position).dot(axis)):blocked=true
			if back>0. and f<=1.19:
				for e in targets:
					if c.cc.mobile(e):c.cc.pull(e,p.position+axis*.96+e.offset,.04)
			ground_move(dt)
		8,14:
			if id==14 and ctx.get("bounce",false):ground_move(dt)
			else:leap(dt,prev)
		9,12:
			move_forward(way*smoothstep(.05 if id==9 else .028,.25 if id==9 else .23,t),id==12 and not route(12,0))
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
	if route(10,2) and t>.075 and not stage:
		# Charge only the windup, without slowing simulation, cooldowns or movement.
		if held_slot>=0 and held_slot<d.skills.size() and d.skills[held_slot].id=="arc" and ctx.charge<MOON_HOLD:
			ctx.charge=minf(MOON_HOLD,ctx.charge+t-.075)
			t=.075
			var amount=ctx.charge/MOON_HOLD
			if amount>=1.:play("charged")
	air_hold=maxf(0.,air_hold)
	p.roll_cooldown=maxf(0.,p.roll_cooldown-dt)
	var before=p.position
	motion(prev,dt,dir)
	# A dash, plunge or moving storm can submerge between the input check
	# and the first damage pulse of this very frame.
	if p.in_water():
		c.enter_water()
		d.face=p.face
		d.roll_cd=p.roll_cooldown
		p.pose(dt,false,-1.,false)
		return
	extra.step(self,prev,dt)
	c.state.art_invincible=(id==11 and not p.body.visible) or route(12,0)
	d.face=p.face
	d.roll_cd=p.roll_cooldown
	previous=sword
	var until_hit:float=milestones[0]-t if stage==0 and not milestones.is_empty() else INF
	p.pose(dt,dir.length()>.1 and id in [10,16],-1.,false,true,until_hit)
	rig.sample(self,dt)
	var frame=p.blade_frame()
	sword=[frame.origin,frame.origin+frame.basis.y*p.avatar.blade_reach]
	if previous.is_empty():previous=sword
	var at=t
	if id==7 and back>0.:at=t-back+.59
	if id==15:
		var left=duration-t
		if left<=.25+EPS and mark==0 and chain<chain_limit():
			mark=1
			play("ready")
		if left<=perfect_window()+EPS and mark==1 and chain<chain_limit():
			mark=2
			play("charged")
		if stage<chain and t>=B.TIME[15][chain-1]-EPS:
			stage=chain
			var multiplier=1.3 if bonus else 1.
			if chain==5 and perfect==4:multiplier=1.8
			pulse(stage,B.POWER[15][chain-1]*multiplier)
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
			else:
				var power=B.POWER[id][mini(stage-1,B.POWER[id].size()-1)]
				if route(1,1):power*=.87
				if route(3,0):power*=.86
				if route(11,0):power*=.78
				if id==4 and stage>1:power=.41
				if id==7 and stage==4:power=2.6
				pulse(stage,power)
	if id==7 and stage in [1,2]:sweep(before,p.position,stage)
	if id==9 and stage:thrust(before)
	if id in [8,14] and land>=0. and prev<land:
		milestones.clear()
		stage=3 if id==8 else 1
		ctx.drop=maxf(0.,origin.y+peak-p.position.y)
		var power=4.5 if id==8 else 2.5
		if route(8,0):power*=1.+minf(.60,floorf(ctx.drop)*.10)
		pulse(stage,power)
		if route(14,1) and ctx.hits>0:
			p.velocity.y=9.2
			p.jumps=1
			p.move_and_slide()
			ctx.bounce=true
			plunge_again=not ctx.again and ctx.rank==3
	if route(3,2,3) and t>=duration-EPS and not on_land() and queue!=8:
		fx.evt("vertical",p.position,axis,2.8,3,.22)
		pulse(stage+1,1.25)
		p.velocity.y=-9.
	if id in [1,3,4,6,7,9,10,13,14,15,16] and t<duration:fx.ribbon(frame,p.avatar.blade_reach)
	if t>=duration-EPS:
		if id in [8,14] and land<0. and t<3.:return
		if id==15 and pending:
			chain+=1
			bonus=pending==2
			if bonus:
				perfect+=1
				if route(15,2):d.mp=minf(c._sheet.mp,d.mp+3.)
			pending=0
			mark=0
			traveled=0.
			duration=B.TRIPLE[chain-1]
			t=0.
		else:end()

func recipients():
	if not c.procession:return c.near
	return c.rules.recipients(sword[1] if sword.size()>1 else p.position,true)
func radius(e):
	if e.has("court_owner"):return e.shape.r
	return c.Stats.stats(e.kind).r
func valid(e,point,maxdiff=1.65):
	if e.get("egg",false):return false
	if e.has("abyss_id") and not c.abyss.targetable(e):return false
	if e.dead or e.get("egg",false) or (e.rank==2 or e.owner in ["morgas","ember_boss"])!=d.locked or c.world.is_safe(e.pos):return false
	var v=e.pos+UP*e.lift
	if absf(point.y-v.y)>maxdiff:return false
	return line(point,v)
func blade_near(e,margin):
	var low=e.pos+UP*(e.lift+.14)
	var high=low+UP*(c.Stats.stats(e.kind).h-.25)
	# Sweep edge and both ends through the elapsed angle, plus authored reach.
	for pair in [sword,previous,[sword[0],previous[0]],[sword[1],previous[1]]]:
		var cp=Geometry3D.get_closest_points_between_segments(pair[0],pair[1],low,high)
		if cp[0].distance_to(cp[1])<=margin+radius(e):return true
	return false
func pulse(n,power):
	if id!=9:fx.paths.queue_beat(self,n)
	var heavy=(id==15 and n in [3,5]) or (id==16 and power>5.) or (id==8 and n==3) or id in [5,14] or (id==7 and n==4)
	var rise=id==4 and n>1
	if rise:fx.evt("arc",p.position+UP*.8,axis,3.,4,.18,0)
	else:fx.burst(id,n,p.position,axis if id!=16 else p.face,heavy)
	if not (id in [7,9] and n<3):
		# Flurry starts with an air cue 55 ms before the first cut.
		if id!=3 or n>1:play("blade_air",.81 if heavy else 1.+(n%3)*.09)
	if id in [7,9] and n<3:return
	if id==5:c.run.roar_buff()
	if route(7,1) and n==3 and not ctx.again:dash_time=1.2
	var reach=B.REACH[id]
	if route(1,0):reach=4.
	if route(13,0):reach=6.
	if route(8,2) and n==3:fx.evt("ring",p.position,axis,4.2,8,.42)
	if route(1,1,3):blade_wave(n,axis.rotated(UP,(n-1)*TAU/7.),.32,1.,6.)
	if route(3,0,3) and n>=12:blade_wave(n,p.face,.32,1.,7.)
	if route(15,1,3) and n==3 and perfect==2:blade_wave(n,axis,3.,2.85,15.)
	for e in recipients():
		var dv=flat(e.pos-p.position)
		var dist=dv.length()
		var forward=dv.dot(p.face)
		var side=dv.dot(p.face.cross(UP))
		var r=radius(e)
		var height_limit=2.82 if id==8 and n<3 else (2.42 if id in [8,16,14] else 1.74)
		if not valid(e,p.position,height_limit):continue
		var factor=power
		match id:
			3,4,15:
				if rise:
					if dist>3.+r:continue
				else:
					if forward<-.06 or dist>reach+r or (forward<dist*.26 and not blade_near(e,.28)):continue
					if dist>1.8 and not blade_near(e,reach-1.13) and absf(side)>1.05:continue
			11:
				if forward<dist*.45 or dist>reach+r:continue
				if route(11,2,3) and e.hp<e.max_hp*.25:factor*=1.8
			13:
				if forward<-.15 or dist>reach+r or (side if n==1 else -side)>.55+r:continue
			7,8,14:
				if dist>(4.2 if route(8,2) and n==3 else 3.)+r:continue
				if id==8 and n<3 and dist>2.31+r and not blade_near(e,.55):continue
			_:
				if dist>reach+(.0 if id==16 else r*.5):continue
		if apply(ctx,n,e,factor):
			if route(5,0,3) and ctx.hits<=5 and d.ult<=0.:c.run.add_energy(5)
			if not rise:react(e,n,dv,heavy)
	extra.pulse(self,n,power)
func apply(instance,n,e,power,primary=true):
	var key=str(n)+":"+str(e.id)
	if e.dead or instance.units.has(key):return false
	if e.get("egg",false):return false
	if e.has("abyss_id") and not c.abyss.targetable(e):return false
	instance.units[key]=true
	var part=e
	e=e.get("court_owner",e)
	var hp=e.hp
	if c.procession:instance.heavy=(instance.id==16 and power>=5.) or (instance.id==15 and n==3)
	c.weapon_damage(part,power*instance.scale,false,instance.id,primary,instance)
	var value=hp-e.hp
	if value<=0.:return false
	var first=not instance.per.has(n)
	instance.per[n]=instance.per.get(n,0.)+value
	instance.hits+=1
	instance.total+=value
	if primary:extra.hit(self,instance,n,e,power)
	if first:
		var fin=(instance.id==16 and power>=5.) or (instance.id in [7,8,15] and n==3) or instance.id in [5,14] or (instance.id==15 and n==5) or (instance.id==7 and n==4)
		var pitch:float=.84 if fin else [1.,1.11,.94,1.045][int(n)%4]
		play("impact%d"%(4 if fin else (1+(n%3))),pitch)
		if fin:shock(.132)
		elif instance.id!=16:shock(.019)
	# Use the struck part even on a killing blow or an off-centre envoy.
	var cut:=4 if instance.id in [1,4,14] else 3 if instance.id==9 else int(n)%2+1
	var face:Vector3=flat(part.pos-p.position).normalized()
	if face.is_zero_approx():face=p.face
	var spot:Vector3=part.pos+UP*(part.lift+clampf(c.Stats.stats(e.kind).h*.53,.31,1.18))
	fx.hit(spot,instance.id,instance.get("branch",-1),cut,face,first)
	if e.dead:return true
	if c.actors.has(e.id):
		if instance.id!=16 or power>=5.:
			c.actors[e.id].model.blade_reaction(e,face,cut)
		var stagger=6.
		if instance.id==15 and n==chain_limit() and n>=3:stagger=100. if perfect==n-1 else 46.
		if instance.id==4 and route(4,2,3) and not c.cc.mobile(e):stagger=46.
		e.poise=maxf(0.,e.poise-stagger)
		if e.poise==0.:e.guard_break=1.
	return true
func react(e,n,v,heavy):
	e=e.get("court_owner",e)
	if e.dead:return
	if id==3 and not on_land():
		air_hold=.41 if route(3,2) else .21
		if route(3,2) and n<=10:duration=maxf(duration,t+.32)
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
			if not on_land():e.glide=.415 if route(3,2) else .215
		4:
			var move=origin-axis*3.+side*clampf(v.dot(side),-.86,.86)-e.pos
			c.cc.impulse(e,flat(move),0. if route(4,0) else 1./1.06,10.6,.73)
		5:
			if route(5,2):c.cc.pull(e,p.position+radial*.85,.33)
			else:c.cc.impulse(e,radial,6.9,4.6,2.)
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
			elif n in [2,4]:c.cc.impulse(e,axis,.32,5.1)
			elif n==3 and chain_limit()>3:c.cc.stagger(e,.55)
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
	var width=.43
	var power=B.POWER[9][0]
	if route(9,2):
		width=2.4 if ctx.draw_cut else 1.45
		if ctx.draw_cut:power*=2.2
		if not ctx.has("flashed"):
			ctx.flashed=true
			fx.evt("arc",p.position+UP*.84,axis,width+.65,id,.23,1)
			if ctx.draw_cut:fx.evt("arc",p.position+UP*.96,axis,width+.81,id,.33,2)
	for e in recipients():
		if e.dead:continue
		var delta=flat(e.pos-origin)
		var along=delta.dot(axis)
		var r=radius(e)
		if along<0. or along>way or along>tip+r or absf(delta.dot(side))>width+r:continue
		var point=flat(e.pos)
		var close=Geometry3D.get_closest_point_to_segment(point,start,finish) if start.distance_squared_to(finish)>EPS else finish
		if point.distance_to(close)>r+width or not valid(e,p.position,1.25):continue
		if apply(ctx,1,e,power) and c.cc.mobile(e):c.cc.stagger(e.get("court_owner",e),.2)

# Stop carrying a victim once its own swept body encounters solid scenery.
# Exclude it from the pull-back so the stagger can finish against the wall.
func wall_impact():
	for e in targets.duplicate():
		if not c.cc.mobile(e):continue
		var chest=e.pos+UP*(e.lift+.71)
		if c.clear_line(chest,chest+axis*(radius(e)+.68)):continue
		targets.erase(e)
		if apply(ctx,19,e,1.6,false) and not e.dead:
			c.cc.release(e)
			c.cc.stagger(e,1.35)
			fx.impact(e.pos,1.3,7)

func sweep(start,finish,n):
	for e in recipients():
		if ctx.units.has("19:"+str(e.id)):continue
		var close=Geometry3D.get_closest_point_to_segment(flat(e.pos),flat(start),flat(finish)) if flat(start).distance_squared_to(flat(finish))>.0000001 else flat(finish)
		close.y=finish.y
		var r=radius(e)+.91
		if flat(close-e.pos).length()>r or not valid(e,close):continue
		if not apply(ctx,n,e,B.POWER[id][n-1]) or not c.cc.mobile(e):continue
		e=e.get("court_owner",e)
		if e not in targets:
			e.offset=axis.cross(UP)*clampf(flat(e.pos-origin).dot(axis.cross(UP)),-.67,.67)
			targets.append(e)
	if n==1:
		for e in targets:
			if c.cc.mobile(e):c.cc.pull(e,p.position+axis*1.01+e.offset,.038)
# Primary and auxiliary shots share the casting action's immutable rank and
# mutable hit ledger. Reserve 20..99 for additional blades and return passes.
func shoot(from,dir,n,length,speed,width,power,ground=false):
	var shot={"skill":id,"instance":ctx,"dir":dir,"at":from,"step":0.,"length":length,
		"speed":speed,"n":n,"ground":ground,"w":width,"power":power}
	jobs.append(shot)
	return shot
func blade_wave(n,dir,power,width,length):
	shoot(p.position,dir,20+n,length,16.,width,power)
func projectile(grounded,fraction=1.):
	fx.paths.queue_beat(self,1 if grounded else wave)
	var from=p.position
	var dir=p.face
	play("swing")
	if grounded:
		shoot(from,dir,1,B.REACH[id],19.,1.5,B.POWER[id][0],true).explode=true
		if route(6,0):
			for i in 2:
				var side=dir.rotated(UP,(2*i-1)*.46)
				shoot(from,side,3+i*2,B.REACH[id],19.,1.5,B.POWER[id][0]*.65,true).explode=ctx.rank==3
		return
	# Launch on the crossing of the release instant, even at 30 Hz.
	var before=previous[0].lerp(previous[1],.38)
	var emit=before.lerp(sword[0].lerp(sword[1],.38),fraction)
	var wanted=emit-UP*.82
	if c.clear_line(from+UP*.82,emit):from=wanted
	var width=1.84 if wave==3 else 1.02
	var power=B.POWER[10][wave-1]
	var amount=ctx.get("charge",0.)/MOON_HOLD
	var moon=route(10,2,3) and amount>=1.
	if amount>0.:
		width*=1.+amount*(2. if moon else .95)
		power*=1.+amount*(.8 if moon else .4)
	var shot=shoot(from,dir,wave,B.REACH[id],16.,width,power)
	shot.moon=moon
	if route(10,0):
		var count=2 if ctx.rank==3 and wave==3 else 1
		for i in range(1,count+1):
			for side in [-1,1]:
				shoot(from,dir.rotated(UP,i*side*.34),30+i*3+side,B.REACH[id],16.,1.,power*.45)
	if route(10,1):
		shot.recall=true
func travel(dt):
	extra.tick(self,dt)
	for j in jobs.duplicate():
		if j.get("homing",false):
			var v=flat(p.position-j.at)
			if v.length()<.3:
				jobs.erase(j)
				continue
			j.dir=v.normalized()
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
			for e in recipients():
				var v=flat(e.pos-at)
				if absf(v.dot(j.dir))>.25+radius(e) or v.length()>j.w+radius(e) or not valid(e,at,1.38):continue
				var damage=j.power if j.has("power") else B.POWER[j.skill][j.n-1]
				if apply(j.instance,j.n,e,damage,false) and not e.dead:
					if j.ground:c.cc.impulse(e,j.dir,0.,2.25)
					elif j.get("moon",false):c.cc.impulse(e.get("court_owner",e),j.dir,6.,2.5)
		fx.shot(j)
		if j.ground:extra.path(self,j)
		if stop or j.step>=j.length-EPS:
			if j.ground and j.get("explode",true):
				fx.impact(j.at,2.02,6,j.instance.get("branch",-1))
				for e in recipients():
					if flat(e.pos-j.at).length()<2.02 and valid(e,j.at):apply(j.instance,j.n+1,e,B.POWER[6][1],false)
			if j.get("recall",false) and not stop:
				j.recall=false
				j.homing=j.instance.rank==3
				j.dir=-j.dir
				j.step=0.
				if j.homing:
					j.length=maxf(j.length,flat(p.position-j.at).length())+5.
					j.n+=40
			else:jobs.erase(j)
