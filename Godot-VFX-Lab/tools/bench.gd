extends SceneTree
## Standalone frame benchmark. See docs/BENCH.md. No screenshots or GPU readbacks.
const Stage = preload("res://scripts/stage.gd")
const Maneki = preload("res://addons/maneki_vfx/maneki_vfx.gd")
const CAZ := Vector3(-.70710678, 0, .70710678)
const SIDE := Vector3(-.70710678, 0, -.70710678)
const PERIOD := .35
const MIB := 1048576.
var path := "res://vfx/04B1.vfx.json"
var warm := .70
var seconds := 3.5
var rounds := 2
var counts := [0, 1, 10, 30, 50]
var stage := Stage.new()
var group := Node3D.new()
var players: Array[Node] = []
var last_frame := 0
var failure := false
var forced := 0

func _initialize() -> void:
	run.call_deferred()

func _process(_delta: float) -> bool:
	if not DisplayServer.window_can_draw() and DisplayServer.get_name()!="headless":
		forced+=1
		RenderingServer.force_draw(false,_delta)
	if last_frame > 0 and Time.get_ticks_msec() - last_frame > 60000:
		push_error("No draw for 60 seconds. Keep the benchmark window visible.")
		quit(2)
	return false

func _drawn():
	last_frame = Time.get_ticks_msec()

func _parse() -> bool:
	for arg in OS.get_cmdline_user_args():
		var v := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--seconds": seconds = v.to_float()
			"--warm": warm = v.to_float()
			"--rounds": rounds = v.to_int()
			"--effect": path = v
			"--counts":
				counts.clear()
				for token in v.split(","):
					if not token.is_valid_int() or token.to_int() < 0: return false
					counts.append(token.to_int())
			_: return false
	return seconds > 0. and warm >= 0. and rounds > 0 and not counts.is_empty()

func run() -> void:
	if DisplayServer.get_name() == "headless" or not _parse() or not FileAccess.file_exists(path):
		push_error("Check display, effect file and arguments in docs/BENCH.md. " + path)
		stage.free()
		group.free()
		quit(2)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.add_child(stage)
	root.add_child(group)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 8.
	cam.far = 340.
	var target := Vector3(0, .8, 0)
	cam.look_at_from_position(target + (-CAZ + Vector3.UP * tan(deg_to_rad(38.))).normalized() * 165., target)
	cam.current = true
	_drawn()
	RenderingServer.frame_post_draw.connect(_drawn)
	await process_frame
	var start := Time.get_ticks_usec()
	stage.setup(1)
	await RenderingServer.frame_post_draw
	var stage_ms := (Time.get_ticks_usec()-start)/1000.
	print("BENCH_META ",JSON.stringify({
		"godot":Engine.get_version_info().string, "os":OS.get_name()+" "+OS.get_version(),
		"cpu":OS.get_processor_name(), "gpu":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"window":str(root.size), "viewport":str(root.get_texture().get_size()),
		"vsync_mode":DisplayServer.window_get_vsync_mode(), "max_fps":Engine.max_fps,
		"effect":path, "warm_s":warm, "measure_s":seconds, "rounds":rounds,
		"stage_setup_and_draw_ms":stage_ms, "counts":counts
	}))
	for cycle in rounds:
		for count in counts:
			await test_batch(cycle + 1, count)
			if failure: break
		if failure: break
	await process_frame
	Maneki.clear_cache()
	for k in 8: await RenderingServer.frame_post_draw
	print("BENCH_CACHE_CLEARED ", JSON.stringify(snapshot()))
	await process_frame
	group.free()
	stage.free()
	cam.free()
	quit(2 if failure else 0)

func snapshot() -> Dictionary:
	return {
		"nodes":get_node_count(), "orphans":Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_mib":snappedf(OS.get_static_memory_usage()/MIB,.01),
		"video_mib":snappedf(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/MIB,.01)
	}

func tick(time: float) -> void:
	stage.sample(time)
	var local := fmod(time, PERIOD)
	for fx in players:
		fx.seek(local)

func test_batch(cycle: int, count: int) -> void:
	await process_frame
	var before := snapshot()
	var start := Time.get_ticks_usec()
	var columns := maxi(1, ceili(sqrt(count*1.6)))
	var rows := ceili(float(count) / columns)
	for i in count:
		var fx := Maneki.create(path)
		if not fx is Node3D:
			if fx: fx.free()
			failure = true
			push_error("Expected a 3D Maneki effect: " + path)
			return
		var x := (i%columns - .5*(columns-1))*minf(1.25, 8./columns)
		var z := (floori(float(i)/columns) - .5*(rows-1))*minf(1.2, 5./rows)
		fx.position = SIDE*x + CAZ*z + Vector3.UP*.88
		group.add_child(fx)
		players.append(fx)
	tick(.045)
	var build := Time.get_ticks_usec()
	await RenderingServer.frame_post_draw
	var first := Time.get_ticks_usec()
	var timestamp := first
	while timestamp-first < warm*1e6:
		await process_frame
		tick((Time.get_ticks_usec()-first)*.000001)
		await RenderingServer.frame_post_draw
		timestamp = Time.get_ticks_usec()
	var begin := timestamp
	var times := PackedFloat64Array()
	var calls := 0
	var peak := 0
	var triangles := 0
	while timestamp-begin < seconds*1e6:
		await process_frame
		tick((Time.get_ticks_usec()-begin)*.000001)
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-timestamp)*.001)
		timestamp = now
		var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		peak = maxi(peak,draws)
		calls += draws
		triangles += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var duration := (timestamp-begin)*.000001
	var frames := times.size()
	times.sort()
	var active := snapshot()
	await process_frame
	for fx in players:
		fx.free()
	players.clear()
	for k in 8: await RenderingServer.frame_post_draw
	print("BENCH_BATCH ", JSON.stringify({
		"round":cycle, "count":count, "create_ms":(build-start)*.001, "first_ms":(first-start)*.001,
		"frames":frames, "elapsed_s":duration, "fps":frames/duration, "mean_ms":duration*1000./frames,
		"p95_ms":times[ceili(.95*frames)-1], "max_ms":times[-1], "draw_mean":float(calls)/frames,
		"draw_max":peak, "primitives_mean":float(triangles)/frames, "before":before, "active":active,
		"released":snapshot(), "forced_frames_cumulative":forced
	}))
