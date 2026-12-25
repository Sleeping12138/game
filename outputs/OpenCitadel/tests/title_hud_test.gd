extends SceneTree
## Run --fixed-fps 60 -s tests/title_hud_test.gd with optional -- --touch.
## TITLE_SHOTS points to an existing folder for rendered evidence.
const Main = preload("res://scenes/main.tscn")
const Title = preload("res://scripts/ui/title.gd")
var app
var checks:=0
var failures:=0
var temp:=DirAccess.create_temp("dusk_menu")
var graphics:=DisplayServer.get_name()!="headless"

func _initialize():
	verify.call_deferred()

func _process(dt:float)->bool:
	if graphics and not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,dt)
	return false

func check(ok:bool, label:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(label+" on "+app.page())

func settle(count:=4):
	for i in count: await process_frame

func capture(name:String):
	var path:=OS.get_environment("TITLE_SHOTS")
	if path.is_empty() or not graphics: return
	await RenderingServer.frame_post_draw
	var suffix:="touch" if app.pad.mobile else "desktop"
	check(root.get_texture().get_image().save_png(path.path_join(name+"-"+suffix+".png"))==OK,"capture "+name)

func box(cmd:String)->Rect2:
	for pair in app.ui.actions:
		if pair[1]==cmd: return pair[0]
	return Rect2()

func layout(commands:Array):
	var safe:=Rect2(Vector2.ZERO,app.ui.size).grow_individual(-app.ui.margin,0,-app.ui.margin,0)
	check(app.ui.actions.size()==commands.size(),"no hidden commands")
	for cmd in commands:
		var rect:=box(cmd)
		check(safe.encloses(rect) and rect.size.x>=48 and rect.size.y>=48,cmd+" size and margins")
		check(app.ui.pick(rect.get_center())==cmd,cmd+" hit")
		for other in app.ui.actions:
			if other[1]!=cmd: check(not rect.intersects(other[0]),cmd+" and "+other[1]+" separated")

func press(point:Vector2):
	for down in [true,false]:
		var event
		if app.pad.mobile:
			event=InputEventScreenTouch.new()
			event.index=1
		else:
			event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		event.position=point
		root.push_input(event,true)
	await settle()

func click(cmd:String, expected:String):
	var target:=box(cmd)
	check(target.has_area(),"present "+cmd)
	if target.has_area(): await press(target.get_center())
	check(app.page()==expected,cmd+" leads to "+expected)

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
	await settle()

func field_check():
	var hud=app.ui
	var old:=Rect2(hud.size.x-hud.margin-268,73 if app.pad.mobile else 20,91,100)
	for action in hud.actions: check(not old.intersects(action[0]),"former portrait is empty "+action[1])
	await press(old.get_center())
	check(app.page()=="" and app.pad.fingers.is_empty(),"no phantom button")
	await click("stats","stats")
	await click("back","")
	await click("skills","skills")
	await click("back","")
	await click("map","map")
	await click("back","")
	if not app.pad.mobile:
		await key(KEY_C)
		check(app.page()=="stats","attribute shortcut")
		await key(KEY_C)
		check(app.page()=="","attribute shortcut return")

func launch(folder:String):
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir().path_join(folder)
	root.add_child(app)
	await settle()

func verify():
	if graphics: DisplayServer.window_set_input_event_callback(Callable())
	await launch("forest")
	check(ProjectSettings.get_setting("application/boot_splash/image")==Title.FOREST.resource_path,"same title and boot artwork")
	for viewport in [Vector2(1280,720),Vector2(1560,720),Vector2(1280,960),Vector2(1920,720)]:
		var rect:=Title.forest_rect(viewport)
		for uv in [Vector2(.5,.52),Vector2(.87,.218)]:
			var point:Vector2=rect.position+rect.size*uv
			check(point.x>viewport.x*.199+185 and Rect2(Vector2.ZERO,viewport).has_point(point),"visible landmark "+str(uv))
	check(app.page()=="menu" and not app.resumable,"clean start")
	layout(["choose","history","help","settings","quit"])
	await capture("title-new")
	await press(box("choose").get_center()+Vector2(0,79))
	check(app.page()=="menu" and not app.live,"empty slot inactive")
	for cmd in ["history","help","settings"]:
		await click(cmd,cmd)
		await click("back","menu")
	await click("choose","choose")
	layout(["new","back","turn"])
	await click("turn","choose")
	await click("back","menu")
	await click("choose","choose")
	seed(221)
	await click("new","")
	check(app.live and app.run.d.floor==1,"forest loaded")
	var id:String=app.run.d.run_id
	if graphics: await settle(156)
	await capture("forest-hud")
	await field_check()
	if app.pad.mobile: await click("pause","pause")
	else: await key(KEY_ESCAPE)
	await click("home","menu")
	check(app.resumable,"save available")
	layout(["continue","choose","history","help","settings","quit"])
	await capture("title-continue")
	await click("choose","choose")
	await click("new","overwrite")
	await click("back","choose")
	await click("back","menu")
	await click("continue","pause")
	check(app.run.d.run_id==id,"cancel overwrite preserves run")
	await click("back","")
	check(app.live and app.run.d.floor==1,"resume play")
	await stop()
	await launch("cavern")
	app.start_azure(354)
	await settle()
	check(app.live and app.run.d.floor==2,"cavern loaded")
	if graphics: await settle(156)
	await capture("cavern-hud")
	await field_check()
	await stop()
	print("Title + HUD checks=",checks," failures=",failures)
	quit(int(failures>0))

func stop():
	app.set_physics_process(false)
	app.sound.stop_all()
	if graphics:
		var deadline:=Time.get_ticks_msec()+320
		while Time.get_ticks_msec()<deadline: await process_frame
	app.free()
