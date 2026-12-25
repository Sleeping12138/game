extends SceneTree
## Exercise the real controls, manual shop and saves in a private run.
## BOARD_SHOTS can point at an existing folder for in-engine PNGs.
const Main = preload("res://scripts/main.gd")
var app
var checks := 0
var failures := 0

func _initialize():
	verify.call_deferred()

func _process(dt: float) -> bool:
	if DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		push_error("%s page=%s" % [label,app.page()])

func settle():
	for i in 3: await process_frame

func shot(label: String):
	if DisplayServer.get_name()=="headless" or not OS.has_environment("BOARD_SHOTS"): return
	app.lasting = 0.
	app.ui.queue_redraw()
	await settle()
	await RenderingServer.frame_post_draw
	var target := OS.get_environment("BOARD_SHOTS").path_join(label+".png")
	check(root.get_texture().get_image().save_png(target)==OK,label)

func bounds(cmd: String) -> Rect2:
	for b in app.ui.actions:
		if b[1]==cmd: return b[0]
	return Rect2()

func tap(cmd: String):
	var rect := bounds(cmd)
	check(rect.has_area() and app.ui.pick(rect.get_center())==cmd and Rect2(Vector2.ZERO,app.ui.size).encloses(rect),cmd)
	if not rect.has_area(): return
	for value in [true,false]:
		var event
		if app.pad.mobile:
			event = InputEventScreenTouch.new()
			event.index = 1
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.position = rect.get_center()
		event.pressed = value
		root.push_input(event,true)
	await settle()

func key(code):
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)
	await settle()

func layout():
	var boxes := []
	for action in app.ui.actions:
		var r: Rect2 = action[0]
		check(Rect2(Vector2.ZERO, app.ui.size).encloses(r),action[1]+" visible")
		if app.pad.mobile: check(minf(r.size.x,r.size.y)>=48.,action[1]+" touch target")
		for other in boxes: check(not r.intersects(other),action[1]+" unique bounds")
		boxes.append(r)

func exercise(touch: bool):
	app.pad.mobile = touch
	app.start(354)
	await settle()
	var d: Dictionary = app.run.d
	app.player.position = d.objects.master.pos + Vector3(1.15,0,0)
	app.find_nearby()
	app.ui.queue_redraw()
	await settle()
	if touch: await tap("skills")
	else: await key(KEY_G)
	check(app.page()=="skills" and not bounds("upgrade/points/spin/1/1").has_area(),"empty board")
	await shot("empty")
	await tap("skill_master")
	check(app.page()=="master","local master")
	if app.page()!="master": return
	app.run.earn(1000)
	for id in ["spin","flurry","gravity","blink"]:
		await tap("master_select/"+id)
		await tap("master_learn/"+id)
	check(d.skills.size()==4,"four learned")
	if d.skills.size()!=4: return
	app.run.give_xp(350)
	check(d.level==8 and d.skill_points==2 and d.pending==7,"level through two grants")
	while d.pending>0: app.run.choose("atk")
	check(app.run.upgrade_skill("flurry",0,"points",1),"advance a second skill")
	d.gold = 286 + app.run.manual_price("spin")
	await tap("master_select/spin")
	await shot("master")
	await tap("master_book/spin/0")
	check(app.page()=="skills" and d.gold==286 and app.manual_count("spin")==1 and d.skills[0].level==1,"buy does not auto-select a branch")
	var before: Dictionary = d.duplicate(true)
	await tap("branch/2")
	await tap("skill_select/gravity")
	await tap("skill_select/spin")
	await tap("branch/1")
	check(d==before,"all previews free and simulation paused")
	layout()
	await shot("board-touch" if touch else "board")
	await tap("passives")
	await tap("back")
	await tap("stats")
	await tap("skills")
	await tap("map")
	await tap("back")
	await tap("bag")
	await tap("back")
	check(app.page()=="skills" and d==before,"tabs keep selection and pause")
	var method := "book" if touch else "points"
	var cmd := "upgrade/%s/spin/1/1"%method
	await tap(cmd)
	check(d.skills[0].level==2 and d.skills[0].branch==1,"advanced selection locked")
	check(d.skill_points==int(touch) and d.gold==(286 if touch else 226) and app.manual_count("spin")==int(not touch),"exclusive first debit")
	var advanced: Dictionary = d.duplicate(true)
	app.action(cmd)
	app.action("branch/2")
	app.action("upgrade/book/spin/2/2")
	check(d==advanced and app.ui.skill_branch==1,"ignore stale payment and reroute")
	await settle()
	await shot("advanced")
	await tap("upgrade/%s/spin/1/2"%("points" if touch else "book"))
	check(d.skills[0].level==3 and d.gold==(186 if touch else 226) and d.skill_points==0 and app.manual_count("spin")==0,"mastered through alternate payment")
	check(not bounds("upgrade/book/spin/1/3").has_area() and not bounds("upgrade/points/spin/1/3").has_area(),"no more purchases")
	await shot("mastery")
	var saved = Main.Run.new(app.save_folder)
	check(saved.restore() and saved.d.skills==d.skills and saved.d.gold==d.gold and saved.d.bag==d.bag and saved.d.skill_points==0,"committed to private save")
	await tap("skill_select/gravity")
	check(not bounds("upgrade/points/gravity/0/1").has_area() and not bounds("upgrade/book/gravity/0/1").has_area(),"unavailable actions excluded")
	await tap("back")
	check(app.page()=="","close board")
	# Even with a full inventory, use a ground manual without a silent upgrade.
	while d.bag.size()<app.run.Def.BAG_SIZE: d.bag.append(app.run.potion("hp"))
	var drop: String = app.run.drop(app.run.book("gravity"),app.player.position)
	app.find_nearby()
	app.interact(drop)
	await settle()
	await tap("study")
	check(not d.objects[drop].used and app.manual_count("gravity")==1,"ground preview")
	await tap("branch/2")
	await tap("upgrade/book/gravity/2/1")
	check(d.objects[drop].used and d.skills[2].branch==2 and d.bag.size()==app.run.Def.BAG_SIZE,"ground manual paid once")
	await tap("back")
	app.player.position += Vector3(7,0,0)
	app.find_nearby()
	await settle()
	await tap("skills")
	await tap("skill_master")
	check(app.page()=="map","remote link offers directions only")
	var gold: int = d.gold
	app.action("master_book/blink/0")
	check(d.gold==gold,"no remote purchase")
	await tap("back")
	await tap("back")

func verify():
	app = Main.new()
	app.save_folder = "user://tests/skill_board_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	app.test_mode = true
	root.add_child(app)
	await settle()
	await exercise(false)
	await exercise(true)
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.32,true,false,true).timeout
	app.free()
	print("Skill board checks=",checks," failures=",failures)
	quit(int(failures>0))
