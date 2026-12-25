extends "res://tests/routes.gd"
## Full application pass: control slot presses, actual pause/level stack, save, and portal.
## Set CITADEL_ROUTE_SHOTS to an existing folder for optional Godot-rendered screenshots.
const Main = preload("res://scripts/main.gd")
var app
var shots := {}
var saw_level:=false
var folder := ""

func capture(label:String):
	if folder.is_empty() or shots.has(label):
		return
	shots[label] = true
	await RenderingServer.frame_post_draw
	var path = folder.path_join(label+".png")
	var code = root.get_texture().get_image().save_png(path)
	check(code==OK,"保存截图")

func step(v:Vector3=V, attack:bool=false, jump:bool=false, skill:int=-1, ult:bool=false):
	await physics_frame
	frames += 1
	pad.clear()
	if v.length_squared()>.001:
		pad.touch(0,"move",Vector2.ZERO)
		pad.drag(0,pad.view_xy(v)*70)
	if attack: pad.touch(1,"attack",Vector2.ZERO)
	if jump:
		pad.touch(2,"jump",Vector2.ZERO)
		jumps += 1
	if skill>=0: pad.touch(3,"s"+str(skill+1),Vector2.ZERO)
	if ult: pad.touch(4,"ult",Vector2.ZERO)
	if app.page()=="level":
		saw_level=true
		check(d.pending>0,"升级窗口有待选属性")
		await capture("victory_level")
		while d.pending>0: app.action("level/atk")

func test():
	folder = OS.get_environment("CITADEL_ROUTE_SHOTS")
	if DisplayServer.get_name()=="headless": folder=""
	app = Main.new()
	app.save_folder=temp
	app.test_mode=true
	root.add_child(app)
	app.action("choose")
	app.start(DIRECT_SEED)
	run = app.run
	d = run.d
	player = app.player
	world = app.world
	combat = app.combat
	pad = app.pad
	combat.feedback.connect(_feedback)
	await approach_portal()
	for i in 6: await step()
	check(saw_level and not d.locked and app.page()=="" and d.pending==0 and d.level>1,"主场景完成胜利加点并解锁")
	app.action("use")
	if app.page()=="nearby": app.action("object/portal")
	check(app.page()=="portal" and app.live,"主动使用显示确认")
	await capture("portal")
	await process_frame
	app.action("portal")
	check(app.page()=="" and app.live and run.can_continue() and run.d.floor==2,"换层后可续玩")
	check(run.profile.history.is_empty() and run.d.kills==1 and run.d.forest_clear.kills==1,"只击败鹿神，换层不提前结算")
	check(run.d.layout.get("biome")=="azure" and run.d.enemies.has("abyss_boss") and not run.d.enemies.has("morgas"),"进入紫晶矿渊")
	await capture("azure")
	await process_frame
	await process_frame
	print("App route: ",frames," physics steps, ",snappedf(d.elapsed,.01)," seconds, hits ",hits," ult ",ult_count," HP ",roundi(d.hp)," failures ",faults)
	if DisplayServer.get_name()!="headless":
		app.sound.music.stop()
		for channel in app.sound.voices: channel.stop()
		var deadline = Time.get_ticks_msec()+320
		while Time.get_ticks_msec()<deadline:
			await process_frame
	app.free()
	for i in 3: await process_frame
	quit(1 if faults else 0)
