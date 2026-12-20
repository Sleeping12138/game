extends MultiMeshInstance3D
## The knight drives this one opaque batch from the same clock as the stroke.
## World-space marks stay where the hands entered, even when the swimmer turns.
const TRAIL_COUNT := 5
const TRAIL_LIFE := .46
const HIT_LIFE := .38
const RIPPLE_COUNT := 6
const DROPS := 3
const WHITE := Color("e2fff3")
const FOAM := Color("a4efea")
const FADE := Color("53a1b0")

class Mark:
	var origin: Vector3
	var forward: Vector3
	var power: float
	var age := INF

	func place(at: Vector3, heading: Vector3, strength: float) -> void:
		origin = at
		forward = heading
		power = strength
		age = 0.

var _trail: Array[Mark] = []
var _hit := Mark.new()
var _next := 0
var _previous := Vector3.INF
var _travel := 0.
var _half := -1
var _side := 1.
var _used := 0

func _init() -> void:
	name = "SwimWake"
	visible = false
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var foam := StandardMaterial3D.new()
	foam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	foam.vertex_color_use_as_albedo = true
	foam.vertex_color_is_srgb = true
	var tile := PlaneMesh.new()
	tile.size = Vector2.ONE
	tile.material = foam
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = tile
	multimesh.instance_count = TRAIL_COUNT*2 + RIPPLE_COUNT + DROPS
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-2.4,-.1,-2.4), Vector3(4.8,.65,4.8))
	for i in TRAIL_COUNT:
		_trail.append(Mark.new())

func _clear() -> void:
	visible = false
	multimesh.visible_instance_count = 0
	_hit.age = INF
	for mark in _trail:
		mark.age = INF
	_previous = Vector3.INF
	_half = -1
	_travel = 0.

func update_wake(dt: float, water_y: float, direction: Vector3, strength: float, stroke_phase: float) -> void:
	if not is_finite(water_y):
		if _previous.is_finite(): _clear()
		return
	if dt <= 0.: return
	var at: Vector3 = get_parent().global_position
	at.y = water_y
	if _previous.is_finite() and (absf(_previous.y-water_y) > .24 or _previous.distance_squared_to(at) > 1.):
		_clear() # Teleport or a step between pools.
	var first := not _previous.is_finite()
	var delta := at - _previous if not first else Vector3.ZERO
	delta.y = 0.
	_previous = at
	direction.y = 0.
	var phase := fposmod(stroke_phase, 1.)
	var half := int(phase * 2.)
	var moving := strength > .02 and direction.length_squared() > .001 and (first or delta.length_squared() > .0000001)
	_hit.age += dt
	for mark in _trail:
		mark.age += dt
	if moving:
		var forward := direction.normalized()
		_travel += delta.length()
		if _half < 0 or _travel >= .23:
			_trail[_next].place(at-forward*.32, forward, strength)
			_next = (_next+1) % TRAIL_COUNT
			_travel = 0.
		# The right hand enters at phase 0, the left hand half a cycle later.
		if half != _half and phase-half*.5 < .12:
			_side = 1. if half == 0 else -1.
			_hit.place(at+forward*.45+forward.cross(Vector3.UP)*(.48*_side), forward, strength)
	_half = half if moving else -1
	if not moving and not visible: return
	global_position = at + Vector3.UP*.035
	_used = 0
	for mark in _trail:
		if mark.age < TRAIL_LIFE:
			_tail(mark, at)
	if _hit.age < HIT_LIFE:
		_splash(at)
	multimesh.visible_instance_count = _used
	visible = _used > 0

func _dash(point: Vector3, along: Vector3, length: float, width: float, tint: Color, normal := Vector3.UP) -> void:
	var axes := Basis(along*length, normal, along.cross(normal)*width)
	multimesh.set_instance_transform(_used, Transform3D(axes, point))
	multimesh.set_instance_color(_used, tint)
	_used += 1

func _tail(mark: Mark, at: Vector3) -> void:
	var p := mark.origin-at
	p.y = 0.
	if p.length_squared() > 1.8*1.8: return
	var fade := mark.age / TRAIL_LIFE
	var scale := mark.power * (1.-fade)
	var across := mark.forward.cross(Vector3.UP)
	for sign_value in [-1., 1.]:
		var outward: Vector3 = across * sign_value
		var axis := (mark.forward - outward*.43).normalized()
		_dash(p+outward*(.39+fade*.23), axis, .06+.18*scale, .028+.052*scale, FOAM.lerp(FADE,fade))

func _splash(at: Vector3) -> void:
	var p := _hit.origin-at
	p.y = .004
	if p.length_squared() > 1.8*1.8: return
	var t := _hit.age
	var fade := t / HIT_LIFE
	var power := _hit.power
	var outward := _hit.forward.cross(Vector3.UP)*_side
	# Broken half-ring on the outside of the arm. Leave the torso unobscured.
	var radius := .09 + .31*fade
	for i in RIPPLE_COUNT:
		var radial := outward.rotated(Vector3.UP,(i-2.5)*.59)
		_dash(p+radial*radius, radial.cross(Vector3.UP), radius*.47, .026+.056*power*(1.-fade), WHITE.lerp(FADE,fade))
	# Ballistic spray. Orient the three tiny quads towards the game camera.
	for i in DROPS:
		var v := (1.18+.32*i)*(.76+.24*power)
		var height := t*(v-4.9*t)
		if height <= 0.: continue
		var point := p+outward*(.04+t*(1.33-.43*i))+_hit.forward*(i-1)*(.07+.49*t)
		point.y += height
		_dash(point, Vector3(.707,0,.707), .055+.02*i, .07+.04*power, WHITE, Vector3(.557,.616,-.557))
