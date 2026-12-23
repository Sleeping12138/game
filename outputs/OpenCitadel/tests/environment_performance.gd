extends "res://tests/river_walk.gd"
## Measure moving through the river and streaming terrain at real wall-clock speed.
## Uses the physical input driver from river_walk, without screenshot readbacks.
var times: Array[float] = []
var last := 0
var calls := 0

func _process(dt: float) -> bool:
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false, dt)
	return false

func sample():
	var now := Time.get_ticks_usec()
	times.append((now - last) / 1000.)
	last = now
	calls = maxi(calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

func run_test():
	if DisplayServer.get_name() == "headless" or "--fixed-fps" in OS.get_cmdline_args():
		printerr("Requires graphical rendering without --fixed-fps")
		quit(2)
		return
	app = preload("res://scripts/main.gd").new()
	app.test_mode = true
	app.save_folder = "user://environment_perf_" + str(Time.get_ticks_usec())
	root.add_child(app)
	await physics_frame
	print("GPU ", RenderingServer.get_video_adapter_name(), " display ", root.get_texture().get_size())
	for q in [2, 1, 0]:
		app.run.settings.environment_quality = q
		app.start(354)
		for i in 60: await physics_frame
		print("3D size ",app.viewport.size," MSAA ",app.viewport.msaa_3d)
		deck = 0
		wet = 0
		calls = 0
		times.clear()
		app.pad.touch(0, "move", Vector2.ZERO)
		last = Time.get_ticks_usec()
		RenderingServer.frame_post_draw.connect(sample)
		for point in [Vector2(1.5,3.8), Vector2(1.5,14.5), Vector2(-4.8,13), Vector2(-5,9),
				Vector2(-9,9), Vector2(-4.2,4), Vector2(-4,-4), Vector2(-12,-5.4), Vector2(-11,0), Vector2.ZERO]:
			await walk(point)
			if failed: break
		RenderingServer.frame_post_draw.disconnect(sample)
		app.pad.release(0)
		var n := times.size()
		if failed or n == 0 or deck < 85 or wet < 60:
			failed = true
			break
		times.sort()
		var mean: float = times.reduce(func(a,b): return a+b, 0.) / n
		var slow := times.filter(func(t): return t > 33.34).size()
		print("quality=%d n=%d fps=%.2f mean=%.2f p95=%.2f p99=%.2f max=%.2f stalls=%d calls=%d bridge=%d wading=%d" % [
			q, n, 1000./mean, mean, times[int(.95*n)], times[int(.99*n)], times.back(), slow, calls, deck, wet])
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.42, true, false, true).timeout
	app.free()
	quit(int(failed))
