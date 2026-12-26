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
var swimming:=false

func _exit_tree():
	if arts:arts.detach()

# A stroke owns the whole tick, even the step that takes us back onto land.
# Clear once per crossing. Cooldowns, damage from enemies and water movement
# still run through the normal simulation.
func enter_water():
	if swimming:return
	swimming=true
	if arts:
		arts.clear()
		# The outgoing skill pose would otherwise override the first stroke.
		arts.rig.recover(0.,false)
	if warrior:
		warrior.cancel()
		warrior.s.used=false
		warrior.hit_stop=0.
		state.next=warrior.s.recovery
	state.erase("arts")
	state.art_invincible=false
	state.charge_guard=false
	state.dash=0.
	state.spin=0.
	state.shout=0.
	state.swing=-1.
	swing=-1.
	d.ult=0.

# Skills and V3 have exclusive movement ownership for any one physics tick.
func prepare_skill(dt:float,slot:int,ult:bool,direction:Vector3,attack:bool,rolling:=false,slots:Array=[])->bool:
	if not arts:return false
	prepared=true
	if player.in_water():
		enter_water()
		arts.held_slot=-1
		arts.resources(dt)
		return false
	swimming=false
	if warrior.s.has("rebound"):
		arts.resources(dt)
		return false
	return arts.input_step(dt,slot,ult,direction,attack,rolling,slots)

const Forage=preload("res://scripts/world/azure/forage.gd")
var regalia=preload("res://scripts/combat/crimson/regalia.gd").new()
const EmberGear=preload("res://scripts/combat/ember_equipment.gd")
const Cave=preload("res://scripts/combat/cave_effects.gd")
const EmberGround=preload("res://scripts/world/ember/loot_ground.gd")
const LootGround=preload("res://scripts/world/azure/loot_ground.gd")
const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const HitReaction = preload("res://data/hit_reaction.gd")
const DroppedWeapon = preload("res://scripts/combat/dropped_weapon.gd")
var dropped_weapon:DroppedWeapon
const Stats = preload("res://data/enemies.gd")
const Forest=preload("res://scripts/combat/forest.gd")
const ForestDisplay=preload("res://forest_skills/display.gd")
const Tactics=preload("res://scripts/combat/tactics.gd")
const Model=preload("res://forest_skills/model.gd")
var rules=Forest.new()
var homeward=preload("res://scripts/combat/homeward.gd").new()
var forest_view:ForestDisplay
const AbyssActor=preload("res://scripts/combat/abyss_actor.gd")
const AbyssRuntime=preload("res://scripts/combat/abyss_runtime.gd")
var abyss
var ember
var procession:=false
var crimson_actor:Script
const EmberActor=preload("res://scripts/combat/ember/actor.gd")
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
const ActorFocus=preload("res://scripts/combat/actor_focus.gd")
var aggro_count := 0
var _pool := {}
const MAX_IDLE_PER_KIND = 3
var fx = Effects.new()
var accents = preload("res://scripts/combat/attack_fx/encounter.gd").new()
var actors := {}
var near := []
var dense_near := false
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
	if d.layout.get("biome")=="azure" and d.layout.get("abyss",false):
		abyss=AbyssRuntime.new()
	elif d.layout.get("biome")=="ember" and d.layout.get("ember_encounters",false):
		ember=load("res://scripts/combat/ember/runtime.gd").new()
	elif d.layout.get("biome")=="crimson" and d.layout.get("procession",0)==1:
		procession=true
		crimson_actor=load("res://scripts/combat/crimson/actor.gd")
		rules=load("res://scripts/combat/crimson/rules.gd").new()
	elif d.layout.get("biome") in ["azure","ember","crimson"]:
		# Exploration-only maps must never mount forest actors or pay out drops.
		d.enemies.clear()
	elif d.layout.has("terrain"):
		trails = TrailNav.new(world,d)
	add_child(fx)
	accents.setup(d.floor==1)
	add_child(accents)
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
	rules.attach(self)
	cc.attach(self)
	if abyss:
		add_child(abyss)
		abyss.setup(self)
		if warrior:warrior.blade=preload("res://scripts/combat/abyss_blade.gd").new()
	elif ember:
		add_child(ember)
		ember.setup(self)
	elif procession:
		if warrior:warrior.blade=preload("res://scripts/combat/crimson/blade.gd").new()
	else:
		forest_view=ForestDisplay.new()
		add_child(forest_view)
	if warrior:
		arts=Arts.new(self)
	if run.disarmed(): _plant_weapon(state.dropped_weapon)
	for spawn in d.layout.spawns:
		if d.enemies.has(spawn.id) or d.defeated.has(spawn.id) or (spawn.kind in ["morgas","abyss_23","ashcrown_phoenix","crimson_22"] and d.boss_dead): continue
		var mob:=spawn_enemy(spawn.id,spawn.kind,spawn.pos)
		if mob.is_empty(): continue
		mob.group=spawn.get("group",-1)
		if spawn.get("ambush",false): mob.mist=spawn.mist
	for id in d.objects:
		if d.objects[id].kind in ["barrel","pot","crate","wall"] or Forage.TINT.has(d.objects[id].kind):
			_props.append(id)
	_wake()
	if procession:rules.restore_scene()
	if forest_view:forest_view.sync(self)

static func flat(v:Vector3) -> Vector3:
	return Vector3(v.x,0,v.z)

func spawn_enemy(id:String, kind:String, at:Vector3, owner_id:String="") -> Dictionary:
	if not Stats.allowed(d.layout,kind):
		return {}
	var t=Stats.stats(kind)
	var tutorial:=id in ["forest_00","forest_01"]
	var hp:=Stats.health(kind,d.floor,d.get("nightmare",false),tutorial)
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
	if abyss:e.abyss_id=t.id
	if ember:e.ember_id=t.id
	rules.init_actor(e)
	d.enemies[id] = e
	return e

func _mount(e:Dictionary) -> void:
	var t = Stats.stats(e.kind)
	var actor:Dictionary
	if not abyss and _pool.has(e.kind) and not _pool[e.kind].is_empty():
		actor = _pool[e.kind].pop_back()
		actor.model.turn_motion.reset()
		if actor.has("focus"):actor.focus.reuse()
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
		var model = AbyssActor.new() if abyss else (EmberActor.new() if ember else (crimson_actor.new() if procession else Model.new()))
		body.add_child(model)
		if ember:model.mount(e,t)
		elif not abyss:model.setup(e.kind,t.h,t.r,t.rank==1)
		body.position = e.pos
		add_child(body)
		actor = {"body":body,"model":model,"shape":shape}
	actor.mounted_at=e.clock
	actors[e.id] = actor
	if abyss:
		abyss.mount(e,actor.model)
		actor.model.mount_strip(actor.body)
	if (abyss or ember or procession) and not actor.has("focus"):
		var unit=actor.model
		var owner=unit if abyss else (unit.tiers if ember else unit.detail)
		owner.focus=ActorFocus.new()
		owner.focus.attach(actor.body,unit.figure if procession else unit.model,t.r*Stats.visual_scale(e.kind))
		if ember and unit.other:
			owner.focus.casters.append_array(unit.other.find_children("*","MeshInstance3D",true,false))
		actor.focus=owner.focus
	rules.sync_air_shape(e)
	_present(e)

func _wake(dt:float=0.0) -> void:
	homeward.probes=0
	near.clear()
	var hero_pos := player.global_position
	var leash:=Nightmare.LEASH+2. if d.get("nightmare",false) else 24.
	var leash_sq:=leash*leash
	var mobs:Dictionary=d.enemies
	var close_count:=0
	for id in mobs:
		var e:Dictionary=mobs[id]
		if e.dead:
			continue
		if e.has("mist"):
			if d.locked or not _inside_mist(d.layout.mists[e.mist]): continue
			e.erase("mist")
			fx.burst(e.pos+UP*.45,Color("c6ef67"),14)
		var at:Vector3=e.pos
		var dist:=at.distance_squared_to(hero_pos)
		if dist>leash_sq and e.aggro and e.rank!=2:
			if ember:ember.disengage(e)
			elif abyss:abyss.disengage(e)
			else:rules.disengage(e)
		if dist>WAKE_RADIUS*WAKE_RADIUS and not e.aggro and not (d.locked and e.rank==2):
			if actors.has(e.id):
				_retire(e.id)
			# Keep walking in the save record without retaining a remote rig.
			if dt>0. and e.has("homeward"):homeward.step(self,e,dt)
			continue
		near.append(e)
		if dist<8.4*8.4:close_count+=1
		if not actors.has(e.id):
			_mount(e)
	# Reuse the wake pass. Separate thresholds keep the presentation budget stable.
	dense_near=close_count>=(7 if dense_near else 9)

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
	if procession and d.enemies[id].dead:
		if actor.has("focus"):actor.focus.stamp.hide()
		actors.erase(id)
		rules.fade(actor)
		return
	if ember:
		ember.retire(d.enemies[id],actor)
		actors.erase(id)
		actor.body.queue_free()
		return
	if abyss:
		abyss.retire(id)
		actors.erase(id)
		actor.body.hide()
		actor.body.queue_free()
		return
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

const NO_REBOUND:Dictionary={}
func rebound_pose(e:Dictionary)->Dictionary:
	if warrior and warrior.s.has("rebound") and warrior.s.rebound.enemy==e.id:
		return warrior.s.rebound.pose
	return NO_REBOUND

func _present(e:Dictionary) -> void:
	var a = actors[e.id]
	a.body.global_position=e.pos
	a.body.visible = world.visible_at(e.pos) and not (procession and d.locked and e.rank!=2)
	if a.body.visible and a.has("focus"):a.focus.update(self,e,a.body)
	if ember:
		rules.sync_air_shape(e)
		if a.body.visible:
			a.model.skin.set_shader_parameter("lava_light",world.ember_warmth(e.pos))
			a.model.present(e,player.global_position,Tactics.gaze(e,a.mounted_at),rebound_pose(e))
		return
	if abyss:
		rules.sync_air_shape(e)
		a.model.visible=a.body.visible
		a.model.update_strip(e)
		return
	if not a.body.visible:
		return
	var model = a.model
	var t = Stats.stats(e.kind)
	if procession:model.paint.set_shader_parameter("warrior_foot",player.global_position)
	# An aggroed forest mob can still have full HP. Do not detach and
	# reattach its billboard in set_hp and pose on every physics step.
	model.set_hp(e.hp/e.max_hp,t.rank==1 or (forest_view!=null and e.aggro))
	var pose:=rebound_pose(e)
	var rebounding:=not pose.is_empty()
	if not rebounding:pose=rules.active(e)
	model.pose(Tactics.gaze(e,a.mounted_at),e.clock,e.lift,e.stride,e.wind,e.strike,e.flash*6,e,pose)
	cc.pose(e,model)
	if e.weaken>0:
		fx.arc(e.pos+UP*(e.lift+.15),t.r*Stats.visual_scale(e.kind)+.12,.06,Effects.SPELL)
	if e.stun>0 and not rebounding:
		fx.arc(e.pos+UP*(e.lift+Stats.visual_top(e.kind,t.h)+.23),.38,.08,Effects.GOLD,e.face.rotated(UP,e.clock*10),2.35)

func _abyss_begin(dt:float):
	var boss:Dictionary=d.enemies.get("abyss_boss",{})
	if not d.boss_dead and not d.locked and not boss.is_empty() and not boss.dead and world.in_arena(player.global_position):
		for e in d.enemies.values():
			if not e.dead and e.rank!=2 and (e.aggro or actors.has(e.id)):abyss.disengage(e)
		state.bolts.clear()
		rules.clear_conditions()
		d.locked=true
		d.flawless=true
		boss.aggro=true
		d.safe_pos=rules.ground(player.global_position)
		feedback.emit("bell/1")
	if d.locked:
		rules.restrict_player()
		# The mining chamber has a round walkable rim. Match the player
		# clamp exactly, without bringing the stag's square fence into it.
		var radius:float=d.layout.arena_radius
		var a:Vector3=d.layout.boss+Vector3.RIGHT*radius
		a.y=world.ground(a)+.07
		for i in range(1,73):
			var b:Vector3=d.layout.boss+Vector3.RIGHT.rotated(UP,i*TAU/72.)*radius
			b.y=world.ground(b)+.07
			fx.beam(a,b,.095,Color("ab9cf8ce"))
			a=b
	abyss.begin(dt)

func tick(dt:float, attack_held:bool, skill:int=-1, ult:bool=false) -> void:
	if d.hp<=0 or dt<=0:
		return
	HitReaction.advance(state,dt)
	if trails: trails.begin_step()
	fx.begin()
	accents.start_tick(dt,run.settings)
	_wake(dt)
	fighting = false
	aggro_count = 0
	_hero_hit = false
	_hero_safe = world.is_safe(player.global_position)
	_spikes = world.spikes()
	Cave.begin(self)
	EmberGear.begin(self)
	if ember:ember.begin(dt)
	elif abyss:_abyss_begin(dt)
	else:rules.begin(dt)
	# If the arena seals behind an unarmed hero, move the same weapon inside.
	if dropped_weapon and d.locked and not rules.in_bounds(state.dropped_weapon):
		_plant_weapon(DroppedWeapon.landing(self,d.face))
	if not abyss and not ember and not procession and d.get("nightmare",false): _mists(dt)
	var remaining:float=d.get("roll_cd",0.)
	var rolling:=Motion.phase(remaining,Motion.cooldown(d))>=0.
	var knocked_down:bool=HitReaction.locked(state) or (procession and rules.controlled("stun"))
	var physical_attack:=attack_held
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
	if not abyss and not rolling and not dashing and not _hero_safe and (not casting or arts.id not in [1,7,8,9,12,14]):
		_separate_bodies(dt)
	# Walking, falling and knockback can cross the waterline after input.
	if warrior and not swimming and player.in_water():
		enter_water()
		casting=false
	if casting:
		warrior.hit_stop=0.
		warrior.ignore_hold=attack_held
		warrior.vfx.update(dt,warrior.s,null,PackedVector3Array(),false)
		arts.step(dt)
		rules.restrict_player()
		_hero_safe=world.is_safe(player.position)
	elif warrior:
		# A held key across a dodge is not a new press when control returns.
		warrior.step(dt,physical_attack,swimming or rolling or knocked_down or dashing or run.disarmed())
		arts.rig.recover(dt,not warrior.s.action and not knocked_down and not rolling)
	else:
		_swing(dt,attack_held and not run.disarmed())
	if arts:arts.travel(dt)
	Cave.pools(self)
	regalia.advance(self,rolling)
	EmberGear.tick(self,dt)
	for e in near:
		if not e.dead and e.has("fang_ticks"): _fang_tick(e, dt)
		if not e.dead and e.has("bleed_left"): _bleed_tick(e, dt)
	_traps(dt)
	_bolts(dt)
	if ember:ember.advance(dt)
	elif abyss:abyss.advance(dt)
	else:rules.advance(dt)
	if state.erase("shield_burst") and d.hp > 0. and not _hero_safe:
		if arts: arts.fx.paths.break_guard(player.position, player.face)
		fx.arc(player.position+UP*.2, 5., .18, Effects.STEEL)
		fx.burst(player.position+UP, Effects.STEEL, 14)
		for e in near:
			var diff := flat(e.pos-player.position)
			if diff.length_squared() <= 25. and _target(e, player.position.y-1.5, player.position.y+1.5) and melee_line(player.position+UP, e.pos+UP):
				cc.impulse(e, diff.normalized(), 6.9, 4.6, 1.)
	if state.get("roar_shield", 0.) > 0.:
		fx.arc(player.position+UP*.7, .85, .05, Color("91e3ce"), d.face, 4.8)
	for e in near:
		if e.dead or d.hp<=0:
			continue
		_present(e)
		if e.get("guardian",false) and not d.boss_dead and actors[e.id].body.visible:
			fx.arc(e.pos+UP*.13,Stats.stats(e.kind).r+.27,.065,Color("ff975b"),e.face.rotated(UP,d.elapsed),2.72)
		if e.get("enraged",false) and actors[e.id].body.visible:
			fx.arc(e.pos+UP*.18,Stats.stats(e.kind).r+.42,.10,Color("ff4234"),e.face.rotated(UP,-d.elapsed*3.),4.9)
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
	if forest_view:forest_view.sync(self)
	if arts:
		if d.hp<=0.:arts.clear()
		else:arts.fx.tick(dt,arts)
	regalia.draw(self)
	accents.finish_tick()
	fx.end(dt)

# Synchronous main-thread ray tests share only the request object. Keep
# every ray, including the second ray against a moving enemy or a broken prop.
var _sight_ray:=PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.UP,1)
func clear_line(a:Vector3, b:Vector3) -> bool:
	if a.is_equal_approx(b):
		return true
	_sight_ray.from=a
	_sight_ray.to=b
	return get_world_3d().direct_space_state.intersect_ray(_sight_ray).is_empty()

func melee_line(a:Vector3,b:Vector3) -> bool:
	return clear_line(a,b) and (not trails or trails.within_reach(a,b))

func _target(e:Dictionary, lo:float, hi:float) -> bool:
	if e.dead or e.get("egg",false) or _hero_safe or world.is_safe(e.pos) or (e.rank==2 or e.owner in ["morgas","ember_boss"])!=d.locked:
		return false
	if abyss and not abyss.targetable(e.get("target",e)):return false
	var bottom = e.pos.y+e.lift
	var shape:Dictionary=e.shape if e.has("shape") else Stats.stats(e.kind)
	return lo <= bottom+shape.h and hi>=bottom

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
		if procession and (e.court_id==18 or e.get("scattered",false) or e.get("marching",false) or (e.action_code==2207 and e.mode=="wind")):continue
		var delta := flat(pos+shift-e.pos)
		var t:Dictionary = Stats.stats(e.kind)
		# Only forest encounters use the extra separation tuned for their rigs.
		# All other floors keep their authored contact radius at any render size.
		var contact_scale:=lerpf(1.,Stats.visual_scale(e.kind),.7) if Stats.TYPES.has(e.kind) else 1.
		var radius:float = Motion.BODY_RADIUS+t.r*contact_scale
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
		if e.rank<2 and not e.cast and not e.has("move_data") and e.get("ember_id",0) not in [12,18,26]:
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
		var end:Vector3 = rules.bounded_position(pos+motion)
		if pos.distance_squared_to(end)<.00000001: return
		if world.ground(end)<world.ground(pos)-rules.max_step-.012 or world.is_safe(end): return
		var hit := player.move_and_collide(end-pos)
		if not hit: return
		motion = hit.get_remainder().slide(hit.get_normal())

# Fallback for unrigged actors. A live warrior only uses the V3 controller.
func _swing(dt:float, pressed:bool) -> void:
	state.next = maxf(0,state.next-dt)
	if pressed and state.next<.00001:
		state.cave_swing = state.get("cave_swing", 0) + 1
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
	regalia.release(self,false)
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
		if offset.length()>reach+Stats.stats(e.kind).r*.5 or (offset.length_squared()>.001 and face.dot(offset.normalized())<Stats.SWORD_DOT):
			continue
		if not melee_line(origin,e.pos+UP*(e.lift+Stats.stats(e.kind).h*.54)):
			continue
		state.hit[e.id] = true
		_hit(e,1.0,face,true)
		if not state.charged and e.owner=="":
			state.charged = true
			run.charge()
	_objects(pos,origin,reach,face)

func _objects(pos:Vector3,origin:Vector3,reach:float,face:Vector3):
	if abyss:abyss.hit_objects(reach,face,origin)
	else:rules.hit_objects(reach,face,origin)
	for id in _props:
		var o = d.objects[id]
		if o.used or pos.distance_squared_to(o.pos)>81:
			continue
		var point:Vector3 = o.pos
		if o.kind=="wall":
			var axis:Vector3 = o.normal.cross(UP)
			point += axis*clampf((pos-o.pos).dot(axis),-3.2,3.2)
		elif o.kind=="shutter":
			var tangent:Vector3=o.axis.cross(UP)
			point+=tangent*clampf((pos-point).dot(tangent),-1.44,1.44)
		var offset = flat(point-pos)
		if offset.length()>reach+.5 or (offset.length_squared()>.001 and face.dot(offset.normalized())<Stats.SWORD_DOT):
			continue
		var h = 3.8 if o.kind=="wall" else 1.06
		if point.y+h<pos.y+Stats.SWORD_BASE or point.y>pos.y+Stats.SWORD_HEIGHT:
			continue
		var check = point+UP*clampf(origin.y-point.y,.15,h-.1)
		if not melee_line(origin,check.move_toward(origin,.76)):
			continue
		if Forage.TINT.has(o.kind):
			Forage.strike(self,o,check)
		else:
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
		if ember:ember.displace(state.knock*dt)
		else:_displace(state.knock*dt)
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
			if flat(e.pos-at).length()>1+Stats.stats(e.kind).r or not melee_line(at+UP,e.pos+UP):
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
func weapon_damage(e:Dictionary,factor:float,ordinary:bool,cut:int,primary:bool=true,instance:Dictionary={}):
	if procession and e.has("court_owner"):
		if not rules.select_part(e,ordinary,cut,instance):return
		e=e.court_owner
	# Use the struck body for combat text, but leave HP and kill credit on the owner.
	var contact_at:Vector3=rules.part_position if procession and rules.part_id==e.id else Vector3.INF
	if procession:
		factor*=rules.direct(e,ordinary,cut,instance)
		if factor<=0.:return
	if ember and e.ember_id==26:
		var points:int=ember.pin_contact(e,ordinary,instance)
		if points>0:_damage_enemy(e,points,false,true,cut,DamageKind.PIN)
		return
	var crit = run.randf_combat()<_sheet.crit
	var hunting: bool = state.get("hunt_crit", false) and (ordinary or (primary and cut in [1,3,4,7,8,9,11,13,14,15,16]))
	if hunting: crit = true
	var armor:float=0. if e.exposed>0. else Stats.stats(e.kind).armor
	if e.rank==2 and e.exposed<=0. and d.get("nightmare",false) and not abyss and not ember and not procession:
		armor=Nightmare.boss_armor(d)
	if e.get("frenzy",false): armor*=.5
	if e.sunder and e.weaken>0:
		armor *= Stats.ROAR_ARMOR
	# Apply on-hit branch rules from the attack's snapshot, even if the board
	# was opened while a cast or its projectiles were already in flight.
	var path_rank := 0
	if not ordinary and cut in [4,13,14]:
		if instance.is_empty(): path_rank = run.branch_rank(run.Arts.IDS[cut], 2)
		elif instance.get("branch", -1) == 2: path_rank = instance.rank
	var broken: bool = e.get("break_until", 0.) > d.elapsed
	if broken: armor *= 1. - e.break_ratio
	if cut == 14 and path_rank == 3 and (broken or e.down > 0. or e.exposed > 0.):
		factor *= 1.5
	if Cave.lance(self, e, ordinary): factor *= 1.25
	var gaze:=regalia.eyes(self,e)
	factor*=1.+gaze*.04
	if not ordinary and EmberGear.boosted(self,instance):factor*=1.25
	var raw = _sheet.atk*factor*(_sheet.mult if crit else 1.0)
	var before: float = e.hp
	_damage_enemy(e,rules.defend(e,raw*100.0/(100+armor),ordinary),crit,true,cut,DamageKind.DIRECT,Color.TRANSPARENT,contact_at)
	if e.get("egg",false):return
	if e.hp >= before: return
	var direct_loss: float = before - e.hp
	if hunting:
		state.erase("hunt_crit")
		if arts: arts.fx.paths.reaction(12,1,true,e.pos+UP*(.95+e.lift),"crit")
	if not ordinary and not e.dead:
		if cut in [4,14] and path_rank >= 2:
			var ratio := .30 if cut == 14 else .25
			if not broken or ratio >= e.break_ratio:
				e.break_ratio = ratio
				e.break_until = d.elapsed + (5. if cut == 14 else 4.)
			fx.burst(e.pos+UP, Color("efc06f"), 6)
			if arts: arts.fx.paths.reaction(cut,2,path_rank==3,e.pos+UP*(.83+e.lift),"break")
		if cut == 13 and path_rank >= 2:
			e.bleed_mastered = path_rank == 3
			e.bleed_left = 4
			e.bleed_clock = e.get("bleed_clock", 1.)
			e.bleed_power = _sheet.atk * .3 * 100. / (100. + armor)
		elif cut != 13 and e.has("bleed_left") and e.bleed_mastered:
			_bleed_tick(e, 0., true)
	var hp_before_leech: float = d.hp
	run.blood_leech(before - e.hp, ordinary, _sheet.hp)
	if arts and d.hp > hp_before_leech:
		arts.fx.paths.reaction(2,0,run.branch_rank("blood",0)==3,e.pos+UP*(.67+e.lift),"drain")
	if ordinary and not run.disarmed():
		match d.gear.get("weapon", {}).get("id", ""):
			"blood_greatsword":
				d.hp = minf(_sheet.hp, d.hp + (before - e.hp) * .05)
			"spider_sword":
				if not e.dead and run.randf_combat() < .25:
					# Refresh the duration, preserving progress towards the next tick.
					e.fang_ticks = 3
					e.fang_clock = e.get("fang_clock", 1.)

	Cave.contact(self, e, direct_loss, ordinary, instance)
	regalia.contact(self,e,direct_loss,ordinary,instance,gaze)
	EmberGear.contact(self,e,direct_loss,ordinary,instance)

# Bleeding refreshes on the second horizontal cut. Bursting consumes exactly
# the unspent ticks. Both go through enemy shields, but cannot trigger on-hit again.
func _bleed_tick(e: Dictionary, dt: float, burst := false):
	e.bleed_clock -= dt
	while not e.dead and (burst or e.bleed_clock <= .00001):
		e.bleed_clock += 1.
		var count: int = e.bleed_left if burst else 1
		e.bleed_left -= count
		if _target(e, -INF, INF):
			var before: float = e.hp
			_damage_enemy(e, rules.defend(e, e.bleed_power * count, false))
			if not burst: run.blood_leech(before - e.hp, false, _sheet.hp)
			elif arts and before>e.hp: arts.fx.paths.reaction(13,2,true,e.pos+UP*(.64+e.lift),"rend")
			if world.visible_at(e.pos): fx.burst(e.pos + UP * .6, Color("e65661"), 12 if burst else 4)
		if e.get("bleed_left",0) == 0:
			e.erase("bleed_mastered")
			e.erase("bleed_left")
			e.erase("bleed_clock")
			e.erase("bleed_power")
			break

func _fang_tick(e: Dictionary, dt: float):
	e.fang_clock -= dt
	while e.fang_clock <= 0. and not e.dead:
		e.fang_clock += 1.
		e.fang_ticks -= 1
		if _target(e, -INF, INF):
			_damage_enemy(e, rules.defend(e, 2., false))
			if world.visible_at(e.pos): fx.burst(e.pos + UP * .5, Color("9ad73d"), 4)
		if e.get("fang_ticks",0) == 0:
			e.erase("fang_ticks")
			e.erase("fang_clock")
			break

func _hit(e:Dictionary, factor:float, direction:Vector3,ordinary:=false) -> void:
	var cut:int=warrior.s.action if warrior and ordinary and warrior.s.action in [1,2,3,4] else 0
	weapon_damage(e,factor,ordinary,cut)
	if e.rank<2 and not e.dead and e.mode not in ["wind","act"]:
		e.recoil = direction*(1.42 if e.rank else 3.45)
	_hero_hit = true

enum DamageKind { DIRECT, SECONDARY, ECHO, PIN }
func _damage_enemy(e:Dictionary, amount:float, crit:bool=false, provoked:bool=false,cut:=0,kind:=DamageKind.DIRECT,bonus:=Color.TRANSPARENT,contact_at:=Vector3.INF) -> void:
	if e.dead or amount<=0 or d.hp<=0 or (e.rank==2 or e.owner in ["morgas","ember_boss"])!=d.locked:
		return
	var before:float=e.hp
	if ember and kind!=DamageKind.PIN:
		amount=ember.defend(e,amount,kind==DamageKind.DIRECT,cut)
		if amount<=0.:return
	# Same-target echoes already use the HP lost after the original stance check.
	if abyss and kind!=DamageKind.ECHO:
		amount=abyss.defend(e,amount)
		if amount<=0.:return
	e.hp = maxf(0,e.hp-amount)
	if procession:rules.after_loss(e,before)
	e.flash = .15
	if provoked and (e.aggro or rules.can_engage(e)):
		e.aggro = true
		e.lost = 0.0
		e.last = player.global_position
	if abyss:
		var heavy:bool=(warrior!=null and warrior.s.action in [4,5]) or cut in [4,5,8,14,15,16]
		abyss.hit(e,before,heavy)
	if not contact_at.is_finite():contact_at=e.pos
	if world.visible_at(contact_at):
		var h:float = Stats.stats(e.kind).h*Stats.visual_scale(e.kind)
		# Tall enemies can extend above the camera and behind the boss HUD.
		var label_at:Vector3=contact_at+UP*(e.lift+minf(h,4.))
		if warrior and warrior.s.action==5 and warrior.s.slam_step>1:
			var view=get_viewport().get_camera_3d()
			if view:label_at+=view.global_basis.x*(.72 if warrior.s.slam_step==2 else -.72)
		var melee:bool=cut>0 or (warrior!=null and warrior.s.action in [5,6] and kind==DamageKind.DIRECT)
		if melee:
			# Reserve a short column on the outer side of the target. Keep the
			# launch path and health bar clear. The blade contact emits its own sparks.
			var cam:=get_viewport().get_camera_3d()
			if cam:
				var right:=cam.global_basis.x
				var sign_side:=1. if right.dot(contact_at-player.global_position)>=0. else -1.
				var offset:=right*sign_side*(.77 if cut%2==0 else .68)
				var sx:=cam.unproject_position(label_at+offset).x
				var margin:=get_viewport().get_visible_rect().size.x*.055
				if sx<margin or sx>get_viewport().get_visible_rect().size.x-margin:offset*= -1.
				label_at+=offset+UP*.09
		if bonus.a>0.:
			# Keep the item's total apart from the primary damage number.
			var view:=get_viewport().get_camera_3d()
			if view:
				var right:=view.global_basis.x
				var side:=1. if right.dot(contact_at-player.global_position)>=0. else -1.
				label_at-=right*side*.89+view.global_basis.y*.12
			fx.damage(label_at,amount,bonus,false,true,e.id)
		else:
			fx.damage(label_at,amount,Effects.GOLD if crit else Color.WHITE,crit,melee)
		if not melee and bonus.a==0.:fx.burst(contact_at+UP*(e.lift+h*.5),Effects.GOLD if crit else Effects.FIRE)
	if ember and ember.after_hit(e,before):return
	if e.hp<=0:
		_die(e,kind!=DamageKind.DIRECT)

func _die(e:Dictionary,secondary:=false) -> void:
	if e.dead:
		return
	e.dead = true
	e.hp = 0.0
	homeward.clear(e)
	e.aggro = false
	rules.on_death(e)
	if abyss:abyss.on_death(e)
	var reward:bool=not ember or ember.on_death(e)
	_retire(e.id)
	if world.visible_at(e.pos):
		fx.burst(e.pos+UP*(e.lift+.5),Effects.GOLD,18)
	if not reward or e.owner!="":
		return
	var at = e.pos
	if procession and e.court_id in [5,12]:
		at=rules.shore_drop(e)
	elif abyss:
		at = LootGround.resolve(self,e,at)
	else:
		var floor_y = world.ground(at)
		if floor_y < -5 or absf(floor_y-at.y)>1.85:
			at = e.home
		else:
			at.y = floor_y
	var refill: float = d.get("blink_refill",0.)
	var unlock_sword:bool=ember!=null and e.rank==2 and d.get("phoenix_due",false)
	var unlock_flame:bool=ember!=null and e.rank==2 and not d.get("white_flame",false)
	var first:int=d.serial+1
	run.kill(e.id,e.kind,e.rank,at,run.Def.ANGEL_CHANCE,secondary)
	if ember:EmberGround.settle(self,first)
	if arts and d.get("blink_refill",0.)>refill:
		arts.fx.paths.reaction(9,0,true,player.position+UP*1.42,"charge")
	if e.get("guardian",false) and not d.boss_dead:
		run.message="鹿神祝福「%s」已解除  ·  剩余 %d/4"%[Nightmare.BLESSINGS[e.kind][0],Nightmare.remaining(d)]
	if e.rank==2 and ember:
		run.message="击败烬翎，通往血泣神庭的传送门已开启"
		if unlock_sword and not d.get("phoenix_due",true):run.message+="  ·  解锁烬翎剑"
		if unlock_flame and d.white_flame:run.message+="  ·  白焰"
	elif e.rank==2:
		if procession:
			run.message="击败绛离，青色传送门已开启" if d.objects.has("portal") else "击败绛离，月下钟楼已解封"
		else:
			run.message="击败%s，青色传送门已开启"%Stats.stats(e.kind).name

func _plant_weapon(at:Vector3) -> void:
	run.Traits.remove(d,"weapon")
	state.dropped_weapon = at
	if dropped_weapon:
		dropped_weapon.global_position = at
		return
	dropped_weapon = DroppedWeapon.new()
	add_child(dropped_weapon)
	dropped_weapon.plant(player,at)

func can_recover_weapon() -> bool:
	if not dropped_weapon or d.hp<=0. or HitReaction.locked(state) or (warrior and player.in_water()): return false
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
	var armored: bool = run.armored()
	EmberGear.dodge(self,source,amount)
	var dealt = Cave.incoming(self, amount, source)
	if dealt<=0:
		return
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
	state.knock = Vector3.ZERO if armored or procession else direction.normalized()*minf(5,amount*.34)
	var at = player.global_position+UP
	fx.received(at+UP,dealt)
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
			if _on_spike(e.pos+UP*e.lift,Stats.stats(e.kind).h,spike) and not world.is_safe(e.pos):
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
			if flat(e.pos-b.pos).length()<.72+Stats.stats(e.kind).r and clear_line(b.pos,e.pos+UP*(e.lift+.5)):
				b.hit[e.id] = true
				_hit(e,b.power,b.dir)
		state.bolts.append(b)
