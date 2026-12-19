extends "res://tests/routes.gd"
## Full application pass: control slot presses, actual pause/level stack, save, and portal.
## Set CITADEL_ROUTE_SHOTS to an existing folder for optional Godot-rendered screenshots.
const Main = preload("res://scripts/main.gd")
var app
var shots := {}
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
		pad.drag(0,Vector2(v.dot(pad.RIGHT),-v.dot(pad.FORWARD))*70)
	if attack: pad.touch(1,"attack",Vector2.ZERO)
	if jump:
		pad.touch(2,"jump",Vector2.ZERO)
		jumps += 1
	if skill>=0: pad.touch(3,"s"+str(skill+1),Vector2.ZERO)
	if ult: pad.touch(4,"ult",Vector2.ZERO)
	if d.locked:
		var b = combat.boss
		phase_seen[b.phase] = true
		actions[b.action] = true
		if b.mode=="wind" and b.time<.52 and b.action in ["sweep","charge","shock"]:
			capture("guard_"+b.action)
		if b.mode=="act" and b.action=="shock" and b.time<.92:
			capture("shockwave")
		if d.ult>0 and combat.swing>.18 and combat.swing<.31: capture("avatar")
	if app.page()=="level":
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
	await approach_boss()
	check(await duel(combat.boss),"主场景铁剑击败 Boss")
	for i in 6: await step()
	check(phase_seen.size()==3 and actions.has("shock") and d.boss_dead and d.level==3 and d.pending==0,"Boss 三阶段、跨两级触发两次加点")
	check(not d.locked and app.page()=="","胜利后恢复探索")
	check(await walk(d.layout.boss+exit_direction*5),"返回走廊")
	check(await walk(d.layout.boss+exit_direction*10),"退出战区")
	check(await walk(d.objects.portal.pos,.7),"抵达传送门")
	app.action("use")
	if app.page()=="nearby": app.action("object/portal")
	check(app.page()=="portal" and app.live,"主动使用显示确认")
	await capture("portal")
	await process_frame
	app.action("portal")
	check(app.page()=="result" and app.outcome=="portal" and not app.live and not run.can_continue(),"结算界面禁用续玩")
	await capture("won")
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
