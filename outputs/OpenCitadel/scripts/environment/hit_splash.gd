extends MultiMeshInstance3D
## One world-space ring and two fans of spray. The hero advances the clock
## explicitly so pausing and hit stop freeze the effect along with the pose.
const SEGMENTS := 16
const PAIRS := 5
const ACROSS := Vector3(.707107,0.,.707107)
const CAMERA := Vector3(.557,.616,-.557)
const WHITE := Color("e2fff3")
const FOAM := Color("a4efea")
const FADE := Color("53a1b0")

var _rays := PackedVector3Array()
var _elapsed := 0.
var _duration := 0.
var _power := 0.
var _used := 0

func _init() -> void:
	name = "HitSplash"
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
	multimesh.instance_count = SEGMENTS+2*PAIRS
	multimesh.custom_aabb = AABB(Vector3(-1.5,-.1,-1.5),Vector3(3.,.8,3.))
	for i in SEGMENTS:
		_rays.append(ACROSS.rotated(Vector3.UP,TAU*i/SEGMENTS))
	reset()

func reset() -> void:
	visible = false
	multimesh.visible_instance_count = 0

func burst(world_pos: Vector3, strength: float) -> void:
	if not world_pos.is_finite() or not is_finite(strength) or strength <= 0.:
		reset()
		return
	global_position = world_pos + Vector3.UP*.045
	_power = clampf((strength-.6)/.7,0.,1.)
	_duration = .46+.14*_power
	_elapsed = 0.
	visible = true
	_render_splash()

func advance(dt: float) -> void:
	if not visible or dt <= 0.: return
	_elapsed += dt
	if _elapsed >= _duration:
		reset()
		return
	_render_splash()

func _tile(at: Vector3, axis: Vector3, normal: Vector3, length: float, width: float, color: Color) -> void:
	var basis3 := Basis(axis*length,normal,axis.cross(normal)*width)
	multimesh.set_instance_transform(_used,Transform3D(basis3,at))
	multimesh.set_instance_color(_used,color)
	_used += 1

func _render_splash() -> void:
	_used = 0
	var f := _elapsed/_duration
	var radius := .38+(.52+.41*_power)*f*(2.-f)
	var width := (.072+.028*_power)*(1.-f)
	var tint := WHITE.lerp(FADE,f)
	for i in SEGMENTS:
		var ray := _rays[i]
		var span := radius*(.36 if i%3 else .24)*(1.-f*f)
		_tile(ray*radius,ray.cross(Vector3.UP),Vector3.UP,span,width,tint)
	# Launch to either side of the silhouette. The narrowest fan still
	# leaves the head readable at the default isometric camera angle.
	var pairs := 3+roundi((PAIRS-3)*_power)
	var t := _elapsed+.024
	for i in 2*pairs:
		var pair := i>>1
		var side := i%2
		var angle := pair-(pairs>>1)+side*(SEGMENTS>>1)
		var ray := _rays[angle] # Negative indices wrap to the other side of ray zero.
		var lift := (1.45+.27*((pair*3+side)%PAIRS))*(.82+.26*_power)
		var y := t*(lift-4.9*t)
		if y <= 0.: continue
		var distance := .41+t*(1.45-.17*pair)*(.8+.42*_power)
		var size := (.064+.031*_power)*(.8+.17*(i%3))
		_tile(ray*distance+Vector3.UP*y,ACROSS,CAMERA,size,size*1.22,WHITE if i%3 else FOAM)
	multimesh.visible_instance_count = _used
