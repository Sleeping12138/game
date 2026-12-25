extends "res://tests/movement_test.gd"
## Real main scene, real physics, private save inherited from movement_test.
## godot --headless --fixed-fps 60 --script tests/canopy_field_test.gd
## Omit --headless to compare actual occluded pixels and the water reflection.
const Pine = preload("res://scripts/environment/tree_instance.gd")
const AXES = preload("res://scripts/controls.gd").DEFAULT_VIEW
var draw := DisplayServer.get_name() != "headless"

func place(at: Vector3):
	app.clear_actions()
	at.y = app.world.ground(at) + .012
	app.player.position = at
	app.player.velocity = Vector3.ZERO
	app.world._refresh(at)
	app.world._animate(at)
	app.follow(0., true)
	await frames(8)

func verify_mesh(mesh: Mesh, tag: String):
	var box := mesh.get_aabb()
	check(absf(box.position.y) < .001 and absf(box.end.y-8.94205) < .001, tag+" root and crown tip")
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var bottom := INF
	for i in vertices.size():
		if uv[i].x > .25 and uv[i].x < .5 and uv[i].y > .75:
			bottom = minf(bottom, vertices[i].y)
	check(bottom > 5.2 and bottom < 5.5, tag+" clear lower trunk")

func verify_lens(label: String):
	var cam: Camera3D = app.camera
	check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE, label+" perspective")
	check(absf(cam.position.distance_to(app.aim)-60.) < .01, label+" follow distance")
	check(absf(120.*tan(deg_to_rad(cam.fov)*.5)-cam.size) < .002, label+" FOV matches span")
	check(cam.global_basis.x.dot(app.pad.view_axes.x) > .9999, label+" input axes")
	var centre := cam.unproject_position(app.player.position+Vector3.UP*.9)/Vector2(app.viewport.size)
	check(centre.distance_to(Vector2(.5,.5)) < .08, label+" hero framing")

func verify_defaults(label: String, pitch:float=26.):
	verify_lens(label)
	var expected: Basis = Basis(Vector3.UP, deg_to_rad(-19.))*AXES
	check(app.pad.view_axes.is_equal_approx(expected), label+" default azimuth")
	check(absf(app.camera.rotation_degrees.x+pitch) < .2 and absf(app.camera.size-15.9)<.04, label+" terrain angle and span")

func verify_mirror(label: String):
	var water = app.world.water_renderer
	var reflected: Camera3D = water.mirror._mirror
	var cam: Camera3D = app.camera
	check(water.stats().visible_tiles > 0 and water.reflections, label+" visible river")
	check(reflected.projection == cam.projection and absf(reflected.fov-cam.fov)<.01, label+" mirrored lens")
	check(absf(reflected.global_rotation.x+cam.global_rotation.x)<.001 and
		absf(reflected.position.y+cam.position.y-2.*water._centre_y)<.01, label+" mirrored transform")
	if draw:
		RenderingServer.force_draw(false, 1./60.)
		check(water.mirror.get_texture().get_image().get_used_rect().has_area(), label+" rendered water texture")

func button(code: MouseButton):
	var e := InputEventMouseButton.new()
	e.position = root.get_visible_rect().get_center()
	e.button_index = code
	e.pressed = true
	e.factor = 1.
	root.push_input(e, true)

func river():
	app.start(354)
	await place(Vector3(1.5,0,8.5))
	verify_defaults("river")
	verify_mirror("river")
	var fov: float = app.camera.fov
	button(MOUSE_BUTTON_WHEEL_UP)
	await frames(10)
	check(app.camera.fov < fov and absf(app.camera.size-15.9*.88)<.01, "scroll changes focal length")
	app.orbit_camera(Vector2(180., -22.))
	await frames(10)
	verify_lens("orbit")
	verify_mirror("orbit")
	var rotated: Basis = Basis(Vector3.UP, deg_to_rad(26.))*AXES
	check(app.pad.view_axes.is_equal_approx(rotated), "orbit rotates direction basis")
	key(KEY_W, true)
	check(app.pad.move().dot(-rotated.z)>.999, "W moves up after orbit")
	key(KEY_W, false)
	button(MOUSE_BUTTON_MIDDLE)
	await frames(12)
	verify_defaults("middle button")
	verify_mirror("middle button")
	var foot: Vector3 = app.player.position
	app.pad.touch(1, "move", Vector2.ZERO)
	app.pad.drag(1, app.pad.view_xy(Vector3.FORWARD)*70.)
	await frames(19)
	app.pad.release(1)
	await frames(3)
	var end: Vector3 = app.player.position
	check(foot.z-end.z>1.4 and absf(foot.x-end.x)<.03 and not app.player.in_water(), "bridge follows world-space stick")
	# At the south end of the bridge a distant peak can lift the lens.
	# Check that resuming restores this same local view, including clearance.
	app.follow(0., true)
	var bridge_pitch:float=-app.camera.rotation_degrees.x
	var map_seed = hash(app.run.d.layout)
	app.orbit_camera(Vector2(43.,-9.))
	app.set_zoom(.7)
	app.action("home")
	await frames(3)
	check(app.page()=="menu" and app.camera.projection==Camera3D.PROJECTION_ORTHOGONAL, "orthographic title restored")
	app.action("continue")
	await frames(3)
	check(app.page()=="pause" and app.player.position.distance_to(end)<.001 and hash(app.run.d.layout)==map_seed, "continue restores position and terrain")
	verify_defaults("continue",bridge_pitch)
	app.back()

func sample(pixel: Vector2i) -> Image:
	RenderingServer.force_draw(false,1./60.)
	return app.viewport.get_texture().get_image().get_region(Rect2i(pixel-Vector2i(3,3),Vector2i(7,7)))

func occlusion():
	# Select a real cylinder in a visible grove. Stand exactly behind it,
	# then test the physical ray and the pixels on the trunk over the avatar.
	var best := INF
	var trunk: CollisionShape3D
	var batch: MultiMeshInstance3D
	for shape in app.world.find_children("*","CollisionShape3D",true,false):
		if not shape.shape is CylinderShape3D or not shape.is_visible_in_tree(): continue
		var grove = shape.get_parent().get_parent().get_node_or_null("Pines")
		if grove == null or not is_equal_approx(shape.shape.radius,.35): continue
		var d: float = shape.global_position.distance_to(app.player.position)
		if d < best:
			best = d
			trunk = shape
			batch = grove
	check(trunk!=null and best<15., "nearby grove collision")
	if not trunk:return
	var base := trunk.global_position-Vector3.UP*1.3
	check(is_equal_approx(trunk.shape.height,2.6) and is_equal_approx(trunk.shape.radius,.35), "original collision dimensions")
	if draw:
		var aligned := false
		for i in batch.multimesh.instance_count:
			var pose := batch.global_transform*batch.multimesh.get_instance_transform(i)
			if pose.origin.distance_to(base)<.005:
				aligned = true
				var height := pose.basis.y.length()*batch.multimesh.mesh.get_aabb().size.y
				check(height>9.8 and height<18.5, "grove planting height")
		check(aligned, "root aligned to terrain collider")
	app.set_physics_process(false)
	app.player.position = base-app.pad.view_axes.z*1.8
	app.player.pose(.02,false,-1.,false)
	app.world._animate(app.player.position)
	app.follow(0.,true)
	await frames(2)
	var target: Vector3 = app.player.position+Vector3.UP*1.15
	var start: Vector3 = target+app.camera.global_basis.z*3.
	var ray := PhysicsRayQueryParameters3D.create(start,target,1)
	var hit := batch.get_world_3d().direct_space_state.intersect_ray(ray)
	check(hit.get("collider")==trunk.get_parent(), "trunk occludes the hero ray")
	check(batch.is_visible_in_tree() and batch.transparency==0. and batch.multimesh.instance_count>0, "foreground grove stays opaque")
	if draw:
		var pixel := Vector2i(app.camera.unproject_position(target))
		var in_front := sample(pixel)
		app.player.body.hide()
		var without_hero := sample(pixel)
		app.player.body.show()
		check(in_front.compute_image_metrics(without_hero,false).max < .025, "trunk centre unchanged over the hero")
		# Positive control. With only this grove omitted the sampled pixels must show the avatar.
		var layers := batch.layers
		batch.layers = 0
		var exposed := sample(pixel)
		app.player.body.hide()
		var bare := sample(pixel)
		app.player.body.show()
		batch.layers = layers
		check(exposed.compute_image_metrics(bare,false).max > .05, "hero visible at sample when grove omitted")
	app.set_physics_process(true)

func play():
	if draw:DisplayServer.window_set_input_event_callback(Callable())
	await river()
	verify_mesh(Pine.detailed,"near")
	verify_mesh(Pine.middle,"mid")
	verify_mesh(Pine.distant,"far")
	for route in [[112403,Vector3(-37.6,0,20.5)],[23,Vector3(-53.6,0,12.5)]]:
		app.start(route[0])
		await place(route[1])
		verify_defaults(str(route[0]))
		var initial: Vector3 = app.player.position
		app.pad.touch(1,"move",Vector2.ZERO)
		app.pad.drag(1,app.pad.view_xy(Vector3.LEFT)*70.)
		await frames(96)
		app.pad.release(1)
		await frames(8)
		check(initial.x-app.player.position.x>7.6 and app.player.is_on_floor(),"slope traversal "+str(route[0]))
		verify_lens("follow "+str(route[0]))
	# Seed 23 has an open clearing after the traverse. Use a flat patch
	# where the trunk and the test avatar stand at the same elevation.
	await place(Vector3(-37.5,0,33.9))
	await occlusion()
	completed=true
