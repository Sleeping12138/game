extends "res://tests/azure_walk.gd"
## Use the existing 60 Hz stick replay to traverse the actual fourth floor.
## Run with --headless --fixed-fps 60 -s tests/crimson_walk.gd.
const Garden=preload("res://scripts/world/crimson/plan.gd")

func _exclude(p:Vector2,r:float):
	var base:=Vector2i(p.floor())
	for x in range(-4,5):
		for z in range(-4,5):
			var c:=base+Vector2i(x,z)
			if (Vector2(c)+Vector2(.5,.5)).distance_to(p)<r+.86:solid[c]=true

func _survey():
	for t in app.world._landscape.districts.tiles.values():
		if t.has("site"):
			for shape in app.world._landscape.Districts.obstacles(t.site,t.anchor):
				_exclude(xy(shape[0]),shape[1])
		for a in t.decor:
			match a.kind:
				"maple":_exclude(xy(a.pos),.55*a.scale)
				"veins":_exclude(xy(a.pos),1.13*a.scale)
				"god_tree":_exclude(xy(a.pos),1.9)
				"bell_gate":
					for side in [-1.,1.]:
						_exclude(xy(a.pos)+Vector2(Garden.POST_X*side,0.).rotated(-a.yaw),.32)
						_exclude(xy(a.pos)+Vector2(Garden.LAMP_X*side,1.45).rotated(-a.yaw),.44)
	super()

func _start():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for i in 3:await process_frame
	app.start_crimson(354,false)
	var d:Dictionary=app.run.d
	for i in 6:await physics_frame
	initial_hp=d.hp
	check(app.player.is_on_floor() and not app.player.in_water() and d.floor==4,"dry arrival")
	_survey()
	check(await _drive(Vector2(13.3,0.)),"cross stone bridge")
	check(await _drive(Vector2.ZERO),"return from bridge")
	check(await _drive(Garden.GATE),"climb lantern stairs")
	check(await _drive(Garden.GATE+Vector2(-2.,0.)),"through belfry gate")
	check(await _drive(Vector2.ZERO),"return to courtyard")
	check(flooded==0,"dry bridge and gate")
	check(await _drive(Garden.POOL),"descend blood falls")
	app.pad.stick=Vector2.ZERO
	for i in 45:
		await physics_frame
		if app.player.in_water():flooded+=1
	check(flooded>30 and app.player.in_water() and app.player.position.y< -2.,"swim in basin")
	check(app.save(),"save in pool")
	check(await _drive(Garden.POOL+Vector2(.1,-7.4)),"climb out on far bank")
	app.pad.stick=Vector2.ZERO
	for i in 15:await physics_frame
	check(app.player.is_on_floor() and not app.player.in_water(),"dry far bank")
	var wet:=flooded
	for key in ["shop","cache_c","forge","cache_b","summit","altar","cache_a","master"]:
		var p:Vector3=d.layout.boss if key=="summit" else d.objects[key].pos
		if not await _go(key,xy(p)):break
		if key=="summit":continue
		app.find_nearby()
		check(key in app.nearby,"interact "+key)
		if key=="cache_c":
			app.pad.held["use"]=true
			app.interact(key)
			for frame in 90:await physics_frame
			app.pad.held.clear()
			check(d.objects[key].used,"opened chest")
		if key in ["shop","forge","master"]:
			app.interact(key)
			check(app.page()==key,"open "+key)
			app.back()
			check(app.page()=="","close "+key)
	# Cross to the far bank and walk the entire outer circuit. No room
	# teleport, jumping, swimming or disabling the scene's collisions.
	for k in range(22):
		var i:int=(14+k)%d.layout.outer_road.size()
		if not await _go("bend "+str(i),d.layout.outer_road[i]):break
	check(flooded==wet and steps>3000,"connected dry paths")
	check(d.hp==initial_hp and d.enemies.is_empty() and not d.locked,"no unintended encounters")
	check(app.save(),"save exploration")
	print("Crimson travel ",roundi(travel)," m, ",steps," physics steps, ",flooded," in water, checks=",checks," failures=",errors)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit(int(errors>0))
