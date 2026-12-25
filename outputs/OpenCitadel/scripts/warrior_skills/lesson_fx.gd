extends "res://scripts/warrior_skills/illuminate.gd"
## A demonstration owns its own three render batches. No combat clocks, hits or costs.
## The blade ribbon uses the hand and tip as actually posed by the master's rig.
const B = preload("res://scripts/warrior_skills/book.gd")
const Motion = preload("master_motion.gd")
# Reindex the chained variants on the demonstration's continuous timeline.
const CHAIN = {
	10: [B.TIME[10][0], B.DURATION[10] + B.TIME[10][0], 2. * B.DURATION[10] + B.TIME[10][0]],
	15: [B.TIME[15][0], B.TRIPLE[0] + B.TIME[15][1], B.TRIPLE[0] + B.TRIPLE[1] + B.TIME[15][2]],
}
var master: Node3D
var origin: Vector3
var forward: Vector3
var side: Vector3
var track: Array = []
var active: int = 0
var last_time := -1.

func setup(npc: Node3D):
	# Illuminate draws world-space positions. A parent transform (e.g. the
	# lesson stage) must not be applied to them again by the renderer.
	top_level = true
	global_transform = Transform3D.IDENTITY
	master = npc
	origin = npc.global_position
	forward = npc.global_basis.z.slide(Y).normalized()
	side = forward.cross(Y)
	reset()

func reset():
	active = 0
	last_time = -1.
	track.clear()
	for layer in layers:
		layer.clear_surfaces()

func sample(index: int, t: float, tip: Vector3, grip: Vector3, delta: float):
	var camera := get_viewport().get_camera_3d()
	if index != active or t < last_time or not camera:
		reset()
	if index < 1 or index >= B.U or not camera:
		return
	active = index
	last_time = t
	start(camera, false)
	amber = Color(B.COLORS[index])
	hot = amber.lerp(WHITE, .64)
	ember = amber.darkened(.32)
	dark = ember.darkened(.53)
	var time := (t - Motion.LEAD) / Motion.STRETCH
	var beats: Array = CHAIN.get(index, B.TIME[index])
	var end := Motion.span(index)
	var power := smoothstep(-.11, .05, time) * (1. - smoothstep(end - .15, end + .05, time))
	if index != 12:
		_ribbon(t, tip, grip, power, delta)
	match index:
		1: _whirl(time, power)
		2: _blood(time, tip)
		5: _impact(origin, time - beats[0], 1.48)
		6: _rift(time - beats[0])
		7:
			_gust(time - .045, .46, 1.)
			_gust(time - .60, .44, -1.)
		8: _impact(origin + forward * .64, time - .88, 1.4)
		9:
			var k := smoothstep(-.02, .08, time) * (1. - smoothstep(.17, .34, time))
			_gust(time, .31, 1.)
			_shard(origin + Y * .83 - forward * .33, tip, .065, k)
			star(tip, .39, amber, k)
		12: _gust(time + .015, .39, 1.)
		14: _impact(origin + forward * .96, time - beats[0], 1.14, true)
	if index in [3, 4, 7, 10, 11, 13, 15]:
		for n in beats.size():
			var age: float = time - beats[n]
			if age >= -.07 and age < .43:
				_cut(index, n, age)
	finish()

func _ribbon(t: float, tip: Vector3, grip: Vector3, power: float, delta: float):
	if delta > .12:
		track.clear()
	var life := .103 if active in [3, 11] else .176
	if track.is_empty() or t > track.back().stamp:
		track.append({"stamp": t, "end": tip, "start": grip.lerp(tip, .24)})
	while track.size() > 1 and track[0].stamp < t - life:
		track.pop_front()
	if power < .005: return
	batch(0)
	haze(grip.lerp(tip, .18), tip, .08, .065, amber, power * .28)
	batch(2)
	stroke(grip.lerp(tip, .32), tip, .012, .006, Color(hot, .7 * power))
	orb(tip, .094, amber, power * .59)
	# Keep fast spins smooth even at 30 Hz. Interpolate only the trail, never the sword itself.
	for i in range(1, track.size()):
		var a = track[i - 1]
		var b = track[i]
		var before = track[maxi(0, i - 2)]
		var after = track[mini(i + 1, track.size() - 1)]
		var distance: float = a.end.distance_to(b.end)
		var speed: float = distance / maxf(.001, b.stamp - a.stamp)
		var prev: Vector3 = a.end
		var inner: Vector3 = prev.lerp(a.start, .85 * (1. - (t - a.stamp) / life))
		var steps := clampi(ceili(distance / .089), 1, 9)
		for j in range(1, steps + 1):
			var f := float(j) / steps
			var outer: Vector3 = a.end.cubic_interpolate(b.end, before.end, after.end, f)
			var hilt: Vector3 = a.start.cubic_interpolate(b.start, before.start, after.start, f)
			var u := 1. - (t - lerpf(a.stamp, b.stamp, f)) / life
			var edge := outer.lerp(hilt, u * .85)
			var k := power * u * smoothstep(.35, 5., speed)
			batch(1)
			q(inner, edge, outer, prev, Color(ember, .0), Color(amber, .02 * k), Color(amber, .60 * k), Color(amber, .54 * k))
			batch(2)
			q(prev.lerp(inner, .21), outer.lerp(edge, .21), outer, prev, Color(amber, 0.), Color(amber, 0.), Color(amber, .68 * k), Color(amber, .62 * k))
			stroke(prev, outer, .012 * u, .014 * u, Color(hot, k))
			prev = outer
			inner = edge

# A tapered crescent in the plane defined by its main and transverse axes.
func _crescent(center: Vector3, axis: Vector3, span: Vector3, angle: float, sweep: float, width: float, k: float, rise := 0.):
	if k < .005: return
	var prev: Vector3
	var inner: Vector3
	var thick: float
	for j in 29:
		var f := j / 28.
		var theta := angle + sweep * (f - .5)
		var ray := axis * cos(theta) + span * sin(theta)
		var point := center + ray + Y * rise * (f - .5)
		var w := sin(PI * f) * width
		var edge := point - (ray.normalized() + Y * rise * .47) * w
		if j:
			batch(1)
			q(prev, point, edge, inner, Color(amber, k), Color(amber, k), Color(ember, .03 * k), Color(ember, .03 * k))
			batch(2)
			q(prev, point, point.lerp(edge, .32), prev.lerp(inner, .32), Color(hot, k), Color(hot, k), Color(amber, 0.), Color(amber, 0.))
			stroke(prev, point, thick * .115, w * .115, Color(WHITE, k))
		prev = point
		inner = edge
		thick = w

func _shard(a: Vector3, b: Vector3, w: float, k: float):
	if k < .005: return
	var mid := a.lerp(b, .64)
	batch(0)
	haze(a, b, w * 2.1, w, amber, k * .31)
	batch(1)
	stroke(a, mid, .001, w, Color(amber, .02), Color(amber, k))
	stroke(mid, b, w, .001, Color(amber, k), Color(WHITE, k))
	batch(2)
	stroke(a, mid, .001, w * .39, Color(hot, 0.), Color(hot, k))
	stroke(mid, b, w * .39, .001, Color(WHITE, k))

func _cut(id: int, n: int, age: float):
	var focal := origin + Y * .89
	var signum := -1. if n % 2 else 1.
	var life := .31 if id in [4, 10, 13, 15] else .17
	var u := clampf(age / life, 0., 1.)
	var k := smoothstep(-.06, .01, age) * (1. - smoothstep(.1, 1., u))
	if k < .005: return
	var plane := side.rotated(forward, .40 * signum)
	match id:
		3:
			_crescent(focal, forward * (1.26 + .27 * u), plane * .94, signum * (.8 - 2. * u), 2.37, .115, .87 * k)
		4:
			_crescent(focal, forward * 1.27, Y * 1.33, .04 + 1.76 * u, 2.09, .21, k)
			for j in 7:
				var at: Vector3 = origin + forward * (.75 + .39 * hash01(j)) + Y * (.32 + 1.52 * u + .22 * sin(j))
				fleck(at, Y * .13, .014, amber, k)
		7:
			if n == 2:
				_crescent(focal, forward * 1.46, side * 1.39, 1.86 * u - .66, 4.28, .24, k)
		10:
			var vertical := n == 2
			var at: Vector3 = focal + forward * (.19 + 1.04 * u)
			_crescent(at, forward * .73, (Y if vertical else plane) * .94, 0., 2.65, .23 if vertical else .14, k)
		11:
			var target := focal + forward * 1.14
			var slope := -.97 if n == 4 else signum * (.54 + .15 * (n % 3))
			var across := (forward * .72 + side * signum * .49 + Y * slope)
			var a := target - across
			var b := target + across
			_shard(a.lerp(b, .47 * u), b, .094 if n < 4 else .15, k)
			star(target, .26, hot, k * .62)
		13:
			var r := 1.49 - .43 * u
			_crescent(focal, forward * r, side * r, signum * (1.12 - 1.31 * u), 2.8, .22, k)
		15:
			if n == 2:
				_crescent(focal, forward * 1.46, Y * 1.21, 1.05 - 2.34 * u, 2.39, .26, k)
				_impact(origin + forward * 1.11, age - .04, .74)
			else:
				_crescent(focal, forward * 1.38, plane * 1.26, signum * (1.17 - 2.63 * u), 3.44, .16 + .045 * n, k)

func _whirl(time: float, power: float):
	var k := power * smoothstep(.02, .18, time) * (1. - smoothstep(.78, 1.01, time))
	if k < .005: return
	var center := master.global_position + Y * .74
	for j in 3:
		var angle := time * -17. + j * TAU / 3.
		var r := .89 + .19 * j
		var p: Vector3 = center + Y * (.29 * j - .59)
		var plane := side.rotated(forward, -.12)
		_crescent(p, forward * r, plane * r, angle, 4.18, .159, k * .81, .69)
		batch(2)
		ring(origin, .82 + .12 * j, .10 + j * .063, .036, amber, k * .68, angle, 3.52)
		for i in 5:
			var u := fposmod(.59 * i + time * 1.72, 1.)
			var dir := forward.rotated(Y, angle * .62 + 3.9 * u)
			var at: Vector3 = origin + dir * (.56 + u * .82) + Y * (u * 1.92)
			fleck(at, (dir.cross(Y) + Y * .52) * .093, .017, amber, k * sin(u * PI))

func _blood(time: float, tip: Vector3):
	var k := smoothstep(-.08, .45, time) * (1. - smoothstep(.69, .94, time))
	if k < .005: return
	batch(2)
	star(tip, .39, amber, k)
	orb(origin + Y * .37, .96, amber, k * .38, .71)
	ring(origin, .58, .07, .021, amber, .71 * k)
	for i in 3:
		ring(origin, .67, .08, .034, amber, .8 * k, TAU / 3. * i + time * 3., 1.74)
	for i in 22:
		var u := fposmod(time * 1.53 + hash01(i), 1.)
		var dir := forward.rotated(Y, i * 2.4 + time * 3.3)
		var at: Vector3 = origin + dir * (.52 + .34 * hash01(i + 32)) + Y * (.16 + u * 1.52)
		_shard(at, at + Y * (.18 + .33 * hash01(i + 9)), .029, k * sin(u * PI))

func _gust(age: float, duration: float, direction: float):
	var u := age / duration
	if u < 0. or u > 1.: return
	var k := sin(PI * u)
	var axis := forward * direction
	var base := origin + (forward * .72 if direction < 0. else Vector3.ZERO)
	for j in 10:
		var p: Vector3 = base + Y * (.12 + hash01(j) * .86) + axis * (u - .36 + .38 * hash01(j + 17))
		p += side * (.48 if j % 2 else -.48)
		_shard(p - axis * (.54 + hash01(j + 4) * .49), p, .018 if j % 3 else .038, k * .92)

func _impact(at: Vector3, age: float, radius: float, vertical := false):
	if age < 0. or age > .41: return
	var u := age / .41
	var k := 1. - smoothstep(.14, 1., u)
	var r := radius * (.14 + .86 * (1. - pow(1. - u, 3.)))
	batch(0)
	orb(at + Y * .18, r, amber, .42 * k, .46)
	ring(at, r, .103, .112 * k, amber, .51 * k)
	batch(2)
	ring(at, r, .113, .028 * k, hot, .91 * k)
	ring(at, .77 * r, .1, .026 * k, amber, .8 * k)
	star(at + Y * .21, .54, amber, k * .69)
	for i in 13:
		var axis := forward.rotated(Y, 2.4 * i)
		var height: float = hash01(i) * .74 + (.77 if vertical else .12)
		var d := .44 if vertical else .73
		var p: Vector3 = at + axis * (r * (d + hash01(i + 51) * .29)) + Y * (.085 + height * sin(PI * u))
		var rise := Y * height * cos(PI * u) + axis * .37
		fleck(p, rise * .12, .039, amber, k)
		if vertical:
			if i % 2 == 0: _shard(p - Y * .62, p, .043, k * .79)
		else:
			_shard(at + Y * .10 + axis * .14, at + Y * .10 + axis * r, .032, .51 * k)

func _rift(age: float):
	if age < 0. or age > .52: return
	var from := origin + forward * .46 + Y * .105
	var prev := from
	for i in 9:
		var u := (age - i * .024) / .31
		if u < 0.: break
		var p: Vector3 = from + forward * ((i + 1) * .156) + side * (.26 * (hash01(i) - .5))
		var k := 1. - smoothstep(.21, 1., u)
		_shard(prev, p, .075, k)
		_shard(p, p + side * (.54 if i % 2 else -.54) + forward * .17, .027, k)
		_shard(p, p + Y * (.27 + .52 * hash01(i + 21)) * k, .071, k)
		prev = p
	_impact(origin + forward * 1.78, age - .19, .58)
