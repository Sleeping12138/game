extends "res://tests/azure_walk.gd"
## Input replay via the same stick vector as a live touch controller.
func _exclude(p:Vector2,r:float):
	var base:=Vector2i(p.floor())
	for x in range(-4,5):
		for z in range(-4,5):
			var c:=base+Vector2i(x,z)
			if (Vector2(c)+Vector2(.5,.5)).distance_to(p)<r+.87:solid[c]=true

func _survey():
	for t in app.run.d.layout.tiles:
		for a in t.decor:
			match a.kind:
				"obelisk":_exclude(xy(a.pos),.46*a.scale)
				"brazier":_exclude(xy(a.pos),.57*a.scale)
				"basalt":_exclude(xy(a.pos),.49*a.scale)
	# Survey the actual rotated footprints of the new industrial buildings.
	for shape in app.world._landscape.city.root.find_children("*","CollisionShape3D",true,false):
		if not shape.get_parent().collision_layer:continue
		var tr=shape.global_transform
		var edge=shape.shape.size*.5
		var extent=ceili(edge.x+edge.z+1.5)
		for x in range(-extent,extent+1):
			for z in range(-extent,extent+1):
				var cell=Vector2i(floori(tr.origin.x)+x,floori(tr.origin.z)+z)
				var relative=tr.basis.transposed()*(Vector3(cell.x+.5,tr.origin.y,cell.y+.5)-tr.origin)
				if absf(relative.x)<edge.x+.56 and absf(relative.z)<edge.z+.56:solid[cell]=true
	for side in [-1.,1.]:_exclude(Vector2(side*2.2,2.8),.57)
	for x in range(-3,4):_exclude(Vector2(x,9),.92)
	super()

func _start():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for i in 3:await process_frame
	app.start_ember(354)
	var d:Dictionary=app.run.d
	for i in 6:await physics_frame
	initial_hp=d.hp
	check(app.player.is_on_floor() and not app.player.in_water() and d.floor==3,"dry arrival")
	_survey()
	check(await _drive(Vector2(0,7.1)),"cross drawbridge")
	app.pad.stick=app.pad.view_xy(Vector3.BACK)
	for i in 36:await physics_frame
	check(app.player.position.z<8.61 and app.player.position.z>7.4,"closed gate blocks")
	check(await _drive(Vector2.ZERO),"return to court")
	check(await _drive(Vector2(-12.,0.)),"climb promenade")
	check(app.player.position.y>1.,"real stair elevation")
	check(await _drive(Vector2.ZERO),"down stairs")
	# A regular jump clears the two-metre branch by the drawbridge.
	check(await _drive(Vector2(1.8,6.2)),"jump approach")
	app.pad.presses["jump"]=true
	check(await _drive(Vector2(6.5,6.2)),"jump over channel")
	app.pad.stick=Vector2.ZERO
	for i in 10:await physics_frame
	check(app.player.is_on_floor() and d.hp==initial_hp,"land on far bank")
	app.pad.presses["jump"]=true
	check(await _drive(Vector2(1.8,6.2)),"jump back")
	check(await _drive(Vector2(0,5.3)),"clear chain")
	check(await _drive(Vector2.ZERO),"return to disc")
	# Step off the disc into the open channel. Recovery should happen
	# before the capsule hits the bed and should never start a swim.
	app.pad.stick=app.pad.view_xy(Vector3.RIGHT)
	for i in 130:
		await physics_frame
		if app.player.in_water():flooded+=1
		if d.hp<initial_hp:break
	app.pad.stick=Vector2.ZERO
	check(d.hp==initial_hp-12 and app.combat.state.cause=="lava","lava contact damage")
	for i in 24:await physics_frame
	check(app.player.is_on_floor() and app.player.position.y>-.1 and d.hp==initial_hp-12,"safe recovery")
	initial_hp=d.hp
	check(await _drive(Vector2.ZERO),"return from lava")
	for key in ["master","cache_a","forge","summit","cache_c","cache_b","shop","altar"]:
		var p:Vector3=d.layout.boss if key=="summit" else d.objects[key].pos
		if not await _go(key,xy(p)):break
		if key=="summit":continue
		app.find_nearby()
		check(key in app.nearby,"interact "+key)
		if key=="cache_a":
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
	for key in ["pyre","coal","landing","stocks","dike","wharf","winch","maw","watch","bastion","race","twin_rail","bellows","quench","stamps","sentence"]:
		if not await _go(key,d.layout.districts[key]):break
	check(flooded==0 and steps>3000,"connected dry paths without swimming")
	check(d.hp==initial_hp and d.enemies.is_empty() and not d.locked,"no unintended encounters")
	check(app.save(),"save exploration")
	print("Ember travel ",roundi(travel)," m, ",steps," physics steps, ",flooded," swimming, checks=",checks," failures=",errors)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit(int(errors>0))
