extends "res://forest_skills/ink.gd"
## One world-space surface. The takeoff vortex stays behind while the gold
## slipstream follows the moving body. Sample the jump clock directly so
## time stops, restores and camera changes do not depend on particle history.
const LIFE := .70
const MINT := Color("cefff1")
const AQUA := Color("52eac5")
const SUN := Color("ffe38a")
const LEAVES := [Color("e4ff7c"), Color("7dff98"), Color("bcff87")]

func _init() -> void:
	name = "FlipBurst"
	top_level = true
	visible = false

func clear() -> void:
	if vertices: erase()
	visible = false

func sample(age: float, origin: Vector3, feet: Vector3, face: Vector3, size: float) -> void:
	if age < 0. or age >= LIFE or not is_finite(age) or size <= 0.:
		clear()
		return
	global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), origin)
	begin_frame()
	if age < .37:
		var t := age / .37
		var fade := 1. - smoothstep(.28, 1., t)
		var radius := .31 + .94 * (1. - pow(1. - t, 3.))
		var angle := .38 + 5.7 * (1. - pow(1. - t, 2.))
		var base := UP * (.08 + t * .10)
		_ribbon(base, Z, X, radius, angle, 3.55, .203, MINT, AQUA, fade)
		_ribbon(base + UP * (.045 + .15 * t), Z, X, radius * .82, angle + PI, 3.24, .13, MINT, AQUA, fade * .8)
	if age > .045 and age < .46:
		var f := Vector3(face.x, 0., face.z).normalized()
		if f.is_zero_approx(): f = Vector3.FORWARD
		var t := (age - .045) / .415
		var strength := smoothstep(0., .23, t) * (1. - smoothstep(.65, 1., t))
		var center := (feet - origin) / size + UP * .92
		var sweep := TAU * smoothstep(0., 1., t)
		# Head-on, separate the two tips over the shoulders instead of
		# viewing a flat arc edge-on through the centre of the face.
		var front := 1. - smoothstep(0., .65, absf(f.dot(_right)))
		var side := f.cross(UP) * front
		_ribbon(center + side * .62, UP, (f + side * .29).normalized(),
			.96, sweep, 2.2, .101 + .13 * front, SUN, Color("eaa756"), .91 * strength)
		_ribbon(center - side * .62, UP, (f - side * .29).normalized(),
			1.04, sweep - .34, 1.14, .052 + .07 * front, SUN, Color("ffbf69"), .55 * strength)
	for i in 6:
		_leaf(i, age)
	finish_frame()
	visible = vertices > 0

# Tapered crescent. The bright edge and a translucent inner skirt share
# points to avoid holes and stay thin enough to see the tucked silhouette.
func _ribbon(center: Vector3, a: Vector3, b: Vector3, radius: float, head: float, sweep: float,
		width: float, color: Color, shade: Color, fade: float) -> void:
	var segments := ceili(sweep * 6.5)
	var prev := center + (a * cos(head) + b * sin(head)) * radius
	var edge := prev
	var inside := prev
	for i in range(1, segments + 1):
		var k := float(i) / segments
		var angle := head - sweep * k
		var radial := a * cos(angle) + b * sin(angle)
		var outer := center + radial * (radius - .10 * k)
		var w := width * sin(PI * k) * (1.53 - 1.08 * k)
		var rim := outer - radial * w * .56
		var inner := outer - radial * w * 1.48
		var opacity := fade * (1. - .8 * k * k)
		quad(prev, edge, rim, outer, alpha(color, opacity))
		quad(edge, inside, inner, rim, alpha(shade, opacity * .36))
		prev = outer
		edge = rim
		inside = inner

func _leaf(i: int, age: float) -> void:
	var t := age - .013 * (i % 3)
	if t <= 0.: return
	var phase := i * TAU / 6. + .27 * sin(4. * i)
	# Tangential kick and radial drift decay with drag. Unequal initial
	# lift produces staggered crests, followed by a fluttering descent.
	var travel := 1. - exp(-4.2 * t)
	var angle := phase + travel * (1.64 + .34 * sin(i))
	var radial := dir(angle)
	var speed := 1.72 + .27 * ((i * 5) % 6)
	var y := .09 + t * (speed - 4.7 * t) + .055 * sin(18. * t + i)
	var p := radial * (.27 + (1.04 + .29 * cos(i * 4.)) * travel) + UP * y
	var fade := 1. - smoothstep(.39 + .027 * (i % 4), LIFE, age)
	var length_m := (.326 + .057 * cos(i * 5.)) * smoothstep(0., .066, t) * (.4 + .6 * fade)
	var roll := phase + (4. + .36 * i) * t
	var axis := _right * cos(roll) + _up * sin(roll)
	var side := axis.cross(_view)
	var curl := sin(phase + t * 15.)
	var breadth := side * length_m * (.22 + .055 * curl)
	var bend := side * length_m * .11 * curl
	var base := p - axis * length_m * .51
	var tip := p + axis * length_m * .49 + bend
	var vein := p + _view * length_m * .06
	var col: Color = LEAVES[i % 3]
	quad(base, p + breadth, tip, vein, alpha(col, fade))
	quad(base, vein, tip, p - breadth, alpha(col.darkened(.265), fade))
