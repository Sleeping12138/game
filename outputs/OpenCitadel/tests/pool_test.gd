extends SceneTree
const Combat = preload("res://scripts/combat/combat.gd")
const Run = preload("res://scripts/run/run.gd")
var checks := 0
var bad := 0

class Pad extends Node3D:
	func visible_at(_p): return true
	func ground(_p): return 0.0
	func in_arena(_p): return false
	func is_safe(_p): return false
	func spikes(): return []

func check(ok:bool, message:String):
	checks+=1
	if not ok:
		bad+=1
		print("FAIL ",message)

func _initialize():
	test.call_deferred()

func test():
	var arena := Pad.new()
	root.add_child(arena)
	var hero := CharacterBody3D.new()
	arena.add_child(hero)
	var c = Combat.new()
	arena.add_child(c)
	var r = Run.new("user://rigpool_"+str(Time.get_ticks_usec()))
	r.new_game(354)
	var d = r.d
	d.layout = {"spawn":Vector3.ZERO,"boss":Vector3.ZERO,"spawns":[]}
	c.setup(r,arena,hero)
	for kind in Combat.Stats.TYPES:
		Combat.Model.warm_rig(kind)
		Combat.Model.warm_rig(kind)
		var e=c.spawn_enemy(kind,kind,Vector3(4,0,0))
		c._wake()
		await physics_frame
		var body=c.actors[kind].body
		var model=c.actors[kind].model
		var query=PhysicsRayQueryParameters3D.create(Vector3(4,7,0),Vector3(4,-1,0),4)
		var direct=arena.get_world_3d().direct_space_state
		check(not direct.intersect_ray(query).is_empty(),kind+" active physics")
		model.obscure(true,Vector3.ZERO,1.5)
		model.pose(Vector3.FORWARD,1.5,0.,1.,.2,.3,.7,3)
		hero.position=Vector3(80,0,80)
		c._wake()
		await physics_frame
		check(not c.actors.has(kind) and not body.visible and direct.intersect_ray(query).is_empty(),kind+" inactive physics")
		e.phase=2
		e.hp=.5*e.max_hp
		hero.position=Vector3.ZERO
		c._wake()
		await physics_frame
		check(c.actors[kind].body==body and body.visible and not direct.intersect_ray(query).is_empty(),kind+" reused")
		check(is_equal_approx(model.bar_fg.scale.x,.61),kind+" hp")
		if kind=="boss":
			check(model.crown.material_override.albedo_color==Color(Combat.Model.EMBER),"phase 2 crown")
		c._retire(kind)
		e.dead=true
	for i in 18:
		var e=c.spawn_enemy("stress"+str(i),"guard",Vector3(2,0,0),"summoner" if i>12 else "")
		e.aggro=true
		e.stun=1.
	c.tick(1./60.,false)
	check(c.aggro_count==18 and c.actors.size()==18,"simultaneous aggro")
	hero.position=Vector3(55,0,55)
	c.tick(1./60.,false)
	await physics_frame
	check(c.aggro_count==0 and c._pool.guard.size()==3 and c.actors.is_empty(),"pool cap")
	for rep in 2:
		c.fx.begin()
		for i in 48:
			c.fx.damage(Vector3.ZERO,80+i,Color.WHITE,i%2==1)
			c.fx.burst(Vector3.ZERO,Color.WHITE,11)
		check(c.fx._particles.size()==528 and c.fx._labels.size()==48,"visible not capped")
		for i in 48:
			var label=c.fx._labels[i]
			check(label.visible and label.text==str(80+i)+("!" if i%2==1 else "") and label.modulate.a==1.0,"label reuse")
		c.fx.end(.016)
		for i in 45:
			c.fx.begin()
			c.fx.end(1./60.)
		await physics_frame
		check(c.fx._labels.is_empty() and c.fx._idle_labels.size()==24 and c.fx._idle_sparks.size()==192,"idle bounded")
	arena.free()
	print("pool checks ",checks," bad ",bad)
	quit(int(bad!=0))
