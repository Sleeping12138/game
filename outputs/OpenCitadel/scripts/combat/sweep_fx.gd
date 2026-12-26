extends Node3D
## +Z is the locked attack direction. Shader clocks and loose sparks are
## sampled from combat time, including pauses. No timers or gameplay RNG.
const Sparks = preload("res://assets/warrior_fx/controllers/EmberSparks.gd")
const Y = Vector3.UP
const X = Vector3.RIGHT
const GOLD = Color("ffc43d")
const HOT = Color("ff4a13")
var sparks := Sparks.new()
var lamp := OmniLight3D.new()
var quality := 2
var contact := Vector3.INF

func _init():
	hide()
	add_child(sparks)
	lamp.light_energy = 0.
	lamp.shadow_enabled = false
	add_child(lamp)

func reset():
	hide()
	sparks.used = 0
	sparks.multimesh.visible_instance_count = 0
	lamp.light_energy = 0.
	contact = Vector3.INF

func begin(q: int):
	show()
	quality = q
	var camera := get_viewport().get_camera_3d()
	sparks.camera_basis = global_basis.inverse() * camera.global_basis if camera else Basis.IDENTITY
	sparks.used = 0
	lamp.light_energy = 0.

func finish():
	sparks.multimesh.visible_instance_count = sparks.used

func light(at: Vector3, hue: Color, power: float, radius: float):
	if not quality: return
	lamp.position = at
	lamp.light_color = hue
	lamp.omni_range = radius
	lamp.light_energy = power

func streak(at: Vector3, velocity: Vector3, size: float, width: float, color: Color, power: float):
	sparks.draw_sprite(0, at, sparks.head(velocity), size, width, color, power)

func gather(at: Vector3, t: float, strength: float, radius: float, hue: Color):
	sparks.draw_sprite(2, at, 0., radius * 2., radius * 1.7, hue, strength * .84)
	sparks.star(at, radius * 1.27, strength, t * 1.3 + .16)
	for i in 3 + quality * 3:
		var u := fposmod(t * 2.9 + i * .618, 1.)
		var axis := X.rotated(Y, i * 2.4 + t * 2.6) + Y * sin(3.7 * i)
		var point := at + axis * (radius * .91 * u * u)
		streak(point, -axis, (.16 + .49 * u) * radius, .061, GOLD, sin(u * PI) * strength)

# Bias the flash towards the visible surface of the victim. Keep the hit
# position fixed while the victim moves away. Only a confirmed hit calls this.
func impact(t: float, strength: float, hue: Color, tangent: Vector3):
	if not contact.is_finite() or t < 0. or t >= .31: return
	var front: Vector3 = sparks.camera_basis.z
	var at := contact + front * .39
	var flash := 1. - smoothstep(.008, .127, t)
	if flash > 0.:
		sparks.star(at, strength * (1.47 + .66 * flash), flash, sparks.head(tangent))
		streak(at, tangent, strength * 2.36, .077, GOLD, flash)
		light(at, hue, strength * 2.04 * flash, 3.53)
	for i in 5 + 4 * quality:
		var p := t / (.14 + .034 * (i % 6))
		if p >= 1.: continue
		var d: Vector3 = (tangent + sparks.camera_basis.x * cos(i * 2.4) * 1.53
				+ sparks.camera_basis.y * sin(i * 2.4) * 1.84).normalized()
		var travel := (.79 + .23 * (i % 5)) * strength
		var tip := at + d * (travel * (.32 + 1.57 * p - .86 * p * p)) - Y * (.36 * p * p)
		streak(tip, d - Y * .57 * p, (.52 + .16 * (i % 4)) * strength * (1. - p),
				.073 * (1. - p * p), GOLD if i % 3 else hue, 1. - p * p)

func layer(geometry: Mesh, source: ShaderMaterial, priority: int, mask: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh = geometry
	node.layers = mask
	node.material_override = source.duplicate()
	node.material_override.render_priority = priority
	node.extra_cull_margin = .7
	add_child(node)
	return node
