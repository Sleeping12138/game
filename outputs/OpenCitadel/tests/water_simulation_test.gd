extends SceneTree
## Real GPU only. Adapted from the still-water, propagation and decay checks in
## simtest.gd, MIT, Copyright (c) 2026 MadManBroz (systems/water/third_party/LICENSE).
const Sim := preload("res://systems/water/water_simulation.gd")
var sim := Sim.new()
var fails := 0
var samples := 0
var flow := 0.
var source := false
var focus := Vector2.ZERO
var point := Vector2(1.5, -2.5)

# Match the project's environment_performance.gd for occluded macOS windows.
var offscreen := 0
func _process(dt: float) -> bool:
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		offscreen += 1
		RenderingServer.force_draw(false,dt)
	return false

func _initialize() -> void:
	call_deferred("_run")

func _sample(p: Vector2) -> Vector4:
	samples += 1
	var fall := source and p.distance_to(Vector2(-3., -3.)) < .6
	var depth := 0. if p.x < -5. else (.35 if p.y < 0. else 1.8)
	return Vector4(depth, flow, 0., float(fall))

func _level(p: Vector2) -> float:
	return 1. if p.y < 0. else -2.

func _steps(n: int) -> Image:
	for k in n:
		await process_frame
		sim.update(1./60., focus, _sample, _level)
		await RenderingServer.frame_post_draw
	return sim.depth_texture().get_image()

func _height(c: Color) -> float:
	return (c.r * 255. - 128. + (c.g * 255. - 128.) / 255.) * (.125 / 127.)

func _check(ok: bool, msg: String) -> void:
	print(("PASS " if ok else "FAIL ") + msg)
	if not ok:
		fails += 1

func _stats(img: Image) -> Dictionary:
	var peak := 0.
	var foam := 0.
	var weighted := 0.
	var mass := 0.
	var outside := 0.
	var ring := 0.
	var location := Vector2.ZERO
	var finite := true
	var residual := 0.
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var d := _height(c)
			var p := sim.origin + (Vector2(x, y) + Vector2.ONE * .5) * (Sim.SPAN / img.get_width())
			var r := point.distance_to(p)
			finite = finite and is_finite(d) and is_finite(c.b)
			if p.y > 0. or p.x < -5.:
				outside = maxf(outside, maxf(absf(d), c.b))
			if absf(d) > peak:
				peak = absf(d)
				location = p
			if r > .9 and r < 1.8:
				ring = maxf(ring, absf(d))
			foam = maxf(foam, c.b)
			mass += c.b
			weighted += p.x * c.b
			residual += d
	return {"peak": peak, "foam": foam, "finite": finite, "outside": outside, "location": location,
		"ring": ring, "centre": weighted / maxf(mass, .001), "residual": residual}

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Use an actual GPU, e.g. godot --audio-driver Dummy --disable-vsync -s tests/water_simulation_test.gd")
		quit(1)
		return
	root.add_child(sim)
	for pair in [Vector2i(96, 30), Vector2i(64, 15)]:
		print("Resolution/Hz ", pair)
		samples = 0
		focus = Vector2.ZERO
		flow = 1.
		source = false
		sim.setup(pair.x, pair.y)
		var st := _stats(await _steps(60))
		_check(st.finite and st.peak < .00001 and st.foam == 0., "still water %s" % str(st))
		_check(sim.ticks == pair.y and samples == 1024, "fixed rate and cached terrain: %d steps, %d samples" % [sim.ticks, samples])
		sim.impulse(point, .36, 1.)
		st = _stats(await _steps(4))
		_check(st.peak > .02 and st.foam > .4 and st.location.distance_to(point) < .3, "impact orientation %s" % str(st))
		focus = Vector2(4., 0.)
		st = _stats(await _steps(24))
		_check(st.ring > .002 and samples == 2048, "wave propagation after 4 m shift %s" % str(st))
		_check(st.centre > point.x + .12 and st.centre < point.x + .9, "foam advection %s" % str(st.centre))
		sim.impulse(Vector2(2., -.25), .6, 1.)
		st = _stats(await _steps(60))
		_check(st.finite and st.outside < .00001 and st.peak < .04, "no cross-level transport %s" % str(st))
		st = _stats(await _steps(270))
		_check(st.finite and st.peak < .001 and st.foam < .01, "decay %s" % str(st))
		focus = Vector2.ZERO
		source = true
		sim.reset()
		st = _stats(await _steps(40))
		_check(st.foam > .2 and st.peak > .001 and st.location.distance_to(Vector2(-3., -3.)) < 1., "waterfall source %s" % str(st))
	# Worst cases for 8-bit residuals and for numerical stability.
	focus = Vector2.ZERO
	flow = 2.
	source = false
	for pair in [Vector2i(32, 60), Vector2i(128, 10)]:
		sim.setup(pair.x, pair.y)
		for j in 6:
			sim.impulse(point, .5, 1.)
			await _steps(6)
		var st := _stats(await _steps(390))
		_check(st.finite and st.peak < .0001 and st.foam == 0., "no trapped flux at %s %s" % [pair, st])
	print("WATER_SIM fails=", fails)
	quit(1 if fails else 0)
