extends "../sweep_fx.gd"
## One phoenix per arena. The extra .3 s of falling feathers belongs to
## this display, never to the move's active window or its saved hit ledger.
const WING = preload("hit_shapes.gd").WING
const EDGE = preload("res://assets/warrior_fx/materials/ember_slash.tres")
const HALO = preload("res://assets/warrior_fx/materials/ember_halo.tres")
const Quality = preload("res://scripts/environment/quality.gd")
const SPAN = deg_to_rad(WING.y)
const IVORY = Color("ffface")
const LIFE = .54
static var sail: ArrayMesh
var primary: MeshInstance3D
var halo: MeshInstance3D
var echo: MeshInstance3D
var feathers := preload("res://forest_skills/ink.gd").new()
var age := LIFE
var rig: Skeleton3D

# Match the native scale and UVs of the warrior's V2 blade material,
# including its noise displacement, but use the actual wing sector.
static func arc_mesh() -> ArrayMesh:
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 65:
		var u := i / 64.
		var radial := Vector3.BACK.rotated(Y, (u - .5) * SPAN)
		var arch := sin(PI * u)
		for side in 2:
			var r := 6.54 - .36 * (1. - arch) - (1. - side) * (.08 + 1.35 * arch)
			strip.set_uv(Vector2(u, side))
			strip.set_color(Color(Color.WHITE, smoothstep(0.,.105,1. - u)))
			strip.add_vertex(radial * r + Y * (.83 - 1.27 * u + .22 * sin(u * TAU)))
	return strip.commit()

func _ready():
	if not sail: sail = arc_mesh()
	add_child(feathers)
	primary = layer(sail, EDGE, 4, 1)
	halo = layer(sail, HALO, 5, 1)
	echo = layer(sail, EDGE, 2, 1)
	var scale0 := WING.x / 6.61
	primary.scale = Vector3.ONE * scale0
	primary.position.y = .76
	halo.transform = primary.transform
	echo.scale = Vector3.ONE * (scale0 * .81)
	echo.position.y = 1.09
	echo.rotation.z = .15
	for part in [primary, echo]:
		var mat: ShaderMaterial = part.material_override
		mat.set_shader_parameter("width", 1.23 if part == primary else .63)
		mat.set_shader_parameter("gain", 1. if part == primary else .82)
		mat.set_shader_parameter("seed", .67 if part == primary else .16)
	halo.material_override.set_shader_parameter("heat", .74)
	halo.material_override.set_shader_parameter("width", .94)

func reset():
	super.reset()
	age = LIFE
	feathers.erase()

func _place(origin: Vector3, face: Vector3):
	global_transform = Transform3D(Basis(Y,atan2(face.x,face.z)), origin)

func prepare(e: Dictionary, a: Dictionary, actor, settings: Dictionary):
	var t: float = a.age - a.wind
	if t < -.52: return
	_place(e.pos, a.dir)
	if not is_instance_valid(rig) and actor:
		rig = actor.model.find_child("Skeleton3D", true, false)
	begin(Quality.read(settings))
	var power := smoothstep(-.52,-.103,t)
	for side in [-1,1]:
		var hand := Vector3(1.79 * side, 2.93, 0.)
		if is_instance_valid(rig):
			var bone := rig.find_bone("hand.L" if side > 0 else "hand.R")
			if bone >= 0: hand = to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
		var tip := hand + Vector3(.41 * side, .12, .19)
		gather(tip, t, power, 1.52, HOT)
		streak(tip, Vector3(side,.17,.14), 2.21 * power, .102, GOLD, power)
	light(Y * 2.37, HOT, power * 1.68, 4.3)
	_blades(t)
	finish()

func release(origin: Vector3, face: Vector3, point: Vector3, settings: Dictionary):
	_place(origin, face)
	contact = to_local(point) + Y * .87 if point.is_finite() else Vector3.INF
	age = 0.
	quality = Quality.read(settings)
	_draw_sweep()

func step(dt: float):
	if not visible: return
	if age >= LIFE:
		# Charging is sampled afresh by resolve. An interruption clears it.
		hide()
		return
	age += dt
	if age >= LIFE: reset()
	else: _draw_sweep()

func _blades(t: float):
	var u := ((1.81 * t if t < 0. else t) + .043) / .418
	primary.visible = u > 0. and u < 1.
	halo.visible = primary.visible and quality > 0
	echo.visible = u > .079 and u < 1.04
	if primary.visible:
		primary.material_override.set_shader_parameter("clock",t)
		primary.material_override.set_shader_parameter("progress",u)
		primary.material_override.set_shader_parameter("low",quality == 0)
	if halo.visible:
		halo.material_override.set_shader_parameter("clock",t)
		halo.material_override.set_shader_parameter("life",u)
	if echo.visible:
		echo.material_override.set_shader_parameter("clock",t)
		echo.material_override.set_shader_parameter("progress",(u - .079) * 1.04)
		echo.material_override.set_shader_parameter("low",quality == 0)

func _draw_sweep():
	begin(quality)
	_blades(age)
	feathers.quality = quality
	feathers.begin_frame()
	var intensity := 1. - smoothstep(.06,.31,age)
	var front := 1. - pow(1. - minf(1., (age + .043) * 3.4 / .418), 3.)
	var ray := Vector3.BACK.rotated(Y, (front - .5) * SPAN)
	var tip := ray * (WING.x - .18) + Y * (1.13 - .6 * front)
	sparks.draw_sprite(2, tip, 0., 2.35, 1.68, HOT, intensity)
	streak(tip, Y.cross(ray), 1.86, .105, GOLD, intensity)
	light(tip, HOT, intensity * 1.96, 4.8)
	for i in 9 + 5 * quality:
		var u := .078 + .88 * fmod(i * .618, 1.)
		var start := .126 * (1. - pow(1. - u, .333)) - .038
		var p := (age - start) / (.32 + .044 * (i % 5))
		if p < 0. or p >= 1.: continue
		var dir := Vector3.BACK.rotated(Y, (u - .5) * SPAN)
		var tangent := Y.cross(dir)
		var velocity := tangent * (1.17 + .76 * sin(13. * i)) + dir * (.27 + .52 * cos(i))
		var at := dir * (3.42 - .16 * (i % 4)) + Y * (1.15 - .48 * u)
		at += velocity * p + Y * p * (3.04 + 1.32 * cos(7. * i) - 3.68 * p)
		var axis := (velocity + Y * (.71 + .94 * cos(i * 2.4 + p * 4.))).normalized()
		var fade := smoothstep(.0,.065,p) * (1. - smoothstep(.29,1.,p))
		var w := (.61 + .21 * (i % 4)) * fade
		if i % 2 == 0:
			_feather(at, axis, w, fade)
			sparks.draw_sprite(2, at, 0., 1.04, .86, HOT, .64 * fade)
		else:
			streak(at + Y * .19, axis, w, .081 * fade, GOLD, fade)
		streak(at + dir * .48, tangent, .36 * fade, .071, HOT, fade)
	feathers.finish_frame()
	impact(age, 1.22, HOT, Vector3(.58,.73,.19))
	finish()

# Bent, split vanes with an incandescent quill.
func _feather(at: Vector3, axis: Vector3, size: float, fade: float):
	var side: Vector3 = axis.cross(sparks.camera_basis.z).normalized() * size
	var base := at - axis * size * .57
	var point := at + axis * size * .43 + side * .176
	var quill := at - side * .037
	var shaft := axis * size
	feathers.quad(base + shaft * .12, at + side * .105, point, quill, Color(GOLD,fade))
	feathers.quad(quill, point, at - side * .114, base + shaft * .34, Color(HOT,fade))
	feathers.tri(base + shaft * .18, at - side * .16, quill, Color(HOT,fade))
	feathers.tri(base + shaft * .11, at - side * .144 - shaft * .11, quill, Color(GOLD,fade))
	feathers.taper(base, quill, .009, .048 * fade, Color(IVORY,fade))
	feathers.taper(quill, point, .048 * fade, .004, Color(IVORY,fade))
