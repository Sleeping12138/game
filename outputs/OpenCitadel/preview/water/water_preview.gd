extends "res://scripts/view.gd"
## Only this scene listens to F1–F5. No Run, saves or global graphics changes.
const Basin = preload("res://preview/water/forest_basin.gd")
const WaterPanel = preload("res://preview/water/water_panel.gd")
const Manager = preload("res://systems/water/water_manager.gd")
const Config = preload("res://systems/water/water_config.gd")
@export var config: Config = preload("res://systems/water/presets/dark_forest_water.tres")
@export_range(1,2147483646,1) var world_seed := 354
@export_group("预览静水位（米）")
## 各自相对于同一世界原点。保留河床、岸顶和原来的碰撞形状。
@export_range(-.05,.05,.005) var lake_level := 0.
@export_range(1.,1.10,.005) var pond_level := 1.05
@export_range(2.75,2.85,.005) var river_lip := 2.8
var manager := Manager.new()
var basin := Basin.new()
var tiles: Array[Dictionary]
var hud := WaterPanel.new()
var seconds := 0.
var view_index := 0
var _ready_for_input := false
var _next_stats := 0.
var _demo := false

func _ready():
	super()
	get_tree().auto_accept_quit = true
	get_tree().quit_on_go_back = true
	basin.lake_level = lake_level
	basin.pond_level = pond_level
	basin.river_lip = river_lip
	basin.build(world,world_seed,pad.mobile)
	tiles = basin.tiles
	basin.old_water.visible = false
	# Leave the knight's optional swim binding detached ONLY in the preview.
	# His normal capsule, drive(), step tests and pose() still run in physics.
	player.shadow.layers = 2
	player.floor_snap_length = player.auto_step_height+.025
	place(Basin.START)
	shot(0)
	_forest_light(BASIN_DISTANCE,not pad.mobile)
	arena.add_child(manager)
	manager.setup(tiles,camera,config,basin.rocks)
	if pad.mobile and manager.quality > config.mobile_quality: manager.quality = config.mobile_quality
	manager.track(player)
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mobile = pad.mobile
	_refresh_stats()
	_ready_for_input = true

func place(xz: Vector2):
	pad.clear()
	_demo = false
	player.position = Vector3(xz.x,basin.surface(xz)+.002,xz.y)
	player.velocity = Vector3.ZERO
	player.face = Vector3(.74,0.,-.67).normalized()
	player.jumps = 0
	if view_index == 0: follow(0.,true)

func shot(index: int):
	view_index = clampi(index,0,5)
	reset_camera()
	camera.size = 16.8
	follow(0.,true)
	if view_index > 0:
		# Centre, orthographic height, azimuth relative to the game, pitch.
		var shots := [
			[Vector3(0.,.4,1.4),17.,0.,38.],
			[Vector3(-4.2,.25,.1),5.8,10.,43.],
			[Vector3(-2.6,.45,-1.1),8.2,12.,28.],
			[Vector3(1.,.12,-3.5),6.2,-31.,32.],
			[Vector3(2.,1.95,6.),9.,28.,34.],
		]
		var frame: Array = shots[view_index-1]
		orbit_camera(Vector2(frame[2]/.25,0.))
		var angle := deg_to_rad(frame[3])
		var back: Vector3 = pad.view_axes.z*cos(angle)+Vector3.UP*sin(angle)
		aim = frame[0]
		camera.size = frame[1]
		camera.position = aim + back*BASIN_DISTANCE
		camera.look_at(aim)
	_next_stats = 0.

# A test can hold a direction over several ticks, including a single jump.
func auto_drive(direction: Vector3, sprint: bool, jump := false):
	_demo = true
	pad.stick = pad.view_xy(direction).limit_length(1.)
	pad.run_key = "move" if sprint else ""
	if sprint: pad.fingers[-99] = "move"
	else: pad.fingers.erase(-99)
	if jump: pad.presses.jump = true

func toggle(index: int):
	match index:
		1:
			manager.visible = not manager.visible
			basin.old_water.visible = not manager.visible
		2:
			manager.quality = (manager.quality+2)%3
			basin.paint.water.set_quality(manager.quality)
		3:
			if manager.visible: manager.reflections = not manager.reflections
		4:
			if manager.visible: manager.foam = not manager.foam
		5:
			if manager.visible: manager.interactions = not manager.interactions
	_refresh_stats()

func _refresh_stats():
	hud.update_stats(manager,view_index)
	_next_stats = seconds+.33

func _notification(what):
	if not _ready_for_input: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		if not _demo: pad.clear()

func _touch(event):
	if not event.pressed:
		pad.release(event.index)
		return
	var picked := hud.pick(event.position)
	if picked > 0:
		toggle(picked)
	elif event.position.x<hud.size.x*.5:
		if not pad.active("move"): pad.touch(event.index,"move",event.position)
	else:
		pad.touch(event.index,"jump",event.position)

func _input(event):
	if not _ready_for_input: return
	if event is InputEventKey:
		if event.echo: return
		if event.pressed:
			match event.keycode:
				KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5:
					toggle(event.keycode-KEY_F1+1)
					return
				KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:
					shot(event.keycode-KEY_0)
					return
				KEY_R:
					place(Basin.START)
					shot(0)
					return
				KEY_H: hud.visible = not hud.visible
				KEY_ESCAPE: get_tree().quit()
				KEY_SPACE:
					pad.presses.jump = true
					return
		pad.keyboard(event)
	elif event is InputEventScreenTouch: _touch(event)
	elif event is InputEventScreenDrag: pad.drag(event.index,event.position)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				var picked := hud.pick(event.position)
				if picked > 0: toggle(picked)
			MOUSE_BUTTON_MIDDLE: shot(0)
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				var steps: float = event.factor if event.button_index==MOUSE_BUTTON_WHEEL_UP else -event.factor
				if view_index == 0: set_zoom(_zoom*pow(.88,steps))
				else: camera.size = clampf(camera.size*pow(.88,steps),4.,22.)
	elif event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_RIGHT:
		if view_index != 0: shot(0)
		orbit_camera(event.relative)

func _physics_process(dt):
	pad.advance(dt)
	player.drive(dt,pad,5.,true,false)
	pad.presses.clear()
	if player.position.y < -4.5: place(Basin.START)
	player.pose(dt,pad.move().length_squared()>.01,-1.,false)
	if view_index == 0: follow(dt)

func _process(dt):
	seconds += dt
	basin.tick(seconds,player.position)
	if seconds >= _next_stats: _refresh_stats()
