extends SubViewport
## Self-contained portrait. The HUD owns this viewport and calls present while open.
const Knight = preload("res://scripts/knight.gd")
const STEP := 1.0 / 30.0
var _camera := Camera3D.new()
var _knight: Knight
var _elapsed := STEP
var _gaze := Vector2.ZERO

func _ready() -> void:
	size = Vector2i(224, 232)
	transparent_bg = true
	msaa_3d = Viewport.MSAA_2X
	gui_disable_input = true
	render_target_update_mode = UPDATE_DISABLED
	world_3d = World3D.new()

	_knight = Knight.new()
	add_child(_knight)
	_knight.collision_layer = 0
	_knight.collision_mask = 0
	_knight.shadow.hide()
	_knight.lamp.hide()

	var camera := _camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.15
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("bfd7ff")
	camera.environment.ambient_light_energy = 0.58
	add_child(camera)
	camera.look_at_from_position(Vector3(-0.12, 1.62, 5), Vector3(-0.12, 0.88, 0))
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-36, -32, 0)
	key.light_color = Color("fff0db")
	key.light_energy = 1.0
	add_child(key)

func shadow_center() -> Vector2:
	return _camera.unproject_position(Vector3.ZERO)

func present(dt: float, gear: Dictionary, look: Vector2, disarmed := false) -> void:
	_elapsed += dt
	if _elapsed < STEP:
		return
	# Never call drive or pose here. Idle is manual and needs no gameplay ticks or rays.
	_knight.outfit(gear)
	_knight.weapon.visible = not disarmed
	var special := Knight.GoldWarrior.GearModels.MODELS.has(_knight.avatar.last_blade)
	var centered := special and not disarmed
	_camera.size = 2.72 if centered else 2.40 if gear.has("head") else 2.15
	var center := Vector3(-.47 if centered else -.12, 1.0 if gear.has("head") else .88, 0.)
	_camera.look_at_from_position(center+Vector3(0.,.74,5.),center)
	_gaze = _gaze.lerp(look, 1.0 - exp(-12.0 * _elapsed))
	_knight.body.rotation.y = PI + 0.22 + 0.10 * _gaze.x
	if centered:
		_knight.body.rotation.y = PI - .49 + .09 * _gaze.x
	_knight.avatar.animate(_elapsed, false, false, 0., -1., 0.)
	_knight.avatar._turn("Head", Vector3(0.20 * _gaze.y, 0.33 * _gaze.x - 0.07, 0))
	# In the front view the axe is edge-on. Turn the wrist to show the blade.
	if _knight.avatar.last_blade == "axe":
		_knight.avatar._turn("Hand.R", Vector3(0, -0.9, 0))
	_elapsed = 0.0
	render_target_update_mode = UPDATE_ONCE
