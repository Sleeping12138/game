extends SceneTree
## --headless -s tests/environment_tree_test.gd
## For rendered comparisons omit --headless and append -- /absolute/new/preview/directory
const Trees = preload("res://scripts/environment/trees.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	test.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func test() -> void:
	var field := Node3D.new()
	root.add_child(field)
	var pines := Trees.new(0.7)
	var a = pines.build(field, {"block": Vector3(-4, 0, 0), "seed": 12}, 4.5)
	var b = pines.build(field, {"block": Vector3(0, 0, 0), "seed": 37}, 4.5)
	var c = pines.build(field, {"block": Vector3(4, 0, 0), "seed": 73}, 4.5)
	check(field.find_children("*", "CollisionObject3D", true, false).is_empty(), "decorative only")
	for quality in 3:
		pines.set_quality(quality)
		pines.tick(1.75, Vector3.ZERO)
		check(a.near and b.near and c.near and a.mesh == c.mesh, "shared near geometry")
		check(a.get_node("Sprigs").multimesh == c.get_node("Sprigs").multimesh, "shared sprigs")
		var tips: MultiMesh = b.get_node("Sprigs").multimesh
		check(tips.instance_count == [6, 12, 20][quality], "needle count")
		# Dummy rendering does not store MultiMesh instance transforms.
		if DisplayServer.get_name() != "headless":
			check(tips.get_instance_transform(0).origin.y > 1.1, "needle attached to crown")
		check(absf(b.mesh.get_aabb().size.y - 4.5) < 0.01, "metres")
		check(pines.sprig_material.get_shader_parameter("elapsed") == 1.75, "shared clock")
		var radius: float = Trees.NEAR_RADIUS[quality]
		pines.tick(1.75, Vector3(0, 0, radius + 0.55))
		check(b.near, "LOD hysteresis")
		pines.tick(1.75, Vector3(0, 0, radius + 1.2))
		check(not b.near and b.get_node("Sprigs").multimesh.instance_count == 0, "distant no sprigs")
		check(b.mesh.get_faces().size() == 90*3, "distant triangles")
		pines.tick(1.75, Vector3(-1.25, 0, 1.25))
		check(b.near and b.is_visible_in_tree() and b.get_node("Sprigs").is_visible_in_tree(), "hero behind")
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		await capture(field, pines, [a, b, c], OS.get_cmdline_user_args()[0])
	field.free()
	print("Tree checks=", checks, " failures=", failures)
	quit(int(failures > 0))


func capture(field: Node3D, pines, trees: Array, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(640, 360)
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	field.reparent(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14
	camera.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0e1324")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9cb5e8")
	env.ambient_light_energy = 0.57
	camera.environment = env
	var sun := DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees = Vector3(-55, 138, 0)
	sun.light_color = Color("fff0e4")
	sun.light_energy = 1.06
	var center := Vector3.UP * 2.25
	camera.position = center + Vector3(16, sqrt(512.0)*tan(deg_to_rad(38)), -16)
	camera.look_at(center)
	for i in 3:
		trees[i].position = Vector3(-1, 0, -1).normalized()*5.5*(i-1)
	pines.tick(0, Vector3(4, 0, -4))
	var start: Image = await snap(viewport, path.path_join("pine-game.png"))
	# Hold clouds still to isolate foliage motion.
	for mat in [pines.material, pines.sprig_material]:
		mat.set_shader_parameter("cloud_enabled", false)
	start = await snap(viewport)
	pines.tick(0.75, Vector3(4, 0, -4))
	var moved: Image = await snap(viewport)
	check(start.get_data() != moved.get_data(), "wind visibly changes foliage")
	var paused: Image = await snap(viewport)
	check(moved.get_data() == paused.get_data(), "unchanged paused frame")
	camera.position = center + Vector3(0, 0, -18)
	camera.look_at(center)
	for i in 3:
		trees[i].position = Vector3.LEFT * 4.0 * (i-1)
		trees[i].rotation.y = PI*0.5*i
	await snap(viewport, path.path_join("pine-turnaround.png"))
	pines.tick(0.75, Vector3(36, 0, 0))
	await snap(viewport, path.path_join("pine-far.png"))
	field.reparent(root)
	viewport.free()


func snap(viewport: SubViewport, file := "") -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := viewport.get_texture().get_image()
	if not file.is_empty():
		check(picture.save_png(file) == OK, "write " + file)
	return picture
