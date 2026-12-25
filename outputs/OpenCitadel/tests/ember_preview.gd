extends "res://tests/azure_map_test.gd"
## Verify the same entry path as the desktop app without opening a user save.
const Game:=preload("res://scripts/main.gd")

func _boot():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir()
	root.add_child(app)
	await frames()
	app.ui.free()
	var h:=Probe.new()
	app.ui=h
	h.app=app
	app.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _close():
	app.set_physics_process(false)
	app.sound.stop_all()
	await frames(5)
	app.free()
	await frames()

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	var args:=Game.preview_from_args(PackedStringArray(["--ember-preview"]))
	check(args=={"floor":3,"seed":354,"folder":"user://ember_preview/seed_354"},"dedicated preview")
	var custom:=Game.preview_from_args(PackedStringArray(["--seed=23","--ember-preview"]))
	check(custom.folder=="user://ember_preview/seed_23" and custom.seed==23,"custom seed")
	check(Game.preview_from_args(PackedStringArray(["--seed=354"])).is_empty(),"campaign default")
	await _boot()
	app.save_folder=app.FORMAL_SAVE
	app.start_ember(354)
	check(not app.live and not app.run.can_continue(),"campaign protected")
	app.save_folder=temp.get_current_dir()
	app.start_ember(354)
	app.lasting=0.
	await frames(8)
	var h:Probe=app.ui
	var d:Dictionary=app.run.d
	check(app.live and d.floor==3 and d.layout.biome=="ember","entry")
	check(d.enemies.is_empty() and d.layout.spawns.is_empty() and not d.objects.has("portal"),"no encounters or portal")
	check(app.combat.spawn_enemy("stray","morgas",d.pos).is_empty(),"no forest reinforcement")
	check(not d.has("forest_clear") and app.run.profile.achievements.is_empty(),"no victory granted")
	for ch in "赤焰熔都熔炉之心石桥熔岩火焰石道铁轨圆台":
		check(h.font.has_char(ch.unicode_at(0)),"missing glyph "+ch)
	check(h.shows("地下三层") and h.shows("赤焰熔都") and h.shows("熔炉之心"),"correct HUD")
	check(not h.shows("鹿神") and not h.shows("晶心"),"no forest or cave markers")
	var seen:Dictionary=d.seen.duplicate()
	var explored:int=h._terrain.explored
	var mesh:Mesh=h._charts[0].mesh
	check(explored>0 and explored<100 and h._charts[0].icons.size()<d.objects.size(),"limited reveal")
	await key(KEY_M)
	check(app.page()=="map" and d.seen==seen and h._charts[1].mesh==mesh,"fog shared")
	for text in h.EMBER_LABEL:check(h.shows(text),"legend "+text)
	check(h.EMBER_INK[3] in h._terrain.colors and h.EMBER_INK[4] in h._terrain.colors,"magma and bridge keys")
	await key(KEY_M)
	await key(KEY_ESCAPE)
	app.action("help")
	await frames()
	check(h.shows("熔炉之心") and h.shows("熔岩") and not h.shows("鹿神"),"ember help")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(app.page()=="","resume")
	app.pad.mobile=true
	h.refresh_insets()
	await frames(5)
	await touch("map")
	check(app.page()=="map","touch map")
	await touch("back")
	check(app.page()=="","touch back")
	app.pad.mobile=false
	app.orbit_camera(Vector2(117,14))
	var axis:Basis=app.pad.view_axes
	for q in [0,1,2]:
		app.world.set_environment_quality(q)
		await frames()
		check(app.pad.view_axes==axis and app.world._landscape.tier==q,"preserve camera on quality switch")
	app.reset_camera()
	check(app.pad.view_axes==app.pad.DEFAULT_VIEW,"restore camera")
	app.player.position=d.layout.boss
	app.player.velocity=Vector3.ZERO
	app.world.tick(.4,app.player)
	app.follow(0.,true)
	await frames(8)
	check(h.shows("已抵达") and not d.locked and not app.run.can_exit_floor(),"furnace reached")
	check(h._terrain.explored>explored,"reveal increased")
	preload("res://tests/ember_survey.gd").visit_banks(app)
	await frames(5)
	await key(KEY_M)
	check(h._terrain.explored==100 and h.shows("100%"),"survey coverage")
	for tint in h.EMBER_INK:check(tint in h._terrain.colors,"missing terrain color")
	await key(KEY_M)
	check(app.save(),"checkpoint")
	var progress:Dictionary=d.seen.duplicate()
	var p:Vector3=d.pos
	await _close()
	await _boot()
	app.start_ember(354)
	await frames()
	check(app.page()=="pause" and app.run.d.run_id==d.run_id,"resume preview")
	check(app.run.d.pos==p and app.run.d.layout==d.layout and app.run.d.seen==progress,"position layout and fog")
	app.action("home")
	app.action("choose")
	await frames()
	check(app.ui.shows("进入赤焰熔都"),"new run destination")
	app.action("new")
	check(app.page()=="overwrite","explicit overwrite")
	app.action("overwrite")
	check(app.live and app.run.d.run_id!=d.run_id and app.run.d.floor==3 and app.run.d.seed==354,"restart preview")
	await _close()
	print("Ember preview checks=",checks," failures=",failed)
	quit(int(failed>0))
