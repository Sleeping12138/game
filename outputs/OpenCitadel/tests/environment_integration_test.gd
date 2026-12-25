extends SceneTree
## Also captures the live HUD and standalone scene when ENV_SHOTS names a directory.
const Game = preload("res://scripts/main.gd")
const Preview = preload("res://scenes/tests/environment/environment.tscn")
const Quality = preload("res://scripts/environment/quality.gd")
var shots := OS.get_environment("ENV_SHOTS")
var checks := 0
var failures := 0

func _initialize():
	verify.call_deferred()

func _process(dt: float) -> bool:
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false, dt)
	return false

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1

func photo(name: String):
	if shots.is_empty() or DisplayServer.get_name() == "headless": return
	for i in 3: await RenderingServer.frame_post_draw
	var file := shots.path_join(name + ".png")
	check(root.get_texture().get_image().save_png(file) == OK, file)

func grass_count(world: Node3D) -> int:
	var count := 0
	for batch in world.find_children("Grass", "MultiMeshInstance3D", true, false):
		if batch.is_visible_in_tree(): count += batch.multimesh.visible_instance_count
	return count

func clocks(field) -> Array:
	return [field.water._surface.get_shader_parameter("sync_time"),
		field.grass.material.get_shader_parameter("elapsed"),
		field.plane.material.get_shader_parameter("elapsed"),
		field.trees.material.get_shader_parameter("elapsed"),
		field.trees.sprig_material.get_shader_parameter("elapsed")]

func check_lighting(app: Game, forest: bool):
	var env: Environment = app.camera.environment
	var lights: Array[Node] = app.viewport.find_children("*", "DirectionalLight3D", false, false)
	check(lights.size() == 1, "one primary sun")
	if lights.size() != 1: return
	var sun := lights[0] as DirectionalLight3D
	if not forest:
		check(sun.light_color.is_equal_approx(Color("fff0e4")) and is_equal_approx(sun.light_energy, 1.06), "title sunlight")
		check(env.ambient_light_color.is_equal_approx(Color("9cb5e8")) and is_equal_approx(env.ambient_light_energy, .57), "title ambient light")
		check(not env.fog_enabled and not sun.shadow_enabled, "title has no fog or real-time shadows")
		return
	check(sun.light_color.is_equal_approx(Color("bcdffb")) and is_equal_approx(sun.light_energy, .471), "forest sunlight")
	check(env.ambient_light_color.is_equal_approx(Color("75a9cd")) and is_equal_approx(env.ambient_light_energy, .245), "forest ambient light")
	check(env.fog_enabled and env.fog_mode == Environment.FOG_MODE_DEPTH and env.fog_light_color.is_equal_approx(Color("1e516f"))
		and is_equal_approx(env.fog_density, .83), "forest depth fog")
	check(absf(env.fog_depth_begin - 61.4) <= .1 and absf(env.fog_depth_end - 88.0) <= .1, "forest fog follows the game camera distance")
	check(env.background_color.is_equal_approx(Color("3c576d")), "moonlit forest backdrop")
	var water = app.world.water_renderer
	check(water.surface.get_shader_parameter("moonwood") == true, "forest surface highlights")
	var mirror: Environment = water.mirror._mirror.environment
	check(mirror.ambient_light_color.is_equal_approx(env.ambient_light_color)
		and is_equal_approx(mirror.ambient_light_energy, env.ambient_light_energy), "moonlight in the reflection")
	check(is_equal_approx(water.surface.get_shader_parameter("reflection_strength"), .45), "forest reflection intensity")
	var tint := Color(.42,.52,.64)
	var palette := {
		"shallow": Color(.126,.445,.413), "middle": Color(.059,.29,.362),
		"deep": Color(.031,.155,.24), "abyss": Color("092831") * tint,
		"foam": Color("c3e8d9") * Color(.48,.60,.73)
	}
	var soil: ShaderMaterial = app.world._landscape.plane.material
	for key in palette:
		var shade: Color = water.surface.get_shader_parameter(key + "_color")
		check(shade.is_equal_approx(palette[key]), "forest water " + key)
		if key in ["shallow", "middle", "deep"]:
			check(shade.is_equal_approx(soil.get_shader_parameter("distant_" + key)), "far water " + key)
	var tier := Quality.read(app.run.settings)
	check(sun.shadow_enabled == (tier == Quality.HIGH), "forest shadows at tier %d" % tier)

func verify():
	var app := Game.new()
	app.test_mode = true
	app.save_folder = "user://environment_checks_" + str(OS.get_process_id()) + "_" + str(Time.get_ticks_usec())
	root.add_child(app)
	await physics_frame
	check(Quality.read({}) == Quality.HIGH and Quality.read(app.run.settings) == Quality.HIGH, "fresh display settings default to high on every platform")
	check_lighting(app, false)
	app.start(354)
	for i in 186: await physics_frame
	var field = app.world._landscape
	check(not app.arena.has_node("ForestPrewarm"), "transient first-frame geometry released")
	check_lighting(app, true)
	check(field.water.renderer.quality == Quality.HIGH and field.water.renderer.stats().reflection_width == 480, "default high water reflections")
	var high := grass_count(app.world)
	var tree_count: int = field.trees._trees.size()
	check(high > 0 and tree_count > 0, "vegetation in opening view")
	check(field.water.active_buoys().size() > 0, "flotsam near opening")
	for t in clocks(field):
		check(is_equal_approx(t, app.run.d.elapsed), "shared gameplay clock")
	check(field.grass.material.get_shader_parameter("foot").is_equal_approx(app.player.position), "foot on player")
	await photo("entry")
	var layout_before := hash(app.run.d.layout)
	var bodies: Array = app.world.find_children("*", "CollisionShape3D", true, false)
	app.action("pause")
	var times := clocks(field)
	var timber: Transform3D = field.water.active_buoys()[0].transform
	for i in 16: await physics_frame
	check(times == clocks(field) and timber == field.water.active_buoys()[0].transform, "pause freezes waves, vegetation and timber")
	app.action("settings")
	await photo("settings")
	var counts := []
	for q in 3:
		app.action("environment_quality")
		check(Quality.read(Game.Run.new(app.save_folder).settings) == q, "quality preference persisted")
		check_lighting(app, true)
		check(field.water.active_buoys().size() <= field.water.LIMITS[q], "buoyancy limit")
		check(field.water._surface.get_shader_parameter("quality") == q, "surface quality")
		counts.append(grass_count(app.world))
	check(counts[0] > 0 and counts[0] < counts[1] and counts[1] < counts[2] and high == counts[2], "density tiers")
	check(times == clocks(field), "no time jump switching tiers")
	check(layout_before == hash(app.run.d.layout), "no layout mutations")
	check(bodies == app.world.find_children("*", "CollisionShape3D", true, false), "no collision replacement")
	print("Visible tufts low/medium/high=", counts, " loaded pines=", tree_count, " unchanged colliders=", bodies.size())
	app.back()
	app.back()
	for i in 8: await physics_frame
	check(clocks(field)[0] > times[0], "resume")
	app.start(0, true)
	field = app.world._landscape
	check(app.page() == "pause" and hash(app.run.d.layout) == layout_before, "resume same layout")
	check(grass_count(app.world) == high, "same placements after restore")
	for t in clocks(field): check(is_equal_approx(t, times[0]), "restored clock")
	app.back()
	app.pad.touch(0, "move", Vector2.ZERO)
	for i in 115:
		var offset: Vector3 = Vector3(1.5, 0., 7.75) - app.player.position
		offset.y = 0.
		if offset.length() < .10: break
		var v := offset.normalized()
		app.pad.drag(0, app.pad.view_xy(v)*70.)
		await physics_frame
	app.pad.release(0)
	check(app.player.position.z > 7.5 and absf(app.player.position.y) < .04, "physical bridge crossing")
	await photo("river")
	app.action("home")
	await physics_frame
	check(app.page() == "menu", "return to title")
	check_lighting(app, false)
	app.action("settings")
	app.action("environment_quality")
	check(Quality.read(app.run.settings) == Quality.LOW, "title menu changes quality")
	app.back()
	app.action("continue")
	await physics_frame
	check(app.page() == "pause" and app.world._landscape.water.renderer.quality == Quality.LOW, "continue respects saved low preference")
	check_lighting(app, true)
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.45, true, false, true).timeout
	app.free()
	await process_frame
	var demo = Preview.instantiate()
	root.add_child(demo)
	for i in 12: await physics_frame
	await photo("environment")
	demo.toggle_pause()
	var stamp: float = demo.run.d.elapsed
	for i in 3:
		demo.choose(i)
		demo.next_debug()
		demo.next_stop()
		check(demo.world._landscape.grass.material.get_shader_parameter("debug_mode") == i+1, "debug switch")
		await physics_frame
	check(demo.run.d.elapsed == stamp, "preview pause")
	demo.next_debug()
	demo.toggle_pause()
	demo.zoom()
	for i in 25: await physics_frame
	check(demo.run.d.elapsed > stamp and demo.camera.size == 8., "preview resumes and zooms")
	await photo("trees")
	demo.visit(0)
	for i in 24: await physics_frame
	await photo("water")
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(154., 551.)
	touch.pressed = true
	demo._input(touch)
	var drag := InputEventScreenDrag.new()
	drag.position = Vector2(80., 485.)
	demo._input(drag)
	check(demo.pad.move().length_squared() > .9, "preview touch motion")
	touch.pressed = false
	demo._input(touch)
	check(demo.pad.move().is_zero_approx(), "preview touch release")
	demo.player.position = demo.run.d.layout.boss
	demo.world.tick(.016, demo.player)
	check(not demo.run.d.locked, "preview cannot lock the arena without a combat controller")
	demo.player.roll_cooldown = .55
	demo.player.jumps = 1
	demo.visit(1)
	check(demo.player.roll_cooldown == 0. and demo.player.jumps == 0, "preview resets movement on teleport")
	await physics_frame
	await physics_frame
	check(demo.player.position.length() < .1, "return to preview entry")
	demo.free()
	print("Environment integration checks=", checks, " failures=", failures)
	quit(int(failures > 0))
