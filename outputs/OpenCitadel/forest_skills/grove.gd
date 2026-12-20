extends RefCounted
## Forest skills 01–10. Every strand and particle is sampled at cast time.
## Rest positions refer to the v001 models in their imported Godot axes.

const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
const FOAM = Color("e6fff2")
const DEW = Color("58e3da")
const MOSS = Color("cef565")
const SILK = Color("f5fdff")
const VENOM = Color("cafa46")
const BRASS = Color("ffb043")
const HOT = Color("fff5b8")


func draw(f) -> void:
	match f.id:
		1: _moss_jump(f)
		2: _dew_roll(f)
		3: _tongue(f)
		4: _mud_drop(f)
		5: _sneeze(f)
		6: _cap_release(f)
		7: _silk_shot(f)
		8: _bite(f)
		9: _cleave(f)
		10: _advance(f)
		39: _snip(f)


func _out(p: float) -> float:
	return 1.0 - pow(1.0 - clampf(p, 0.0, 1.0), 3.0)


func _bead(f, point: Vector3, size: float, color: Color) -> void:
	if size < 0.004:
		return
	f.orb(point, size, color)
	if size > 0.042:
		f.orb(point + Vector3(0.17, 0.67, 0.42) * size, size * 0.27, f.alpha(FOAM, color.a))


# A broken lip of liquid curls above the spreading foot of the splash.
# Its bounds are the actual contact radius. Both jumps leave a wet imprint.
func _splash(f, age: float, radius: float, mud: bool) -> void:
	var life: float = 1.35 if mud else 0.84
	if age < 0.0 or age > life:
		return
	var wash: Color = Color("8b552f") if mud else Color("1baa95")
	var lip: Color = Color("ffdb87") if mud else FOAM
	var fleck: Color = Color("cd803e") if mud else DEW
	var reach: float = _out(age / 0.31)
	var rise: float = sin(PI * age / 0.42) if age < 0.42 else 0.0
	var fade: float = 1.0 - smoothstep(0.25, life, age)
	var base: Vector3 = f.end + UP * 0.036
	var pool: Vector3 = f.floor_at(base)
	var r: float = radius * (0.46 + 0.54 * reach)
	var lobes: int = 10 if mud else 7
	var steps: int = lobes * 7
	var last_top: Vector3
	var last_bottom: Vector3
	for i in range(steps + 1):
		var a: float = TAU * i / steps
		var ray: Vector3 = f.dir(a)
		var swell: float = (0.86 + 0.1 * sin(a * 5) + 0.04 * cos(a * 9))
		var bottom: Vector3 = f.floor_at(base + ray * r * swell)
		var wave: float = pow(0.5 + 0.5 * sin(a * lobes + 1.42 * cos(3.0 * a)), 2.0)
		var top: Vector3 = bottom + ray * r * (1.0 - swell) * rise * wave
		top += UP * rise * (0.06 + wave * (0.22 + 0.19 * sin(3 * a))) * radius
		if i > 0:
			f.tri(pool, last_bottom, bottom, f.alpha(wash, 0.37 * fade))
			if rise > 0.0:
				f.quad(last_bottom, last_top, top, bottom, f.alpha(fleck, 0.76 * rise))
				f.line(last_top, top, (0.022 + 0.041 * wave) * rise, f.alpha(lip, 0.93 * rise))
			elif i % 4 < 2:
				f.line(last_bottom, bottom, 0.021 * fade, f.alpha(fleck, fade * 0.64))
		last_top = top
		last_bottom = bottom
	if age < 0.32:
		f.ring(base + UP * 0.02, r, 0.105 * (1.0 - reach * 0.88), f.alpha(lip, 1.0 - age / 0.32))
		f.glow(pool + UP * 0.14, r, f.alpha(lip, 0.59 * (1.0 - age / 0.32)))
	for i in range(f.count(22)):
		var p: float = age / (0.5 + 0.067 * (i % 5))
		if p >= 1.0:
			continue
		var ray: Vector3 = f.dir(i * 2.4 + 0.3)
		var drop: Vector3 = base + ray * radius * (0.55 + _out(p) * (0.34 + 0.09 * sin(i * 71.0)))
		drop = f.floor_at(drop)
		drop += UP * (0.08 + radius * p * (1.0 - p) * (1.8 + 1.1 * cos(i * 1.62)))
		var size: float = (0.036 + (i % 3) * 0.022) * radius * (1.0 - p * p)
		if i % 4 == 0 and not mud:
			f.leaf(drop, (ray + UP * cos(p * 8.0 + i)).normalized(), size * 3.5, MOSS)
		else:
			if p < 0.47 and i % 3 == 0:
				var trail: Vector3 = drop - ray * size * 0.62 - UP * size * 2.6
				f.taper(trail, drop, 0.004, size * 1.53, fleck)
			_bead(f, drop, size, fleck if i % 2 else wash)
	if f.hit:
		f.burst(f.target + UP * 0.41, age, 0.32, radius * 0.62, lip, 9)


func _moss_jump(f) -> void:
	if f.u < 0.0:
		var bud: Vector3 = f.rest("frond", Vector3(0.327, 0.956, -0.04))
		f.glow(bud, 0.35 * f.w, f.alpha(MOSS, f.w * 0.84))
		f.star(bud, 0.16 * pow(f.w, 2), FOAM)
		# Loose leaves lean in the same direction as the frond.
		var n: int = f.count(7)
		for i in range(n):
			var p: float = clampf(f.w * 1.6 - 0.60 * i / (n - 1), 0.0, 1.0)
			var ray: Vector3 = f.dir(0.86 + i * 2.40)
			var point: Vector3 = f.pos + ray * (0.55 + 0.19 * sin(PI * p)) + UP * (0.12 + 0.38 * p)
			f.leaf(point, (UP + Z * p * 3.0).normalized(), 0.25 * sin(p * PI), MOSS)
		return
	var age: float = f.u - f.flight
	if age < 0.16:
		# Tapered elastic strands lift from the two sides, then fall into the splash.
		for side in [-1, 1]:
			var last: Vector3
			var size: float = 0.0
			for j in range(12):
				var b: float = j / 11.0
				var p: float = clampf((f.u - 0.27 * b) / maxf(.001, f.flight), 0.0, 1.0)
				var point: Vector3 = f.end * p + UP * (f.rise * p + 0.28 + 1.05 * 4.0 * p * (1.0 - p) - 0.19 * b)
				point.x = side * (0.36 + 0.12 * sin(b * PI + f.u * 8.0))
				var wide: float = (1.0 - b) * 0.17 * (1.0 - smoothstep(0.0, 0.16, age))
				if j > 0 and p > 0.0 and p < 1.0:
					f.taper(last, point, size, wide, f.alpha(DEW, 0.66 * (1.0 - b)))
					f.taper(last, point, size * 0.25, wide * 0.25, f.alpha(FOAM, 1.0 - b))
				if j % 4 == 3 and p > 0.0:
					f.leaf(point, (Z + UP * cos(PI * p)).normalized(), wide * 1.8, MOSS)
				size = wide
				last = point
	_splash(f, age, 1.0, false)


func _dew_roll(f) -> void:
	var p: float = clampf(f.u / maxf(.001, f.flight), 0, 1)
	var fade: float = 1.0 - smoothstep(0.0, 0.23, f.u - f.flight)
	if fade > 0.0:
		# The model rotates around its middle, so its root passes
		# overhead at half turn. Work at the pivot throughout the roll.
		var center: Vector3 = f.rest("root", UP * 0.46)
		var floor_y: float = center.y - 0.396
		for i in range(7):
			var k: float = smoothstep(0.08 * i, 0.50 + 0.08 * i, f.w)
			var a: float = 0.38 + 0.18 * i + p * TAU
			var radial: Vector3 = UP * cos(a) - Z * sin(a)
			var point: Vector3 = center + radial * 0.53
			if p < 0.12:
				var back: Vector3 = f.rest("body", Vector3(0.0, 0.36 + 0.05 * sin(i * 1.31), -0.37))
				var start: Vector3 = back + (UP - Z) * (1.0 - k) * 0.44
				point = start.lerp(point, smoothstep(0.0, 0.12, p))
			point.x += (i - 3) * 0.112
			point.y = maxf(floor_y, point.y)
			_bead(f, point, (0.064 + 0.036 * (i % 2)) * k * fade, DEW)
			if i % 3 == 0:
				f.glow(point, 0.21 * k * fade, f.alpha(DEW, 0.52))
				f.star(point, 0.14 * k * k * fade, FOAM)
			if p > 0.0 and i % 3 == 0:
				# Bright trails curve around the rolling body and skim the floor.
				var prev: Vector3 = point
				for j in range(1, 10):
					var q: float = j / 9.0
					var behind: float = a - minf(2.38, p * TAU) * q
					var arc: Vector3 = center + (UP * cos(behind) - Z * sin(behind)) * (0.53 + 0.115 * q)
					arc.x = point.x
					arc.y = maxf(floor_y, arc.y)
					var width: float = (1.0 - q) * fade
					f.line(prev, arc, width * 0.082, f.alpha(DEW, width * 0.72))
					f.line(prev, arc, width * 0.026, FOAM)
					prev = arc
	if f.u < 0.0:
		return
	# Little eddies and drops are left in place while the actor rolls away.
	for i in range(f.count(15)):
		var trail: float = fposmod(i * 0.618, 1.0)
		var q: float = (f.u - trail * f.flight) / (0.52 + 0.04 * (i % 4))
		if q <= 0 or q >= 1:
			continue
		var point: Vector3 = f.end * trail + X * sin(i * 1.61 + 0.2) * (0.34 + q * 0.24)
		point.y = 0.05 + q * (1.0 - q) * (0.62 + 0.46 * cos(2.32 * i))
		_bead(f, f.floor_at(point), 0.069 * sin(q * PI), Color("85f8ff"))
		if i % 3 == 0:
			point.y = 0.043
			f.arc(point, 0.09 + q * 0.23, 0.032 * (1.0 - q), 0.41, 4.3, f.alpha(DEW, 1.0 - q))


# The throat cue uses one full inflation for the tongue and two for the jump.
func _inflate(f, cycles: int) -> void:
	var pulse: float = pow(sin(f.w * PI * cycles), 2.0)
	var sac: Vector3 = f.rest("throat", Vector3(0.0, 0.325, 0.89))
	f.glow(sac, 0.61 * pulse, f.alpha(BRASS, 0.66 * pulse))
	for side in [-1, 1]:
		var last: Vector3
		for i in range(8):
			var a: float = 0.2 + i * 0.22
			var point: Vector3 = sac + Vector3(side * sin(a) * 0.4, -cos(a) * 0.24, -0.16 * sin(a))
			point.x *= 1.0 + pulse * 0.28
			if i > 0:
				f.line(last, point, 0.033 * pulse, f.alpha(HOT, pulse))
			last = point
		f.star(last, 0.09 * pulse, HOT)


func _tongue(f) -> void:
	var mouth: Vector3 = f.rest("tongue", Vector3(0.19, 0.543, 0.795))
	var age: float = f.u - f.flight
	var hold: float = 0.32 if f.hit else 0.01
	if age >= hold + 0.19:
		return
	if f.u < 0.0:
		_inflate(f, 1)
	var reach: float = smoothstep(0.0, f.flight, f.u) * (1.0 - smoothstep(hold, hold + 0.19, age))
	var locked: Vector3 = f.target if f.hit and age >= 0.0 else f.floor_at(f.end)
	var tip: Vector3 = mouth.lerp(locked + UP * 0.59, reach)
	var emerge: float = smoothstep(0.54, 0.99, f.w) * (1.0 - smoothstep(hold + 0.11, hold + 0.19, age))
	tip += Z * 0.16 * emerge * (1.0 - reach)
	if emerge <= 0.0:
		return
	# Layered stripes describe the glossy, slightly buckled tongue under tension.
	var last: Vector3 = mouth
	var width: float = 0.18 * emerge
	for i in range(1, 19):
		var p: float = i / 18.0
		var point: Vector3 = mouth.lerp(tip, p)
		point.y += sin(PI * p) * (0.095 * sin(8.5 * p - 31.0 * f.u) + 0.04) * reach
		point.x += sin(PI * p) * 0.071 * sin(12.0 * p - 25.0 * f.u) * reach
		var w: float = (0.148 + 0.035 * cos(p * 6.1) + 0.084 * pow(p, 7)) * emerge
		f.taper(last, point, width, w, Color("891435"))
		f.taper(last + UP * 0.018, point + UP * 0.018, width * 0.72, w * 0.72, Color("f44961"))
		if i % 7 != 3:
			f.line(last + UP * 0.038, point + UP * 0.038, 0.018 * emerge, Color("ffb394"))
		last = point
		width = w
	var bind: float = _out(age / 0.085) * reach
	if f.hit and bind > 0.0:
		var prior: Vector3 = tip
		for i in range(11):
			var a: float = PI - i * 0.49
			var point: Vector3 = tip + (f.dir(a) * 0.37 + UP * (0.13 - 0.023 * i)) * bind
			f.line(prior, point, 0.115 * bind, Color("c7234f"))
			f.line(prior + UP * 0.035, point + UP * 0.035, 0.028 * bind, Color("ff9784"))
			prior = point
		tip = prior
		f.burst(f.target + UP * 0.61, age, 0.29, 0.94, Color("ffd48a"), 12)
	_bead(f, tip, (0.081 + 0.066 * reach) * emerge, Color("ff6979"))
	f.glow(tip, 0.25 * emerge, f.alpha(Color("ff506b"), 0.49))
	f.star(tip + UP * 0.088, 0.092 * emerge, Color("ffefe0"))
	if f.u >= 0.0 and age < 0.0:
		for side in [-1, 1]:
			var offset: Vector3 = X * side * 0.176
			f.taper(tip + offset * 1.42 - Z * 0.87 * reach, tip + offset, 0.0, 0.034 * reach, Color("ffd4c0"))


func _mud_drop(f) -> void:
	if f.u < 0.0:
		_inflate(f, 2)
	var age: float = f.u - f.flight
	if f.u > -0.19 and age < 0.0:
		for side in [-1, 1]:
			var heel: Vector3 = Vector3(side * 0.61, 0.068, -0.32)
			f.burst(f.floor_at(heel), f.u + 0.19, 0.35, 0.44, Color("eac376"), 7)
			# Clods fall from the hind feet before the frog lands.
			for i in range(f.count(7)):
				var q: float = (f.u - i * 0.052) / maxf(.001, f.flight)
				if q < 0.0:
					continue
				var drag: float = (f.u / maxf(.001, f.flight) - q) * 2.5
				var clod: Vector3 = heel + f.end * q
				clod.y += f.rise * q + 1.28 * 4.0 * q * (1.0 - q) - drag * drag
				clod.x += 0.16 * sin(1.95 * i)
				if clod.y > 0.04:
					_bead(f, clod, 0.087 * (1.0 - drag), Color("c08449"))
	_splash(f, age, 1.6, true)


# 80-degree sneeze. The intake motes reverse direction at release and the
# fan accelerates out between the two edge jets.
func _sneeze(f) -> void:
	var mouth: Vector3 = f.rest("head", Vector3(0.0, 0.46, 0.345))
	if f.u < 0.0:
		var n: int = f.count(15)
		for i in range(n):
			var p: float = clampf(f.w * 1.92 - 0.92 * i / (n - 1), 0.0, 1.0)
			if p <= 0.0 or p >= 1.0:
				continue
			var ray: Vector3 = f.dir(sin(3.86 * i) * 1.12)
			ray.y += 0.38 * cos(i * 5.08)
			var point: Vector3 = mouth + ray * (1.0 - p * p)
			f.taper(point + ray * 0.22, point, 0.0, 0.045 * sin(p * PI), HOT)
			f.orb(point, 0.032 * sin(PI * p), VENOM)
		f.glow(mouth, f.w * 0.31, f.alpha(VENOM, f.w * 0.81))
		return
	if f.u > 0.90:
		return
	var extent: float = _out(f.u / 0.22)
	var fade: float = 1.0 - smoothstep(0.10, 0.44, f.u)
	for i in range(9):
		var ray: Vector3 = f.dir(deg_to_rad(-40.0 + 10.0 * i))
		var head: Vector3 = (ray * 2.6 + UP * (0.48 + sin(i * 2.32) * 0.24))
		var point: Vector3 = mouth.lerp(head, extent)
		var tail: Vector3 = mouth.lerp(head, _out((f.u - 0.19) / 0.23))
		if fade > 0.0:
			f.taper(tail, point, 0.022, 0.36 * fade, f.alpha(Color("85ca37"), 0.41 * fade))
			f.taper(tail, point, 0.0, 0.065 * fade, f.alpha(HOT, 0.92 * fade))
			f.glow(point, 0.48, f.alpha(VENOM, 0.55 * fade))
	_spores(f, mouth, false)


# These six patches sit on the actual white scales of the animated cap.
const SPOTS = [
	Vector3(-0.41, 1.078, -0.127), Vector3(0.35, 1.08, -0.09),
	Vector3(-0.31, 1.027, 0.214), Vector3(0.116, 1.178, -0.23),
	Vector3(0.18, 1.19, 0.18), Vector3(-0.12, 1.212, 0.032)
]


func _cap_release(f) -> void:
	if f.u > 1.16:
		return
	if f.u < 0.28:
		for i in range(SPOTS.size()):
			var p: float = clampf((f.w - 0.139 * i) * 5.2, 0.0, 1.0)
			var point: Vector3 = f.rest("cap", SPOTS[i])
			var k: float = (0.68 * p + 0.52 * sin(p * PI)) * (1.0 - smoothstep(0.0, 0.28, f.u))
			f.glow(point, 0.32 * k, f.alpha(HOT, k))
			f.star(point + UP * 0.022, 0.144 * k, Color("ffffea"))
	if f.u < 0.0:
		return
	var fade: float = 1.0 - smoothstep(0.08, 0.46, f.u)
	var extent: float = _out(f.u / 0.27)
	if fade > 0.0:
		for i in range(11):
			# Vented mist curls at its edges and breaks into spore heads.
			var a: float = TAU * i / 11.0 + sin(1.74 * i) * 0.054
			var wind: float = 0.72 + 0.26 * sin(8.3 * i)
			var vapor: Color = Color("6bd780").lerp(VENOM, wind * 0.68)
			var last: Vector3
			for j in range(10):
				var p: float = j / 9.0
				var ray: Vector3 = f.dir(a + p * p * (wind - 0.63))
				var point: Vector3 = ray * (0.49 + p * (1.04 + 0.67 * wind) * extent)
				point.y = 0.53 + 0.21 * cos(4.9 * p + f.u * 4.2 + i * 3.0)
				var k: float = sin(p * PI) * fade
				if j > 0:
					f.line(last, point, k * 0.18, f.alpha(vapor, k * 0.36))
					f.line(last, point, k * 0.044, f.alpha(HOT, 0.54 * k))
				if j == 5 or j == 8:
					f.orb(point, 0.31 * fade * wind, f.alpha(vapor, 0.18 * fade))
					f.glow(point, 0.73, f.alpha(vapor, fade * 0.69))
				last = point
			f.arc(UP * (0.34 + f.u * 0.64), 0.51 + 1.69 * extent, 0.051 * fade,
					a - 0.18, a + 0.19, f.alpha(vapor, fade * 0.74))
	_spores(f, UP * 0.6, true)


func _spores(f, origin: Vector3, radial: bool) -> void:
	var n: int = f.count(48 if radial else 30)
	for i in range(n):
		var t: float = f.u - (i % 7) * 0.014
		var p: float = t / ((0.78 if radial else 0.56) + (i % 4) * 0.085)
		if p <= 0.0 or p >= 1.0:
			continue
		var a: float = i * 2.39996 if radial else deg_to_rad(80.0 * (fposmod(i * 0.618, 1.0) - 0.5))
		var ray: Vector3 = f.dir(a)
		var r: float = (2.2 if radial else 2.6) * (0.73 + 0.24 * sin(i * 3.872))
		var point: Vector3 = origin.lerp(ray * r + UP * 0.41, _out(t / 0.245))
		point.y += p * (0.27 + 0.35 * sin(i * 16.0)) + 0.26 * sin(i * 2.39 + p * 4.36)
		var size: float = sin(pow(p, 0.51) * PI) * (0.063 + 0.016 * (i % 3))
		if i % 3 == 0:
			f.glow(point, size * 5.6, f.alpha(Color("94f149"), 0.68))
			f.orb(point, size * 2.45, f.alpha(Color("6ab954"), 0.26))
		var color: Color = HOT if i % 4 == 0 else VENOM
		f.orb(point, size * 0.82, color)
		if i % 4 == 1:
			f.star(point, size * 1.68, HOT)
	if f.hit:
		f.burst(f.target + UP * 0.56, f.u - 0.075, 0.33, 0.64, VENOM, 10)


func _silk_shot(f) -> void:
	var age: float = f.u - f.flight
	if age >= 0.42:
		return
	var muzzle: Vector3 = f.muzzle
	var strike: Vector3 = f.aim
	# Draw the silk out between the forelegs, then let the two strands snap.
	if f.u < 0.13:
		var pull: float = smoothstep(0.08, 0.91, f.w)
		var recoil: float = smoothstep(0.0, 0.13, f.u)
		for side in [-1, 1]:
			var bone: String = "leg1.L" if side > 0 else "leg1.R"
			var toe: Vector3 = f.rest(bone, Vector3(0.478 * side, 0.212, 0.674))
			var hitch: Vector3 = toe.lerp(muzzle, 1.0 - pull)
			var center: Vector3 = muzzle.lerp(hitch, recoil)
			var mid: Vector3 = center.lerp(hitch, 0.45) - UP * (0.19 * (1.0 - pull) + recoil * 0.073)
			f.line(hitch, mid, 0.032, f.alpha(SILK, pull * (1.0 - recoil)))
			f.line(mid, center, 0.032, f.alpha(SILK, pull * (1.0 - recoil)))
			f.star(hitch, 0.104 * pull * (1.0 - recoil), SILK)
	if age < 0.0:
		var heading := muzzle.direction_to(strike)
		var head := muzzle.lerp(strike,clampf(f.u/maxf(.001,f.flight),0.,1.))
		var size: float = 0.188 * smoothstep(0.19, 1.0, f.w)
		var trail := minf(head.distance_to(muzzle), 1.62)
		if trail > 0.0:
			for s in range(3):
				var last: Vector3 = head
				for i in range(1, 13):
					var p: float = i / 12.0
					var a: float = s * TAU / 3.0 + p * TAU + f.u * 18.0
					var point: Vector3 = head - heading * trail * p
					point += (UP * cos(a) + X * sin(a)) * sin(p * PI * 0.87) * 0.147
					f.taper(last, point, 0.034 * (1.1 - p), 0.03 * (1.0 - p), f.alpha(SILK, 1.0 - p * p))
					last = point
		if size <= 0.002:
			return
		f.glow(head, size * 2.6, Color("b7e8ff99"))
		f.orb(head, size, Color("89a6c4"))
		for s in range(3):
			var axis: Vector3 = X.rotated(Z, s * PI / 3.0 + f.t * 9.3)
			var last: Vector3
			for i in range(11):
				var a: float = i * TAU / 10.0
				var point: Vector3 = head + (axis * cos(a) + Z * sin(a)) * size * 1.16
				if i > 0:
					f.line(last, point, size * 0.18, SILK)
				last = point
		f.star(head + size * UP, size * 0.82, SILK)
		return
	if not f.hit:
		return
	# A scalloped cobweb unfurls and contracts around the legs.
	var open: float = 0.28 + 0.53 * _out(age / 0.13) - 0.56 * smoothstep(0.14, 0.42, age)
	var alpha: float = 1.0 - smoothstep(0.1, 0.42, age)
	var center: Vector3 = f.target + UP * 0.29
	for i in range(8):
		var ray: Vector3 = f.dir(i * PI / 4.0 + 0.16)
		var next: Vector3 = f.dir((i + 1) * PI / 4.0 + 0.16)
		ray.y = 0.19 * cos(2.3 * i)
		next.y = 0.19 * cos(2.3 * ((i + 1) % 8))
		f.taper(center, center + ray * open, 0.049 * alpha, 0.012, f.alpha(SILK, alpha))
		for layer in [0.53, 0.94]:
			var mid: Vector3 = center + (ray + next) * 0.39 * open * layer
			f.line(center + ray * open * layer, mid, 0.025, f.alpha(SILK, alpha))
			f.line(center + next * open * layer, mid, 0.025, f.alpha(SILK, alpha))
		f.star(center + ray * open, 0.077 * alpha, SILK)


func _bite(f) -> void:
	if f.u >= 0.48:
		return
	var drive: float = _out(f.u / 0.14)
	var fade: float = 1.0 - smoothstep(0.11, 0.29, f.u)
	for side in [-1, 1]:
		var bone: String = "fang.L" if side > 0 else "fang.R"
		var tooth: Vector3 = f.rest(bone, Vector3(0.089 * side, 0.155, 0.678))
		if f.u < 0.0:
			var k: float = smoothstep(0.05, 0.84, f.w)
			var drop: Vector3 = tooth - UP * (0.095 * k)
			f.taper(tooth, drop, 0.055 * k, 0.024 * k, VENOM)
			_bead(f, drop, 0.048 * k, VENOM)
			f.glow(tooth, 0.244 * k, f.alpha(VENOM, 0.65 * k))
			f.star(tooth, 0.13 * k, HOT)
			continue
		if fade <= 0.0:
			continue
		# A pair of hooked teeth. Each has a pale cutting edge and purple back.
		var start: Vector3 = tooth + X * side * 0.23
		var bend: Vector3 = Vector3(side * 1.41, 1.19, 1.07)
		var finish: Vector3 = Vector3(side * -0.164, 0.63, 1.525)
		var prior: Vector3 = start
		var old_width: float = 0.0
		for i in range(1, 16):
			var p: float = drive * i / 15.0
			var point: Vector3 = start.lerp(bend, p).lerp(bend.lerp(finish, p), p)
			var w: float = 0.28 * sin(p * PI) * fade
			f.taper(prior, point, old_width, w, Color("612f80"))
			f.taper(prior, point, old_width * 0.67, w * 0.67, VENOM)
			f.taper(prior, point, old_width * 0.24, w * 0.24, Color("ffffcd"))
			if i == 7:
				f.star(point + UP * w * 0.29, w * 0.58, HOT)
				f.glow(point, w * 1.39, f.alpha(VENOM, 0.51 * fade))
			prior = point
			old_width = w
		f.glow(prior, 0.33, f.alpha(VENOM, fade * 0.6))
	if f.hit:
		var contact: Vector3 = f.target + UP * 0.55
		f.burst(contact, f.u - 0.05, 0.29, 0.91, VENOM, 14)
		f.star(contact, 0.29 * sin(PI * clampf((f.u - 0.05) / 0.13, 0.0, 1.0)), SILK)
		for i in range(f.count(10)):
			var p: float = (f.u - 0.053) / (0.32 + (i % 3) * 0.052)
			if p > 0.0 and p < 1.0:
				var ray: Vector3 = f.dir(2.4 * i)
				var droplet: Vector3 = contact + ray * (0.18 + 0.44 * _out(p))
				droplet.y += 1.52 * p * (1.0 - p) - p * 0.54
				_bead(f, droplet, 0.056 * (1.0 - p), VENOM)


func _shield_ring(f, expansion: float, color: Color, fade: float) -> void:
	var last: Vector3
	for i in range(11):
		var a: float = TAU * (i + 0.5) / 10.0
		var offset: Vector3 = Vector3(0.91, 0, -0.41) * sin(a) + UP * cos(a)
		var point: Vector3 = f.rest("shield_socket", Vector3(0.402, 0.515, 0.435) + offset * expansion)
		if i > 0:
			f.line(last, point, 0.034 * fade, f.alpha(color, fade))
		last = point


func _cleave(f) -> void:
	if f.u < 0.0:
		var clang: float = f.t - 0.204
		if clang >= 0.0:
			var boss: Vector3 = f.rest("shield_socket", Vector3(0.435, 0.52, 0.516))
			var fade: float = 1.0 - smoothstep(0.0, 0.27, clang)
			_shield_ring(f, 0.217 + _out(clang / 0.31) * 0.29, BRASS, fade)
			f.glow(boss, 0.64 * fade, f.alpha(BRASS, fade * 0.68))
			f.star(boss, 0.43 * fade, HOT)
			f.burst(boss, clang, 0.34, 0.72, BRASS, 14)
		var tip: Vector3 = f.rest("weapon_socket", Vector3(-0.828, 0.337, 0.53))
		f.star(tip, 0.17 * smoothstep(0.57, 1.0, f.w), SILK)
		return
	if f.u < 0.37:
		# A short diagonal chop sweeps through 95 degrees in the active window.
		var head: float = _out(f.u / 0.18)
		var tail: float = smoothstep(0.08, 0.37, f.u)
		var prev: Vector3
		var inner: Vector3
		var old_width: float = 0.0
		for i in range(25):
			var p: float = i / 24.0
			var q: float = lerpf(tail, head, p)
			var a: float = deg_to_rad(-47.5 + 95.0 * q)
			var ray: Vector3 = f.dir(a)
			var edge: Vector3 = ray * 2.0 + UP * (1.05 - q * 0.82)
			var w: float = sin(p * PI) * (head - tail)
			var base: Vector3 = edge - (ray - UP * 0.31) * (0.52 * w)
			if i > 0:
				f.quad(inner, prev, edge, base, f.alpha(Color("ff6b24"), 0.61 * w))
				f.taper(prev, edge, old_width * 0.19, w * 0.19, BRASS)
				f.taper(prev, edge, old_width * 0.083, w * 0.083, HOT)
				f.line(inner, base, w * 0.029, f.alpha(Color("ffde93"), 0.81 * w))
			prev = edge
			inner = base
			old_width = w
		f.glow(prev, 0.38 * (head - tail), Color("ffac4dbb"))
		f.star(prev, 0.21 * (head - tail), HOT)
	if f.hit:
		var contact: Vector3 = f.target + UP * 0.62
		f.burst(contact, f.u - 0.045, 0.39, 0.92, BRASS, 14)
		f.star(contact, 0.35 * sin(clampf((f.u - 0.045) / 0.16, 0, 1) * PI), HOT)


func _advance(f) -> void:
	var guard: float = smoothstep(0.39, 1.0, f.w) * (1.0 - smoothstep(0.0, 0.146, f.u - f.flight))
	if guard > 0.0:
		_shield_ring(f, 0.306, HOT, guard)
		var boss: Vector3 = f.rest("shield_socket", Vector3(0.44, 0.515, 0.516))
		f.star(boss, 0.094 * guard, HOT)
		# Tilted plate edges frame the protected 100 degrees, leaving the back open.
		var radius: float = 0.78
		var scan: float = sin((f.u + 0.1) * 7.4)
		for i in range(5):
			var a: float = deg_to_rad((i - 2) * 20.0)
			var ray: Vector3 = f.dir(a)
			var left: Vector3 = f.dir(a - deg_to_rad(9.45))
			var right: Vector3 = f.dir(a + deg_to_rad(9.45))
			var pulse: float = maxf(0.0, 1.0 - 2.55 * absf(scan - ray.x))
			var height: float = (0.61 - 0.055 * absf(i - 2)) * guard
			var origin: Vector3 = f.pos + UP * (0.54 - height * 0.5)
			var base_l: Vector3 = origin + left * radius
			var base_r: Vector3 = origin + right * radius
			var top_l: Vector3 = base_l + (UP - left * 0.2) * height
			var top_r: Vector3 = base_r + (UP - right * 0.2) * height
			var tip: Vector3 = origin + ray * radius - UP * 0.12 * guard
			var tint: Color = Color("60b1d7").lerp(SILK, 0.42 * pulse)
			f.quad(base_l, top_l, top_r, base_r, f.alpha(tint, (0.19 + pulse * 0.12) * guard))
			f.tri(base_l, base_r, tip, f.alpha(tint, 0.37 * guard))
			f.line(top_l, top_r, 0.038 * guard, HOT)
			f.line(base_l, tip, 0.025 * guard, tint)
			f.line(base_r, tip, 0.025 * guard, tint)
			f.line(top_l, base_l, 0.018 * guard, f.alpha(SILK, guard * 0.59))
			f.line(top_r, base_r, 0.018 * guard, f.alpha(SILK, guard * 0.59))
			f.star(top_l.lerp(top_r, 0.5), 0.099 * pulse * guard, SILK)
	if f.u < 0.0:
		return
	for i in range(5):
		var step_time: float = (i + 0.42) / 5.0
		var age: float = f.u - step_time * f.flight
		if age < 0.0 or age >= 0.35:
			continue
		var side: float = 1.0 if i % 2 == 0 else -1.0
		var foot: Vector3 = f.floor_at(f.end * step_time + X * side * 0.23 + UP * 0.06)
		f.burst(foot, age, 0.32, 0.37, Color("cda476"), 8)
		for j in range(3):
			var dust: Vector3 = foot + Vector3(side * (j + 1.0) * 0.21, 0.28, -j * 0.61) * age
			f.glow(dust, 0.22 + age * 0.41, f.alpha(Color("edc597"), 0.54 * (1.0 - age / 0.35)))


# Hatchlings have one small, non-venomous bite.
func _snip(f) -> void:
	if f.u > .33: return
	var close := smoothstep(-.06,.12,f.u)
	var glow := smoothstep(.4,.91,f.w)*(1.-smoothstep(.1,.33,f.u))
	for side in [-1.,1.]:
		var tooth:Vector3 = f.rest("fang.L" if side>0. else "fang.R",Vector3(.089*side,.155,.678))
		var tip := tooth.lerp(Vector3(.03*side,.25,1.02),close)
		var turn := tooth.lerp(tip,.51)+Vector3(.31*side,.13,0.)*glow
		f.taper(tooth,turn,.012,.08*glow,FOAM)
		f.taper(turn,tip,.08*glow,.002,FOAM)
		f.star(tip,.098*glow,HOT)
	if f.hit: f.burst(f.target+UP*.25,f.u,.27,.37,FOAM,5)
