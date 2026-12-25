extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/forest_statues.gd
## For engine captures set STATUE_SHOTS to a directory and omit --headless.
const Sites=preload("res://scripts/world/statue_sites.gd")
const Nav=preload("res://scripts/world/trail_nav.gd")
const Plan=preload("res://scripts/world/layout.gd")
const Texts=preload("res://i18n/zh_cn.gd")
var app
var failed:=0
var checks:=0
var shots:=OS.get_environment("STATUE_SHOTS")

func _initialize():test.call_deferred()

func check(condition:bool,label:String):
	checks+=1
	if not condition:
		failed+=1
		printerr("FAIL ",label)

func frames(n:=3):
	for j in n: await process_frame

func tap(code:int):
	for pressed in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.pressed=pressed
		root.push_input(ev,true)

func touch(action:String):
	await frames()
	for pair in app.ui.actions:
		if pair[1]!=action:continue
		for pressed in [true,false]:
			var ev:=InputEventScreenTouch.new()
			ev.index=4
			ev.pressed=pressed
			ev.position=pair[0].get_center()
			root.push_input(ev,true)
		return
	check(false,"touch action "+action)

func capture(tag:String):
	if shots.is_empty() or DisplayServer.get_name()=="headless":return
	await frames(3)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(tag+".png"))==OK,"capture "+tag)

func placement_test():
	var compact=Plan.Settings.preset(3)
	compact.map_width=240
	compact.map_depth=240
	var small:=Plan.new()
	small.generate(1012,compact)
	var wooded:=Plan.new()
	var map:=wooded.generate(1012,compact,true,false)
	Sites.restore({"layout":map,"floor":1,"objects":wooded.objects,"pos":map.spawn,
		"safe_pos":map.spawn,"enemies":{}})
	for key in Sites.IDS:
		check(small.objects.has("statue_"+key),"compact site "+key)
		check(wooded.objects.has("statue_"+key),"compact legacy site "+key)
		var lines=Texts.STATUES[key].history.split("\n")
		check(lines.size()==4,"story paragraphs "+key)
		for line in lines:check(line.length()<=24,"story width "+key)
	var prior:={}
	for seed_value in [354,1012,354]:
		var plan:=Plan.new()
		var layout:=plan.generate(seed_value)
		var placed:={}
		for key in Sites.IDS:
			var o:Dictionary=plan.objects.get("statue_"+key,{})
			check(not o.is_empty(),"placement "+key)
			if o.is_empty():continue
			if prior:
				check((o==prior.get(key))==(seed_value==354),"seed "+key)
			for other in placed.values():check(o.pos.distance_to(other.pos)>27.,"spacing")
			placed[key]=o
			for spawn in layout.spawns:
				check(((spawn.pos-o.pos)*Sites.FLAT).length()>6.,"encounter "+key)
		if not prior:prior=placed
	var plan:=Plan.new()
	var layout:=plan.generate(354,null,true,false)
	check(plan.objects.values().all(func(o):return o.kind!="statue"),"not on next floor")
	var old:={"layout":layout,"floor":1,"objects":plan.objects,"pos":prior.keeper.pos,
		"safe_pos":layout.spawn,"enemies":{}}
	var original:Dictionary=old.objects.duplicate(true)
	var tiles:Array=layout.tiles.duplicate(true)
	Sites.restore(old)
	for id in original: check(old.objects[id]==original[id],"old object "+id)
	check(layout.tiles==tiles,"old terrain unchanged")
	for key in Sites.IDS:
		var o:Dictionary=old.objects.get("statue_"+key,{})
		check(o and old.pos.distance_to(o.pos)>4.,"migrate away from player "+key)
	var migrated:Dictionary=old.objects.duplicate(true)
	Sites.restore(old)
	check(old.objects==migrated,"no duplicate on resume")

func move_to(p:Vector3):
	p.y=app.world.ground(p)
	app.player.position=p
	app.player.velocity=Vector3.ZERO
	app.world._refresh(p)
	app.follow(0,true)
	app.find_nearby()

func test():
	placement_test()
	var saves:=DirAccess.create_temp("forest_statues")
	app=load("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder=saves.get_current_dir()
	root.add_child(app)
	await frames()
	app.action("choose")
	app.start(354)
	app.lasting=0.
	await frames(5)
	var d:Dictionary=app.run.d
	var nav:=Nav.new(app.world,d)
	var placed:={}
	for key in Sites.IDS:
		var id:String="statue_"+key
		var o:Dictionary=d.objects[id]
		placed[id]=o.duplicate()
		var p:Vector3=o.pos
		check(not nav.passable(Nav.cell(p)),key+" solid")
		for x in range(-1,2):
			for z in range(-1,2):check(absf(app.world.ground(p+Vector3(x,0,z))-p.y)<.001,"level plinth "+key)
		move_to(p+Vector3(4,0,0))
		await frames()
		check(id not in app.nearby,"out of reach "+key)
		tap(KEY_E)
		check(app.page()!="statue","no remote access "+key)
		app.lasting=0.
		move_to(p+app.pad.view_axes.x*1.88+app.pad.view_axes.z*1.06)
		app.set_zoom(.55)
		app.follow(0,true)
		await frames(8)
		var node=app.world._props.get(id)
		check(node!=null and node.is_visible_in_tree(),"stream "+key)
		check(node.find_children("*","MeshInstance3D",true,false).size()==1,"glb "+key)
		check(app.current==id and app.ui.actions.any(func(pair):return pair[1]=="use"),"prompt "+key)
		await physics_frame
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*6,p+Vector3.UP*.5,1)
		var hit:Dictionary=app.player.get_world_3d().direct_space_state.intersect_ray(ray)
		check(hit and node.is_ancestor_of(hit.collider),"physical collider "+key)
		await capture(key)
		tap(KEY_E)
		var t:float=d.elapsed
		await frames()
		check(app.page()=="statue" and app.current==id and app.ui._idol._key==key,"open "+key)
		check(t==d.elapsed and not o.used,"freeze while reading "+key)
		await capture(key+"_story")
		tap(KEY_E)
		check(app.page()=="","close "+key)
		tap(KEY_E)
		check(app.page()=="statue","read again "+key)
		tap(KEY_ESCAPE)
		check(app.page()=="","escape "+key)
	tap(KEY_M)
	check(app.page()=="map","open map after discovery")
	await capture("map")
	tap(KEY_ESCAPE)
	app.pad.bind({"use":KEY_F})
	tap(KEY_E)
	check(app.page()=="","old binding ignored")
	tap(KEY_F)
	check(app.page()=="statue","rebound")
	tap(KEY_F)
	app.pad.mobile=true
	app.ui.queue_redraw()
	await touch("use")
	check(app.page()=="statue","touch read")
	await touch("back")
	check(app.page()=="","touch back")
	app.pad.mobile=false
	app.save()
	app.start(0,true)
	for id in placed:check(app.run.d.objects[id]==placed[id],"resume "+id)
	app.back()
	await frames()
	check(app.current=="statue_fox","resume interaction")
	print("Statue checks=",checks," failures=",failed)
	# A fixed-fps capture can finish several frames before the audio
	# thread releases the scene's last playback. Allow one real drain.
	for player in app.find_children("*","AudioStreamPlayer",true,false):player.stop()
	app.queue_free()
	await frames()
	var deadline=Time.get_ticks_msec()+180
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(10)
		await process_frame
	quit(int(failed!=0))
