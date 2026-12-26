extends "res://scripts/combat/sweep_fx.gd"
## Three hooked talons share a mesh and material. Index 0 is the longest.
const BLOOD = Color("ff3029")
const ANGLE = deg_to_rad(110.)
static var blades: ArrayMesh
var cuts: MeshInstance3D

static func path(u: float, claw: int) -> Vector3:
	var angle := (u - .5) * ANGLE * (1. - .083 * absf(claw))
	var r := 1.61 + .275 * claw - .25 * pow(2. * u - 1., 2.)
	var height := .95 + .018 * claw + .93 * (.5 - u) + .13 * sin(PI * u)
	return Vector3(sin(angle) * r, height, cos(angle) * r)

static func make_blades() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(-1, 2):
		for i in 33:
			var u := i / 32.
			var axis := path(u - .01, j).direction_to(path(u + .01, j))
			for edge in 2:
				tool.set_normal(axis)
				tool.set_uv(Vector2(u, edge))
				tool.set_uv2(Vector2(j, 0.))
				tool.add_vertex(path(u, j))
			if i == 0: continue
			var base := (j + 1) * 66 + i * 2 - 2
			for index in [0, 1, 2, 2, 1, 3]: tool.add_index(base + index)
	return tool.commit()

func _ready():
	if not blades: blades = make_blades()
	var material := ShaderMaterial.new()
	material.shader = preload("rake.gdshader")
	material.set_shader_parameter("ash", preload("res://assets/warrior_fx/textures/turbulence.png"))
	material.set_shader_parameter("chip", preload("res://assets/warrior_fx/textures/fracture.png"))
	sparks.layers = get_parent().stroke_layers
	cuts = layer(blades, material, 5, sparks.layers)

func sample(f):
	var t: float = f.u
	if t < -.46 or t >= .42:
		reset()
		return
	begin(f.quality)
	if t < .008:
		var paw: Vector3 = f.anchor("hand.R", Vector3(-.2,.17,.53)) + Vector3(-.07,.08,.29)
		var head: Vector3 = f.anchor("head", Vector3(0.,.91,.53))
		var power := smoothstep(-.46,-.105,t) * (1. - smoothstep(-.06,.008,t))
		gather(paw, t, power, 1.16, BLOOD)
		light(paw, BLOOD, 1.23 * power, 2.7)
		for side in [-1, 1]:
			var eye := head + Vector3(.148 * side,.155,.38)
			sparks.draw_sprite(2, eye, 0., .64, .48, BLOOD, power)
			streak(eye, X, .96, .076, GOLD, power)
	cuts.visible = t > -.056 and t < .342
	if cuts.visible:
		cuts.material_override.set_shader_parameter("time", t)
		cuts.material_override.set_shader_parameter("low", not quality)
		var k := smoothstep(-.054,0.,t) * (1. - smoothstep(.055,.252,t))
		for j in range(-1, 2):
			var u := smoothstep(-.056,.041,t - j * .006)
			var at := path(u, j)
			var tangent := at - path(u - .05, j)
			sparks.draw_sprite(2, at, 0., .76, .78, BLOOD, k * .71)
			streak(at, tangent, .73, .08, GOLD, k)
			for i in 3 + 2 * quality:
				var along := (i + .4) / (3. + 2. * quality)
				if along > u: break
				sparks.draw_sprite(2, path(along,j), 0., .79, .74, BLOOD, k * .36)
	if f.hit and t >= -.00001:
		if not contact.is_finite(): contact = f.target + Y * .84
		impact(maxf(t,0.), 1., BLOOD, Vector3(.86,-.73,.22))
	else:
		contact = Vector3.INF
	finish()
