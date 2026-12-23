extends SceneTree
## Requires GL Compatibility. Test driftwood sampling against the actual
## interpolated vertex displacement, without transient GPU impulses.
const Entry = preload("res://scenes/main.tscn")
const ENCODE := 3.9

func _initialize():
	_run.call_deferred()

func _process(dt: float) -> bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,dt)
	return false

func _run():
	var temp := DirAccess.create_temp("dusk_wave_probe")
	if not temp or DisplayServer.get_name()=="headless":
		printerr("Water height probe requires graphics and a temporary save directory")
		quit(2)
		return
	var game = Entry.instantiate()
	game.test_mode = true
	game.save_folder = temp.get_current_dir()
	root.add_child(game)
	await physics_frame
	game.run.settings.environment_quality = 0
	game.start(354)
	var manager = game.world.water_renderer
	var water = game.player.water
	game.set_physics_process(false)
	game.camera.cull_mask = 4
	# This overhead measurement maps a fixed number of metres per pixel.
	game.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game.camera.size = 18.
	game.camera.environment.fog_enabled = false
	game.camera.look_at_from_position(Vector3(0.,90.,9.),Vector3(0.,0.,9.),Vector3.FORWARD)
	# Keep the actual vertex stage. Encode signed height in red and use
	# green/blue to discard clear pixels. Readbacks are confined to tests.
	var shader := Shader.new()
	var src: String = manager.surface.shader.code
	shader.code = src.left(src.find("void fragment()")) + """
void fragment() {
	ALBEDO = vec3(0.5 + crest * %.2f, 1.0, 0.0);
	ALPHA = 1.0;
}
""" % ENCODE
	manager.surface.shader = shader
	var worst := 0.
	var points := 0
	for time in [.15,6.28,4201.55]:
		manager.sync(time)
		for i in 4: await RenderingServer.frame_post_draw
		var img: Image = game.viewport.get_texture().get_image()
		var size := Vector2(img.get_size())
		var scale: float = game.camera.size/size.y
		for y in range(2,img.get_height()-2,3):
			for x in range(2,img.get_width()-2,3):
				var at: Vector3 = game.camera.global_position + Vector3(
					(x+.5-size.x*.5)*scale,0.,(y+.5-size.y*.5)*scale)
				var level: float = water.level_at(at)
				var pixel := img.get_pixel(x,y)
				if not is_finite(level) or pixel.g<.99 or pixel.b>.01: continue
				var cpu: float = water.calc_water_height(at)
				var gpu := level + (pixel.r-.5)/ENCODE
				worst = maxf(worst,absf(gpu-cpu))
				points += 1
	print("WAVE SAMPLES=",points," worst mm=",worst*1000.)
	game.sound.stop_all()
	# At fixed FPS the audio mixer can outlive a simulated 0.45 seconds.
	var end := Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<end: await process_frame
	game.free()
	await process_frame
	quit(int(not is_finite(worst) or worst>.002 or points<10000))
