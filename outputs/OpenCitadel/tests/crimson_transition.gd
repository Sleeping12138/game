extends "res://tests/ember_transition.gd"
## Full campaign, optional copy of a pre-update open-gate save, and real HUD input.
## Run with --fixed-fps 60. CRIMSON_SHOTS optionally names an existing directory.
const UI=preload("res://tests/azure_map_test.gd")
const Forest=preload("res://scripts/ui/forest.gd")
var graphics:=DisplayServer.get_name()!="headless"

func _start():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	var legacy:=OS.get_environment("CRIMSON_LEGACY")
	if "--from-foundry" in args:
		app=Main.instantiate()
		app.test_mode=true
		app.save_folder=folder.get_current_dir()
		app.ember_combat_preview=true
		root.add_child(app)
		await process_frame
		app.start_ember(seed_value)
		app.set_physics_process(false)
		bind_floor()
		await test_third()
		return
	if legacy.is_empty():
		await super._start()
		return
	for file in ["profile.sav","run.sav"]:
		check(DirAccess.copy_absolute(legacy.path_join(file),folder.get_current_dir().path_join(file))==OK,"copy "+file)
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=folder.get_current_dir()
	root.add_child(app)
	await process_frame
	app.action("continue")
	bind_floor()
	app.set_physics_process(false)
	check(app.live and d.floor==3 and run.can_exit_floor(),"pre-update checkpoint")
	app.back()
	await enter_fourth()

func _process(delta:float)->bool:
	if graphics and not DisplayServer.window_can_draw():RenderingServer.force_draw(false,delta)
	return false

func visit_portal():
	hero.position=d.objects.portal.pos
	hero.velocity=Vector3.ZERO
	app.world.tick(.4,hero)
	app.find_nearby()
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=KEY_E
		ev.pressed=down
		root.push_input(ev,true)
	if app.page()=="nearby":
		check("portal" in app.nearby,"portal offered beside other rewards")
		app.action("object/portal")
	check(app.page()=="portal","E opens gate on floor "+str(d.floor))

func probe():
	app.ui.free()
	app.ui=UI.Probe.new()
	app.ui.app=app
	app.add_child(app.ui)
	app.ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func redraw(mobile:=false):
	app.pad.mobile=mobile
	if graphics:root.size=Vector2i(1728,800) if mobile else Vector2i(1280,720)
	app.ui.refresh_insets()
	app.follow(0.,true)
	app.draw_once()
	app.ui.queue_redraw()
	for i in 5:await process_frame

func shot(label:String):
	var path:=OS.get_environment("CRIMSON_SHOTS")
	if not graphics or path.is_empty():return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,"capture "+label)

func press_button(cmd:String):
	var hit:=Rect2()
	for pair in app.ui.actions:
		if pair[1]==cmd:hit=pair[0]
	check(hit.size.x>=48 and hit.size.y>=48 and Rect2(Vector2.ZERO,app.ui.size).encloses(hit),"touch area "+cmd)
	for down in [true,false]:
		var ev:=InputEventScreenTouch.new()
		ev.pressed=down
		ev.position=hit.get_center()
		root.push_input(ev,true)
	for i in 3:await process_frame

func check_prompt():
	probe()
	app.lasting=0.
	await redraw()
	check(app.ui.shows("前往地下四层") and app.ui.shows("进入血泣神庭") and app.ui.shows("无法返回赤焰熔都"),"campaign destination and return warning")
	await shot("gate-desktop")
	await redraw(true)
	await shot("gate-touch")
	await press_button("back")
	check(app.page()=="" and run.can_exit_floor(),"touch cancel returns to the cleared foundry")
	await redraw()
	await shot("return-desktop")
	await redraw(true)
	await press_button("use")
	if app.page()=="nearby":
		check(app.ui.shows("传送门 · 血泣神庭"),"nearby menu identifies fourth floor")
		await shot("choice-touch")
		await press_button("object/portal")
	check(app.page()=="portal","touch opens confirmation")

func confirm_gate():
	await redraw(true)
	check(app.ui.shows("换层存档失败"),"save error visible on confirmation")
	await shot("retry-touch")
	await press_button("portal")

func check_fourth():
	app.lasting=0.
	await redraw()
	check(app.ui.shows("血泣神庭") and app.ui.shows("月下钟楼") and app.page()=="","correct arrival HUD")
	await shot("arrival-desktop")
	await redraw(true)
	await shot("arrival-touch")
	var id:String=d.run_id
	var entry:Vector3=d.pos
	await reload_floor(4)
	check(d.run_id==id and c.procession and hero.position==entry and not c.fighting and d.enemies.size()==42,"continue in same court")
	check(d.has("ember_clear") and app._can_restore_crimson(),"court record accepted")
	var origin:int=app._preview_floor
	app._preview_floor=4
	check(not app._can_restore_crimson(),"no campaign restore through standalone court")
	app._preview_floor=0 if origin==3 else 3
	app.ember_combat_preview=true
	check(not app._can_restore_crimson(),"no mixing of campaign and foundry trial")
	app._preview_floor=origin
	app.ember_combat_preview=origin==3
	var rows:Array=d.layout.spawns
	var last=rows.pop_back()
	check(not app._can_restore_crimson(),"incomplete court rejected")
	rows.append(last)
	hero.position=d.layout.boss+Vector3(3.4,.03,-3.4)
	hero.velocity=Vector3.ZERO
	app.world.tick(.5,hero)
	c.tick(dt,false)
	check(d.locked and not d.objects.has("portal") and not run.can_exit_floor(),"belfry locks")
	d.enemies.crimson_boss.hp=840.
	c.tick(dt,false)
	await reload_floor(4)
	check(d.locked and d.enemies.crimson_boss.phase==2 and d.enemies.crimson_boss.hp==840.,"continue during second phase")
	c._damage_enemy(d.enemies.crimson_boss,9999.)
	for i in 140:
		run.tick(dt)
		c.tick(dt,false)
	while d.pending>0:run.choose("atk")
	app.world.tick(.5,hero)
	check(d.boss_dead and not d.locked and run.can_exit_floor() and not run.advance_floor(),"final exit only after defeat")
	check(run.profile.history.is_empty() and app.live,"victory allows collecting drops")
	if not d.objects.has("portal"):
		check(false,"missing belfry exit")
		await finish_checks()
		return
	var gate:Vector3=d.objects.portal.pos
	check(gate==d.layout.crimson_exit and Forest.landmark(d)=="传送门" and Forest.destination(d)==gate,"HUD targets exit")
	var rewards:int=d.objects.size()
	var kills:int=d.kills
	await reload_floor(4)
	check(d.run_id==id and d.kills==kills and run.can_exit_floor() and d.objects.size()==rewards and d.objects.portal.pos==gate,"same loot and portal after reload")
	check(not run.kill("crimson_boss","crimson_22",2,d.layout.boss),"no repeat boss payout")
	probe()
	hero.position=d.layout.boss
	hero.velocity=Vector3.ZERO
	app.world.tick(.5,hero)
	app.find_nearby()
	app.lasting=0.
	await redraw()
	check(app.world._props.has("portal") and app.world._props.portal.has_node("Core"),"rendered arch")
	check(app.ui.shows("传送门"),"post-boss compass")
	await shot("cleared-desktop")
	app.action("map")
	await redraw()
	check(app.ui.shows("青色菱形  传送门") and not app.ui.shows("金钟  月下钟楼"),"cleared map legend")
	app.back()
	visit_portal()
	await redraw()
	check(app.ui.shows("离开血泣神庭") and app.ui.shows("离开并结算"),"final prompt")
	await shot("exit-desktop")
	await redraw(true)
	await shot("exit-touch")
	await press_button("back")
	check(app.page()=="" and app.live and run.can_exit_floor(),"cancel keeps loot accessible")
	visit_portal()
	await redraw(true)
	await press_button("portal")
	check(not app.live and app.page()=="result" and run.profile.history.size()==1 and not run.can_continue(),"finished exactly once")
	app.action("portal")
	check(run.profile.history.size()==1 and not run.end_run("portal"),"stale input ignored")
	var row:Dictionary=run.profile.history.front()
	check(row.floor==4 and row.reason=="portal" and row.run_id==id and row.has("ember_clear"),"one history entry")
	if "--from-foundry" in args:
		check(row.ember_clear.preview and not row.has("mine_clear") and not row.has("forest_clear"),"isolated foundry clears only")
	else:
		check(row.has_all(["forest_clear","mine_clear"]) and not row.ember_clear.has("preview"),"all campaign clear records")
	await redraw()
	check(app.ui.shows("第四层结算") and app.ui.shows("神庭"),"court ending")
	await shot("result-desktop")
	print("Crimson transition checks=",checks," errors=",failures)
	await finish_checks()
