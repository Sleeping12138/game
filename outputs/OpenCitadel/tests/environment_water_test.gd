extends SceneTree
## Run with a graphical Godot to also compare the actual shader to CPU samples.
const Water = preload("res://scripts/world/water_mesh.gd")
const Buoy = preload("res://scripts/environment/water_buoy.gd")
const LEVEL := -.52
var failures := 0
var checks := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, what: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)

func tile(parent: Node, water: Water, pos: Vector3, deck := Rect2()) -> Node3D:
	var child := Node3D.new()
	parent.add_child(child)
	child.position = pos
	var depth := PackedFloat32Array()
	depth.resize(100)
	depth.fill(.58)
	for x in 10:
		depth[x] = -.1
		depth[x+90] = -.1
	water.build(child,{"depth":depth, "water":LEVEL, "pos":pos, "deck":deck}, null)
	return child

func simulate():
	var world := Node3D.new()
	root.add_child(world)
	var water := Water.new(.7, 2)
	# Add far tiles first. The budget must still select the closest visible ones.
	for x in [2, -2, 1, -1, 0]: tile(world, water, Vector3(8*x,1.47,0))
	var blocked := tile(world, water, Vector3(0,2,8), Rect2(-4,4,8,8))
	check(not blocked.has_node("Driftwood"), "keep timber away from bridges")
	check(world.find_children("*","CollisionObject3D",true,false).is_empty(), "no added collision")
	water.tick(0.,Vector3.ZERO)
	check(water.active_buoys().size()==5, "high quality budget")
	var body := water.active_buoys()[0] as Buoy
	check(body.anchor.length()<2., "distance priority")
	var start := water.calc_water_height(body.anchor)
	body.position.y += .42
	water.tick(.016,Vector3.ZERO)
	check(body.velocity < 0., "released timber falls")
	var dip := INF
	var rise := -INF
	var tilt := 0.
	for i in range(2,241):
		water.tick(i / 60.,Vector3.ZERO)
		var err := body.global_position.y-water.calc_water_height(body.anchor)
		dip = minf(dip, err)
		if i>120:
			rise = maxf(rise, absf(err))
			tilt = maxf(tilt, absf(body.rotation.z))
	print("Timber lowest offset=",dip," settled error=",rise," max tilt=",tilt)
	check(dip<-.03 and rise<.05 and tilt>.001,"buoyancy restores and tilts")
	check(absf(water.calc_water_height(body.anchor) - start) > .001,"moving waves")
	var current := body.transform
	water.tick(4.,Vector3.ZERO)
	check(current.is_equal_approx(body.transform), "paused clock holds position")
	water.set_quality(1)
	water.tick(4.1,Vector3.ZERO)
	check(water.active_buoys().size()==3, "medium quality budget")
	body.get_parent().visible = false
	water.set_quality(0)
	water.tick(4.2,Vector3(1,-.88,0))
	check(water.active_buoys().size()==1 and body not in water.active_buoys(), "low quality budget and hidden tiles")
	var low := water.active_buoys()[0] as Buoy
	check(low.spin.is_zero_approx() and is_zero_approx(low.rotation.x) and is_zero_approx(low.rotation.z), "switch to one probe levels timber")
	var wake: Vector3 = water._surface.get_shader_parameter("wake")
	check(is_equal_approx(wake.z,4.2), "wading ripple")
	water._surface.set_shader_parameter("height_scale",0.)
	water.tick(4.3,Vector3.ZERO)
	check(is_equal_approx(water.calc_water_height(body.anchor),LEVEL), "zero wave amplitude")
	world.free()

func image_of(view: SubViewport) -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	return view.get_texture().get_image()

func gpu():
	var view := SubViewport.new()
	view.size = Vector2i(256,128)
	view.own_world_3d = true
	root.add_child(view)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 8.
	camera.look_at_from_position(Vector3(-4,8,0),Vector3(-4,0,0),Vector3.FORWARD)
	camera.current = true
	var water := Water.new(.3)
	tile(view,water,Vector3(-8,2.14,0))
	tile(view,water,Vector3.ZERO)
	water._surface.set_shader_parameter("water_debug",1)
	var peak := 0.
	var count := 0
	for seconds in [.33,5.15,8312.99]:
		water.tick(seconds)
		await process_frame
		var img := image_of(view)
		for y in range(2,128,7):
			for x in range(1,256,3):
				var pos := Vector3(-12.+(x+.5)/16.,0.,-4.+(y+.5)/16.)
				var measured := LEVEL + (img.get_pixel(x,y).r-.5)*.2
				peak = maxf(peak,absf(measured-water.calc_water_height(pos)))
				count += 1
	print("GPU vs CPU samples=",count," max error (mm)=", peak*1000.)
	check(peak<.002, "rendered wave matches actual triangle height")
	water._surface.set_shader_parameter("water_debug",2)
	await process_frame
	var img := image_of(view)
	var foam := 0
	var stray := 0
	for y in 128:
		for x in 256:
			if img.get_pixel(x,y).r>.1:
				foam += 1
				if y > 7 and y < 120: stray += 1
	print("Foam pixels=",foam," away from shore=",stray)
	check(foam>100 and stray==0,"foam only at bank edges, never tile seams")
	view.free()

func run():
	simulate()
	if DisplayServer.get_name() != "headless": await gpu()
	else: print("GPU checks skipped in headless mode")
	print("Water checks=",checks," failures=",failures)
	quit(int(failures>0))
