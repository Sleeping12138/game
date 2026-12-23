extends "res://scripts/view.gd"
## A separate run with real terrain, player and camera. No combat, autosave or game UI.
const Run = preload("res://scripts/run/run.gd")
const Quality = preload("res://scripts/environment/quality.gd")
const MODES = ["原野", "风动", "脚印", "光影"]
const STOPS = [Vector2(1.5, 6.8), Vector2.ZERO, Vector2(-4.8, 8.5), Vector2(6.2, .8)]
@export var map_seed := 354
@export_enum("Low", "Medium", "High") var quality := 2
@export_range(0., 1., .05) var grass_density := 1.
var run
var debug := 0
var stop := 0
var frozen := false
var toolbar := HBoxContainer.new()
var options: Array[Button] = []
var debug_button: Button
var play_button: Button

func _ready():
	super()
	run = Run.new("user://environment_preview_" + str(Time.get_ticks_usec()))
	run.new_game(map_seed)
	run.settings.environment_quality = quality
	# There is no combat controller to unlock an arena in this preview.
	world.setup(run,camera,player)
	if world._landscape: player.bind_water(world._landscape.water)
	if world.water_renderer:
		player.shadow.layers=2
		if player.swim: player.swim.wake.layers=4
	player.auto_step_height = world.relief.get("auto_step_height",.38)
	player.floor_snap_length = player.auto_step_height+.025
	world._landscape.grass.density = grass_density
	world.set_environment_quality(quality)
	player.outfit(run.d.gear)
	terrain_zoom=false
	camera.size = 13.
	visit(0)
	_ui()
	_refresh()

func visit(index: int):
	stop = index
	pad.clear()
	var p: Vector2 = STOPS[stop]
	var target := Vector3(p.x, 0., p.y)
	target.y = world.ground(target) + .035
	player.position = target
	player.velocity = Vector3.ZERO
	player.roll_cooldown = 0.
	player.jumps = 0
	player.sprinting = false
	player.face = Vector3(.12, 0., -.99).normalized()
	run.d.pos = target
	world._refresh(target)
	world._animate(target)
	player.pose(0., false, -1., false)
	follow(0., true)

func _physics_process(dt):
	if frozen: return
	pad.advance(dt)
	run.d.elapsed += dt
	player.drive(dt, pad, 5., run.double_jump(), true)
	world.tick(dt, player)
	run.d.pos = player.position
	player.pose(dt, pad.move().length_squared() > .001, -1., false)
	pad.presses.clear()
	follow(dt)

func _input(event):
	if event is InputEventScreenTouch:
		if not event.pressed:
			pad.release(event.index)
		elif not frozen and not (toolbar.visible and toolbar.get_global_rect().has_point(event.position)):
			if not pad.active("move"): pad.touch(event.index, "move", event.position)
	elif event is InputEventScreenDrag:
		pad.drag(event.index, event.position)
	elif event is InputEventKey:
		if event.pressed and not event.echo:
			match event.keycode:
				KEY_1, KEY_2, KEY_3: choose(event.keycode - KEY_1)
				KEY_G: next_debug()
				KEY_R: next_stop()
				KEY_Z: zoom()
				KEY_SPACE: toggle_pause()
				KEY_H: toolbar.visible = not toolbar.visible
				KEY_ESCAPE: get_tree().quit()
		if not frozen: pad.keyboard(event)

func choose(tier: int):
	quality = tier
	world.set_environment_quality(tier)
	_refresh()

func next_debug():
	debug = (debug + 1) % MODES.size()
	world._landscape.grass.set_debug(debug)
	_refresh()

func next_stop():
	visit((stop + 1) % STOPS.size())

func zoom():
	camera.size = 8. if camera.size > 10. else 16.

func toggle_pause():
	pad.clear()
	frozen = not frozen
	_refresh()

func _refresh():
	debug_button.text = "G   " + MODES[debug]
	play_button.text = "空格   " + ("继续" if frozen else "暂停")
	for i in options.size():
		options[i].button_pressed = (quality == i)

func _button(title: String, callback: Callable, width: int) -> Button:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(width, 42)
	button.add_theme_font_override("font", ui_font)
	button.add_theme_font_size_override("font_size", 17)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var panel := StyleBoxFlat.new()
		panel.bg_color = Color("173448ec") if state == "normal" else Color("2a555b") if state == "hover" else Color("936232")
		panel.border_width_bottom = 2
		panel.border_color = Color("65918c") if state == "normal" else Color("f0b968")
		button.add_theme_stylebox_override(state, panel)
	button.pressed.connect(callback)
	toolbar.add_child(button)
	return button

func _ui():
	add_child(toolbar)
	toolbar.position = Vector2(18, 16)
	toolbar.add_theme_constant_override("separation", 3)
	var info := Label.new()
	info.text = "  原野环境   /   拖动移动    " if pad.mobile else "  原野环境   /   WASD 移动    "
	info.add_theme_font_override("font", ui_font)
	info.add_theme_font_size_override("font_size", 17)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("0d1b2deb")
	panel.content_margin_top = 10
	panel.content_margin_bottom = 10
	info.add_theme_stylebox_override("normal", panel)
	toolbar.add_child(info)
	for i in Quality.LABELS.size():
		var option := _button("%d   %s" % [i + 1, Quality.LABELS[i]], choose.bind(i), 64)
		option.toggle_mode = true
		options.append(option)
	debug_button = _button("", next_debug, 103)
	_button("R   位置", next_stop, 98)
	_button("Z   远近", zoom, 98)
	play_button = _button("", toggle_pause, 118)
