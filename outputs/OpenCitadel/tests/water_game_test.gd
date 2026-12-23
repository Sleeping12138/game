extends SceneTree
## Godot --path . --headless --fixed-fps 60 -s tests/water_game_test.gd
## Drop --headless to exercise GL viewports during the same route.
const Main = preload("res://scenes/main.tscn")
const Manager = preload("res://systems/water/water_manager.gd")
const Plan = preload("res://scripts/world/layout.gd")
const Bridge := Vector3(1.5,0.,8.5)
var game
var checks := 0
var failures := 0
var saves: DirAccess

func _initialize():
	_run.call_deferred()

func _process(dt: float) -> bool:
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label," @ ",game.player.position)

func frames(n: int):
	for i in n: await physics_frame

func _wet(t: Dictionary) -> bool:
	if not t.has("depth"): return false
	for z in 8:
		for x in 8:
			if t.depth[11+10*z+x] > 0.: return true
	return false

# Derive expected visible sheets independently from the world's loaded tiles.
# A retained hidden mesh is fine, two submitted shaders on one parcel are not.
func _surfaces(label: String) -> Dictionary:
	var renderer: Manager = game.world._landscape.water.renderer
	var wanted := {}
	var visible := {}
	var mapped := true
	var duplicate := false
	for id in game.world._tiles:
		if not game.world._tiles[id].is_visible_in_tree(): continue
		var t: Dictionary = game.run.d.layout.tiles[id]
		if _wet(t): wanted[t.cell] = true
	var all_water: Array = game.arena.find_children("Water*","MeshInstance3D",true,false)
	for mesh: MeshInstance3D in all_water:
		if not mesh.is_visible_in_tree(): continue
		var p := mesh.global_position
		var key := Vector2i(roundi(p.x/8.),roundi(p.z/8.))
		if visible.has(key): duplicate = true
		visible[key] = true
		mapped = mapped and mesh.get_active_material(0) == renderer.surface
	check(not wanted.is_empty() and visible == wanted,label+" covers precisely the visible wet parcels")
	check(mapped and not duplicate,label+" uses one new shader per parcel")
	check(renderer.stats().visible_tiles > 0,label+" visible in the game camera")
	print(label," wet parcels in world=",visible.size()," water meshes loaded=",all_water.size(),
			" camera=",renderer.stats().visible_tiles)
	return visible

func _place(p: Vector3):
	game.clear_actions()
	game.player.position = p
	game.player.velocity = Vector3.ZERO
	game.world._refresh(p)
	game.world._animate(p)
	game.follow(0.,true)
	await frames(24)

func _actor(renderer: Manager):
	var owners := 0
	var registered := {}
	for c in renderer.effects.contacts:
		if c.body == game.player: owners += 1
		if is_instance_valid(c.body): registered[c.body] = true
	check(owners==1 and game.player.water==game.world._landscape.water,"one knight contact on the active water")
	var tracked: bool = not game.combat.actors.is_empty()
	for actor in game.combat.actors.values():
		tracked = tracked and registered.has(actor.body)
	check(tracked,"active monsters share the contact system")
	check(renderer.find_children("*","CollisionObject3D",true,false).is_empty(),"effect contains no physics bodies")

func _settings(renderer: Manager):
	var colliders: Array = game.world.find_children("*","CollisionShape3D",true,false)
	var stamp: float = renderer.surface.get_shader_parameter("clock")
	var ticks: int = renderer.simulation.ticks
	var rings := renderer.effects.active_count()
	game.action("pause")
	# Give any queued GL update a chance to finish, then compare the actual
	# render target. This GPU readback lives only in the integration test.
	await frames(3)
	var graphic := DisplayServer.get_name() != "headless"
	var frozen := PackedByteArray()
	if graphic:
		frozen = renderer.simulation.depth_texture().get_image().get_data()
		check(renderer.mirror.get_texture().get_image().get_used_rect().has_area(),"reflection has opaque game geometry")
	await frames(16)
	check(ticks > 0 and renderer.effects.process_mode==Node.PROCESS_MODE_DISABLED,"pre-pause simulation active and particles stopped")
	if graphic:
		check(not frozen.is_empty() and renderer.simulation.depth_texture().get_image().get_data()==frozen,
				"paused simulation texture stays identical")
	check(game.page()=="pause" and renderer.simulation.ticks==ticks,"pause freezes local simulation")
	check(renderer.surface.get_shader_parameter("clock")==stamp and renderer.effects.active_count()==rings,
			"pause freezes the surface and active ripples")
	game.action("settings")
	for tier in [0,1,2]:
		game.action("environment_quality")
		await frames(3)
		var settings: Dictionary = game.run._store.latest("settings")
		check(renderer.quality == tier and settings.get("environment_quality")==tier,"settings persisted tier %d"%tier)
		check(renderer.surface.get_shader_parameter("quality")==tier,"shader tier %d"%tier)
		check((renderer.simulation==null)==(tier==0),"simulation budget tier %d"%tier)
		if tier==0:
			check(renderer.mirror.render_target_update_mode==SubViewport.UPDATE_DISABLED,"low disables real-time reflection")
	check(game.world.find_children("*","CollisionShape3D",true,false)==colliders,"quality preserves physics")
	check(renderer.surface.get_shader_parameter("clock")==stamp,"settings do not advance water")
	game.back()
	game.back()
	await frames(20)
	check(game.page()=="" and renderer.surface.get_shader_parameter("clock")>stamp and renderer.simulation.ticks>1,
			"resume advances water")
	check(renderer.effects.process_mode==Node.PROCESS_MODE_INHERIT,"resume restarts particle processing")
	_surfaces("settings")

func _route():
	var water = game.world._landscape.water
	var renderer: Manager = water.renderer
	var terrain := hash(game.run.d.layout.tiles)
	_actor(renderer)
	check(renderer.quality==2,"opening quality")
	var loaded: int = game.arena.find_children("Water*","MeshInstance3D",true,false).size()
	var wet_count := 0
	for t in game.run.d.layout.tiles:
		if _wet(t): wet_count += 1
	check(loaded>0 and loaded<wet_count,"new game builds a local window of water")
	await _place(Bridge)
	var at_bridge := _surfaces("bridge")
	check(water.level_at(Bridge)<Bridge.y and not game.player.in_water() and not game.player.swim.in_water,
			"standing on deck stays dry")
	check(renderer.level_at(Vector2(Bridge.x,Bridge.z))==water.level_at(Bridge),"river still runs below deck")
	check(not renderer.effects.contacts[0].wet,"no visual contact on bridge")
	# Step off the deck into the river via the normal input and collision paths.
	var events := renderer.effects.events
	game.pad.touch(1,"move",Vector2.ZERO)
	game.pad.drag(1,game.pad.view_xy(Vector3.RIGHT)*70.)
	await frames(60)
	game.pad.release(1)
	check(game.player.position.x>6. and game.player.in_water() and game.player.swim.in_water,"swim beyond the eastern seam")
	check(renderer.effects.events>events and renderer.effects.active_count()>0,"river crossing emits ripples")
	check(renderer.effects.contacts[0].wet,"visual contact below waterline")
	await _settings(renderer)
	await frames(88)
	check(renderer.effects.active_count()==0,"idle ripples decay")
	var pos: Vector3 = game.player.position
	var last: float = game.run.d.elapsed
	var prior: WeakRef = weakref(renderer)
	game.action("home")
	await frames(4)
	check(game.page()=="menu" and game.resumable and prior.get_ref()==null,"title releases previous world and reflection")
	check(game.arena.find_children("Water*","MeshInstance3D",true,false).is_empty(),"no water left in title")
	game.action("continue")
	await frames(6)
	water = game.world._landscape.water
	renderer = water.renderer
	_actor(renderer)
	check(game.page()=="pause" and game.player.position.is_equal_approx(pos) and game.player.swim.in_water,
			"continue restores paused swimmer")
	check(is_equal_approx(game.run.d.elapsed,last) and is_equal_approx(renderer.surface.get_shader_parameter("clock"),last),
			"loaded shader clock matches saved time")
	check(renderer.effects.active_count()==0,"load creates no landing")
	game.back()
	await frames(24)
	_surfaces("continue")
	var basin: Vector3 = game.run.d.layout.basin
	await _place(basin)
	var high := _surfaces("mountain lake")
	check(high!=at_bridge and not high.has(Vector2i(0,1)),"travel hides distant river meshes")
	check(game.player.in_water() and water.level_at(basin)>0. and
			is_equal_approx(renderer.level_at(Vector2(basin.x,basin.z)),water.level_at(basin)),"upland water level and swim agree")
	await _place(Bridge)
	check(_surfaces("return")==at_bridge and not game.player.in_water(),"same river after stream-out and return")
	check(hash(game.run.d.layout.tiles)==terrain,"immutable layout survives gameplay, quality, save and streaming")

func _new_seed(seed_value: int, tier: int):
	var previous: WeakRef = weakref(game.world.water_renderer)
	game.action("home")
	game.action("settings")
	game.action("environment_quality")
	game.back()
	game.start(seed_value)
	await frames(24)
	check(game.run.d.seed==seed_value and previous.get_ref()==null,"new seed and fresh water manager")
	var renderer: Manager = game.world.water_renderer
	_actor(renderer)
	await _place(Bridge)
	var label := "seed %d tier %d" % [seed_value,tier]
	var views := _surfaces(label)
	var layout := hash(game.run.d.layout.tiles)
	var stats := renderer.stats()
	check(stats.sim_size==[0,64,96][tier] and stats.reflection_width==[0,240,480][tier],label+" render budget")
	var original: WeakRef = weakref(renderer)
	game.action("home")
	game.action("continue")
	await frames(6)
	renderer = game.world.water_renderer
	check(original.get_ref()==null and renderer.quality==tier,label+" reloaded quality and new world")
	check(game.page()=="pause" and not game.player.in_water() and game.run.d.seed==seed_value,
			label+" reloaded on dry deck")
	check(hash(game.run.d.layout.tiles)==layout,label+" exact terrain restored")
	game.back()
	await frames(24)
	check(views==_surfaces(label+" after reload"),label+" same sheets after reload")
	_actor(renderer)

# Construct a pre-Highlands save using the original Watershed pass.
# It lacks the riverbed surfaces needed by the translucent material.
func _legacy_save():
	game.action("home")
	await frames(4)
	var plan := Plan.new()
	plan.rng.seed = 354
	plan.config = Plan.Settings.preset(4).values()
	if not plan._random_floor():
		check(false,"legacy fixture generation")
		return
	plan._dress()
	var layout := {"version":6,"open_field":true,"tiles":plan.tiles,"links":plan.links,
		"spawns":[],"spawn":Vector3.ZERO,"boss":plan.objects.portal.pos-Vector3.BACK*3.4,
		"retries":[],"fallback":false,"rng_state":plan.rng.state}
	Plan.Watershed.new().apply(layout,plan.objects)
	game.run.new_game(354)
	game.run.d.layout = layout
	game.run.d.objects = plan.objects
	game.run.d.pos = Bridge
	check(game.run.save() and layout.version==6,"saved the v6 fixture")
	game.action("continue")
	await frames(8)
	check(game.page()=="pause" and game.world.water_renderer==null,"v6 uses classic water")
	game.back()
	await frames(24)
	var water = game.world._landscape.water
	var meshes: Array = game.arena.find_children("Water*","MeshInstance3D",true,false)
	var y: float = water.level_at(game.player.position)
	check(water.renderer==null and not meshes.is_empty(),"classic water drawn")
	check(is_finite(y) and y<0. and not game.player.in_water(),"legacy deck is dry above water")
	game.action("home")
	await frames(4)
	game.action("continue")
	await frames(6)
	check(game.run.d.layout.version==6 and game.world.water_renderer==null and game.page()=="pause",
			"save and continue preserves the legacy layout")

func _run():
	# Hold the unique temporary directory until the game has exited. The
	# engine removes it on release, including its own .sav and .bak files.
	saves = DirAccess.create_temp("dusk_water_game")
	if not saves:
		printerr("No temporary save directory")
		quit(2)
		return
	game = Main.instantiate()
	game.save_folder = saves.get_current_dir()
	game.test_mode = true
	root.add_child(game)
	await physics_frame
	game.run.settings.environment_quality = 2
	game.start(354)
	await frames(24)
	var bound: bool = game.world._landscape.water.get("renderer") is Manager
	check(bound,"game uses the upgraded water")
	if bound:
		await _route()
		await _new_seed(35,0)
		await _new_seed(112403,1)
		await _legacy_save()
	game.set_physics_process(false)
	game.sound.stop_all()
	var end := Time.get_ticks_msec()+450
	while Time.get_ticks_msec()<end: await process_frame
	game.free()
	saves = null
	print("WATER_GAME checks=",checks," failures=",failures)
	quit(int(failures>0))
