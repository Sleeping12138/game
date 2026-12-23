extends SceneTree
## --headless --fixed-fps 60 -s tests/flip_burst_test.gd
## Omit --headless and pass -- /path/to/folder for optional captures.
const Burst = preload("res://scripts/environment/flip_burst.gd")
const Y := Vector3.UP
const HEADING := Vector3(-.70710678, 0., -.70710678)
const ORIGIN := Vector3(3., 1.65, 6.)
var checks := 0
var failures := 0
var peak := 0
var view := SubViewport.new()
var hero := Node3D.new()
var burst := Burst.new()
var camera := Camera3D.new()

func _initialize() -> void:
	test.call_deferred()

func check(ok: bool, info: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", info)

func pose(age: float, direction := HEADING, scale_factor := 1., speed := 5.) -> void:
	hero.position = ORIGIN + direction * speed * age + Y * age * (8. - 10. * age)
	burst.sample(age, ORIGIN, hero.global_position, direction, scale_factor)
	peak = maxi(peak, burst.vertices)

func test() -> void:
	root.add_child(view)
	view.own_world_3d = true
	view.size = Vector2i(640,360)
	view.add_child(hero)
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("142e3f")
	var aim := ORIGIN + HEADING * .79 + Y * 1.39
	camera.look_at_from_position(aim + Vector3(16.,17.68,-16.), aim, Y)
	hero.add_child(burst)
	await process_frame
	var mesh := burst._brush
	check(not burst.visible and not burst.vertices, "no emission on spawn")
	for fps in [30,60,120]:
		for size in [1.,1.5]:
			for direction in [Vector3.ZERO,HEADING,HEADING.rotated(Y,PI/2.),-HEADING]:
				for tick in range(roundi(fps * .70)):
					pose(float(tick) / fps, direction, size)
					check(burst.visible and burst.vertices>0 and burst.vertices<=1024 and mesh.get_surface_count()==1, "one bounded draw surface")
					check(burst.global_position==ORIGIN and burst.top_level, "impulse stays at lift-off")
				pose(.70)
				check(not burst.visible and mesh.get_surface_count()==0, "expiry")
	pose(.21)
	var bounds := mesh.get_aabb()
	check(bounds.position.y<.38 and bounds.end.y>2.6, "takeoff and body occupy separate elevations")
	pose(.52)
	check(mesh.get_aabb().end.y<1., "leaves stay behind")
	burst.clear()
	burst.clear()
	pose(.21)
	check(mesh.get_aabb()==bounds and burst.visible, "repeatable after cancel or resume")
	check(burst.get_child_count()==1 and burst._brush==mesh, "no added effect nodes or meshes")
	for invalid in [-.01, .7, 2., INF, NAN]:
		burst.sample(invalid, ORIGIN, hero.global_position, HEADING, 1.)
		check(not burst.visible and not burst.vertices, "out-of-range time")
	if DisplayServer.get_name()!="headless":
		await render()
	view.free()
	print("FlipBurst checks=",checks," failures=",failures," peak_vertices=",peak)
	quit(1 if failures else 0)

func shot() -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	return view.get_texture().get_image()

func render() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var plain := shot()
	for size in [16.8, 5.25]:
		camera.size = size
		for tick in [5,12,16,23,32]:
			pose(tick/60.)
			var image := shot()
			var mint := 0
			var gold := 0
			var green := 0
			for y in image.get_height():
				for x in image.get_width():
					var p := image.get_pixel(x,y)
					if p == plain.get_pixel(x,y): continue
					if p.g>.53 and p.b>.45 and p.g>p.r: mint+=1
					if p.r>.46 and p.r>p.g and p.g>p.b: gold+=1
					if p.g>.52 and p.g>p.b*1.46 and p.g>p.r: green+=1
			print("Size ",size," tick ",tick," mint ",mint," gold ",gold," green ",green)
			check(green>=4,"readable leaves")
			if tick<=12: check(mint>=12,"readable wind")
			if tick==12 or tick==16: check(gold>=4,"readable turn")
			if not args.is_empty(): image.save_png(args[0].path_join("burst_%d_%d.png"%[roundi(size),tick]))
	burst.clear()
	check(shot().get_data()==plain.get_data(),"no residual pixels")
