extends SceneTree
## godot --headless --fixed-fps 60 --path outputs/OpenCitadel -s tests/master_lesson_test.gd
## Real page, real input routing and isolated run. A preview must never drive combat.
const Main = preload("res://scenes/main.tscn")
const Book = preload("res://scripts/warrior_skills/book.gd")
var app
var folder := DirAccess.create_temp("master_lesson")
var checks := 0
var failures := 0

func _initialize():
	test.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label," page=",app.page()," move=",app.ui.master_id)

func settle(frames := 2):
	for i in frames: await process_frame

func point(cmd: String) -> Vector2:
	for row in app.ui.actions:
		if row[1]==cmd: return row[0].get_center()
	check(false,"missing "+cmd)
	return Vector2(-1,-1)

func press(pos: Vector2, down: bool, finger := 1):
	var event
	if app.pad.mobile:
		event = InputEventScreenTouch.new()
		event.index = finger
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = down
	root.push_input(event,true)

func tap(cmd: String):
	var p := point(cmd)
	press(p,true)
	press(p,false)
	await settle()

func key(code: Key):
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event,true)
	await settle()

func layout():
	var screen := Rect2(Vector2.ZERO,app.ui.size)
	var areas: Array[Rect2] = []
	for row in app.ui.actions:
		var r: Rect2 = row[0]
		check(screen.encloses(r) and minf(r.size.x,r.size.y)>=48, "bounds "+row[1])
		check(not areas.any(func(a): return r.intersects(a)), "overlap "+row[1])
		areas.append(r)

func exercise(touch: bool):
	app.pad.mobile = touch
	app.start(1436887809)
	var d: Dictionary = app.run.d
	d.gold = 500
	app.player.position = d.objects.master.pos + Vector3(-1.4,0,.72)
	app.find_nearby()
	await settle(5)
	if touch: await tap("use")
	else: await key(KEY_E)
	if app.page()=="nearby": await tap("object/master")
	var lesson=app.lesson
	check(app.page()=="master" and is_instance_valid(lesson.stage), "open")
	if not is_instance_valid(lesson.stage): return
	var old: Dictionary = d.duplicate(true)
	var pos: Vector3 = app.player.position
	var face: Vector3 = app.player.face
	var camera: Transform3D = app.camera.transform
	var actor: Node3D = app.world._props.master.get_node("WarriorMaster")
	var clip: float = actor.player.current_animation_position
	check(not actor.visible and not app.player.visible and not app.combat.visible, "field actors parked")
	check(lesson.student.model_key==app.player.model_key and lesson.student.collision_layer==0, "display gear")
	check(lesson.stage.get_camera_3d()==lesson.lens and app.viewport.get_camera_3d()==app.camera, "separate lenses")
	for i in range(1,Book.U):
		var id: String = Book.IDS[i]
		await tap("master_select/"+id)
		check(app.ui.master_id==id and lesson.move==i and lesson.effects.active==i, "animation "+id)
		var blade: Vector3 = lesson.motion.tip()
		for tick in 9: lesson.advance(app,.04)
		check(lesson.motion.tip().is_finite() and not blade.is_equal_approx(lesson.motion.tip()),"swing "+id)
		layout()
	await key(KEY_RIGHT)
	check(app.ui.master_id=="spin" and lesson.move==1, "clockwise wrap")
	await key(KEY_LEFT)
	check(app.ui.master_id=="triple" and lesson.move==15, "counterclockwise wrap")
	await tap("replay")
	check(lesson.t<.15 and lesson.move==15, "replay")
	for i in 80: lesson.advance(app,.05)
	check(lesson.move==0 and lesson.effects.active==0, "return to idle")
	await key(KEY_SPACE)
	check(lesson.move==15 and not app.pad.active("ult"),"space replays without casting")
	await tap("master_select/flurry")
	var button := point("master_learn/flurry")
	press(button,true)
	press(Vector2(68,188),false)
	check(d==old and app.player.position==pos and app.player.face==face, "free previews, cancel and frozen world")
	check(clip==actor.player.current_animation_position and app.camera.transform==camera,"field pose frozen")
	press(button,true)
	if touch:
		press(button,true,2)
		press(button,false,2)
		check(d.gold==500,"second finger ignored")
	press(button,false)
	await settle()
	check(d.gold==445 and d.skills.size()==1, "one lesson paid")
	press(button,true)
	press(button,false)
	check(app.page()=="master" and app.run.manual_count("flurry")==0,"no accidental second purchase")
	for i in 12: lesson.advance(app,.05)
	await tap("master_book/flurry/0")
	check(app.page()=="skills" and app.run.manual_count("flurry")==1 and d.gold==325,"one manual")
	check(not is_instance_valid(lesson.stage) and actor.visible and app.player.visible and app.combat.visible,"board releases stage")
	press(button,true)
	press(button,false)
	check(d.skills[0].level==1 and app.run.manual_count("flurry")==1,"shop click cannot upgrade")
	await tap("branch/1")
	await tap("upgrade/book/flurry/1/1")
	check(d.skills[0].level==2 and d.gold==325 and app.run.manual_count("flurry")==0,"intentional upgrade")
	await tap("back")
	check(app.page()=="master" and app.ui.master_id=="flurry" and lesson.move==3,"restore selection")
	var restored=app.Run.new(app.save_folder)
	check(restored.restore() and restored.d.gold==d.gold and restored.d.pos==pos and restored.d.skills==d.skills,"real position and purchases persisted")
	await tap("back")
	check(app.page()=="" and not is_instance_valid(lesson.stage) and not app.ui.master_veil.visible,"leave")
	check(app.texture.texture==app.viewport.get_texture() and app.viewport.get_camera_3d()==app.camera and actor.visible and app.player.visible and app.combat.visible,"field restored")

func test():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=folder.get_current_dir()
	root.add_child(app)
	await settle()
	await exercise(false)
	await exercise(true)
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.32,true,false,true).timeout
	app.free()
	print("Master lesson checks=",checks," failures=",failures)
	quit(int(failures>0))
