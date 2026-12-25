extends RefCounted
## The stage shares only the landscape with the run. Neither the actor used by
## world interaction nor the player's body, camera or combat clock is driven here.
const Ring = preload("res://scripts/ui/warrior_master.gd")
const Book = preload("res://scripts/warrior_skills/book.gd")
const Teacher = preload("res://scripts/world/warrior_master.gd")
const Knight = preload("res://scripts/knight.gd")
const Motion = preload("res://scripts/warrior_skills/master_motion.gd")
const Effects = preload("res://scripts/warrior_skills/lesson_fx.gd")
const OFFSET := Vector3(1.96,0,.73)
const NO_POINTER := -2

var stage: SubViewport
var lens: Camera3D
var student: Knight
var motion: Motion
var effects: Effects
var _hidden: Array[Node3D] = []
var _screen := Vector2.ZERO
var _clock := 0.
var move := 0
var t := 0.
var performance_length := 0.
var focus_command := ""
var press_target := ""
var _finger := NO_POINTER
var notice := ""
var notice_time := 0.
var _guard := 0.
var _purchase := ""

# All stack changes (including the growth board shortcut) call clear_actions.
func sync(app):
	_cancel_press()
	if app.page() != "master":
		close(app)
		if not app.pages.has("master"): focus_command = ""
		return
	if is_instance_valid(stage): return
	var site: Dictionary = app.run.d.objects.get(app.current,{})
	if site.get("kind","") != "master": return
	var prop: Node3D = app.world._props.get(app.current)
	if not prop: return
	var actor: Node3D = prop.get_node("WarriorMaster")
	var base: Vector3 = site.pos
	var at := base + OFFSET
	at.y = app.world.ground(at)+.01
	stage = SubViewport.new()
	stage.name = "MasterLesson"
	stage.gui_disable_input = true
	stage.world_3d = app.viewport.find_world_3d()
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	app.add_child(stage)
	for live_actor in [actor,app.player,app.combat]:
		if live_actor.visible:
			_hidden.append(live_actor)
			live_actor.hide()
	lens = Camera3D.new()
	lens.cull_mask = app.camera.cull_mask
	# Keep foreground crystals out of the cave demonstration. The two actors
	# stand 10.5 m from the lens and the closest strike remains beyond 8 m.
	if app.world.is_azure(): lens.near = 5.55
	lens.environment = app.camera.environment.duplicate()
	lens.environment.fog_depth_begin = 11.8
	lens.environment.fog_depth_end = 34.5
	lens.environment.fog_density = .89
	stage.add_child(lens)
	lens.make_current()
	student = Knight.new()
	student.position = at
	student.face = -OFFSET.normalized()
	stage.add_child(student)
	student.collision_layer = 0
	student.collision_mask = 0
	student.outfit(app.run.d.gear)
	student.shadow.layers = app.player.shadow.layers
	student.pose(.016,false,-1.,false)
	var teacher := Teacher.new(app.run.d.layout.get("biome",""))
	teacher.position = actor.global_position
	teacher.rotation.y = atan2(OFFSET.x,OFFSET.z)
	stage.add_child(teacher)
	motion = Motion.new()
	motion.setup(teacher)
	effects = Effects.new()
	stage.add_child(effects)
	effects.setup(teacher)
	app.texture.texture = stage.get_texture()
	_clock = 0.
	_compose(app)
	present(app.ui.master_id)

func _compose(app):
	_screen = app.get_viewport().get_visible_rect().size
	# Size the pupil and teacher in logical pixels, independent of the
	# resolution of the field renderer or the aspect ratio of the device.
	var height := clampi(app.get_window().size.y,360,720)
	if OS.has_feature("mobile"): height = mini(height,app.budget.height()*2)
	stage.size = Vector2i(roundi(height*_screen.x/_screen.y),height)
	stage.msaa_3d = app.viewport.msaa_3d
	var span := 8.10/720.
	var aim: Vector3 = (app.run.d.objects[app.current].pos+student.position)*.5+Vector3.UP*.88
	var goal := Ring.pivot(_screen)+Vector2(-1,3)
	var back := Vector3(.58,0,-.83).normalized()
	var angle := deg_to_rad(17.)
	var dist := 10.5
	lens.fov = rad_to_deg(2.*atan(span*_screen.y*.5/dist))
	lens.look_at_from_position(aim+(back*cos(angle)+Vector3.UP*sin(angle))*dist,aim)
	lens.position += (lens.basis.y*(goal.y-_screen.y*.5)+lens.basis.x*(_screen.x*.5-goal.x))*span

func close(app):
	if not is_instance_valid(stage): return
	for actor in _hidden:
		if is_instance_valid(actor): actor.show()
	_hidden.clear()
	app.texture.texture = app.viewport.get_texture()
	stage.free()
	stage = null
	motion = null
	move = 0
	notice = ""
	notice_time = 0.
	# The field may have last drawn with the two original actors hidden.
	if app.live: app.draw_once()

func present(id: String):
	if not is_instance_valid(stage): return
	var i := Book.IDS.find(id)
	if i < 1 or i >= Book.U: return
	effects.reset()
	move = i
	performance_length = motion.duration(move)
	t = 0.
	motion.sample(move,0.)
	notice = ""

func advance(app, dt: float):
	_guard = maxf(_guard-dt,0.)
	if not is_instance_valid(stage): return
	if app.get_viewport().get_visible_rect().size != _screen: _compose(app)
	notice_time = maxf(notice_time-dt,0.)
	dt = minf(dt,.05)
	_clock += dt
	student.avatar.animate(dt,false,false,0.,-1.,0.)
	student.avatar._aim_weapon(-.23,-.27,1.)
	if move != 0:
		t += dt
		if t >= performance_length:
			effects.reset()
			move = 0
		else:
			motion.sample(move,t)
			effects.sample(move,t,motion.tip(),motion.grip(),dt)
	if move == 0: motion.sample(0,_clock)
	app.ui.queue_redraw()

# A new button may replace the one just pressed at exactly the same spot.
# Protect that one transition without delaying selection or another lesson.
func paid(id: String):
	_guard = .46
	_purchase = id
	focus_command = ""

func blocks_upgrade(cmd: String) -> bool:
	# A deliberate branch or skill selection ends the double-click sequence.
	if cmd.begins_with("branch/") or cmd.begins_with("skill_select/"):
		_guard = 0.
	return _guard>0. and cmd.begins_with("upgrade/") and cmd.get_slice("/",2)==_purchase

func _cancel_press():
	_finger = NO_POINTER
	press_target = ""

func input(app, e: InputEvent):
	if e is InputEventKey:
		if e.pressed and not e.echo: _key(app,e.keycode)
		return
	if e is InputEventMouseMotion:
		if not app.pad.mobile: app.ui.queue_redraw()
		return
	if e is InputEventScreenDrag:
		if _finger==e.index and app.ui.pick(e.position)!=press_target: press_target=""
		return
	var touch := e is InputEventScreenTouch
	if not touch and not (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT): return
	if e.device==InputEvent.DEVICE_ID_EMULATION: return
	var finger: int = e.index if touch else -1
	if e.pressed:
		if _finger!=NO_POINTER: return
		_finger = finger
		focus_command = ""
		press_target = app.ui.pick(e.position)
		if _guard>0. and press_target.begins_with("master_book/"+_purchase+"/"):
			press_target = ""
	elif _finger==finger:
		var cmd := press_target
		_cancel_press()
		if not e.canceled and cmd!="" and cmd==app.ui.pick(e.position): _dispatch(app,cmd)

func _dispatch(app,cmd: String):
	if cmd=="replay":
		present(app.ui.master_id)
		return
	if cmd.begins_with("master_book/") or cmd.begins_with("master_learn/"):
		if cmd!=Ring.quote(app.ui): return
	app.action(cmd)

func _key(app,key: Key):
	if key==KEY_ESCAPE or key==app.pad.keys.pause:
		app.back()
		return
	if key==app.pad.keys.skills:
		app.action("skills")
		return
	var selected: String = "master_select/"+app.ui.master_id
	match key:
		KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN:
			var step := -1 if key in [KEY_LEFT,KEY_UP] else 1
			var i := wrapi(Book.IDS.find(app.ui.master_id)+step,1,Book.U)
			focus_command = "master_select/"+Book.IDS[i]
			_dispatch(app,focus_command)
		KEY_SPACE, KEY_R:
			present(app.ui.master_id)
		KEY_TAB:
			var choices := [selected,"replay"]
			var offer := Ring.quote(app.ui)
			if offer!="": choices.append(offer)
			choices.append_array(["skills","back"])
			focus_command = choices[(choices.find(focus_command)+1)%choices.size()]
		KEY_ENTER, KEY_KP_ENTER:
			if focus_command=="" or focus_command==selected: present(app.ui.master_id)
			elif app.ui.actions.any(func(a): return a[1]==focus_command): _dispatch(app,focus_command)
