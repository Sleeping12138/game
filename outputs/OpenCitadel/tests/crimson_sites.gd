extends SceneTree
## Optional tour of the current preview, and a save / interaction regression.
## Not exported. The desktop map, other preview runs and campaign are separate.
const Main=preload("res://scenes/main.tscn")
const Districts=preload("res://scripts/world/crimson/districts.gd")
const Stops=["forge","shop","master","cache_a","altar","cache_b","cache_c","belfry","arrival"]
var temp:=DirAccess.create_temp("garden_tour")
var app
var d:Dictionary
var visit:=0
var failures:=0
var checked:=0
var testing:=DisplayServer.get_name()=="headless" or "--check" in OS.get_cmdline_user_args()
var photos:=OS.get_environment("COURT_SHOTS") if testing else ""

class JumpKeys extends Node:
	signal shift(step:int)
	func _input(event):
		if event is InputEventKey and event.pressed and not event.echo:
			var key:Key=event.physical_keycode if event.physical_keycode else event.keycode
			if key in [KEY_BRACKETLEFT,KEY_BRACKETRIGHT]:
				get_viewport().set_input_as_handled()
				shift.emit(1 if key==KEY_BRACKETRIGHT else -1)

func _initialize():
	start.call_deferred()

func _process(delta:float)->bool:
	if testing and DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,delta)
	return false

func _check(ok:bool,note:String):
	checked+=1
	if not ok:
		failures+=1
		printerr("FAIL ",note)

func boot():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir()
	root.add_child(app)
	for i in 3:await process_frame
	app.start_crimson(354,false)
	d=app.run.d
	_check(app.live and d.floor==4 and d.layout.biome=="crimson" and app.save_folder==temp.get_current_dir(),"preview isolation")
	var skip:=JumpKeys.new()
	app.add_child(skip)
	skip.shift.connect(move)
	for i in 7:await physics_frame

func start():
	if not temp:
		printerr("Cannot create a temporary preview folder")
		quit(1)
		return
	await boot()
	show_stop()
	if testing:await regression()
	else:app.notify("按 [ 和 ] 切换地点，按 E 互动")

func move(step:int):
	if not app.live or app.page()!="" or app.run.d.floor!=4:return
	visit=posmod(visit+step,Stops.size())
	show_stop()

func show_stop():
	var id:String=Stops[visit]
	var p:Vector3
	app.reset_camera()
	match id:
		"arrival":p=d.layout.spawn
		"belfry":p=d.layout.boss+Districts.NEAR*sqrt(2.)
		_:
			p=d.objects[id].pos+Districts.NEAR*1.49+Districts.RIGHT*1.53
			app.set_zoom(.80)
	var hero=app.player
	p.y=app.world.ground(p)
	hero.position=p
	hero.velocity=Vector3.ZERO
	hero.jumps=0
	hero.face=(d.objects[id].pos-p).normalized() if d.objects.has(id) else -Districts.NEAR
	app.world.tick(.4,hero)
	app.follow(0.,true)
	app.find_nearby()
	app.ui.queue_redraw()

func _photo(label:String,screen:=false):
	if photos.is_empty() or DisplayServer.get_name()=="headless":return
	for i in 5:await process_frame
	await RenderingServer.frame_post_draw
	var data:Image=(root if screen else app.viewport).get_texture().get_image()
	_check(data.save_png(photos.path_join(label+".png"))==OK,label)

func _key(key:Key):
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=key
		event.physical_keycode=key
		event.pressed=pressed
		root.push_input(event)
		await process_frame

func close_game():
	app.set_physics_process(false)
	app.sound.stop_all()
	if DisplayServer.get_name()!="headless":
		var end:=Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<end:await process_frame
	app.free()
	await process_frame

func regression():
	app.lasting=0.
	var layout_stamp:=hash(d.layout)
	var actor=app.world._props.forge
	var smith:AnimationPlayer=actor.get_meta("action")
	_check(smith.has_animation("idle") and smith.has_animation("greet"),"bellsmith clips")
	var rig:Skeleton3D=actor.find_children("*","Skeleton3D",true,false)[0]
	_check(rig.find_bone("weapon_socket")>=0,"hammer socket")
	var socket:=rig.find_bone("weapon_socket")
	var rest:=rig.get_bone_global_pose(socket)
	var dist:=0.
	for i in 205:
		await physics_frame
		dist=maxf(dist,rest.origin.distance_to(rig.get_bone_global_pose(socket).origin))
		if i==24:await _photo("greet")
	_check(dist>.085 and smith.current_animation=="idle","greet + idle playback")
	await _key(KEY_BRACKETLEFT)
	_check(visit==8 and app.player.position.distance_to(d.layout.spawn)<.05,"reverse shortcut")
	await _key(KEY_BRACKETRIGHT)
	for i in Stops.size():
		var id:String=Stops[i]
		_check(visit==i,"shortcut "+id)
		for k in 9:await physics_frame
		var p:Vector3=app.player.position
		_check(app.player.is_on_floor() and not app.player.in_water(),"dry approach "+id)
		await _photo(id)
		if d.objects.has(id):
			_check(id in app.nearby,"real reach "+id)
			_check(app.world._props[id].visible,"present "+id)
			_check(not app.world._props[id].find_children("*","MeshInstance3D",true,false).is_empty(),"mesh "+id)
			if id in ["shop","forge","master"]:
				await _photo(id+"-hud",true)
				app.interact(id)
				_check(app.page()==id,"open "+id)
				await _key(KEY_BRACKETRIGHT)
				_check(visit==i,"modal blocks shortcut")
				app.back()
				_check(app.page()=="","resume "+id)
			elif id.begins_with("cache"):
				app.pad.held["use"]=true
				app.interact(id)
				for k in 90:await physics_frame
				app.pad.held.clear()
				_check(d.objects[id].used and d.choices.has(id),"held E "+id)
				_check(not app.run.open_chest(id),"already claimed "+id)
				for k in 4:await physics_frame
				_check(not app.world._props.has(id),"chest cleared "+id)
				await _photo(id+"-opened")
			_check(p.distance_to(app.player.position)<.15,"stable ground "+id)
		app.lasting=0.
		await _key(KEY_BRACKETRIGHT)
	_check(hash(d.layout)==layout_stamp,"terrain and save layout immutable")
	_check(d.choices.size()==3,"all three independent")
	_check(app.save(),"temporary autosave")
	var gold:int=d.gold
	var start_pos:Vector3=d.pos
	await close_game()
	await boot()
	_check(app.page()=="pause" and d.pos==start_pos and d.gold==gold,"return to same adventure")
	app.back()
	for key in ["cache_a","cache_b","cache_c"]:
		visit=Stops.find(key)
		show_stop()
		for i in 6:await physics_frame
		_check(d.objects[key].used and not app.world._props.has(key) and not app.run.open_chest(key),"used on load "+key)
	visit=0
	show_stop()
	# Simulate an old map saved where the forge now stands.
	app.player.position=Districts.obstacles("forge",d.objects.forge.pos)[0][0]
	_check(app.save(),"legacy checkpoint")
	await close_game()
	await boot()
	_check(d.pos.distance_to(d.objects.forge.pos+Districts.NEAR*sqrt(2.))<.02,"unstuck legacy player")
	app.back()
	app.find_nearby()
	_check("forge" in app.nearby and d.choices.size()==3,"resume without rerolling chests")
	if not photos.is_empty():
		app.lasting=0.
		app.pad.mobile=true
		root.size=Vector2i(1728,800)
		app.ui.refresh_insets()
		visit=0
		show_stop()
		await _photo("forge-touch",true)
	await close_game()
	print("Crimson sites checks=",checked," failures=",failures," socket travel=",dist)
	quit(int(failures>0))
