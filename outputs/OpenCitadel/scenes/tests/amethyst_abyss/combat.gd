extends Node3D
## Test-scene adapter around the shipping knight, mobility, V3 controller,
## sword trails, stats and hurt reactions. No main menu or save hooks.
const DB=preload("res://scripts/combat/abyss/roster.gd")
const Hero=preload("res://scripts/knight.gd")
const InputPad=preload("res://scripts/controls.gd")
const RunSheet=preload("practice_run.gd")
const V3=preload("res://scripts/warrior_v3/controller.gd")
const Motion=preload("res://data/movement.gd")
const Reaction=preload("res://data/hit_reaction.gd")
const LocalBlade=preload("abyss_sweep.gd")
const World=preload("terrace.gd")
const Unit=preload("res://scripts/combat/abyss/unit.gd")
const AI=preload("res://scripts/combat/abyss/director.gd")
const Field=preload("res://scripts/combat/abyss/field.gd")
const UP=Vector3.UP
const EYE=Vector3(.898794,0.,-.438371)
const RIGHT=Vector3(-.438371,0.,-.898794)
signal feedback(kind)
var player
var world
var pad=InputPad.new()
var run
var d={}
var state={}
var _sheet={}
var _hero_safe=false
var _hero_hit=false
var actors={}
var rules=self
var arts=self
var swing=-1.
var queue=0
var warrior
var near=[]
var units=[]
var field
var director
var fx
var roster={}
var rng=RandomNumberGenerator.new()
var dt=.01666667
var id=12
var pair=-1
var chosen=0
var single=false
var inspect_mode=false
var inspection="idle"
var look=0
var visual_time=0.
var paused=false
var invincible=false
var stopped=false
var defeat=0.
var hits=0
var total=0.
var dealt=0.
var hero_hits=0
var snare=0.
var landed=false
var freeze=0.
var shake=0.
var death_count=0
var boss_count=0
var last_foot=Vector3.ZERO
var message=""
var message_time=0.
var numbers=[]
var dev_boxes=false
var root_camera:Camera3D
var yaw=0.
var tilt=0.
var zoom=1.
var aim=Vector3.ZERO
var shot_scale=1.

func init_game():
	pad.bind({})
	roster=JSON.parse_string(FileAccess.get_file_as_string(Unit.BASE+"monsters.json"))
	root_camera=Camera3D.new()
	add_child(root_camera)
	root_camera.current=true
	root_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	root_camera.far=260.
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("020916")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("92c8ff")
	env.ambient_light_energy=.46
	env.fog_enabled=true
	env.fog_mode=Environment.FOG_MODE_DEPTH
	env.fog_light_color=Color("071e39")
	env.fog_depth_begin=48.
	env.fog_depth_end=69.
	env.fog_density=.84
	root_camera.environment=env
	var sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-55.,138.,0.)
	sun.light_color=Color("b8deff")
	sun.light_energy=.74
	sun.shadow_enabled=false
	pad.view_axes=Basis(RIGHT,UP,EYE)

func _exit_tree():
	_clear_trial()

func _clear_trial():
	if field:field.clear()
	if fx:fx.reset()
	if director:director.books.clear()
	if warrior and is_instance_valid(warrior.vfx):
		warrior.vfx.free()
	warrior=null
	if is_instance_valid(player):player.free()
	player=null
	near.clear()
	numbers.clear()
	for u in units:u.free()
	units.clear()
	director=null
	field=null

func _stage_layout(n:int,index:int)->Vector3:
	if inspect_mode:return Vector3.ZERO
	if n==10:return Vector3(0.,0.,-World.TRACK_END)
	if n==23:return Vector3.ZERO
	if pair==4:
		return [Vector3(-2.5,0,1.6),Vector3(.82,0,3.35),Vector3(3.36,0,.2)][index]
	if pair==0:return Vector3(-2.67,0.,1.57) if n==11 else Vector3(.01,0.,3.67)
	if pair==1:return Vector3(-3.35,0.,1.91) if n==4 else Vector3(2.58,0.,3.73)
	if pair==2:return Vector3(-2.61,0,1.83)
	if pair==3:return Vector3(-2.89,0.,2.1) if n==3 else Vector3(.79,0,2.35)
	if n==11:return Vector3(-1.57,0,1.35)
	if n==22:return Vector3(-1.43,0,1.54)
	if n in [13,4,15]:return Vector3(-1.72,0,1.09)
	if n==9:return Vector3(-.16,0.,.92)
	if n in [17,19,20,21]:return Vector3(-1.01,0.,2.19)
	return Vector3(-.78,0.,1.54)

func primary():
	if not units[0].dead:return units[0]
	for u in units:
		if not u.dead:return u
	return units[0]

func _warp(p:Vector3):
	player.position=world.nearest(p,Motion.BODY_RADIUS)+UP*.008
	player.velocity=Vector3.ZERO
	last_foot=hero()

func arrange(u,move:int):
	var vital=Vector3(.444,0.,-.896).normalized()
	var dist=2.1
	match u.serial:
		1:dist=2.93
		2:dist=4.49
		3,8,12:dist=5.
		13:
			vital=Vector3(.75,0.,-.661438)
			dist=5.
		4:dist=3.16
		5:dist=1.81
		6:dist=1.73
		7:dist=1.58 if move==0 else 1.32
		9:dist=2.73
		10:
			_warp(Vector3(0,0,1.1))
			u.cd=.43
			return
		11:dist=3.18
		14,15:dist=2.48
		16:dist=[5.16,1.93,1.55][move]
		17:dist=[1.91,2.93,3.28][move]
		19:dist=[2.15,5.92,6.35,4.69][move]
		20:dist=[4.72,4.83,2.51][move]
		21:dist=4.88
		22:
			if move==0:vital=Vector3(.155,0,-.988)
			dist=[4.19,3.28,2.32][move]
		23:
			dist=4.87
			if move==1:vital=preload("res://scripts/combat/abyss/auris.gd").vein(1)
	_warp(u.p+vital*dist)
	if u.serial==23:
		u.phase=1+floori(move/3.)
		u.hp=u.max_hp*[1.,.65,.32][u.phase-1]
	if u.serial==9:u.wake=true
	u.set_mode("free")
	u.cd=.43
	u.face=flat(hero()-u.p).normalized() if u.serial!=23 else EYE
	if u.serial==6 or (u.serial==16 and move==1) or (u.serial==17 and move==2):u.face=-u.face
	if u.serial==22 and move==0:u.face=Vector3.RIGHT

func load_trial(number:int,combo:=-1,move:=-1,clip:=""):
	_clear_trial()
	pad.clear()
	pair=combo
	id=number
	if pair>=0:id=DB.MATCHES[pair][0]
	single=move>=0
	chosen=move if single else 0
	inspect_mode=not clip.is_empty()
	inspection=clip if inspect_mode else "idle"
	paused=false
	stopped=false
	visual_time=0.
	freeze=0.
	shake=0.
	landed=false
	defeat=0.
	snare=0.
	hero_hits=0
	hits=0
	total=0.
	dealt=0.
	death_count=0
	boss_count=0
	message_time=0.
	rng.seed=7293+id
	yaw=0.
	tilt=0.
	zoom=1.
	pad.view_axes=Basis(RIGHT,UP,EYE)
	var theme=DB.biome(id)
	if inspect_mode:theme="studio"
	if not is_instance_valid(world) or world.theme!=theme:
		if is_instance_valid(world):world.free()
		world=World.new()
		add_child(world)
		world.build(theme)
	field=Field.new(self)
	director=AI.new(self)
	run=RunSheet.new()
	d=run.d
	state=d.combat
	_sheet=run.stats()
	player=Hero.new()
	add_child(player)
	player.bind_combat(state)
	player.bind_water(world.paint.water)
	player.lamp.omni_range=3.8
	warrior=V3.new(self)
	warrior.blade=LocalBlade.new()
	var spawn=Vector3(.79,0.,-1.92)
	if id in [4,13,15]:spawn=Vector3(1.52,0.,-1.38)
	if id==23:spawn=EYE*4.65+RIGHT*1.39
	if id==10:spawn=Vector3(.27,0,-.14)
	if id==9:spawn=Vector3(.69,0.,-.88)
	if id==11:spawn=Vector3(.39,0.,-1.53)
	if id==22:spawn=Vector3(.75,0.,-1.01)
	_warp(spawn)
	var ids=DB.MATCHES[pair] if pair>=0 else [id]
	for index in ids.size():
		var n=ids[index]
		var u=Unit.new()
		add_child(u)
		var at=world.nearest(_stage_layout(n,index),minf(.89,DB.ROWS[n][3]),n==11 and not inspect_mode)
		var facing=flat(hero()-at).normalized() if n!=23 else EYE
		if n==10:facing=Vector3.BACK
		u.start(n,index+1,roster[str(n)],at,facing)
		units.append(u)
		director.register(u)
		u.cd=.91+index*.51
		if n==2:u.pose("roost",.96,false,"drop")
		if single:arrange(u,chosen)
		if inspect_mode:
			u.face=Vector3.BACK
			present()
		if inspect_mode and not u.anim.has_animation(inspection):inspection="idle"
		u.visible_pose(inspection if inspect_mode else ("disguise" if n==9 and not single else u.neutral()),0.,world)
	player.face=flat(primary().p-hero()).normalized() if not inspect_mode else pad.view_axes.z
	player.pose(0.,false,-1.,false)
	camera_step(0.,true)
	fx.reset()

func present():
	var u=primary()
	var dir=[Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3(.68,0,.733)][look]
	var side=UP.cross(dir).normalized()
	pad.view_axes=Basis(side,UP,dir.normalized())
	var gap=maxf(2.08,u.radius+1.31)
	if id in [2,6,15]:gap=2.21
	if id in [16,17,19,20,21,22]:gap=3.59
	if id==23:gap=5.38
	if look==1 and id==22:gap=5.55
	if look==1 and id in [9,16,17,19]:gap=4.63
	_warp(u.p+side*gap)
	player.face=dir
	yaw=0.
	tilt=0.

func camera_step(delta:float,snap_now:=false):
	var center=hero()
	var u=primary()
	var base=10.87 if id<16 else 12.92
	var pitch=37.5
	var eye=pad.view_axes.z
	if id==23:base=15.32
	if pair>=0 or id==10:base=13.64 if id!=23 else 15.32
	if inspect_mode:
		center=hero().lerp(u.p,.6)
		base=maxf(4.73,u.height*1.87+1.25)
		if id==17:base=8.34
		if id==21:base=7.93
		if id==23:base=11.74
		center.y=u.p.y+(3.05 if id==23 else (1.84 if id in [17,19,20,21] else 1.))
		pitch=37.8 if look==3 else 11.
		eye=eye.rotated(UP,yaw)
	else:
		var focus=Vector3.ZERO
		var alive=0
		for actor in units:
			if actor.dead:continue
			focus+=actor.p
			alive+=1
		focus=focus/maxi(1,alive) if alive else u.p
		var v=flat(focus-hero())
		center+=v.limit_length(base*.58)*.42
		center.y=lerpf(world.ground(hero()),hero().y,.28)+(1.64 if id==23 else .83)
		base+=clampf((v.length()-6.)*.54,0.,3.51)
	pitch=clampf(pitch+tilt,7. if inspect_mode else 25.,70.)
	var radians=deg_to_rad(pitch)
	var offset=(eye*cos(radians)+UP*sin(radians))*42.
	var blend=1. if snap_now else 1.-exp(-delta*9.45)
	aim=aim.lerp(center,blend)
	root_camera.size=lerpf(root_camera.size,base*zoom*shot_scale,blend)
	var offset2=Vector3(sin(d.elapsed*187.),sin(d.elapsed*311.),cos(d.elapsed*142.))*shake
	root_camera.look_at_from_position(aim+offset+offset2,aim+offset2)
	world.tick(d.elapsed,hero(),offset,units)

func hero()->Vector3:return player.global_position
func flat(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
func clear_queue():queue=0
func _objects(_at,_origin,_reach,_dir):pass
func knock_scale(e):return 0. if e.rank>0 or e.unit.serial in [10,11] else .77

func launch_enemy(e,height:float,dir:Vector3)->bool:
	if e.unit.serial in [10,11] or e.unit.mode!="free" or e.rank!=0:return false
	e.unit.vz=sqrt(maxf(.01,height)*34.)
	e.unit.knock=dir*1.6
	return true

func _target(e,lo:float,hi:float)->bool:
	if e.dead or e.unit.dead:return false
	if e.has("bud"):return not e.bud.dead
	return e.unit.targetable and e.pos.y+e.lift<=hi and e.pos.y+e.lift+e.shape.h>=lo

func melee_line(from:Vector3,to:Vector3)->bool:
	return world.clear(from,to,.65)

func _displace(v:Vector3,_step:=false):
	if not world.open(hero()+v,Motion.BODY_RADIUS):return false
	return player.move_and_collide(v)==null

func restrict_player():
	var p=hero()
	var safe=not world.solid(p) and world._free(p,Motion.BODY_RADIUS*.93)
	if safe and (p.y<world.ground(p)-.13 or p.y<-.84):safe=false
	if not safe:
		var keep=last_foot
		keep.y=maxf(p.y,world.ground(keep)+.01)
		player.position=keep
	else:last_foot=p

func nudge(v:Vector3):
	var dpos=world.travel(hero(),hero()+v,Motion.BODY_RADIUS)
	var displacement=flat(dpos-hero())
	if displacement.length_squared()>.000001:player.move_and_collide(displacement)
	restrict_player()

func kick(value:float):shake=maxf(shake,value)

func notify(text:String,lifetime:=1.13):
	message=text
	message_time=lifetime

func label(at:Vector3,text:String,color:Color):
	numbers.append({"at":at,"text":text,"t":0.,"color":color,"side":(numbers.size()%3-1)*.34})

# Both the original player orb and the enemy bar show ceil(HP).
# Convert only for display, after applying all reductions at full precision.
func _lost_hp(previous:float,current:float)->String:
	var change=ceili(previous)-ceili(current)
	return str(change) if change>0 else "<1"

func incoming(z,raw:float,dir:Vector3)->bool:
	if d.hp<=0. or Reaction.immune(state):return false
	var previous_hp:float=d.hp
	var amount=run.hurt(raw)
	if amount<=0.:return false
	hits+=1
	total+=amount
	player.flash=.147
	var loss=_lost_hp(previous_hp,d.hp)
	if invincible:d.hp=_sheet.hp
	fx.pop(hero()+UP*.83,z.family,.78)
	label(hero()+UP*1.88,("练习 " if invincible else "−")+loss,Color("ff9479"))
	kick(.051)
	if d.hp<=0.:
		warrior.cancel()
		player.reaction.death_time=0.
		defeat=.001
	elif Reaction.receive(state,false):
		warrior.cancel()
		nudge(dir*.21)
	return true

func _hit(e,power:float,_dir:Vector3,_ordinary:bool):
	if not _target(e,-INF,INF):return
	if e.has("bud"):
		field.crack(e.bud)
		e.dead=true
		return
	var u=e.unit
	var crit=rng.randf()<_sheet.crit
	var base=_sheet.atk*power*(_sheet.mult if crit else 1.)
	var heavy=warrior.s.action==5 or warrior.s.action==4
	deal(u,base,e.part,heavy,crit)
	e.dead=u.dead
	_hero_hit=true

func deal(u,base:float,part:="body",heavy:=false,crit:=false)->float:
	if u.dead or not u.targetable:return 0.
	var face=flat(hero()-u.p).normalized().dot(u.face)
	var weak=u.exposed
	var amount=base
	var armor=u.row[1]
	var shield=false
	match u.serial:
		3:shield=u.pose_clip=="retract"
		5:shield=face>.685 and u.mode=="free"
		10:shield=not u.exposed
		16:shield=u.mode=="action" and u.a.k==0 and u.age>.51
		17:weak=u.exposed and part=="tail"
		20,22:weak=u.exposed and absf(face)<.83
		23:weak=(part=="core" and u.phase==3) or u.exposed
	if shield:
		amount*=.24 if u.serial==16 else .36
		fx.pop(u.p+u.face*u.radius+UP*.69,1,.84)
		u.guard=.19
	elif weak:
		armor=0.
		amount*=DB.WEAK
	var hit=minf(u.hp,amount*100./(100.+armor))
	var previous_hp:float=u.hp
	var before=previous_hp/u.max_hp
	u.hp=maxf(0.,u.hp-hit)
	u.hurt=.14
	u.count_hit+=1
	u.last_hit=d.elapsed
	dealt+=hit
	hero_hits+=1
	var caption=("弱点 " if weak else ("格挡 " if shield else ""))+_lost_hp(previous_hp,u.hp)+("!" if crit else "")
	label(u.p+UP*(minf(3.6,u.height)+.29),caption,Color("ffd692") if weak or crit else Color("e7fcff"))
	if u.hp<=0.:
		die(u)
		return hit
	match u.serial:
		2:
			if u.pose_clip=="glide":u.pose("grounded",1.51,true)
		3:
			if heavy and face>.46 and u.pose_clip!="retract":
				field.cancel_wind(u)
				u.pose("retract",1.17,false,"peek")
		8:
			if u.mode=="action" and u.age<u.a.release:
				fx.pop(u.a.spot.shape.p+UP*.18,3,1.)
				field.clear(u)
				u.pose("extinguish",1.18,true)
		9:
			if u.mode=="mimic":director.reveal(u)
		12:
			if u.mode=="action" and ((u.a.k==1 and u.age<u.a.release) or heavy):
				field.cancel_wind(u)
				u.pose("huddle",1.12,true)
		14:
			if u.mode=="action" and u.age<u.a.release and heavy:
				field.clear(u)
				u.pose("deflate",.62,true,"flat")
		19:
			if not u.enraged and u.roars==0 and before>=DB.APE_RAGE and u.hp/u.max_hp<DB.APE_RAGE:
				if u.mode=="action":u.pending=true
				else:fury(u)
		21:
			if u.exposed and not u.extended:
				u.extended=true
				u.until+=.89
		23:
			var next=DB.phase(u.hp/u.max_hp)
			if next>u.phase:set_phase(u,next)
	if u.rank==0 and u.mode=="free" and u.serial not in [10,11] and not shield:
		u.stun=.266
	return hit

func fury(u):
	if u.dead or u.roars>0:return
	u.pending=false
	u.roars+=1
	u.pose("rage",1.49)
	kick(.042)

func vent(u):
	field.clear(u,"droplet")
	u.pose("overheat",2.36,true,"cool")

func rat_turn(u):
	if units.size()<2:return
	for i in units.size():
		var next=units[(u.uid+i)%units.size()]
		if not next.dead:
			director.turn=next.uid
			next.cd=maxf(.05,next.cd)
			return

func set_phase(u,n:int,force:=false):
	if u.dead or u.serial!=23 or (n<=u.phase and not force):return
	field.clear(u)
	u.trails.clear()
	u.a={}
	single=false
	if force:u.hp=u.max_hp*[1.,.65,.33][n-1]
	u.phase=n
	u.next=0
	u.pose("split" if n==2 else "shed",1.69)
	u.transition=n
	fx.pop(u.p+UP*2.58,8,1.61)
	kick(.086)

func die(u):
	if u.dead:return
	u.dead=true
	u.hp=0.
	u.pending=false
	u.set_mode("death")
	u.until=u.length_of("death")
	u.a={}
	u.trails.clear()
	field.clear(u)
	if u.serial==1 and u.uid==director.turn:rat_turn(u)
	if u.serial==23:boss_count+=1
	death_count+=1
	d.kills+=1
	fx.pop(u.p+UP*minf(u.height*.57,1.68),u.row[8],1.04+u.rank*.56)

func parts():
	near.clear()
	field.parts(near)
	for u in units:u.hit_parts(near)

func _step_player(delta:float):
	Reaction.advance(state,delta)
	var ground_before=player.is_on_floor()
	_sheet=run.tick(delta)
	pad.advance(delta)
	snare=maxf(0.,snare-delta)
	warrior.drive(delta,pad,_sheet.speed*field.slow*(.24 if snare>0. else 1.),run.double_jump(),true)
	restrict_player()
	landed=not ground_before and player.is_on_floor()
	d.roll_cd=player.roll_cooldown
	var blocked=Reaction.locked(state) or Motion.phase(player.roll_cooldown,player.roll_period)>=0. or run.disarmed()
	parts()
	warrior.step(delta,pad.active("attack"),blocked)
	_hero_hit=false
	for e in near:
		if e.recoil.length_squared()>.001 and e.unit.mode=="free":e.unit.knock=e.recoil
		if e.stun>0.:e.unit.stun=maxf(e.stun,e.unit.stun)
	if warrior.hit_stop>0.:freeze=warrior.hit_stop
	kick(warrior.hit_shake)

func _push_out():
	for u in units:
		if u.dead or not u.targetable or u.serial==10 or u.lift>.47:continue
		if u.mode=="action" and u.a.move_at>=0. and u.age>=u.a.move_at and u.age<u.a.move_end:continue
		var v=flat(hero()-u.p)
		var limit=u.radius*.79+.29
		if v.length_squared()<limit*limit and hero().y-u.p.y<1.2:
			var toward=v.normalized() if v.length_squared()>.0001 else u.face
			nudge(toward*minf(.17,limit-v.length()))

func simulation(delta:float):
	if paused or stopped:return
	dt=delta
	if freeze>0.:
		freeze-=delta
		return
	visual_time+=delta
	shake=move_toward(shake,0.,delta*.46)
	message_time-=delta
	for item in numbers:item.t+=delta
	numbers=numbers.filter(func(n):return n.t<.77)
	if inspect_mode:
		var u=primary()
		d.elapsed+=delta
		var along=fposmod(visual_time,u.length_of(inspection)+.35)/u.length_of(inspection)
		u.place(u.p,u.face)
		u.play(inspection,minf(along,.9999))
		player.pose(delta,false,-1.,false)
	elif defeat>0.:
		defeat+=delta
		player.reaction.death_time=defeat
		player.pose(delta,false,-1.,false)
		if defeat>1.48:stopped=true
	else:
		_step_player(delta)
		for u in units:director.advance(u,delta)
		_push_out()
		field.step(delta)
		if defeat>0.:field.clear()
		if death_count==units.size() and units.all(func(u):return not u.visible):stopped=true
	pad.presses.clear()
	camera_step(delta)
	fx.step(delta)
