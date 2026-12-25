extends SceneTree
## Optional clean captures from a temporary game instance. No changes to fog,
## player art, lighting or camera framing. CRIMSON_SHOTS is a local directory.
const Main:=preload("res://scenes/main.tscn")
var app
var dir:=DirAccess.create_temp("crimson_view")
var out:=OS.get_environment("CRIMSON_SHOTS")

func _initialize():
	if out.is_empty() or DisplayServer.get_name()=="headless":
		print("Set CRIMSON_SHOTS and run with a display to capture the garden.")
		quit()
		return
	_capture.call_deferred()

func _process(dt:float)->bool:
	if not DisplayServer.window_can_draw():RenderingServer.force_draw(false,dt)
	return false

func _shot(label:String):
	for i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var photo:Image=app.viewport.get_texture().get_image()
	var err:=photo.save_png(out.path_join("crimson-"+label+".png"))
	if err!=OK:push_error("Capture failed "+label)
	print(label," ",photo.get_size()," ",app.player.position," ",app.camera.size)

func _capture():
	DisplayServer.window_set_input_event_callback(Callable())
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for i in 4:await process_frame
	app.start_crimson(354,false)
	app.lasting=0.
	await _shot("arrival")
	var d:Dictionary=app.run.d
	for key in ["bridge","basin","belfry","forest"]:
		var p:Vector3
		match key:
			"bridge":p=Vector3(8.,0.,0.)
			"basin":p=Vector3(-1.,0.,-13.)
			"belfry":p=d.layout.boss
			"forest":p=d.objects.master.pos
		p.y=app.world.ground(p)
		app.player.position=p
		app.player.velocity=Vector3.ZERO
		app.world.tick(.4,app.player)
		app.follow(0.,true)
		await _shot(key)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit()
