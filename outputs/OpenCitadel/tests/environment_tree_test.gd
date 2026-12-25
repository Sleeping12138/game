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


# The fan occupies column 2 in the first row of the 4x4 PBR atlas.
# The near mesh has two extra side shoots per spray. Retain all shared tips.
func branch_tips(mesh: Mesh) -> PackedVector3Array:
	var attrs := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = attrs[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = attrs[Mesh.ARRAY_TEX_UV]
	var tips := PackedVector3Array()
	for i in points.size():
		if absf(uv[i].x - .375) < .002 and absf(uv[i].y - .75928) < .002:
			tips.append(points[i])
	return tips


func test() -> void:
	var field := Node3D.new()
	root.add_child(field)
	var pines := Trees.new(0.7)
	var a = pines.build(field, {"block": Vector3(-4, 0, 0), "seed": 12}, 4.5)
	var b = pines.build(field, {"block": Vector3(0, 0, 0), "seed": 37}, 4.5)
	var c = pines.build(field, {"block": Vector3(4, 0, 0), "seed": 73}, 4.5)
	check(field.find_children("*", "CollisionObject3D", true, false).is_empty(), "decorative only")
	for channel in ["pigment", "surface", "relief", "cut"]:
		var atlas := pines.material.get_shader_parameter(channel) as Texture2D
		var size := 256 if channel == "cut" else 1024
		check(atlas != null and atlas.get_size() == Vector2(size, size), "shared spruce " + channel)
	var grove := Node3D.new()
	field.add_child(grove)
	var places := PackedVector3Array([Vector3.ZERO, Vector3(2, 0.4, 1)])
	pines.build_grove(grove, {"forest": places, "pos": Vector3.ZERO, "seed": 12})
	var batch := grove.get_node("Pines") as MultiMeshInstance3D
	check(batch.material_override == pines.material and batch.multimesh.instance_count == 2, "one shared grove batch")
	pines.tick(0, Vector3.ZERO)
	check(batch.multimesh.mesh == b.mesh, "grove uses detailed spruce")
	check(b.mesh.get_faces().size() / 3 + 20 * 3 <= 3000, "high quality triangle budget")
	var near_bounds: AABB = b.mesh.get_aabb()
	pines.tick(0, Vector3(50, 0, 0))
	check(batch.multimesh.mesh == b.mesh and not b.near, "grove switches to distant spruce")
	var far_bounds: AABB = b.mesh.get_aabb()
	check(absf(near_bounds.position.y) < 0.01 and absf(far_bounds.position.y) < 0.01, "root pivots")
	check(absf(near_bounds.end.y - far_bounds.end.y) < 0.01, "consistent LOD height")
	var near_tips := branch_tips(Trees.Pine.detailed)
	var mid_tips := branch_tips(Trees.Pine.middle)
	var far_tips := branch_tips(Trees.Pine.distant)
	check(near_tips.size() == 165 and mid_tips.size() == 55 and far_tips.size() == 46, "spruce sprays")
	var matched := 0
	for tip in mid_tips + far_tips:
		for point in near_tips:
			if tip.distance_to(point) < 0.01:
				matched += 1
				break
	check(matched == mid_tips.size() + far_tips.size(), "distant branch tips match folded branches")
	for mesh in [Trees.Pine.detailed, Trees.Pine.middle, Trees.Pine.distant]:
		check(mesh.get_surface_count() == 1, "single surface")
		var attrs: Array = mesh.surface_get_arrays(0)
		check(attrs[Mesh.ARRAY_TEX_UV] != null and attrs[Mesh.ARRAY_COLOR] != null, "spruce UV and shade")
	grove.free()
	for setting in 3:
		pines.set_quality(setting)
		var quality := mini(1, setting) if pines.handheld else setting
		pines.tick(1.75, Vector3.ZERO)
		check(a.near and b.near and c.near and a.mesh == c.mesh, "shared near geometry")
		check(a.get_node("Sprigs").multimesh == c.get_node("Sprigs").multimesh, "shared sprigs")
		var tips: MultiMesh = b.get_node("Sprigs").multimesh
		check(tips.instance_count == [6, 12, 20][quality], "needle count")
		# Dummy rendering does not store MultiMesh instance transforms.
		if DisplayServer.get_name() != "headless":
			check(tips.get_instance_transform(0).origin.y > 5.2, "needle attached to crown")
		check(absf(b.mesh.get_aabb().size.y - 8.94205) < 0.001, "metres")
		check(pines.sprig_material.get_shader_parameter("elapsed") == 1.75, "shared clock")
		var radius: float = Trees.NEAR_RADIUS[quality]
		pines.tick(1.75, Vector3(0, 0, radius + 0.55))
		check(b.near, "LOD hysteresis")
		pines.tick(1.75, Vector3(0, 0, radius + 1.2))
		check(not b.near and b.get_node("Sprigs").multimesh.instance_count == 0, "distant no sprigs")
		check(b.mesh == Trees.Pine.middle and b.mesh.get_faces().size() == 1072*3, "middle triangles")
		pines.tick(1.75, Vector3(0, 0, 36))
		check(b.mesh == Trees.Pine.distant and b.mesh.get_faces().size() == 214*3, "distant triangles")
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
