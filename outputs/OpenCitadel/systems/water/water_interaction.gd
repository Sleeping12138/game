extends Node3D
## Read-only visual contacts. The first tracked body is the local simulation focus.
## No dependency on the knight, movement state, physics layers or health.
const Config = preload("res://systems/water/water_config.gd")
const LIMIT := 8
const LIFETIME := 1.32
class Contact:
	var body: Node3D
	var last := Vector3.INF
	var wet := false
	var travel := 0.
	var elapsed := 0.
	var from_above := false
	var velocity_y := 0.

var contacts: Array[Contact] = []
var _spray: Array[CPUParticles3D] = []
var _drop := BoxMesh.new()
var _taper := Curve.new()
var _mist: CPUParticles3D
var _falls := PackedVector3Array()
var _extents := PackedVector3Array()
var _mist_index := -1
var _waves := PackedVector4Array()
var _levels := PackedFloat32Array()
var _next := 0
var _surface: ShaderMaterial
var _config: Config
var _tier := 0
var _time := 0.
var _count := 0
var events := 0
var landings := 0
var splashes := 0

# Merge adjacent impact cells at equal height. A stationary sheet should
# keep its spray across the entire lip while the observer moves along it.
func _group_falls(falls: PackedVector3Array):
	var pool := {}
	for p in falls: pool[p] = true
	for p in falls:
		if not pool.has(p): continue
		pool.erase(p)
		var axis := Vector3.RIGHT if pool.has(p+Vector3.RIGHT) or pool.has(p-Vector3.RIGHT) else Vector3.BACK
		var a := p
		var b := p
		while pool.erase(a-axis): a -= axis
		while pool.erase(b+axis): b += axis
		_falls.append((a+b)*.5)
		_extents.append(Vector3(.42,.045,.42)+(b-a)*.5)

func setup(surface: ShaderMaterial, config: Config, falls: PackedVector3Array):
	_group_falls(falls)
	_surface = surface
	_config = config
	_waves.resize(LIMIT)
	_levels.resize(LIMIT)
	_drop.size = Vector3(.071,.104,.071)
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = _config.foam_color
	_drop.material = paint
	_taper.add_point(Vector2(0.,.85))
	_taper.add_point(Vector2(.3,1.))
	_taper.add_point(Vector2(1.,0.))

func set_quality(tier: int):
	_tier = tier
	reset()
	for shot in _spray: shot.free()
	_spray.clear()
	if _mist:
		_mist.free()
		_mist = null
		_mist_index = -1
	if tier == 0 or _config.splash_count == 0: return
	# Fixed, small one-shot pool. The Compatibility renderer needs no compute,
	# collisions, sub-emitters or particle texture for these pixel-sized droplets.
	for n in (5 if tier == 2 else 3):
		var shot := CPUParticles3D.new()
		shot.emitting = false
		shot.one_shot = true
		shot.local_coords = false
		shot.explosiveness = .92
		shot.lifetime = .52
		shot.amount = _config.splash_count if tier == 2 else maxi(1,_config.splash_count >> 1)
		shot.mesh = _drop
		shot.layers = 4
		shot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shot.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
		shot.emission_sphere_radius = .21
		shot.direction = Vector3.UP
		shot.spread = 58.
		shot.gravity = Vector3.DOWN * 10.
		shot.scale_amount_curve = _taper
		shot.scale_amount_min = .65
		shot.scale_amount_max = 1.45
		add_child(shot)
		_spray.append(shot)
	# One extra emitter for the nearest plunge pool, sharing the same draw
	# mesh as the foot spray. This also warms its GL variant before first entry.
	if not _falls.is_empty():
		_mist = _spray[0].duplicate() as CPUParticles3D
		_mist.one_shot = false
		_mist.explosiveness = 0.
		_mist.lifetime = .62
		_mist.initial_velocity_min = 1.3
		_mist.initial_velocity_max = 3.2
		_mist.scale_amount_max = 1.1
		_mist.amount *= 2
		_mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_mist.visible = false
		add_child(_mist)

# On maps without a waterfall at spawn the first burst would otherwise
# compile the Compatibility particle variant during the first landing.
func warm_spray(camera: Camera3D):
	if _spray.is_empty() or DisplayServer.get_name()=="headless": return
	var shot := _spray.back() as CPUParticles3D
	shot.global_position = camera.global_position-camera.global_basis.z*(camera.far-1.)
	shot.scale_amount_min = .0001
	shot.scale_amount_max = .0001
	shot.visible = true
	shot.restart()

func mist(focus: Vector2, camera: Camera3D):
	if not _mist: return
	var best := 18.*18.
	var nearest := -1
	if camera:
		for i in _falls.size():
			var p := _falls[i]
			var dist := focus.distance_squared_to(Vector2(p.x,p.z))
			if dist < best and camera.is_position_in_frustum(p):
				best = dist
				nearest = i
	if nearest == _mist_index: return
	_mist_index = nearest
	_mist.visible = nearest >= 0
	_mist.emitting = nearest >= 0
	if nearest >= 0:
		_mist.emission_box_extents = _extents[nearest]
		_mist.global_position = _falls[nearest]+Vector3.UP*.09
		_mist.restart()

func reset():
	_next = 0
	_count = 0
	_waves.fill(Vector4(0.,0.,-100.,0.))
	_surface.set_shader_parameter("ring_limit",0)
	for c in contacts:
		c.last = Vector3.INF
		c.wet = false
		c.from_above = false
	for shot in _spray:
		shot.emitting = false
		shot.visible = false

func track(body: Node3D):
	for c in contacts:
		if c.body == body: return
	var c := Contact.new()
	c.body = body
	contacts.append(c)

func untrack(body: Node3D):
	for i in range(contacts.size()-1,-1,-1):
		if contacts[i].body == body: contacts.remove_at(i)

func _burst(at: Vector3, landed: bool):
	for shot in _spray:
		if shot.visible and shot.emitting: continue
		shot.scale_amount_max = 1.45
		shot.scale_amount_min = .65
		shot.global_position = at + Vector3.UP*.11
		shot.initial_velocity_min = 1.75 if landed else 1.18
		shot.initial_velocity_max = 3.65 if landed else 2.42
		shot.visible = true
		shot.restart()
		splashes += 1
		return

func active_count() -> int:
	var count := 0
	for i in _count:
		if _time-_waves[i].z < LIFETIME: count += 1
	return count

func _push(at: Vector3, power: float, landed: bool, impulse: Callable):
	var strength := power * _config.ripple_strength
	if strength <= 0.: return
	var limit := 8 if _tier == 2 else (5 if _tier == 1 else 3)
	_waves[_next] = Vector4(at.x,at.z,_time,strength)
	_levels[_next] = at.y
	_next = (_next+1)%limit
	_count = mini(_count+1,limit)
	_surface.set_shader_parameter("rings",_waves)
	_surface.set_shader_parameter("ring_y",_levels)
	_surface.set_shader_parameter("ring_limit",_count)
	events += 1
	if landed: landings += 1
	if _tier > 0:
		impulse.call(Vector2(at.x,at.z),.54 if landed else .37,minf(strength,1.))
		if power >= .69: _burst(at,landed)

func advance(dt: float, seconds: float, level_at: Callable, impulse: Callable):
	_time = seconds
	if _count and active_count() == 0:
		_count = 0
		_next = 0
		_surface.set_shader_parameter("ring_limit",0)
	for i in range(contacts.size()-1,-1,-1):
		var c := contacts[i]
		if not is_instance_valid(c.body):
			contacts.remove_at(i)
			continue
		if not c.body.is_visible_in_tree():
			c.last = Vector3.INF
			c.wet = false
			continue
		var at := c.body.global_position
		var water_y: float = level_at.call(Vector2(at.x,at.z))
		var wet := at.y < water_y and at.y > water_y-1.65
		if not c.last.is_finite() or at.distance_squared_to(c.last)>4.:
			c.last = at
			c.wet = wet
			c.travel = 0.
			c.elapsed = 0.
			c.velocity_y = 0.
			c.from_above = false
			continue
		var motion := at - c.last
		var dy := motion.y/maxf(.001,dt)
		c.elapsed += dt
		if wet:
			c.travel += Vector2(motion.x,motion.z).length()
			var entering := not c.wet
			var interval := .145 if _tier == 2 else .215
			if entering or (c.travel > .39 and c.elapsed >= interval):
				var landing := entering and (c.from_above or minf(c.velocity_y,dy)<-4.)
				var running := c.travel > 6.*c.elapsed
				var power := 1.25 if landing else (.76 if running else (.64 if entering else .48))
				_push(Vector3(at.x,water_y,at.z),power,landing,impulse)
				c.elapsed = 0.
				c.travel = 0.
			c.from_above = false
		else:
			c.travel = 0.
			c.elapsed = 0.
			if is_finite(water_y) and at.y > water_y+.42: c.from_above = true
			elif not is_finite(water_y): c.from_above = false
		c.velocity_y = dy
		c.last = at
		c.wet = wet
