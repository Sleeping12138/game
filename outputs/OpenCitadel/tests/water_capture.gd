extends SceneTree
## Capture at --fixed-fps 30. Only this utility reads the final frame.
## WATER_SHOTS is an absolute output directory. Add -- reel for the 16 s sequence.
var app = preload("res://preview/water/water_preview.tscn").instantiate()
var directory := OS.get_environment("WATER_SHOTS")
var errors := 0

# Match the project's environment_performance.gd for occluded macOS windows.
var offscreen := 0
func _process(dt: float) -> bool:
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		offscreen += 1
		RenderingServer.force_draw(false,dt)
	return false

func _initialize(): _capture.call_deferred()

func _wait(frames: int):
	for i in frames: await RenderingServer.frame_post_draw

func _photo(name: String):
	var image := root.get_texture().get_image()
	if not image or image.save_png(directory.path_join(name+".png"))!=OK:
		push_error("Capture failed for "+name)
		errors += 1

func _photos():
	await _wait(45)
	app.hud.hide()
	app.shot(1)
	await _wait(12)
	_photo("overview")
	app.toggle(1)
	await _wait(10)
	_photo("original")
	app.toggle(1)
	app.shot(2)
	await _wait(36)
	_photo("shore")
	app.place(Vector2(-1.5,-2.25))
	app.shot(3)
	await _wait(48)
	_photo("reflection")
	app.toggle(3)
	await _wait(2)
	_photo("reflection_off")
	app.toggle(3)
	app.place(Vector2(4.8,-3.5))
	app.shot(4)
	await _wait(12)
	app.auto_drive(Vector3.LEFT,true)
	await _wait(21)
	_photo("wading")
	app.auto_drive(Vector3.ZERO,false,true)
	await _wait(33)
	_photo("landing")
	app.shot(5)
	await _wait(38)
	_photo("waterfall")
	app.camera.size = 15.
	app.camera.position += Vector3(0.,.2,4.)
	await _wait(12)
	_photo("river")
	app.shot(2)
	app.camera.position += Vector3(-5.3,1.,4.4)
	app.camera.size = 9.
	await _wait(12)
	_photo("pond")
	app.shot(5)
	app.camera.position += Vector3(0.,.7,7.45)
	app.camera.size = 13.7
	await _wait(12)
	_photo("upstream")
	app.shot(1)
	app.place(Vector2(2.5,-3.5))
	for tier in [2,1,0]:
		app.manager.quality = tier
		await _wait(30)
		_photo(["low","medium","high"][tier])

# Only the camera, public preview controls and the hero's movement input are
# directed. Water, animation, lights, shadow and actual physics run normally.
func _reel():
	app.hud.hide()
	app.shot(1)
	await _wait(24)
	for i in 480:
		if i < 90:
			app.camera.size = lerpf(18.,14.,smoothstep(0.,89.,i))
		elif i < 162:
			if i == 90: app.shot(2)
			app.camera.size = lerpf(6.5,5.3,smoothstep(90.,161.,i))
		elif i < 267:
			if i == 162:
				app.place(Vector2(5.6,-3.5))
				app.shot(4)
				app.camera.size = 7.8
			if i == 166: app.auto_drive(Vector3.LEFT,true)
			if i == 186: app.auto_drive(Vector3.ZERO,false,true)
			if i == 221: app.auto_drive(Vector3.LEFT,false)
			if i == 249: app.auto_drive(Vector3.ZERO,false)
			app.camera.position.x -= .045 if i<249 else 0.
		elif i < 351:
			if i == 267:
				app.place(Vector2(-1.5,-2.25))
				app.shot(3)
			app.camera.size = lerpf(7.1,8.45,smoothstep(267.,350.,i))
		else:
			if i == 351: app.shot(5)
			var f := smoothstep(351.,479.,i)
			app.camera.size = lerpf(15.,8.2,f)
			app.camera.position = app.aim+app.camera.global_basis.z*28.72+Vector3(0.,.2,4.)*(1.-f)
		await RenderingServer.frame_post_draw
		_photo("%04d"%i)

func _capture():
	if directory.is_empty() or DisplayServer.get_name()=="headless":
		printerr("Set WATER_SHOTS and run with a real GL display")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(directory)
	root.add_child(app)
	if "reel" in OS.get_cmdline_user_args(): await _reel()
	elif "controls" in OS.get_cmdline_user_args():
		await _wait(200)
		_photo("controls")
	else: await _photos()
	print("WATER_CAPTURE ",directory," failures=",errors)
	quit(int(errors>0))
