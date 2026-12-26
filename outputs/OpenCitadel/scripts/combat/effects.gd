extends Node3D
## One vertex-colour mesh per physics tick for hero ribbons and sparks.
## Visual particles never consume a combat roll. No autonomous tweens while a panel is open.
class Spark:
	var time:float
	var v:Vector3
	var pos:Vector3
	var tint:Color

const Numbers = preload("res://scripts/combat/damage_numbers.gd")

# 仅限制空闲容量。不限制同时显示的数量，也不改变表现层随机数消耗顺序。
const MAX_IDLE_SPARKS = 192
const MAX_IDLE_LABELS = 24
var _idle_sparks:Array[Spark] = []
var _idle_labels:Array[Numbers.Hit] = []
var _mesh := ImmediateMesh.new()
static var _mat: StandardMaterial3D
var _drawing := false
var _particles:Array[Spark] = []
var _labels:Array[Numbers.Hit] = []
var _rng := RandomNumberGenerator.new()
const FIRE = Color("ff5130")
const HEAT = Color("ffac56")
const STEEL = Color("9afff8")
const SPELL = Color("c473ff")
const GOLD = Color("ffdc6d")

func _ready() -> void:
	_rng.seed = 708
	if not _mat:
		_mat=StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.render_priority = 1
	var canvas = MeshInstance3D.new()
	canvas.mesh = _mesh
	canvas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(canvas)

func begin() -> void:
	_mesh.clear_surfaces()
	_drawing = false

func end(dt:float) -> void:
	for i in range(_particles.size()-1,-1,-1):
		var p := _particles[i]
		p.time -= dt
		if p.time <= 0:
			_particles.remove_at(i)
			if _idle_sparks.size() < MAX_IDLE_SPARKS:
				_idle_sparks.append(p)
			continue
		p.v.y -= 8.6*dt
		p.pos += p.v*dt
		var w = Vector3(1,0,1)*minf(.07,p.time)
		var h = Vector3.UP*minf(.13,p.time)
		quad(p.pos-w-h,p.pos-w+h,p.pos+w+h,p.pos+w-h,p.tint)
	for i in range(_labels.size()-1,-1,-1):
		var label := _labels[i]
		label.time -= dt
		if label.time <= 0:
			_labels.remove_at(i)
			if _idle_labels.size() < MAX_IDLE_LABELS:
				_idle_labels.append(label)
			continue
		if label.precise:
			var age := label.duration - label.time
			label.position.y += dt * (.82 + 2.72 * (1. - smoothstep(0., .15, age)))
		else:
			label.position.y += dt * (.72 + label.time * 1.72)
	if _drawing:
		_mesh.surface_end()

func burst(at:Vector3, tint:Color, count:int=9) -> void:
	for i in count:
		var p:Spark = Spark.new() if _idle_sparks.is_empty() else _idle_sparks.pop_back()
		p.v = Vector3(_rng.randf_range(-3,3),_rng.randf_range(.4,3.4),_rng.randf_range(-3,3))
		p.time = _rng.randf_range(.22,.54)
		p.pos = at
		p.tint = tint
		_particles.append(p)

func damage(at:Vector3, amount:float, tint:Color, critical:bool=false, precise:=false, group_id:="") -> void:
	if not group_id.is_empty():
		for previous in _labels:
			if previous.group_id == group_id and previous.time > .32:
				previous.set_amount(previous.total + amount)
				return
		_number(at, amount, tint, Numbers.Kind.BONUS, precise, group_id)
	elif critical:
		_number(at, amount, Numbers.GOLD, Numbers.Kind.CRITICAL, precise)
	else:
		_number(at, amount, Numbers.PAPER if tint == Color.WHITE else tint, Numbers.Kind.NORMAL, precise)

func received(at: Vector3, amount: float, tint := Numbers.HURT) -> void:
	_number(at, amount, tint, Numbers.Kind.RECEIVED, false)

func _number(at: Vector3, amount: float, ink: Color, kind: Numbers.Kind, precise: bool, group_id := "") -> void:
	var label: Numbers.Hit = Numbers.Hit.new() if _idle_labels.is_empty() else _idle_labels.pop_back()
	label.duration = (.42 if precise else .62) + (.14 if kind == Numbers.Kind.CRITICAL else 0.)
	label.time = label.duration
	label.group_id = group_id
	label.kind = kind
	label.precise = precise
	label.tint = ink
	label.size = Numbers.SIZES[kind]
	label.set_amount(amount)
	if not precise:
		at += Vector3(1, 0, 1) * _rng.randf_range(-.28, .28)
	label.place(at, get_viewport().get_camera_3d(), _labels)
	_labels.append(label)

func _color(tint:Color) -> void:
	if not _drawing:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,_mat)
		_drawing = true
	_mesh.surface_set_color(tint)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color) -> void:
	_color(tint)
	_mesh.surface_add_vertex(a)
	_mesh.surface_add_vertex(b)
	_mesh.surface_add_vertex(c)
	_mesh.surface_add_vertex(c)
	_mesh.surface_add_vertex(d)
	_mesh.surface_add_vertex(a)

func beam(a:Vector3,b:Vector3,width:float,tint:Color) -> void:
	var side = (b-a).cross(Vector3.UP).normalized()*width
	quad(a-side,a+side,b+side,b-side,tint)

func arc(at:Vector3, radius:float, width:float, tint:Color, direction:Vector3=Vector3.BACK, angle:float=PI) -> void:
	if radius <= .001:
		return
	_color(tint)
	var inner := maxf(.0,radius-width)
	var count := maxi(6,ceili(angle*9))
	var ray := direction.rotated(Vector3.UP,-angle)
	var a := at+ray*inner
	var b := at+ray*radius
	for i in count:
		ray = direction.rotated(Vector3.UP,lerpf(-angle,angle,float(i+1)/count))
		var c := at+ray*radius
		_mesh.surface_add_vertex(a)
		_mesh.surface_add_vertex(b)
		_mesh.surface_add_vertex(c)
		# 实心圆扇的第二个三角形两点重合，省去零面积图元。
		if inner > 0.:
			var d := at+ray*inner
			_mesh.surface_add_vertex(c)
			_mesh.surface_add_vertex(d)
			_mesh.surface_add_vertex(a)
			a = d
		b = c

func bolt(at:Vector3, face:Vector3, style:String) -> void:
	if style=="wave":
		arc(at-face*.44,1.12,.3,STEEL,face,1.23)
		arc(at-face*.78,.92,.17,Color(STEEL,.49),face,1.23)
