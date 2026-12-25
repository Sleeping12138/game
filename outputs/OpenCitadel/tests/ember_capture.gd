extends SceneTree
## Capture the unmodified game camera and HUD in a disposable save folder.
const Main:=preload("res://scenes/main.tscn")
var app
var dir:=DirAccess.create_temp("ember_view")
var out:=OS.get_environment("EMBER_SHOTS")

func _initialize():
	if out.is_empty() or DisplayServer.get_name()=="headless":
		print("Select an existing directory with EMBER_SHOTS and run with a display.")
		quit()
		return
	_capture.call_deferred()

func _process(dt:float)->bool:
	if not DisplayServer.window_can_draw():RenderingServer.force_draw(false,dt)
	return false

func _shot(label:String,hud:=false):
	for i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var photo:Image=(root if hud else app.viewport).get_texture().get_image()
	var err:=photo.save_png(out.path_join("ember-"+label+".png"))
	if err!=OK:push_error("Capture failed "+label)
	print(label," ",photo.get_size()," ",app.player.position," ",app.camera.size)

func _capture():
	DisplayServer.window_set_input_event_callback(Callable())
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for i in 4:await process_frame
	app.start_ember(354)
	app.lasting=0.
	await _shot("arrival")
	await _shot("hud-desktop",true)
	app.push("map")
	await _shot("map-desktop",true)
	app.back()
	app.pad.mobile=true
	app.ui.refresh_insets()
	await _shot("hud-touch",true)
	app.pad.mobile=false
	app.ui.refresh_insets()
	var d:Dictionary=app.run.d
	for key in ["promenade","forge","summit"]:
		var p:Vector3
		match key:
			"promenade":p=Vector3(-11.,0.,0.)
			"forge":p=d.objects.forge.pos+Vector3(3,0,-3)
			"summit":p=d.layout.boss
		p.y=app.world.ground(p)
		app.player.position=p
		app.player.velocity=Vector3.ZERO
		app.world.tick(.4,app.player)
		app.follow(0.,true)
		await _shot(key)
	# Walk the visibility sampler over the map for a separate overview.
	# Only the temporary save is used and the earlier shots show normal fog.
	preload("res://tests/ember_survey.gd").visit_banks(app)
	for j in 6:await process_frame
	app.push("map")
	await _shot("overview",true)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit()
