extends RefCounted
## Forest hunters, skills 11–20. Local space, +Z forward. No frame history:
## wind-up, moving ribbons, contact and falling debris can all be scrubbed.

const UP := Vector3.UP
const SIDE := Vector3.RIGHT
const AHEAD := Vector3.BACK
const IVORY := Color("fff7d0")
const GOLD := Color("ffc05a")
const BARK := Color("693631")
const INK := Color("221a38")
const LILAC := Color("e8bfff")
const HONEY := Color("ffaf21")
const VENOM := Color("cefa48")
const AUTUMN := [Color("adbe45"), Color("e48a31"), Color("ffe977"), Color("93bf50")]


func draw(f) -> void:
	match f.id:
		11, 12: _archer(f, f.id == 12)
		13: _pounce(f)
		14: _rake(f)
		15: _bough(f)
		16: _roots(f)
		17: _sting(f)
		18: _glide(f)
		19: _knell(f)
		20: _swoop(f)


# A narrow, curved speed stroke with a sharp end at either side.
func _wisp(f, a: Vector3, control: Vector3, b: Vector3, width: float, color: Color) -> void:
	if width < .001 or color.a < .01:
		return
	var last := a
	var old_width := .0
	var n: int = 5 + 2 * f.quality
	for i in range(1, n + 1):
		var p := float(i) / n
		var point := a.lerp(control, p).lerp(control.lerp(b, p), p)
		var w := width * (4. * p * (1. - p))
		f.taper(last, point, old_width, w, color)
		last = point
		old_width = w


func _impact(f, at: Vector3, age: float, hue: Color, size: float = 1.) -> void:
	if not f.hit or age < 0. or age >= .35:
		return
	var flash := 1. - smoothstep(.02, .17, age)
	f.glow(at, size * .64, f.alpha(hue, flash * .74))
	f.star(at, size * .35 * flash, IVORY)
	f.burst(at, age, .34, size * .85, hue, 14)


# Loose leaves have different fall times and spin rates. Their last few
# frames settle on the floor even if they were emitted high above it.
func _tumble(f, origin: Vector3, drift: Vector3, p: float, i: int, size: float) -> void:
	if p <= 0. or p >= 1.:
		return
	var angle := i * 2.4 + p * (5. + i % 4)
	var axis := Vector3(cos(angle), sin(angle * 1.7), sin(angle))
	var at := origin + drift * p + axis * (.1 * sin(p * PI))
	var floor_point: Vector3 = f.floor_at(Vector3(at.x, .055, at.z))
	at.y = lerpf(origin.y, floor_point.y, p) + sin(PI * p) * (.17 + .065 * (i % 5))
	f.leaf(at, axis.normalized(), size * (1. - smoothstep(.63, 1., p)), AUTUMN[i % 4])


# 11 松羽直射 / 12 弃位短射
# The bow's grip is the shield_socket on this rig. Bring the tip into
# alignment before release, so the projectile never follows a moving hand.
func _archer(f, short_shot: bool) -> void:
	if short_shot and f.lead > .0:
		_retreat(f)
	var age: float = f.u - f.flight
	var muzzle: Vector3 = f.muzzle
	var endpoint: Vector3 = f.aim
	var axis := muzzle.direction_to(endpoint)
	if axis.is_zero_approx(): axis=Vector3.BACK
	var color := Color("ff8840") if short_shot else Color("c9f075")
	var bank := .76 if short_shot else .13
	var progress: float = f.w
	if f.u < 0.:
		if progress <= .001:
			return
		var lift := smoothstep(.02, .74, progress)
		var ready := smoothstep(.32, .83, progress)
		var hand: Vector3 = f.anchor("weapon_socket", f.pos + Vector3(-.15, .54, .19))
		var aim := Vector3(.14, -.86, .54).normalized().slerp(axis, lift)
		var tension := smoothstep(.36, .85, progress)
		var nock := hand.lerp(muzzle - aim * .72, ready)
		var tip := nock + aim * .72
		for side: int in [-1, 1]:
			var notch: Vector3 = f.rest("shield_socket", Vector3(.4, .555 + .405 * side, .17))
			f.line(notch, nock, .017, f.alpha(IVORY, tension))
			if not f.telegraphs: continue
			var bead := notch.lerp(nock, smoothstep(.19, .86, progress))
			f.glow(bead, .14, f.alpha(color, tension * .62))
		_arrow(f, tip, aim, bank, color, smoothstep(.01, .28, progress))
		if not f.telegraphs: return
		f.glow(tip, .12 + tension * .23, f.alpha(color, tension * .8))
		f.star(tip, .19 * sin(PI * smoothstep(.55, 1., progress)), IVORY)
		return

	if f.u < .24:
		var snap: float = f.u / .24
		for side: int in [-1, 1]:
			var flare := UP.rotated(axis, bank) * side
			var root := muzzle - axis * .24
			_wisp(f, root + axis * snap * .44, root + flare * .33 + axis * .23,
					root + flare * (.32 + snap * .44) - axis * .38,
					.062, f.alpha(color, 1. - snap))
		f.glow(muzzle, .36, f.alpha(IVORY, .85 * (1. - snap)))

	if age < .13:
		var p := clampf(f.u / maxf(.001, f.flight), 0., 1.)
		var tip := muzzle.lerp(endpoint, p)
		var fade := 1. - smoothstep(0., .13, age)
		var reach := minf(muzzle.distance_to(tip), 1.25 if short_shot else 2.)
		var tail := tip - axis * reach * fade
		if reach > .01:
			f.taper(tail, tip, .004, .15 * fade, f.alpha(color, .55 * fade))
			f.taper(tail, tip, .002, .048 * fade, f.alpha(IVORY, fade))
			for side: int in [-1, 1]:
				var offset := SIDE.rotated(axis, bank + p * 2.2) * side * .19
				_wisp(f, tail + offset, tail.lerp(tip, .46) - offset * .84,
						tip, .035 * fade, f.alpha(color, .92 * fade))
		if age <= 0.:
			_arrow(f, tip, axis, bank + p * 4.6, color, 1.)
			f.glow(tip, .29, f.alpha(color, .71))
			f.star(tip, .11, IVORY)
	_impact(f, endpoint, age, GOLD, .84 if short_shot else 1.)


func _arrow(f, tip: Vector3, axis: Vector3, roll: float, color: Color, alpha: float) -> void:
	var nock := tip - axis * .72
	var flank := axis.cross(UP).normalized().rotated(axis, roll)
	f.line(nock, tip - axis * .1, .054, f.alpha(BARK, alpha))
	f.line(nock, tip - axis * .1, .022, f.alpha(GOLD, alpha))
	for i in 3:
		var fin := flank.rotated(axis, i * TAU / 3.)
		var barb := tip - axis * .21 + fin * .108
		f.tri(tip, barb, tip - axis * .13, f.alpha(IVORY if i else color, alpha))
		f.quad(nock, nock - axis * .04 + fin * .089,
				nock + axis * .14 + fin * .075, nock + axis * .25, f.alpha(color, alpha))
		f.taper(nock + fin * .085, nock + axis * .21, .024, .004, f.alpha(IVORY, alpha))


func _retreat(f) -> void:
	# Boot scuffs face the old position. A second, shorter skid marks the stop.
	if f.t > .89:
		return
	var fade := 1. - smoothstep(.32, .68, f.t)
	for side: int in [-1, 1]:
		var sole: Vector3 = f.floor_at(Vector3(f.pos.x,0.,f.pos.z) + Vector3(side * .22, .065, .06))
		var start: Vector3 = f.floor_at(f.source + Vector3(side * .34, .06, .18))
		_wisp(f, sole, sole.lerp(start, .6) + Vector3(side * .26, .19, 0.),
				start, .085, f.alpha(Color("ffd695"), fade))
		f.burst(start, f.t, .37, .52, Color("d59c61"), 6)
		f.burst(f.floor_at(Vector3(side * .24, .05, .03)), f.t - .37, .32, .41,
				Color("ffca7b"), 5)
	for i: int in f.count(10):
		var p: float = (f.t - i * .034) / .49
		var at := Vector3(.21 * cos(2.8 * i), .06, 1.55 - i * .154)
		_tumble(f, f.floor_at(at), Vector3(.61 * cos(2.8 * i), 0., .56), p, i, .19)


# 13 穿林奔袭
func _pounce(f) -> void:
	var age: float = f.u - f.flight
	var rush := smoothstep(-.04, .09, f.u) * (1. - smoothstep(.0, .21, age))
	var glare := smoothstep(.31, .86, f.w) * (1. - smoothstep(.0, .13, age))
	for side: int in [-1, 1]:
		if glare > .001:
			var eye: Vector3 = f.rest("head", Vector3(.173 * side, 1.074, 1.08))
			f.glow(eye, .21, f.alpha(Color("ff5923"), glare))
			f.star(eye, glare * .113, GOLD)
		# Two staggered paw scrapes just before the sprint.
		var scrape: float = f.t - (.19 if side == 1 else .41)
		if scrape > .0 and f.u < .31:
			var start := Vector3(side * .24, .045, .61)
			var gouge := 1. - smoothstep(.02, .31, f.u)
			var cut := smoothstep(.0, .19, scrape)
			for j in range(-1, 2):
				var a: Vector3 = f.floor_at(start + SIDE * j * .085)
				var b: Vector3 = f.floor_at(start + Vector3(j * .11, .0, -.53 * cut))
				f.taper(a, b, .01, .075, f.alpha(Color("44202a"), gouge))
				f.taper(a, b, .01, .035, f.alpha(GOLD, gouge * .78))
			f.burst(f.floor_at(start - AHEAD * .46), scrape - .1, .32, .46, Color("e6ae70"), 7)
		if rush > .001:
			var tail := clampf((f.u - .22) / maxf(.001, f.flight), .0, 1.)
			var nose: Vector3 = f.pos + Vector3(side * .2, .78, 1.06)
			var rear: Vector3 = f.end * tail + Vector3(side * .39, .48, -.52)
			var shoulder := rear.lerp(nose, .64) + Vector3(side * .54, .54, .32)
			_wisp(f, rear, shoulder, nose, .16 * rush, f.alpha(Color("ec5633"), .7 * rush))
			_wisp(f, rear, shoulder, nose, .047 * rush, f.alpha(IVORY, rush))
			var low := Vector3(.0, -.29, -.25)
			_wisp(f, rear + low, shoulder + low, nose + low, .047, f.alpha(GOLD, rush))
			var flank: Vector3 = f.pos + Vector3(side * .48, .14, .36)
			f.taper(flank - AHEAD * 1.54, flank, .004, rush * .083, f.alpha(GOLD, rush))

	if f.u >= 0.:
		for i: int in f.count(14):
			var q := (i * 7 % 15) / 15.
			var at: Vector3 = f.end * q + Vector3(.39 * cos(i * 2.7), .06, .14)
			var p: float = (f.u - q * f.flight) / .42
			_tumble(f, f.floor_at(at), Vector3(cos(i * 2.7) * .67, 0., -.55), p, i, .21)
		for side: int in [-1, 1]:
			f.burst(f.floor_at(f.end + Vector3(side * .31, .06, .4)), age, .32, .58,
					Color("d38b4b"), 8)
		_impact(f, f.target + UP * .72, age, Color("ff7336"), 1.15)


# Continuous swept surface in radial coordinates. Its thickness and pointed
# ends follow progress along the visible portion, even as the tail dissolves.
func _cut(f, age: float, reach: float, angle: float, y: float, slope: float,
		width: float, tint: Color, inner: Color) -> void:
	if age <= 0. or age >= .37:
		return
	var leading := clampf(age / .18, 0., 1.)
	var trailing := smoothstep(.135, .37, age)
	var fade := 1. - smoothstep(.15, .37, age)
	var upper := Vector3.ZERO
	var lower := Vector3.ZERO
	var edge := Vector3.ZERO
	var n: int = 14 + f.quality * 4
	for i in n + 1:
		var p := float(i) / n
		var s := lerpf(trailing, leading, p)
		var d: Vector3 = f.dir(deg_to_rad(angle * (s - .5)))
		var curve := (4. * p * (1. - p)) * (.68 + p * .64)
		var extent := width * curve * fade
		var ridge := d * reach + UP * (y + slope * (.5 - s) + sin(PI * s) * .12)
		var underside := ridge - d * extent + UP * extent * .27
		# A shared cross-section removes the sawtooth gaps that appear when
		# broad ribbons are drawn as independent camera-facing line segments.
		var tangent := UP.cross(d) * (reach * deg_to_rad(angle))
		tangent += UP * (.12 * PI * cos(PI * s) - slope)
		var lip := tangent.cross(f._view).normalized() * extent * .32
		if i:
			f.quad(upper, lower, underside, ridge, f.alpha(inner, .56 * fade))
			f.quad(upper + edge, ridge + lip, ridge - lip, upper - edge, f.alpha(tint, fade))
			f.quad(upper + edge * .3, ridge + lip * .3, ridge - lip * .3,
					upper - edge * .3, f.alpha(IVORY, fade))
		upper = ridge
		lower = underside
		edge = lip
	if age < .18:
		f.glow(upper, width * 1.85, f.alpha(tint, .83))
		f.star(upper, .13, IVORY)


# 14 回首裂爪
func _rake(f) -> void:
	if f.u < .04:
		var paw: Vector3 = f.anchor("hand.R", Vector3(-.24, .17, .53))
		var light := smoothstep(.38, .94, f.w) * (1. - smoothstep(.0, .04, f.u))
		f.glow(paw, .47, f.alpha(Color("ff5136"), light * .87))
		for j in range(-1, 2):
			var base := paw + SIDE * j * .105
			var tip := base + Vector3(-.09, .135, .29) * light
			f.shard(base, tip, light * .053, GOLD)
			f.star(tip, light * .074, IVORY)
	f.rake.sample(f)
	# Short chips pull off the three edges, even on a miss.
	for i in f.count(16):
		var u := .18 + .76 * fmod(i * .618, 1.)
		var p: float = (f.u + .035 - .08 * u) / (.18 + .048 * (i % 5))
		if p <= 0. or p >= 1.: continue
		var origin: Vector3 = f.rake.path(u, i % 3 - 1)
		var drift := SIDE * (.3 + .61 * u) + AHEAD * (.15 + .47 * sin(i * 4.))
		var point := origin + drift * p + UP * p * (.95 * sin(i * 2.4) - .78 * p)
		f.taper(point - drift * (.25 * (1. - p)), point, .006, .062 * (1. - p),
			f.alpha(GOLD if i % 3 else Color("ff4527"), 1. - p * p))


# 15 朽枝横抡
func _bough(f) -> void:
	var arm: Vector3 = f.anchor("forearm.R", Vector3(-1.01, 1.55, -.21))
	if f.u < .12:
		var lift := smoothstep(.06, .67, f.w) * (1. - smoothstep(.0, .12, f.u))
		f.glow(arm, .65, f.alpha(GOLD, lift * .67))
		for i in 3:
			var a: float = 2.094 * i + f.t * 4.
			var point: Vector3 = arm + f.dir(a) * .34 + UP * sin(2. * a) * .24
			f.leaf(point, f.dir(a + PI * .5), lift * .25, GOLD)
			_wisp(f, point, arm + f.dir(a - .7) * .6, arm + f.dir(a - 1.5) * .37,
					lift * .046, f.alpha(GOLD, lift))
	_cut(f, f.u, 2.6, 130., 1., .52, .52, Color("f49739"), BARK)
	_cut(f, f.u - .028, 2.22, 130., .92, .45, .097, GOLD, Color("99a533"))
	_cut(f, f.u - .047, 1.84, 130., .8, .42, .067, Color("ffc27f"), BARK)
	# Lift bark flakes and individual leaves as the moving limb passes them.
	for i: int in f.count(23):
		var q := (i * 13 % 23) / 23.
		var a := deg_to_rad(-65. + 130. * q)
		var d: Vector3 = f.dir(a)
		var tangent: Vector3 = f.dir(a + PI * .5)
		var at := d * (1.69 + .17 * (i % 5)) + UP * (1.28 - .45 * q)
		var p: float = (f.u - .18 * q) / (.49 + .08 * (i % 4))
		var drift := tangent * (1.08 + .34 * sin(i)) + d * .32
		if i % 3:
			_tumble(f, at, drift, p, i, .26)
		elif p >= .0 and p < 1.:
			var chip := at + drift * p + UP * p * (.72 - 1.52 * p)
			f.shard(chip, chip + tangent * .31 + UP * .15 * sin(12. * p),
					.063 * (1. - p), Color("e19654"))
	_impact(f, f.target + UP, f.u - .09, GOLD, 1.2)


# 16 走根裂土
# Each shoot bends once, forks, then sinks. The outer roots and the central
# hook fit a 1.4 m wide, 0.55 m tall crest. The cracks outlive the crest.
func _roots(f) -> void:
	if f.u < .15:
		var decay := 1. - smoothstep(.0, .15, f.u)
		var chest: Vector3 = f.anchor("spine", Vector3(0., .94, -.08))
		for side: int in [-1, 1]:
			var prev := chest + Vector3(side * .28, .91, .38)
			for j in 8:
				var point := chest + Vector3(side * (.24 + .1 * sin(2.4 * j)),
						.72 - j * .225, .54 + sin(.64 * j) * .13)
				var light := smoothstep(.09 * j, .09 * j + .21, f.w) * decay
				var tip := prev.lerp(point, light)
				f.taper(prev, tip, .078, .055, f.alpha(Color("ff7419"), light))
				f.line(prev, tip, .026, f.alpha(IVORY, light))
				f.glow(tip, .21, f.alpha(GOLD, light * .67))
				if j % 3 == 1:
					f.taper(tip, tip + Vector3(side * .18, .14, 0.), .046, 0.,
							f.alpha(GOLD, light))
				prev = point

	var length_m: float = f.end.z
	if length_m <= 0.:
		return
	for i: int in f.count(18):
		var q := float((i * 7) % 18) / 18.
		var p: float = (f.t - .34 - .47 * q) / .48
		var point: Vector3 = f.floor_at(Vector3(.46 * sin(4.7 * i), .05, length_m * q))
		_tumble(f, point, Vector3(.1 * cos(i), 0., .25), p, i, .204)
	if f.u < .0:
		return
	var rows := ceili(length_m / .4)
	var spacing := length_m / rows
	for row in rows:
		var z := spacing * (row + 1)
		var age: float = f.u - z / 5.
		if age < -.08 or age > .64:
			continue
		var center := Vector3(.08 * sin(row * 2.1), .043, z - spacing * .54)
		var seam := (1. - smoothstep(.18, .64, age)) * smoothstep(-.08, .0, age)
		var a: Vector3 = f.floor_at(center - AHEAD * spacing * .55)
		var b: Vector3 = f.floor_at(center + AHEAD * spacing * .54)
		f.taper(a, b, .22, .12, f.alpha(Color("42242a"), seam))
		for branch in range(-1, 2):
			var lift := smoothstep(-.08, .0, age) * (1. - smoothstep(.03, .29, age))
			var sway := sin(row * 2.2 + branch)
			var base := Vector3(branch * .34 + .074 * sway, .038, z - spacing * .93)
			var tip := Vector3(.55 * branch + .106 * sway, .038, z)
			tip.z -= .127 * absf(branch) * (.51 + .49 * sway)
			if branch:
				var fork: Vector3 = f.floor_at(base + AHEAD * spacing * (.48 + .31 * sway))
				f.taper(a, fork, .113, .072, f.alpha(Color("382330"), seam))
				f.taper(fork, f.floor_at(tip), .074, .005, f.alpha(Color("382330"), seam))
				f.taper(fork, f.floor_at(tip), .05, .0, f.alpha(GOLD, lift))
			if lift <= .001:
				continue
			var height := .51 if branch == 0 else .36 + .068 * cos(row * 1.7 + branch)
			var bend := base.lerp(tip, .48) + SIDE * (.089 * cos(row + branch))
			var root: Vector3 = f.floor_at(base)
			var knee: Vector3 = f.floor_at(bend) + UP * height * lift * .71
			var crown: Vector3 = f.floor_at(tip) + UP * height * lift
			var radius := lift * (.143 if branch == 0 else .107)
			f.shard(root, knee, radius, Color("974825"))
			f.shard(root.lerp(knee, .52), crown, radius * .79, Color("ce7434"))
			f.taper(knee + UP * (.045 * lift), crown, radius * .52, .015 * lift, IVORY)
			if branch == 0:
				f.shard(knee, crown + Vector3(.2 * sin(row * 2.2), -.076 * lift, -.12),
						radius * .46, GOLD)
				f.glow(crown, .37, f.alpha(GOLD, lift * .69))
		f.burst(f.floor_at(center), age, .32, .65, Color("ffb250"), 6)
		for i: int in f.count(3):
			var p := age / (.33 + i * .05)
			var drift := Vector3(.57 * sin(i * 2.4 + row), 0., -.24 * cos(row * i))
			_tumble(f, f.floor_at(center), drift, p, row + i, .184)
	_impact(f, f.target + UP * .34, f.u - f.flight, GOLD)


# 17 悬针俯刺
func _sting(f) -> void:
	var age: float = f.u - f.flight
	var p := clampf(f.u / maxf(.001, f.flight), 0., 1.)
	var show := smoothstep(.22, .81, f.w) * (1. - smoothstep(.8, 1.33, age))
	var pivot: Vector3 = f.rest("abdomen", Vector3(.0, .76, -.11))
	var floor_point: Vector3 = f.floor_at(f.end + UP * .054)
	var needle: Vector3 = f.rest("abdomen", Vector3(.0, .65, -.05))
	needle += Vector3(0., -.13, .16) * show
	needle = needle.lerp(floor_point, p * p * p)
	if show > .001:
		f.shard(pivot, needle, .126 * show, Color("522b49"))
		f.shard(pivot.lerp(needle, .26), needle, .077 * show, VENOM)
		f.glow(needle, .39, f.alpha(VENOM, .85 * show))
		f.star(needle, show * (.14 + .05 * sin(f.t * 17.)), IVORY)
	if f.u < .0:
		# Short wing beats stop abruptly just before the dive.
		var wingbeat := (1. - smoothstep(.63, .74, f.w)) * smoothstep(.03, .18, f.w)
		for side: int in [-1, 1]:
			var root: Vector3 = f.anchor("wing.L" if side > 0 else "wing.R",
					f.pos + Vector3(side * .09, 1.55, .0))
			var high := root + Vector3(.83 * side, .52 + .18 * sin(f.t * 68.), -.31)
			_wisp(f, root, high + UP * .32, high, .077, f.alpha(IVORY, wingbeat))
			_wisp(f, root, high - UP * .41, high, .04, f.alpha(HONEY, wingbeat))
		return
	if age < .18:
		var fade := 1. - smoothstep(.0, .18, age)
		var distance := minf(f.end.z * p, 1.77) * fade
		var trail: Vector3 = needle + Vector3(.0, distance * .65, -distance)
		f.taper(trail, needle, .019, .22 * fade, f.alpha(VENOM, fade * .44))
		f.taper(trail, needle, .006, .064 * fade, f.alpha(IVORY, fade))
		for side: int in [-1, 1]:
			var edge := trail + SIDE * side * .28
			var mid := needle.lerp(edge, .44) + SIDE * side * .33
			_wisp(f, edge, mid, needle, .076, f.alpha(HONEY, fade))
			_wisp(f, edge + UP * .19, mid + UP * .28, needle, .034, f.alpha(IVORY, fade))
	_impact(f, f.target + UP * .38, age, VENOM, .88)
	if age < .0 or age > 1.35:
		return
	# Flecks of resin around the embedded sting. No persistent poison pool.
	for i: int in f.count(10):
		var q := age / (.34 + (i % 5) * .064)
		var d: Vector3 = f.dir(i * 2.4)
		if q < 1.:
			var drop := floor_point + d * (.31 + .074 * (i % 4)) * q
			drop.y += q * (1. - q) * (1.31 + .65 * sin(i))
			f.orb(drop, .065 * (1. - q * q), VENOM if i % 3 else HONEY)
		elif i % 3 == 0:
			var fleck := floor_point + d * .29
			f.taper(fleck, fleck + d * .24, .046, .003,
					f.alpha(Color("c19345"), 1. - smoothstep(.63, 1.23, age)))


# 18 振翅侧滑
# Polygonal wing ghosts and pollen drift sideways behind the hornet.
func _glide(f) -> void:
	var age: float = f.u - f.flight
	var wing := Color("96eaff")
	var beat := smoothstep(.0, .62, f.w) * (1. - smoothstep(.0, .23, age))
	if beat > .0:
		for side: int in [-1, 1]:
			var root: Vector3 = f.anchor("wing.L" if side > 0 else "wing.R",
					f.pos + Vector3(.09 * side, 1.55, .0))
			var tilt: float = -.29 * side * signf(f.end.x) * f.w + .2 * sin(f.t * 46.)
			var tip := root + Vector3(side * .91, .56 + tilt, -.36)
			var vein := root.lerp(tip, .59) - AHEAD * .28
			f.tri(root, tip, vein, f.alpha(wing, beat * .31))
			f.tri(root, tip, vein + AHEAD * .43, f.alpha(IVORY, beat * .24))
			f.line(tip, vein, .044, f.alpha(wing, beat))
			f.line(root, tip, .024, f.alpha(IVORY, beat))
			f.star(tip, .13 * beat, IVORY)
	if f.u <= .0:
		return
	for i in 4:
		var delay := i * .073
		var p: float = (f.u - delay) / .35
		if p < .0 or p >= 1.:
			continue
		var origin: Vector3 = f.floor_at(f.end * (delay / maxf(.001, f.flight)))
		var tip := origin + Vector3((-.47 - .53 * p) * signf(f.end.x), 1.88 - p * .57, -.23)
		var bend := origin + Vector3(-.24 * signf(f.end.x), 1.27 - .47 * p, -.14)
		var base := origin + Vector3(.02, 1.55, 0.)
		f.tri(base, bend, tip, f.alpha(wing, .32 * (1. - p)))
		_wisp(f, tip, bend, base, .059, f.alpha(wing, 1. - p))
	for j in range(-1, 2):
		var end: Vector3 = f.pos + Vector3(-.09, 1.52 + .17 * j, .22 * j)
		var tail := Vector3(-.48 * signf(f.end.x), 1.23 + .23 * j, .3 * j)
		var fade := 1. - smoothstep(.0, .25, age)
		var crest := end.lerp(tail, .46) + UP * (.36 + .08 * j)
		_wisp(f, end, crest, tail.lerp(end, 1. - fade), .068 * fade,
				f.alpha(wing if j else GOLD, fade))
	for i: int in f.count(13):
		var q := float((i * 7) % 13) / 13.
		var p: float = (f.u - f.flight * q) / .51
		if p < 0. or p >= 1.:
			continue
		var center: Vector3 = f.end * q + Vector3(-p * .52,
				1.48 - p * p * .83 + .28 * cos(i), .34 * sin(i * 2.4))
		f.star(center, .084 * (1. - p), GOLD if i % 3 else IVORY)


# Raven plumage. A cut silhouette on each side of the quill is still
# legible edge-on because the barbs are slightly folded around the shaft.
func _feather(f, tip: Vector3, axis: Vector3, length_m: float, roll: float, fade: float) -> void:
	if fade < .01 or length_m <= .01 or axis.is_zero_approx():
		return
	var side := axis.cross(f._view)
	if side.length_squared() < .01:
		side = axis.cross(SIDE)
	side = side.normalized().rotated(axis, roll)
	var ridge := side.cross(axis) * .039 * length_m
	var root := tip - axis * length_m
	for hand: int in [-1, 1]:
		var edge := side * hand * length_m
		var dark := INK if hand == 1 else Color("493267")
		var heel := root + axis * length_m * .16
		var last := heel
		var spine := heel
		for i in 5:
			var q := float(i + 1) * .2
			var point := heel.lerp(tip, q) + ridge * sin(PI * q)
			var barb := point + edge * (.18 * sin(PI * q))
			barb += axis * (.104 * length_m * sin(PI * q)) - ridge * sin(PI * q)
			f.quad(spine, last, barb, point, f.alpha(dark, fade))
			f.taper(last, barb, .025 * length_m, .012 * length_m, f.alpha(LILAC, fade))
			# Small notches cut back into the silhouette between larger vanes.
			last = barb.lerp(point, .39 if i == (2 + hand) else .04)
			spine = point
	f.taper(root, tip, .046 * length_m, .008, f.alpha(LILAC, fade))


# 19 丧钟落羽
func _knell(f) -> void:
	var beak: Vector3 = f.rest("head", Vector3(0., .96, .924))
	var start: Vector3 = f.muzzle
	var finish: Vector3 = f.aim
	var axis := start.direction_to(finish)
	var age: float = f.u - f.flight

	# Two calls, each a broken pressure wave lifted from the beak.
	for i in 2:
		var q: float = (f.t - .08 - .334 * i) / .32
		if q < .0 or q >= 1.:
			continue
		var center := beak + AHEAD * (.12 + .53 * q)
		var radius := (.08 + .49 * q) * (1. + .29 * i)
		var last := center + SIDE * radius
		for j in range(1, 23):
			var a := TAU * j / 22.
			var next := center + (SIDE * cos(a) + UP * sin(a)) * radius
			if j % 11 < 9:
				f.taper(last, next, .04 * (1. - q), .066 * (1. - q),
						f.alpha(LILAC, 1. - q * q))
			last = next
		f.star(beak, .21 * (1. - q), LILAC)

	if f.u < .0:
		var draw := smoothstep(.29, .91, f.w)
		var tip := (beak + AHEAD * .25).lerp(start, smoothstep(.56, .94, f.w))
		var quill := Vector3(.08, -.81, .57).normalized().slerp(axis, draw)
		f.glow(tip, .52, f.alpha(Color("b157ff"), draw * .84))
		_feather(f, tip, quill, .91 * draw, .38, draw)
		for i: int in f.count(9):
			var q: float = (f.w - i * .034) / .72
			if q < .0 or q >= 1.:
				continue
			var d := Vector3(cos(3.7 * i + q), sin(3.7 * i + q), .0)
			var point := tip + d * (.82 * (1. - q))
			f.shard(point, point - d * .16, .045 * sin(PI * q), Color("a977e4"))
		return

	if age < .19:
		var progress := clampf(f.u / maxf(.001, f.flight), .0, 1.)
		var tip := start.lerp(finish, progress)
		var fade := 1. - smoothstep(.0, .19, age)
		var span := minf(2.16, start.distance_to(tip)) * fade
		var tail := tip - axis * span
		for side: int in [-1, 1]:
			var offset := Vector3(.26 * side, side * .14, .0)
			var mid := tip.lerp(tail, .6) - offset * 1.43
			_wisp(f, tip, mid, tail + offset, .23 * fade, f.alpha(INK, fade * .77))
			_wisp(f, tip, mid + UP * .13, tail + offset, .042 * fade, f.alpha(LILAC, fade))
		for i: int in f.count(8):
			var q := float(i + 1) / 9.
			var d := Vector3(cos(i * 2.4), sin(i * 2.4 + f.t * 6.), .0)
			var pos := tip.lerp(tail, q) + d * (.17 + .13 * q)
			f.leaf(pos, axis + d * .27, .16 * fade, LILAC if i % 3 == 1 else INK)
		if age <= .0:
			f.glow(tip - axis * .37, .65, Color("be73ffb2"))
			_feather(f, tip, axis, 1.11, .16 + .49 * sin(f.u * 10.), 1.)
			f.star(tip, .14, IVORY)
	_impact(f, finish, age, LILAC)


# 20 啄影回掠
# The old position is fixed. The ink splash and feathers are environmental
# fallout and never jump to the dodging actor on a miss.
func _swoop(f) -> void:
	var age: float = f.u - f.flight
	var beak: Vector3 = f.rest("head", Vector3(0., .955, .917))
	if f.u < .0:
		var fold := smoothstep(.13, .86, f.w)
		f.glow(beak, .39, f.alpha(LILAC, fold * .8))
		f.star(beak, fold * .173, IVORY)
		for side: int in [-1, 1]:
			var wing: Vector3 = f.rest("wrist.L" if side > 0 else "wrist.R",
					Vector3(side * 1.3, 1.14, .05))
			var end := beak + Vector3(side * .16, .02, -.18)
			var bend := wing.lerp(end, .51) + Vector3(side * .39, -.46, .14)
			_wisp(f, wing, bend, end, .107 * fold, f.alpha(INK, fold))
			_wisp(f, wing, bend - UP * .12, end, .049 * fold, f.alpha(LILAC, fold))
		return
	if age < .25:
		var fade := 1. - smoothstep(.0, .25, age)
		var p := clampf(f.u / maxf(.001, f.flight), 0., 1.)
		var reach := minf(p * f.end.z, 2.26) * fade
		for side: int in [-1, 1]:
			var wing: Vector3 = f.rest("wrist.L" if side > 0 else "wrist.R",
					Vector3(side * 1.19, 1.17, .04))
			for j in 3:
				var front := wing.lerp(beak, .27 * j)
				var tail := front + Vector3(side * (.43 - .1 * j), reach * .49, -reach)
				var bend := front.lerp(tail, .52) + Vector3(side * .19, -.37, .0)
				_wisp(f, front, bend, tail, .32 * fade, f.alpha(INK, .84 * fade))
				_wisp(f, front, bend + UP * .16, tail, .059 * fade,
						f.alpha(LILAC if j == 0 else Color("9b78d8"), fade))
		var center: Vector3 = f.pos + UP * .79
		f.glow(center, .62, f.alpha(Color("b679ff"), fade * .57))
	if age < .0 or age >= .91:
		return
	var origin: Vector3 = f.floor_at(f.end + UP * .052)
	var radius := 1.1 * smoothstep(-.02, .136, age)
	var intensity := 1. - smoothstep(.085, .44, age)
	if intensity > .0:
		for i in 12:
			var a := TAU * i / 12. + .16 * sin(i * 2.4) + .75 * age
			var reach := radius * (.86 + .14 * sin(3.71 * i))
			var point: Vector3 = f.floor_at(f.end + f.dir(a + .39) * reach + UP * .054)
			var left: Vector3 = f.floor_at(f.end + f.dir(a - .22) * reach * .54 + UP * .05)
			var right: Vector3 = f.floor_at(f.end + f.dir(a + .32) * reach * .48 + UP * .05)
			f.quad(origin, left, point, right, f.alpha(INK, intensity * .92))
			_wisp(f, left, left.lerp(point, .53) + UP * (.09 + .09 * cos(i * 1.9)),
					point, .067 * intensity, f.alpha(LILAC, intensity))
			if i % 3 == 0:
				f.arc(f.end + UP * .063, radius, .039 * intensity, a, a + .73,
						f.alpha(LILAC, intensity))
	for i: int in f.count(11):
		var p := age / (.59 + (i % 3) * .14)
		if p > 1.:
			continue
		var d: Vector3 = f.dir(i * 2.4 + .48 * p)
		var tip := origin + d * (.35 + .95 * (1. - pow(1. - p, 4.)))
		tip.y += p * (1. - p) * (2.47 + 1.4 * sin(i * 1.5))
		var axis := (d * .79 + UP * (.91 - 1.23 * p)).normalized()
		_feather(f, tip, axis, .38 + .10 * sin(i * 2.3), i + 5. * p, 1. - smoothstep(.39, 1., p))
	_impact(f, f.target + UP * .64, age, LILAC)

