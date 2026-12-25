extends "res://tests/azure_map_test.gd"
## Reuse the existing map HUD probe, keyboard and touch input helpers.
## godot --headless --fixed-fps 60 -s tests/crimson_preview.gd
## With a display, set CRIMSON_SHOTS to an existing directory for captures.
const Game:=preload("res://scripts/main.gd")

func shot(name:String):
	var directory:=OS.get_environment("CRIMSON_SHOTS")
	if not graphics or directory.is_empty():return
	await RenderingServer.frame_post_draw
	var target:=directory.path_join("crimson-"+name+".png")
	check(root.get_texture().get_image().save_png(target)==OK,"capture "+name)

func boot():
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

func close_game():
	app.set_physics_process(false)
	app.sound.stop_all()
	if graphics:
		var end:=Time.get_ticks_msec()+380
		while Time.get_ticks_msec()<end:await process_frame
	app.free()
	await frames(1)

func survey(d:Dictionary):
	# Visit uncovered parcels in the test session. Only the world can lift fog.
	for t in d.layout.tiles:
		if t.edge_only or d.seen.has(t.id):continue
		# Some parcels now contain only a lake edge and rock. Visit the
		# actual water surface there instead of silently skipping the parcel.
		var site:=Vector3.INF
		for i in range(11,89):
			if i%10 in [0,9] or t.rock[i]==255:continue
			var y:float=t.levels[i] if t.depth[i]>0. else t.ground[i]
			site=t.pos+Vector3(i%10-4.5,y,floori(i/10.)-4.5)
			if t.depth[i]==0.:break
		if site.is_finite():
			app.player.position=site
			app.world.tick(.4,app.player)
	app.player.position=d.layout.spawn
	app.player.velocity=Vector3.ZERO
	app.world.tick(.4,app.player)
	app.follow(0,true)
	await frames(6)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	var preview:=Game.preview_from_args(PackedStringArray(["--crimson-preview"]))
	var other:=Game.preview_from_args(PackedStringArray(["--seed=23","--crimson-preview"]))
	var azure:=Game.preview_from_args(PackedStringArray(["--azure-preview"]))
	check(Game.preview_from_args(PackedStringArray(["--continue","--seed=23"])).is_empty(),"campaign is the default")
	check(preview.floor==4 and preview.seed==354 and preview.folder=="user://crimson_preview/seed_354","crimson defaults")
	check(other.floor==4 and other.seed==23 and other.folder=="user://crimson_preview/seed_23","custom seed folder")
	check(azure.floor==2 and azure.folder=="user://azure_preview/seed_354","azure path unchanged")
	await boot()
	check(app.CRIMSON_PREVIEW_SAVE!=app.PREVIEW_SAVE and app.CRIMSON_PREVIEW_SAVE!=app.FORMAL_SAVE,"save roots are independent")
	app.save_folder=app.FORMAL_SAVE
	app.start_crimson(354,false)
	check(not app.live and not app.run.can_continue(),"preview cannot start in the campaign")
	app.save_folder=temp.get_current_dir()
	app.start_crimson(354,false)
	app.lasting=0.
	await frames(8)
	var d:Dictionary=app.run.d
	var h:Probe=app.ui
	check(app.live and app.page()=="" and d.floor==4 and d.layout.biome=="crimson","crimson entry")
	check(d.seed==354 and not d.has("forest_clear") and app.run.profile.achievements.is_empty(),"no simulated rewards")
	check(d.enemies.is_empty() and d.layout.spawns.is_empty() and not d.objects.has("portal"),"no encounters or exit")
	check(app.combat.spawn_enemy("stray","morgas",d.pos).is_empty(),"no forest reinforcement")
	check(Forest.destination(d)==d.layout.boss and Forest.landmark(d)=="月下钟楼","belfry bearing")
	check(h.shows("地下四层") and h.shows("血泣神庭") and h.shows("月下钟楼"),"floor and objective")
	check(not h.shows("鹿神") and not h.shows("晶心"),"no old objective")
	for ch in "血泣神庭月下钟楼岩壁石桥浅滩高台血河":
		check(h.font.has_char(ch.unicode_at(0)),"bundled font contains "+ch)
	var seen:Dictionary=d.seen.duplicate()
	var initial:int=h._terrain.explored
	var mesh:Mesh=h._charts[0].mesh
	check(initial>0 and initial<100 and h.shows("探索 %d%%"%initial),"fog at arrival")
	check(h._charts[0].icons.size()<d.objects.size(),"undiscovered services hidden")
	await shot("hud-desktop")
	await key(KEY_M)
	check(app.page()=="map" and d.seen==seen and h._charts[1].mesh==mesh,"both maps share unchanged visible parcels")
	check(h.actions.size()==1 and h.actions[0][1]=="back","map blocks play commands")
	for label in h.CRIMSON_LABEL:check(h.shows(label),"legend "+label)
	check(h.CRIMSON_INK[5] in h._terrain.colors,"arrival bridge is drawn")
	await shot("map-desktop")
	await key(KEY_M)
	await key(KEY_ESCAPE)
	check(app.page()=="pause" and h.shows("地下四层"),"pause")
	app.action("help")
	await frames()
	check(h.shows("月下钟楼") and not h.shows("晶心") and not h.shows("鹿神"),"floor-specific help")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(app.page()=="","return to play")
	app.pad.mobile=true
	if graphics:root.size=Vector2i(1728,800)
	h.refresh_insets()
	await frames(5)
	await shot("hud-touch")
	await touch("map")
	check(app.page()=="map","touch map opens")
	await shot("map-touch")
	await touch("back")
	check(app.page()=="","touch map closes")
	app.player.position=d.layout.boss
	app.player.velocity=Vector3.ZERO
	app.world.tick(.4,app.player)
	app.follow(0,true)
	await frames(8)
	check(h.shows("已抵达") and not d.locked and not d.boss_dead and not app.run.can_exit_floor(),"arrival without combat")
	check(h._terrain.explored>initial and h._charts[0].mesh!=mesh,"exploration grew")
	await shot("belfry-touch")
	await survey(d)
	await touch("map")
	check(h._terrain.explored==100 and h.shows("100%"),"complete survey")
	for tint in h.CRIMSON_INK:check(tint in h._terrain.colors,"mapped terrain "+str(tint))
	var kinds:=[]
	for icon in h._charts[1].icons:kinds.append(icon[2])
	for kind in ["master","forge","shop","altar","chest"]:check(kind in kinds,"mapped site "+kind)
	await shot("map-visible-touch")
	await touch("back")
	app.pad.mobile=false
	if graphics:root.size=Vector2i(1280,720)
	h.refresh_insets()
	await frames(4)
	await key(KEY_M)
	check(h.shows("100%") and h.shows("金钟"),"desktop preserves full survey")
	await shot("map-visible-desktop")
	await key(KEY_M)
	check(app.save(),"save preview")
	var location:Vector3=d.pos
	var progress:Dictionary=d.seen.duplicate()
	await close_game()
	await boot()
	app.start_crimson(354,false)
	await frames()
	check(app.page()=="pause" and app.run.d.run_id==d.run_id,"same preview resumes paused")
	check(app.run.d.pos==location and app.run.d.layout==d.layout and app.run.d.seen==progress,"map, fog and position restored")
	app.action("home")
	app.action("choose")
	await frames()
	check(app.ui.shows("进入血泣神庭"),"new run stays in preview")
	app.action("new")
	check(app.page()=="overwrite","must confirm reset")
	app.action("overwrite")
	check(app.live and app.run.d.run_id!=d.run_id and app.run.d.floor==4 and app.run.d.seed==354,"restart uses the same preview seed")
	await close_game()
	print("Crimson preview checks=",checks," failures=",failed)
	quit(int(failed>0))
