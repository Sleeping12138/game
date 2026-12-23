extends Node3D
## Owns the deterministic combat step. All mutable gameplay state is kept in run.d,
## including hit sets and lingering skill effects. Scene nodes are disposable.
signal feedback(kind:String)
signal skill_cue(kind:String,pitch:float)
signal skill_impact(strength:float,finisher:bool)
const Arts=preload("res://scripts/warrior_skills/arts.gd")
var arts:Arts
var cc=preload("res://scripts/combat/warrior_control.gd").new()
var prepared=false

func _exit_tree():
	if arts:arts.detach()

# Skills and V3 have exclusive movement ownership for any one physics tick.
func prepare_skill(dt:float,slot:int,ult:bool,direction:Vector3,attack:bool,rolling:=false)->bool:
	if not arts:return false
	prepared=true
	return arts.input_step(dt,slot,ult,direction,attack,rolling)

const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const HitReaction = preload("res://data/hit_reaction.gd")
const DroppedWeapon = preload("res://scripts/combat/dropped_weapon.gd")
var dropped_weapon:DroppedWeapon
const Stats = preload("res://data/enemies.gd")
const Forest=preload("res://scripts/combat/forest.gd")
const ForestDisplay=preload("res://forest_skills/display.gd")
const Model=preload("res://forest_skills/model.gd")
var rules=Forest.new()
var forest_view=ForestDisplay.new()
const Effects = preload("res://scripts/combat/effects.gd")
const Stepper = preload("res://scripts/world/stepper.gd")
const TrailNav = preload("res://scripts/world/trail_nav.gd")
const UP = Vector3.UP
const PLAYER_H = 1.64
const SEPARATION_SPEED := 5.0
const WAKE_RADIUS = 19.0
var run
var world
var player: CharacterBody3D
var d: Dictionary
var state: Dictionary
const WarriorV3=preload("res://scripts/warrior_v3/controller.gd")
var warrior:WarriorV3
var swing = -1.0
var fighting = false
var aggro_count := 0
var _pool := {}
const MAX_IDLE_PER_KIND = 3
var fx = Effects.new()
var actors := {}
var near := []
var trails:TrailNav
var _props := []
var _sheet: Dictionary
var _spikes: Array
var _hero_hit := false
var _hero_safe := false

func setup(session, map, hero:CharacterBody3D) -> void:
	run = session
	world = map
	player = hero
	d = run.d
	Stats.discard_retired(d)
	if d.layout.has("terrain"): trails = TrailNav.new(world,d)
	add_child(fx)
	if d.combat.is_empty():
		d.combat = {
			"next":0.0,"period":1.0,"swing":-1.0,"hit":{},"charged":false,
			"bolts":[],"trap":0.0,"knock":Vector3.ZERO,
			"dash":0.0,"dir":Vector3.ZERO,"dazed":false,"contacts":{},
			"spin":0.0,"spin_time":0.0,"spin_r":0.0,"shout":0.0,"cause":""
		}
	state = d.combat
	swing = state.swing
	if player.has_method("blade_frame") and player.avatar:
		warrior=WarriorV3.new(self)
		swing=state.swing
	add_child(forest_view)
	rules.attach(self)
	cc.attach(self)
	if warrior:
		arts=Arts.new(self)
	if run.disarmed(): _plant_weapon(state.dropped_weapon)
	for spawn in d.layout.spawns:
		if d.enemies.has(spawn.id) or d.defeated.has(spawn.id) or (spawn.kind=="morgas" and d.boss_dead): continue
		var mob:=spawn_enemy(spawn.id,spawn.kind,spawn.pos)
		if mob.is_empty(): continue
		mob.group=spawn.get("group",-1)
		if spawn.get("ambush",false): mob.mist=spawn.mist
	for id in d.objects:
		if d.objects[id].kind in ["barrel","pot","crate","wall"]:
			_props.append(id)
	_wake()
	forest_view.sync(self)

static func flat(v:Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func spawn_enemy(id:String, kind:String, at:Vector3, owner_id:String="") -> Dictionary:
	if not Stats.TYPES.has(kind):
		return {}
	var t = Stats.TYPES[kind]
	var hp = t.hp*(1+Stats.LEVEL_STEP*(d.floor-1))
	var tutorial:=id in ["forest_00","forest_01"]
	if d.get("nightmare",false) and not tutorial:
		hp=Nightmare.health(hp,t.rank)
	var aim = flat(d.layout.spawn-at).normalized()
	if aim.is_zero_approx():
		aim = Vector3.BACK
	var e = {
		"id":id,"kind":kind,"rank":t.rank,"hp":hp,"max_hp":hp,"dead":false,
		"pos":at,"home":at,"face":aim,"owner":owner_id,"last":at,"lift":t.get("lift",0.0),
		"mode":"idle","time":0.0,"step":0.0,"mind":0.0,"aggro":false,"lost":0.0,
		"action":"","prev":"","aim":at,"line":0.0,"strikes":0,"clock":0.0,
		"stun":0.0,"weaken":0.0,"sunder":false,"recoil":Vector3.ZERO,"flash":0.0,"trap":0.0,
		"stride":0.0,"wind":0.0,"strike":0.0
	}
	if d.get("nightmare",false):
		if tutorial: e.tutorial=true
		if d.layout.get("guardians",{}).get(kind,"")==id: e.guardian=true
	rules.init_actor(e)
	d.enemies[id] = e
	return e

func _mount(e:Dictionary) -> void:
	var t = Stats.TYPES[e.kind]
	var actor:Dictionary
	if _pool.has(e.kind) and not _pool[e.kind].is_empty():
		actor = _pool[e.kind].pop_back()
		actor.body.position = e.pos
		actor.shape.position.y = actor.shape.shape.height*.5+.025
		actor.body.process_mode = Node.PROCESS_MODE_INHERIT
		actor.body.reset_physics_interpolation()
	else:
		var body = CharacterBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 1
		var shape = CollisionShape3D.new()
		shape.shape = CapsuleShape3D.new()
		shape.shape.radius = t.r*.89
		shape.shape.height = maxf(t.h,t.r*2)
		shape.position.y = shape.shape.height*.5+.025
		body.add_child(shape)
		var model = Model.new()
		body.add_child(model)
		model.setup(e.kind,t.h,t.r,t.rank==1)
		body.position = e.pos
		add_child(body)
		actor = {"body":body,"model":model,"shape":shape}
	actors[e.id] = actor
	rules.sync_air_shape(e)
	_present(e)

func _wake() -> void:
	near.clear()
	var hero_pos = player.global_position
	var leash:=Nightmare.LEASH+2. if d.get("nightmare",false) else 24.
	for id in d.enemies:
		var e = d.enemies[id]
		if e.dead:
			continue
		if e.has("mist"):
			if d.locked or not _inside_mist(d.layout.mists[e.mist]): continue
			e.erase("mist")
			fx.burst(e.pos+UP*.45,Color("c6ef67"),14)
		var dist = e.pos.distance_squared_to(hero_pos)
		if dist>leash*leash and e.aggro and e.rank!=2: rules.disengage(e)
		if dist>WAKE_RADIUS*WAKE_RADIUS and not e.aggro and not (d.locked and e.rank==2):
			if actors.has(e.id):
				_retire(e.id)
			continue
		near.append(e)
		if not actors.has(e.id):
			_mount(e)

func _inside_mist(center:Vector3)->bool:
	var p:=player.global_position
	return flat(p-center).length_squared()<=Nightmare.MIST_RADIUS**2 and absf(p.y-center.y)<2.0

func _mists(dt:float):
	var inside:=false
	if not d.locked and not _hero_safe:
		for cloud in state.get("spores",[]):
			cloud.left-=dt
			var at:Vector3=cloud.center
			if _inside_mist(at): inside=true
			if world.visible_at(at):
				fx.arc(at+UP*.085,Nightmare.MIST_RADIUS,.09,Color("cdec70"),Vector3.BACK,TAU)
				for i in 12:
					var p:=at+Vector3.RIGHT.rotated(UP,i*2.4+d.elapsed*.4)*sqrt(i*.73)
					p.y=world.ground(p)+.1+fposmod(cloud.left+i*.37,1.)*.8
					fx.beam(p-UP*.28,p+UP*.28,.58,Color("a7ce553f"))
		if state.has("spores"):
			state.spores=state.spores.filter(func(cloud):return cloud.left>0.)
			if state.spores.is_empty(): state.erase("spores")
		for center:Vector3 in d.layout.get("mists",[]):
			if player.global_position.distance_squared_to(center)>400.: continue
			if _inside_mist(center): inside=true
			if not world.visible_at(center): continue
			var time:float=d.elapsed
			# Trace the edge over slopes. The haze rises and fades inside it.
			var edge:=center+Vector3.RIGHT*Nightmare.MIST_RADIUS
			edge.y=world.ground(edge)+.08
			for i in range(1,33):
				var dir:=Vector3.RIGHT.rotated(UP,TAU*i/32.)
				var next:=center+dir*Nightmare.MIST_RADIUS
				next.y=world.ground(next)+.08
				fx.beam(edge,next,.044,Color("aed95fbb"))
				var height:=UP*(.35+.14*sin(time*1.7+i*.7))
				fx.quad(edge,next,next+height,edge+height,Color("97bd5726"))
				var wisp:=center+dir.rotated(UP,time*.19)*(.25+fmod(i*1.24,2.45))
				var t:=fmod(time*.54+i*.327,1.)
				wisp.y=world.ground(wisp)+.06+t*.83
				fx.beam(wisp-.48*dir,wisp+.48*dir,.35,Color(.69,.92,.28,.24*sin(t*PI)))
				edge=next
	state.mist_time=state.get("mist_time",0.)+dt if inside else 0.
	if state.mist_time>=1.-.00001:
		rules.poison()
		state.mist_time=maxf(.00001,state.mist_time-1.)

func _retire(id:String) -> void:
	if not actors.has(id):
		return
	var actor = actors[id]
	actors.erase(id)
	if trails: trails.forget(id)
	var kind = actor.model.kind
	if not _pool.has(kind):
		_pool[kind] = []
	# 仅限制空闲池，场上数量始终由遭遇决定。默认 DISABLE_MODE_REMOVE 会移出物理空间。
	actor.model.clear_reaction()
	actor.body.hide()
	actor.body.process_mode = Node.PROCESS_MODE_DISABLED
	if _pool[kind].size() < MAX_IDLE_PER_KIND:
		_pool[kind].append(actor)
	else:
		actor.body.queue_free()

func _present(e:Dictionary) -> void:
	var a = actors[e.id]
	a.body.global_position=e.pos
	a.body.visible = world.visible_at(e.pos)
	if not a.body.visible:
		return
	var model = a.model
	var t = Stats.TYPES[e.kind]
	model.set_hp(e.hp/e.max_hp,t.rank==1)
	model.pose(e.face,e.clock,e.lift,e.stride,e.wind,e.strike,e.flash*6,e,rules.active(e))
	cc.pose(e,model)
	if e.weaken>0:
		fx.arc(e.pos+UP*(e.lift+.15),t.r*Stats.visual_scale(e.kind)+.12,.06,Effects.SPELL)
	if e.stun>0:
		fx.arc(e.pos+UP*(e.lift+t.h*Stats.visual_scale(e.kind)+.23),.38,.08,Effects.GOLD,e.face.rotated(UP,e.clock*10),2.35)

func tick(dt:float, attack_held:bool, skill:int=-1, ult:bool=false) -> void:
	if d.hp<=0 or dt<=0:
		return
	HitReaction.advance(state,dt)
	if trails: trails.begin_step()
	fx.begin()
	_wake()
	fighting = false
	aggro_count = 0
	_hero_hit = false
	_hero_safe = world.is_safe(player.global_position)
	_spikes = world.spikes()
	rules.begin(dt)
	# If the arena seals behind an unarmed hero, move the same weapon inside.
	if dropped_weapon and d.locked and not rules.in_bounds(state.dropped_weapon):
		_plant_weapon(DroppedWeapon.landing(self,d.face))
	if d.get("nightmare",false): _mists(dt)
	var remaining:float=d.get("roll_cd",0.)
	var rolling:=Motion.phase(remaining,Motion.cooldown(d))>=0.
	var knocked_down:=HitReaction.locked(state)
	if rolling or knocked_down:
		# Cancel the swing, preserving its original cooldown and previous hits.
		state.swing=-1.
		attack_held=false
		skill=-1
		ult=false
		if Motion.evading(remaining,Motion.cooldown(d)) and not knocked_down:
			var at=player.global_position+UP*.16
			fx.arc(at,.52,.066,Color(Effects.STEEL,.62),-d.face,.84)
	if arts and not prepared:prepare_skill(dt,skill,ult,Vector3.ZERO,attack_held)
	prepared=false
	if not arts and ult and run.activate():
		fx.burst(player.global_position+UP,Effects.GOLD,28)
		feedback.emit("ult")
	_sheet = run.stats()
	if not arts and skill>=0 and not _hero_safe:
		_cast(skill)
	var dashing:bool = state.dash>0.
	_skills(dt)
	_hero_safe = world.is_safe(player.global_position)
	rules.restrict_player()
	var casting:bool=arts!=null and arts.id!=0
	if not rolling and not dashing and not _hero_safe and (not casting or arts.id not in [1,7,8,9,12,14]):
		_separate_bodies(dt)
	if casting:
		warrior.hit_stop=0.
		warrior.ignore_hold=attack_held
		warrior.vfx.update(dt,warrior.s,null,PackedVector3Array(),false)
		arts.step(dt)
		rules.restrict_player()
		_hero_safe=world.is_safe(player.position)
	elif warrior:
		warrior.step(dt,attack_held,rolling or knocked_down or dashing or run.disarmed())
		arts.rig.recover(dt,not warrior.s.action and not knocked_down and not rolling)
	else:
		_swing(dt,attack_held and not run.disarmed())
	if arts:arts.travel(dt)
	for e in near:
		if not e.dead and e.has("fang_ticks"): _fang_tick(e, dt)
	_traps(dt)
	_bolts(dt)
	rules.advance(dt)
	for e in near:
		if e.dead or d.hp<=0:
			continue
		_present(e)
		if e.get("guardian",false) and not d.boss_dead and actors[e.id].body.visible:
			fx.arc(e.pos+UP*.13,Stats.TYPES[e.kind].r+.27,.065,Color("ff975b"),e.face.rotated(UP,d.elapsed),2.72)
		if e.get("enraged",false) and actors[e.id].body.visible:
			fx.arc(e.pos+UP*.18,Stats.TYPES[e.kind].r+.42,.10,Color("ff4234"),e.face.rotated(UP,-d.elapsed*3.),4.9)
		if e.aggro:
			aggro_count += 1
			fighting = true
	if _hero_hit:
		feedback.emit("hit")
	var shield := HitReaction.protected_time(state)
	if shield>0.:
		var center := player.global_position
		var swim = player.get("swim")
		if swim and swim.in_water:
			center.y = maxf(center.y,swim.water.calc_water_height(center))
		fx.arc(center+UP*.105,.66,.06,Color(Effects.STEEL,.84),Vector3.FORWARD,PI*shield/HitReaction.PROTECTION)
	forest_view.sync(self)
	if arts:
		if d.hp<=0.:arts.clear()
		else:arts.fx.tick(dt,arts)
	fx.end(dt)

func clear_line(a:Vector3, b:Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	var query = PhysicsRayQueryParameters3D.create(a,b,1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func melee_line(a:Vector3,b:Vector3) -> bool:
	return clear_line(a,b) and (not trails or trails.within_reach(a,b))

func _target(e:Dictionary, lo:float, hi:float) -> bool:
	if e.dead or _hero_safe or world.is_safe(e.pos) or (e.rank==2 or e.owner=="morgas")!=d.locked:
		return false
	var bottom = e.pos.y+e.lift
	return lo <= bottom+Stats.TYPES[e.kind].h and hi>=bottom

# Resolve only the inward component after movement. Remaining overlap (e.g.
# after a roll) eases out at a fixed speed, independent of the number of foes.
func _separate_bodies(dt:float) -> void:
	var pos := player.global_position
	var shift := Vector3.ZERO
	var escape := Vector3.ZERO
	var step := SEPARATION_SPEED*dt
	var budget := step+flat(player.velocity).length()*dt
	for e in near:
		if e.has("v3_air") or cc.displaced(e):continue
		var delta := flat(pos+shift-e.pos)
		var t:Dictionary = Stats.TYPES[e.kind]
		# Allow for the larger silhouettes without putting even an unarmed
		# strike out of reach or changing the navigation and damage capsules.
		var radius:float = Motion.BODY_RADIUS+t.r*lerpf(1.,Stats.visual_scale(e.kind),.7)
		if delta.length_squared()>=radius*radius or not _target(e,pos.y,pos.y+PLAYER_H): continue
		# A shield advance is a walk. Rushes and leaps must finish their
		# own swept hit tests before we push anyone out of the way.
		if e.mode=="act" and e.skill in rules.MOBILE and e.skill!=10:
			var cast:Dictionary = rules.active(e)
			if not cast.is_empty() and cast.t<cast.wind+cast.flight: continue
		if not melee_line(pos+UP*.72,e.pos+UP*.72): continue
		var gap := delta.length()
		var normal:Vector3 = delta/gap if gap>.0001 else d.face
		var depth := minf(radius-gap,step+maxf(0.,-normal.dot(player.velocity))*dt)
		# Keep committed attacks anchored to their telegraph. Smaller bodies
		# yield more, elites barely move and the stag never yields.
		if e.rank<2 and not e.cast:
			var share := .03 if e.rank==1 else clampf(.65-t.r,.1,.45)
			var push := minf(depth,step)*share
			if push>.00001 and rules.walk(e,-normal*push): depth-=push
		shift = (shift+normal*depth).limit_length(budget)
		if depth*depth>escape.length_squared(): escape=normal*depth
	if escape.length_squared()<.00000001: return
	_nudge_player(shift)
	# Opposing bodies or a wall can cancel the entire correction. Try the
	# tangent, favouring the player's input and keeping both paths swept.
	if flat(player.global_position-pos).length_squared()<escape.length_squared()*.01:
		var side := escape.cross(UP).limit_length(step)
		if side.dot(player.velocity)<0.: side=-side
		_nudge_player(side)
		if player.global_position.is_equal_approx(pos): _nudge_player(-side)

func _nudge_player(motion:Vector3) -> void:
	for i in 2:
		var pos := player.global_position
		var end := rules.bounded_position(pos+motion)
		if pos.distance_squared_to(end)<.00000001: return
		if world.ground(end)<world.ground(pos)-rules.max_step-.012 or world.is_safe(end): return
		var hit := player.move_and_collide(end-pos)
		if not hit: return
		motion = hit.get_remainder().slide(hit.get_normal())

# Fallback for unrigged actors. A live warrior only uses the V3 controller.
func _swing(dt:float, pressed:bool) -> void:
	state.next = maxf(0,state.next-dt)
	if pressed and state.next<.00001:
		state.period = 1.0/_sheet.haste
		state.next = state.period
		state.hit.clear()
		state.charged = false
		state.swing=0.
		feedback.emit("swing")
	swing = (1.0-state.next/state.period) if state.next>0 and state.swing>=0. else -1.0
	state.swing = swing
	var pos = player.global_position
	if d.ult>0:
		fx.arc(pos+UP*.09,.94,.11,Effects.GOLD,d.face.rotated(UP,d.elapsed*6),2.72)
	if swing<Stats.SWING_BEGIN or swing>Stats.SWING_END:
		return
	var f = inverse_lerp(Stats.SWING_BEGIN,Stats.SWING_END,swing)
	var face:Vector3 = d.face
	var origin = pos + UP*.86
	var reach:float = _sheet.reach
	fx.arc(origin,reach,.16,Effects.GOLD if d.ult>0 else Effects.STEEL,face.rotated(UP,lerpf(-.88,.88,f)),.48)
	fx.arc(origin,reach-.18,.28,Color(Effects.STEEL,.28),face,acos(Stats.SWORD_DOT))
	if _hero_safe:
		return
	for e in near:
		if state.hit.has(e.id) or not _target(e,pos.y+Stats.SWORD_BASE,pos.y+Stats.SWORD_HEIGHT):
			continue
		var offset = flat(e.pos-pos)
		if offset.length()>reach+Stats.TYPES[e.kind].r*.5 or (offset.length_squared()>.001 and face.dot(offset.normalized())<Stats.SWORD_DOT):
			continue
		if not melee_line(origin,e.pos+UP*(e.lift+Stats.TYPES[e.kind].h*.54)):
			continue
		state.hit[e.id] = true
		_hit(e,1.0,face,true)
		if not state.charged and e.owner=="":
			state.charged = true
			run.charge()
	_objects(pos,origin,reach,face)

func _objects(pos:Vector3,origin:Vector3,reach:float,face:Vector3):
	rules.hit_objects(reach,face,origin)
	for id in _props:
		var o = d.objects[id]
		if o.used or pos.distance_squared_to(o.pos)>81:
			continue
		var point:Vector3 = o.pos
		if o.kind=="wall":
			var axis:Vector3 = o.normal.cross(UP)
			point += axis*clampf((pos-o.pos).dot(axis),-3.2,3.2)
		var offset = flat(point-pos)
		if offset.length()>reach+.5 or (offset.length_squared()>.001 and face.dot(offset.normalized())<Stats.SWORD_DOT):
			continue
		var h = 3.8 if o.kind=="wall" else 1.06
		if point.y+h<pos.y+Stats.SWORD_BASE or point.y>pos.y+Stats.SWORD_HEIGHT:
			continue
		var check = point+UP*clampf(origin.y-point.y,.15,h-.1)
		if not melee_line(origin,check.move_toward(origin,.76)):
			continue
		run.broken(id)
		fx.burst(check,Effects.HEAT,14)
		_hero_hit = true

func _cast(index:int) -> void:
	if not run.cast(index):
		feedback.emit("nomana")
		return
	var skill = d.skills[index]
	var rank = skill.level-1
	var face = d.face
	var origin = player.global_position
	feedback.emit("cast")
	match skill.id:
		"wave":
			for angle in ([-.52,0,.52] if rank==2 else [0]):
				project("wave",origin+UP*.71,face.rotated(UP,angle),Stats.WAVE_SPEED,Stats.WAVE_RANGE[rank],Stats.WAVE_DAMAGE,"")
		"spin":
			state.spin = Stats.SPIN_TIME[rank]
			state.spin_time = 0.0
			state.spin_r = Stats.SPIN_RANGE[rank]
		"dash":
			state.dash = Stats.DASH_RANGE[rank]
			state.dazed = rank==2
			state.dir = face
			state.contacts.clear()
		"roar":
			state.shout = .44
			fx.burst(origin+UP,Effects.SPELL,12)
			for e in near:
				if _target(e,origin.y-.65,origin.y+2.2) and flat(e.pos-origin).length()<=Stats.ROAR_RANGE and clear_line(origin+UP,e.pos+UP):
					e.weaken = Stats.ROAR_TIME[rank]
					e.sunder = rank==2

func _skills(dt:float) -> void:
	if state.knock.length_squared()>.04:
		_displace(state.knock*dt)
		state.knock = state.knock.move_toward(Vector3.ZERO,22*dt)
	if state.dash>0:
		var step = minf(dt*Stats.DASH_SPEED,state.dash)
		state.dash -= step
		if not _displace(state.dir*step,true):
			state.dash = 0
		var at = player.global_position
		_hero_safe = world.is_safe(at)
		fx.beam(at+UP*.65,at+UP*.65-state.dir*1.8,.48,Color(Effects.STEEL,.5))
		for e in near:
			if state.contacts.has(e.id) or not _target(e,at.y+.02,at.y+PLAYER_H):
				continue
			if flat(e.pos-at).length()>1+Stats.TYPES[e.kind].r or not melee_line(at+UP,e.pos+UP):
				continue
			state.contacts[e.id] = true
			_hit(e,Stats.DASH_DAMAGE,state.dir)
			if state.dazed and not e.dead:
				rules.interrupt(e,Stats.STUN)
	if state.shout>0:
		state.shout -= dt
		fx.arc(player.global_position+UP*.25,Stats.ROAR_RANGE*(1-state.shout/.44),.23,Effects.SPELL)
	if state.spin<=0:
		return
	state.spin -= dt
	state.spin_time -= dt
	var center = player.global_position
	var dir:Vector3 = d.face.rotated(UP,d.elapsed*16)
	fx.arc(center+UP*.76,state.spin_r,.17,Effects.STEEL,dir,1.7)
	fx.arc(center+UP*.92,state.spin_r*.8,.18,Color(Effects.STEEL,.64),-dir,1.86)
	if state.spin_time<=0:
		state.spin_time += Stats.SPIN_INTERVAL
		for e in near:
			if not _target(e,center.y+.04,center.y+Stats.SWORD_HEIGHT):
				continue
			if flat(e.pos-center).length()<=state.spin_r and melee_line(center+UP,e.pos+UP):
				_hit(e,Stats.SPIN_DAMAGE,flat(e.pos-center).normalized())

func _displace(v:Vector3, allow_step:=false) -> bool:
	if trails and allow_step: Stepper.try_step(player,v,trails.max_step)
	return player.move_and_collide(v)==null

# Both basic and learned attacks use nightmare protections, shields, armor and loot.
func weapon_damage(e:Dictionary,factor:float,ordinary:bool,cut:int):
	var crit = run.randf_combat()<_sheet.crit
	var armor:float=0. if e.exposed>0. else Stats.TYPES[e.kind].armor
	if e.rank==2 and e.exposed<=0. and d.get("nightmare",false):
		armor=Nightmare.boss_armor(d)
	if e.get("frenzy",false): armor*=.5
	if e.sunder and e.weaken>0:
		armor *= Stats.ROAR_ARMOR
	var raw = _sheet.atk*factor*(_sheet.mult if crit else 1.0)
	var before: float = e.hp
	_damage_enemy(e,rules.defend(e,raw*100.0/(100+armor),ordinary),crit,true,cut)
	if ordinary and e.hp < before and not run.disarmed():
		match d.gear.get("weapon", {}).get("id", ""):
			"blood_greatsword":
				d.hp = minf(_sheet.hp, d.hp + (before - e.hp) * .05)
			"spider_sword":
				if not e.dead and run.randf_combat() < .25:
					# Refresh the duration, preserving progress towards the next tick.
					e.fang_ticks = 3
					e.fang_clock = e.get("fang_clock", 1.)

func _fang_tick(e: Dictionary, dt: float):
	e.fang_clock -= dt
	while e.fang_clock <= 0. and not e.dead:
		e.fang_clock += 1.
		e.fang_ticks -= 1
		if _target(e, -INF, INF):
			_damage_enemy(e, rules.defend(e, 2., false))
			if world.visible_at(e.pos): fx.burst(e.pos + UP * .5, Color("9ad73d"), 4)
		if e.fang_ticks == 0:
			e.erase("fang_ticks")
			e.erase("fang_clock")
			break

func _hit(e:Dictionary, factor:float, direction:Vector3,ordinary:=false) -> void:
	var cut:int=warrior.s.action if warrior and ordinary and warrior.s.action in [1,2,3,4] else 0
	weapon_damage(e,factor,ordinary,cut)
	if e.rank<2 and not e.dead and e.mode not in ["wind","act"]:
		e.recoil = direction*(1.42 if e.rank else 3.45)
	_hero_hit = true

func _damage_enemy(e:Dictionary, amount:float, crit:bool=false, provoked:bool=false,cut:=0) -> void:
	if e.dead or amount<=0 or d.hp<=0 or (e.rank==2 or e.owner=="morgas")!=d.locked:
		return
	e.hp = maxf(0,e.hp-amount)
	e.flash = .15
	if provoked and (e.aggro or rules.can_engage(e)):
		e.aggro = true
		e.lost = 0.0
		e.last = player.global_position
	if world.visible_at(e.pos):
		var h:float = Stats.TYPES[e.kind].h*Stats.visual_scale(e.kind)
		# Tall enemies can extend above the camera and behind the boss HUD.
		var label_at:Vector3=e.pos+UP*(e.lift+minf(h,4.))
		if warrior and warrior.s.action==5 and warrior.s.slam_step>1:
			var view=get_viewport().get_camera_3d()
			if view:label_at+=view.global_basis.x*(.72 if warrior.s.slam_step==2 else -.72)
		if cut:
			# Reserve a short column on the outer side of the target. Keep the
			# launch path and health bar clear. The blade contact emits its own sparks.
			var cam:=get_viewport().get_camera_3d()
			if cam:
				var right:=cam.global_basis.x
				var sign_side:=1. if right.dot(e.pos-player.global_position)>=0. else -1.
				var offset:=right*sign_side*(.77 if cut%2==0 else .68)
				var sx:=cam.unproject_position(label_at+offset).x
				var margin:=get_viewport().get_visible_rect().size.x*.055
				if sx<margin or sx>get_viewport().get_visible_rect().size.x-margin:offset*= -1.
				label_at+=offset+UP*.09
		fx.damage(label_at,amount,Effects.GOLD if crit else Color.WHITE,crit,cut>0)
		if not cut:fx.burst(e.pos+UP*(e.lift+h*.5),Effects.GOLD if crit else Effects.FIRE)
	if e.hp<=0:
		_die(e)

func _die(e:Dictionary) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	e.aggro = false
	rules.on_death(e)
	_retire(e.id)
	if world.visible_at(e.pos):
		fx.burst(e.pos+UP*(e.lift+.5),Effects.GOLD,18)
	if e.owner!="":
		return
	var at = e.pos
	var floor_y = world.ground(at)
	if floor_y < -5 or absf(floor_y-at.y)>1.85:
		at = e.home
	else:
		at.y = floor_y
	run.kill(e.id,e.kind,e.rank,at)
	if e.get("guardian",false) and not d.boss_dead:
		run.message="鹿神祝福「%s」已解除  ·  剩余 %d/4"%[Nightmare.BLESSINGS[e.kind][0],Nightmare.remaining(d)]
	if e.rank==2: run.message="击败幽林鹿神·莫尔加斯，青色传送门已开启"

func _plant_weapon(at:Vector3) -> void:
	state.dropped_weapon = at
	if dropped_weapon:
		dropped_weapon.global_position = at
		return
	dropped_weapon = DroppedWeapon.new()
	add_child(dropped_weapon)
	dropped_weapon.plant(player,at)

func can_recover_weapon() -> bool:
	if not dropped_weapon or d.hp<=0. or HitReaction.locked(state): return false
	var at:Vector3 = state.dropped_weapon
	var here := player.global_position
	return here.distance_squared_to(at)<=DroppedWeapon.PICKUP_RADIUS**2 and melee_line(here+UP*.8,at+UP*.8)

func recover_weapon() -> bool:
	if not can_recover_weapon(): return false
	state.erase("dropped_weapon")
	dropped_weapon.hide()
	dropped_weapon.queue_free()
	dropped_weapon = null
	if player.has_method("blade_frame"):
		player.weapon.visible = not player.in_water()
	run.message = "已拾回 · "+run.name_of(d.gear.weapon)
	return true

func hurt(amount:float, direction:Vector3, source:String, force_down:bool=false) -> void:
	if d.hp<=0 or _hero_safe or HitReaction.immune(state) or state.get("art_invincible",false):
		return
	var dealt = run.hurt(amount)
	if dealt<=0:
		return
	var armored:bool=d.ult>0.
	if d.hp<=0:
		if arts:arts.clear()
		if warrior:warrior.cancel()
		state.erase("reaction")
	elif not armored and HitReaction.receive(state,force_down):
		if arts:
			arts.end(false)
			arts.clear_queue()
		if warrior:warrior.cancel()
		# Keep spent resources, cooldowns and projectiles already in flight.
		state.swing = -1.
		swing = -1.
		state.dash = 0.
		state.spin = 0.
		state.shout = 0.
		if not run.disarmed() and d.gear.has("weapon") and run.randf_combat()<HitReaction.WEAPON_DROP_CHANCE:
			_plant_weapon(DroppedWeapon.landing(self,direction))
	state.cause = source
	state.knock = Vector3.ZERO if armored else direction.normalized()*minf(5,amount*.34)
	var at = player.global_position+UP
	fx.damage(at+UP,dealt,Effects.FIRE)
	fx.burst(at,Effects.FIRE)
	feedback.emit("hurt")

func _traps(dt:float) -> void:
	state.trap = maxf(0,state.trap-dt)
	for e in near:
		e.trap = maxf(0,e.trap-dt)
	for spike in _spikes:
		if state.trap<=0 and not _hero_safe and _on_spike(player.global_position,PLAYER_H,spike):
			state.trap = Stats.SPIKE_COOLDOWN
			hurt(Stats.SPIKE_DAMAGE,Vector3.ZERO,"spike")
		for e in near:
			if e.trap>0 or e.dead:
				continue
			if _on_spike(e.pos+UP*e.lift,Stats.TYPES[e.kind].h,spike) and not world.is_safe(e.pos):
				e.trap = Stats.SPIKE_COOLDOWN
				_damage_enemy(e,Stats.SPIKE_DAMAGE)

func _on_spike(p:Vector3, h:float, point:Vector3) -> bool:
	return p.y<point.y+Stats.SPIKE_HEIGHT and p.y+h>point.y and flat(p-point).length()<Stats.SPIKE_RADIUS

func project(kind:String, at:Vector3, direction:Vector3, speed:float, distance:float, power:float, source:String) -> void:
	if kind != "wave":
		return
	state.bolts.append({"kind":kind,"pos":at,"dir":direction.normalized(),"speed":speed,"left":distance,
		"power":power,"source":source,"hit":{}})

func _bolts(dt:float) -> void:
	var pending:Array = state.bolts
	state.bolts = []
	for b in pending:
		var old:Vector3 = b.pos
		b.pos += b.dir*dt*b.speed
		b.left -= dt*b.speed
		if b.left<=0 or world.is_safe(b.pos) or not clear_line(old,b.pos):
			continue
		if world.visible_at(b.pos):
			fx.bolt(b.pos,b.dir,b.kind)
		for e in near:
			if b.hit.has(e.id) or not _target(e,b.pos.y-.48,b.pos.y+.49):
				continue
			if flat(e.pos-b.pos).length()<.72+Stats.TYPES[e.kind].r and clear_line(b.pos,e.pos+UP*(e.lift+.5)):
				b.hit[e.id] = true
				_hit(e,b.power,b.dir)
		state.bolts.append(b)
