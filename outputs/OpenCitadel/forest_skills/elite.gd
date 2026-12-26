extends RefCounted
## 精英怪物 21–32. All motion is sampled from local cast time, including
## loose leaves, silk tension, hatching, the traveling wave and the ward.

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const O := Vector3.ZERO
const CREAM := Color("fff8d6")
const BARK := Color("583032")
const SCARLET := Color("eb5032")
const COPPER := Color("ff953d")
const MOSS := Color("afce51")
const LIME := Color("d5ff54")
const VIOLET := Color("674082")
const SILK := Color("e1fdff")
const BLUE := Color("8dd3ef")
const SLATE := Color("636277")
const DUST := Color("d89558")
const AMBER := Color("ffb433")
const GOLD := Color("ffcf59")
const JADE := Color("5cd9be")


func draw(f) -> void:
	match f.id:
		21: _tusks(f)
		22: _charge(f)
		23: _whip(f)
		24: _pincers(f)
		25: _web(f)
		26: _hatch(f)
		27: _smash(f)
		28: _fault(f)
		29: _throw(f)
		30: _bolt(f)
		31: _ward(f)
		32: _wreath(f)


func _impact(f, age: float, color: Color) -> void:
	if not f.hit or age < 0. or age >= .37:
		return
	var point: Vector3 = f.target + Y * .74 + f._view * .41
	var k := 1. - smoothstep(.02, .21, age)
	f.glow(point, .82, f.alpha(color, .85 * k))
	f.star(point, .32 * k, CREAM)
	f.burst(point, age, .37, .96, color, 14)


# A sliver of reflected light along the outer edge keeps the silhouette
# readable against light ground without an emissive postprocess.
func _blade(f, a: Vector3, b: Vector3, da: Vector3, db: Vector3, tint: Color, edge: Color, fade: float) -> void:
	f.quad(a + da, b + db, b, a, f.alpha(tint, .68 * fade))
	f.quad(a + da * .44, b + db * .44, b, a, f.alpha(edge, .86 * fade))
	f.taper(a, b, da.length() * .21, db.length() * .21, f.alpha(CREAM, fade))
	f.line(a + da * 1.17, b + db * 1.17, .019 * fade, f.alpha(edge, .84 * fade))


# 21 獠牙挑击. A low scrape resolves into two upward hooks.
func _tusks(f) -> void:
	var u: float = f.u
	if u < 0.:
		f.warn(O, 2.3, f.w, COPPER, 100.)
	if u >= .43:
		return
	for side: float in [-1., 1.]:
		var tooth: Vector3 = f.rest("boar_head", Vector3(.415 * side, .90, 1.18))
		var heat := smoothstep(.04, .59, f.t) * (1. - smoothstep(.0, .27, u))
		f.glow(tooth, .47, f.alpha(COPPER, .8 * heat))
		f.star(tooth, .15 * heat, CREAM)
		var soil := Vector3(.41 * side, .055, 1.32)
		f.burst(soil, u + .13, .38, .7, DUST, 8)
		if u <= -.1:
			continue
		var head := 1. - pow(1. - clampf((u + .1) / .31, 0., 1.), 1.63)
		var tail := smoothstep(.01, .44, u)
		var fade := 1. - smoothstep(.18, .43, u)
		var prev := O
		var old_cut := O
		for i in 17:
			var q := i / 16.
			var h := lerpf(tail, head, q)
			var a := h * 2.79 - 1.42
			var p := Vector3(side * (.49 + .54 * h), 1.15 + 1.07 * sin(a), 1.18 + .978 * cos(a))
			var cut := Vector3(-.57 * side, -sin(a), -cos(a)) * (.478 * sin(PI * q) * fade)
			if i:
				_blade(f, prev, p, old_cut, cut, SCARLET, COPPER, fade)
			prev = p
			old_cut = cut
		f.glow(prev, .41, f.alpha(COPPER, .7 * fade))
		f.star(prev, .17 * fade, CREAM)
		for i: int in f.count(6):
			var age := clampf((u + .055 - .022 * i) / .52, 0., 1.)
			var drift := Vector3(side * (.64 + .255 * (i % 3)), 0., .27 + .195 * (i % 4))
			var p := soil + drift * age + Y * sin(PI * age) * (.47 + .12 * i)
			f.leaf(p, drift + Y * cos(age * 12.), .248 * sin(PI * age), MOSS if i % 2 else COPPER)
	_impact(f, u, COPPER)


# 22 荆棘冲阵. Each knock cuts one furrow. Flying dirt is emitted at a
# fixed world location when the hooves reach it, so it stays behind.
func _charge(f) -> void:
	var u: float = f.u
	var length_m: float = f.end.z
	if u < 0.:
		f.lane(Z * (length_m * .5), 2.2, length_m, f.w, SCARLET)
	var saddle: Vector3 = f.rest("weapon_socket", Vector3(-.43, .94, -.12))
	for side: float in [-1., 1.]:
		var beat: float = f.t - (.24 if side < 0. else .77)
		if beat < 0.:
			continue
		if beat < .31:
			var life := 1. - beat / .31
			f.ring(saddle, .14 + .54 * (1. - life), .09 * life, f.alpha(COPPER, life))
			f.star(saddle, .37 * life, CREAM)
			f.burst(saddle, beat, .24, .54, GOLD, 8)
		var start := Vector3(.47 * side, .061, 0.)
		for i in 16:
			var a := start + Z * length_m * i / 16.
			var b := a + Z * length_m / 16.
			var growth := clampf(beat / .31 * 16. - i, 0., 1.)
			# Without a preview, only leave tracks behind the rider.
			if not f.telegraphs:
				growth = clampf(u / maxf(.001, f.flight) * 16. - i, 0., 1.)
			if growth <= 0.:
				break
			var age: float = u - f.flight * i / 16.
			var k := 1. - smoothstep(.27, .9, age)
			if k <= 0.:
				continue
			var end: Vector3 = f.floor_at(a.lerp(b, growth))
			var base: Vector3 = f.floor_at(a)
			var lip := X * side * (.13 + .052 * sin(i * 4.21)) - Z * .10
			f.taper(base, end, .14, .09, f.alpha(BARK, .93 * k))
			f.tri(base, end, end + lip, f.alpha(DUST, k * .82))
			f.line(base, end, .039, f.alpha(COPPER, k if age < .05 else .44 * k))
			if age >= 0. and age < .52:
				var p := age / .52
				var dir := Vector3(.52 * side, 0., -.35)
				var chip := base + dir * p + Y * (.29 + .21 * cos(i * 1.62)) * sin(PI * p)
				f.shard(chip, chip + (X * side + Y * sin(11. * p)) * .21, .092 * (1. - p), DUST)
				f.glow(chip, .46 + .19 * p, f.alpha(DUST, .39 * (1. - p)))
				if i % 3 == 0:
					f.leaf(chip + Y * .25, dir + Y * cos(13. * p), .28 * sin(PI * p), MOSS)
		if u < 0. or u >= f.flight + .2:
			continue
		var power := 1. - smoothstep(f.flight, f.flight + .2, u)
		var nose: Vector3 = f.pos + Vector3(.41 * side, .7, 1.26)
		f.glow(nose, .56, f.alpha(COPPER, power * .92))
		var prev := nose
		for j in range(1, 10):
			var p := j / 9.
			var tip := nose + Vector3(.58 * side * sin(p * 2.17), .43 * sin(p * 3.), -2.6 * p)
			f.taper(prev, tip, (.245 - p * .21) * power, (.21 - p * .21) * power, SCARLET)
			f.line(prev, tip, .058 * power * (1. - p), CREAM)
			if j % 2 == 1:
				f.shard(tip, tip + Vector3(.095 * side, .26, -.27) * power, .085 * power, COPPER)
			prev = tip
		for j: int in f.count(7):
			var p := fposmod(u * 3.71 + .38 * j, 1.)
			var tip: Vector3 = f.pos + Vector3(side * (.72 + .1 * (j % 4)), .28 + .21 * j, .84 - 1.6 * p)
			f.taper(tip, tip - Z * (.36 + p * 1.5), .047 * power * sin(PI * p), 0., GOLD)
	_impact(f, u - f.flight, COPPER)


# 23 回马棘鞭. The warning hedge is behind the rider. The tip sweeps
# across its arc, flicks back and then draws slack into the hand.
func _whip(f) -> void:
	var u: float = f.u
	const SPAN := 1.3962634 # 80° either side of the rear
	if u < 0.:
		f.warn(O, 3., f.w, SCARLET, 160., 180.)
	if u < .36:
		var fade := 1. - smoothstep(.06, .36, u)
		var last := O
		for i in 25:
			var a := PI + SPAN * (i / 12. - 1.)
			var d: Vector3 = f.dir(a)
			var power := smoothstep(i * .019, i * .019 + .28, f.t) * fade
			var p: Vector3 = f.floor_at(d * 2.69 + Y * (.064 + .062 * power * (1. + sin(i * 1.57))))
			if i:
				f.line(last, p, .085 * power, BARK)
				f.line(last, p, .039 * power, SCARLET)
			if i % 2:
				f.shard(p, p + (d * .23 + Y * .38) * power, .114 * power, COPPER)
			last = p
	if u < -.48 or u >= 1.47:
		return
	var hand: Vector3 = f.anchor("weapon_socket", Vector3(-.43, 1.37, .01))
	var swing := smoothstep(-.113, .113, u)
	var reel := smoothstep(.19, 1.47, u)
	var power := smoothstep(-.48, -.1, u) * (1. - reel)
	var angle := PI + SPAN * (1. - 2. * swing)
	angle += .72 * sin(3. * PI * reel) * (1. - reel)
	if u > -.11 and u < .4:
		var tail := smoothstep(-.04, .395, u)
		var fade := 1. - smoothstep(.12, .4, u)
		var prev := O
		var cut := O
		for i in 21:
			var q := i / 20.
			var a := PI + SPAN * (1. - 2. * lerpf(tail, swing, q))
			var d: Vector3 = f.dir(a)
			var edge := d * 2.95 + Y * (.86 + .27 * cos(a * 3.))
			var inner := -(d * .66 + Y * .11) * sin(PI * q)
			if i:
				_blade(f, prev, edge, cut, inner, SCARLET, COPPER, fade)
			prev = edge
			cut = inner
	var old := hand
	for i in range(1, 19):
		var p := i / 18.
		var drag := sin(PI * p) * (.45 + .27 * sin(u * 8. + p * 4.))
		var d: Vector3 = f.dir(angle - drag)
		var tip := hand.lerp(d * 2.91 + Y * (.86 + .27 * cos(angle * 3.)), p * power)
		tip.y += (.19 * sin(p * 12. - 10. * u) - .24 * reel) * sin(p * PI) * power
		var thick := (.17 - .096 * p) * power
		f.line(old, tip, thick, BARK)
		f.line(old, tip, thick * .36, COPPER)
		if i % 2:
			var thorn := (d * .08 + Vector3(d.z, 1., -d.x) * .22) * power
			f.shard(tip, tip + thorn, .092 * power, SCARLET)
			f.leaf(tip - .45 * thorn, -thorn, .25 * power, MOSS)
		old = tip
	f.star(old, .25 * power, CREAM)
	f.glow(old, .52, f.alpha(SCARLET, .86 * power))
	_impact(f, u, COPPER)


# 24 双螯合剪. Two separate edges converge at one shared contact.
func _pincers(f) -> void:
	var u: float = f.u
	if u < 0.:
		f.warn(O, 2.2, f.w, LIME, 90.)
	if u >= .32:
		_impact(f, u, LIME)
		return
	for side: float in [-1., 1.]:
		var root: Vector3 = f.rest("leg1.L" if side > 0. else "leg1.R", Vector3(.79 * side, .32, 1.32))
		var open := smoothstep(.02, .62, f.w)
		var power := open * (1. - smoothstep(.06, .32, u))
		var pinch := smoothstep(-.135, .084, u)
		var prev := root
		var cut := O
		for i in 15:
			var q := i / 14.
			var a: float = lerpf(.765, -.565, lerpf(smoothstep(-.03, .32, u), pinch, q))
			var dir: Vector3 = f.dir(side * a)
			var tip := dir * 2.16 + Y * (.886 + side * .1 - a * .77)
			var edge := root.lerp(tip, open)
			var inner := (-dir * .37 - Y * .156) * sin(PI * q) * power
			if i > 0 and u >= -.135 and u < .32:
				_blade(f, prev, edge, cut, inner, VIOLET, LIME, power)
			cut = inner
			prev = edge
		var elbow := root.lerp(prev, .51) + X * side * .27 + Y * .16
		f.shard(root, elbow, .14 * power, VIOLET)
		f.shard(elbow, prev, .116 * power, LIME)
		f.taper(elbow, prev, .052 * power, 0., CREAM)
		f.glow(prev, .44, f.alpha(LIME, power * .78))
		f.star(prev, .147 * power, CREAM)
		for i: int in f.count(5):
			var p := fposmod(f.t * 2.54 + .35 * i, 1.)
			var drop := prev + Vector3(side * .045 * i, -p * p * (prev.y - .04), .08 * sin(7. * p + i))
			f.orb(drop, .057 * power * sin(PI * p), LIME)
	_impact(f, u, LIME)


# 25 织网封径. Silk launches from the fangs to the two breakable knots.
# Three connected orb webs span the exact 4.5 × 1.2 m footprint.
func _web(f) -> void:
	var u: float = f.u
	var center: Vector3 = f.end
	if u >= 4.32:
		return
	var fade := 1. - smoothstep(4., 4.32, u)
	if u < 0.:
		f.lane(center, 4.5, 1.2, f.w, BLUE)
	else:
		var reach := smoothstep(-.14, .08, u) * fade
		for j in range(-1, 2):
			var hub: Vector3 = f.floor_at(center + X * j * 1.5 + Y * .113)
			var prev := O
			for i in 13:
				var a := TAU * i / 12.
				var x := clampf(1.42 * sin(a), -1., 1.)
				var z := clampf(1.42 * cos(a), -1., 1.)
				var rim: Vector3 = f.floor_at(center + X * (1.5 * j + x * .75) + Z * (.6 * z) + Y * .081)
				var p := hub.lerp(rim, reach)
				if i > 0:
					f.tri(hub, prev, p, f.alpha(BLUE, .15 * reach))
					f.line(hub, p, .062 * fade, f.alpha(VIOLET, .79))
					f.line(hub, p, .03 * fade, SILK)
					for k in range(1, 4):
						var b := k / 3.
						var l := hub.lerp(prev, b)
						var r := hub.lerp(p, b)
						var mid := l.lerp(r, .5).lerp(hub, .16 if k < 3 else .05)
						var width := (.019 + .004 * k) * fade
						f.line(l, mid, width, SILK)
						f.line(mid, r, width, SILK)
						if (i + j + k) % 5 == 0:
							var dew := sin(a + j * 1.5 - u * 4.32 + k)
							f.star(mid, (.07 + .047 * dew) * fade, CREAM)
				prev = p
			f.orb(hub, .074 * fade, SILK)
		for side: float in [-1., 1.]:
			var edge: Vector3 = center + Z * .6 * side + Y * .07
			var prev: Vector3 = f.floor_at(edge - X * 2.25 * reach)
			for i in range(1,13):
				var point: Vector3 = f.floor_at(edge + X * (i/12.-.5) * 4.5 * reach)
				f.line(prev,point,.047*fade,BLUE)
				prev=point
			for end_side: float in [-1., 1.]:
				var knot: Vector3 = f.floor_at(center + X * 2.25 * end_side + Y * .27)
				var corner:Vector3 = f.floor_at(edge + X * 2.25 * end_side * reach)
				f.line(corner, knot, .035 * fade, SILK)
				f.line(corner, knot - X * .73 * end_side, .024 * fade, SILK)
	for side: float in [-1., 1.]:
		var knot: Vector3 = f.floor_at(center + X * 2.25 * side + Y * .27)
		var power := smoothstep(.07, .54, f.w) * fade
		if u < .21:
			var fang: Vector3 = f.anchor("fang.L" if side > 0. else "fang.R", Vector3(.15 * side, .51, .78))
			var prev := fang
			var range_k := smoothstep(0., .36, f.w)
			var pull := 1. - smoothstep(-.13, .21, u)
			for i in range(1, 13):
				var p := range_k * i / 12.
				var silk := fang.lerp(knot, p) + Y * sin(PI * p) * (.11 + .52 * (1. - power))
				f.line(prev, silk, .042 * pull, SILK)
				prev = silk
			f.star(prev, .125 * pull, CREAM)
		f.glow(knot, .53 * power, f.alpha(BLUE, .8 * power))
		f.orb(knot, .195 * power, BLUE)
		for j in 3:
			var axis: Vector3 = f.dir(j * PI / 3. + f.t)
			var top := knot + Y * .255 * power
			var base := knot - Y * .214 * power
			for s: float in [-1., 1.]:
				var mid := knot + axis * s * .237 * power
				f.line(base, mid, .057 * power, SILK)
				f.line(top, mid, .044 * power, SILK)
		f.star(knot + Y * .116, power * (.145 + .057 * sin(6.3 * f.t)), CREAM)
		f.burst(knot, u, .4, .59, SILK, 7)


# 26 裂囊孵化. The two sacs detach in order. The six shell sections
# separate along the same ribs that light up during the incubation.
func _hatch(f) -> void:
	var u: float = f.u
	if u < -.45 and not f.telegraphs: return
	var sac: Vector3 = f.rest("abdomen", Vector3(.415*f.sac_side, 1.29, -.485))
	var nest: Vector3 = f.floor_at(f.end + Y * .055)
	var age := u - 2.5
	if age >= .64:
		return
	var fade := 1. - smoothstep(.04, .64, age)
	var heat := smoothstep(.04, .67, f.w)
	var incubate := clampf(u / 2.5, 0., 1.)
	var pulse := .5 + .5 * sin(6. * u + 5. * u * incubate)
	var show_nest: bool = u >= 0. or f.telegraphs
	if show_nest:
		for i in 6:
			var a := TAU * i / 6. + .024
			var glow := smoothstep(.025 * i, .26 + .025 * i, f.w) * fade
			f.arc(f.end + Y * .05, .96, .099, a, a + .97, f.alpha(VIOLET, glow))
			f.arc(f.end + Y * .058, .914, .044, a, a + .97, f.alpha(SILK, glow))
			var petal: Vector3 = f.dir(a + .49)
			f.leaf(nest + petal * .715, petal, .26 * glow, LIME)
			if u >= 0.:
				var progress := clampf(incubate * 6. - i, 0., 1.)
				if progress > 0.:
					f.arc(f.end + Y * .057, 1.05, .071 * fade, a, a + progress * .97, LIME)
	if u < -.45:
		f.glow(sac + Y * .3, .95, f.alpha(LIME, .96 * heat))
		f.star(sac + Y * .418, .257 * heat, CREAM)
		for i in 3:
			var a: float = i * TAU / 3. + f.t * 3.
			f.arc(sac + Y * .18, .53, .036 * heat, a, a + 1.09, CREAM)
		return
	var p := clampf(1. + u / .45, 0., 1.)
	var squash := .16 * sin(23. * u) * (1. - smoothstep(.0, .29, u)) if u > 0. else 0.
	var pos := sac.lerp(nest + Y * .46, p) + Y * (4.1 * p * (1. - p) - squash)
	pos.x += .044 * sin(u * 28.) * incubate * incubate
	var radius := .443 + .046 * pulse * incubate + squash * .66
	var height := .48 - squash + .036 * incubate
	var split := smoothstep(-.025, .31, age)
	if show_nest:
		f.ring(f.end + Y * .038, .384 * fade * p, .384, Color("17132a83"))
		f.glow(pos, 1.09, f.alpha(LIME, (.34 + .35 * pulse + .3 * split) * fade))
	f.orb(pos, .37 * (1. - split), Color("83bc75"))
	for i in 6:
		var a := i * TAU / 6.
		var da: Vector3 = f.dir(a)
		var db: Vector3 = f.dir(a + TAU / 6.)
		var radial: Vector3 = f.dir(a + PI / 6.)
		var offset := radial * split * (.43 + .13 * sin(i)) + Y * (.56 * sin(PI * split) - .27 * split)
		var base := pos + offset - Y * height * .92
		var top := pos + offset + Y * height * (1. - 1.56 * split) + radial * .46 * split
		var left := pos + da * radius + offset
		var right := pos + db * radius + offset
		var lower_a := left.lerp(base, .66) + da * .155
		var lower_b := right.lerp(base, .66) + db * .155
		var upper_a := left.lerp(top, .57) + da * .119
		var upper_b := right.lerp(top, .57) + db * .119
		var tint := Color("acf09a").lerp(CREAM, .54 * pulse * incubate)
		f.tri(base, lower_a, lower_b, f.alpha(Color("4c796d"), .81 * fade))
		f.quad(lower_a, left, right, lower_b, f.alpha(Color("71ae86"), .74 * fade))
		f.quad(left, upper_a, upper_b, right, f.alpha(tint, .72 * fade))
		f.tri(upper_a, top, upper_b, f.alpha(tint.lightened(.19), .91 * fade))
		f.line(base, lower_a, .021 * fade, BLUE)
		f.line(lower_a, left, .023 * fade, SILK)
		f.line(left, upper_a, .027 * fade, SILK)
		f.line(upper_a, top, .031 * fade, CREAM)
		f.shard(left - da * .042, left + da * .085, .051 * fade, GOLD)
		if incubate > .66:
			var crack := smoothstep(.66 + .023 * i, 1., incubate) * fade
			var mid := left.lerp(right, .43) + Y * .061
			f.taper(upper_a, mid, .041 * crack, .062 * crack, CREAM)
			f.taper(mid, right.lerp(base, .22), .065 * crack, .0, CREAM)
	f.burst(nest, u, .36, .85, SILK, 9)
	f.burst(nest + Y * .36, age, .61, 1.44, LIME, 19)
	if age >= 0. and age < .24:
		f.star(nest + Y * .58, .64 * (1. - age / .24), CREAM)


# Cut basalt with a broken amber seam. Flat faces and a tilted crown
# echo the broad planes of the giant's hands.
func _basalt(f, pos: Vector3, size: Vector3, rot: Basis, heat: float, opacity: float = 1.) -> void:
	# Painter's mesh does not write depth. Clip the far faces of this
	# convex hull before drawing the amber seams, even during a tumble.
	var eye: Vector3 = f._view
	var top := pos + rot * (Vector3(.11, 1., -.12) * size)
	var bottom := pos - rot.y * size.y
	for i in 6:
		var a := (i + 2) * TAU / 6.
		var d: Vector3 = f.dir(a)
		var e: Vector3 = f.dir(a + PI / 3.)
		var base_a := pos + rot * ((d * .77 - Y * .84) * size)
		var base_b := pos + rot * ((e * .77 - Y * .84) * size)
		var rim_a := pos + rot * ((d + Y * (.45 + .19 * cos(2. * a))) * size)
		var rim_b := pos + rot * ((e + Y * (.45 + .19 * cos(2. * a + 2. * PI / 3.))) * size)
		var color := SLATE.lightened(.095 * (i % 3))
		var width := size.x * .14 * heat * opacity
		if (base_b - bottom).cross(base_a - bottom).dot(eye) > 0.:
			f.tri(base_a, base_b, bottom, f.alpha(SLATE.darkened(.37), opacity))
		if (base_b - base_a).cross(rim_a - base_a).dot(eye) > 0.:
			f.quad(base_a, rim_a, rim_b, base_b, f.alpha(color.darkened(.28), opacity))
			if width > .001 and i % 2 == 1:
				var split := (base_a + rim_b * 2.) / 3.
				f.taper(base_b, split, 0., width, AMBER)
				f.taper(split, rim_a, width, width * .39, GOLD)
		if (rim_a - top).cross(rim_b - top).dot(eye) > 0.:
			f.tri(rim_a, top, rim_b, f.alpha(color.lightened(.14), opacity))
			if width > .001 and i % 2 == 1:
				f.taper(rim_a, top, width * .56, .0, GOLD)


# Forking cracks are painted on the sampled surface, never on the terrain mesh.
func _cracks(f, ground: Vector3, radius: float, phase: float, visibility: float, heat: float) -> void:
	var center := ground + Y * .055
	for j in 8:
		var a := j * TAU / 8. + .174 * sin(3. * j)
		var dir: Vector3 = f.dir(a)
		var side: Vector3 = f.dir(a + PI * .5)
		var last: Vector3 = f.floor_at(center)
		for k in range(1, 5):
			var p := k / 4.
			var dist := radius * phase * (.9 + .1 * cos(3. * j)) * p
			var point: Vector3 = f.floor_at(center + dir * dist + side * (.134 * sin(k * 3.37 + j) * phase))
			var width := (.149 - .1 * p) * visibility
			f.taper(last, point, width, width * .43, f.alpha(BARK, visibility))
			f.taper(last, point, width * .43, .004, f.alpha(AMBER, heat * visibility))
			if k == 3:
				var fork: Vector3 = f.floor_at(center + (dir + side * .39) * dist)
				f.taper(last, fork, .079 * visibility, 0., f.alpha(BARK, visibility))
				f.taper(last, fork, .036 * visibility, 0., f.alpha(GOLD, heat * visibility))
			last = point


func _rubble(f, ground: Vector3, age: float, radius: float, life: float) -> void:
	if age < 0. or age >= life:
		return
	var fade := 1. - smoothstep(life * .48, life, age)
	var hot := 1. - smoothstep(.04, .52, age)
	var progress := .39 + .61 * smoothstep(0., .137, age)
	_cracks(f, ground, radius, progress, fade, hot)
	f.ring(ground + Y * .053, radius * progress, .196 * hot, f.alpha(AMBER, .83 * hot))
	f.ring(ground + Y * .069, radius * progress, .054 * hot, f.alpha(CREAM, hot))
	var center: Vector3 = f.floor_at(ground + Y * .125)
	f.glow(center, radius * 1.45, f.alpha(AMBER, .7 * hot))
	f.burst(center, age, .51, radius * 1.02, GOLD, 21)
	for i: int in f.count(21):
		var dir: Vector3 = f.dir(2.4 * i)
		var p := clampf(age / (.41 + .077 * (i % 5)), 0., 1.)
		var scale := (.057 + .031 * (i % 4)) * (1. - smoothstep(.59, 1., p))
		var reach := (.41 + .18 * p + .084 * (i % 5)) * radius * progress
		var dest: Vector3 = f.floor_at(ground + dir * reach + Y * .058)
		var pos := dest + Y * sin(PI * p) * (.44 + .22 * (i % 5))
		if p < 1.:
			var axis := (dir + Y * cos(i + p * 8.)).normalized()
			f.shard(pos - axis * scale, pos + axis * scale * 1.3, scale, SLATE if i % 3 else DUST)
		if i % 3 == 1:
			f.glow(dest + Y * .18, .46 + .37 * p, f.alpha(DUST, .45 * fade))


# 27 岩拳砸落. The heavy afterimage closes over the selected ground
# point in the last quarter-second, then sits embedded through recovery.
func _smash(f) -> void:
	var u: float = f.u
	var hand: Vector3 = f.anchor("hand.L", Vector3(1.49, 1.93, .79))
	var contact: Vector3 = f.floor_at(f.end + Y * .31)
	var drop := clampf(1. + u / .262, 0., 1.)
	if u < 0.:
		f.warn(f.end, 1.45, f.w, COPPER)
		for i: int in f.count(10):
			var p := fposmod(.147 * i + 1.71 * f.t, 1.)
			var dir: Vector3 = f.dir(i * 2.4)
			var point := hand + dir * (.31 + .11 * (i % 3)) - Y * hand.y * (.91 * p * p)
			f.shard(point, point + dir * .07 + Y * .105, .071 * sin(PI * p) * (1. - drop), SLATE)
			f.taper(point, point + Y * .29, .027 * sin(PI * p), 0., GOLD)
		f.glow(hand, .93, f.alpha(AMBER, .64 * f.w))
	_rubble(f, f.end, u, 1.45, 1.47)
	if u > -.262 and u < 1.43:
		var fade := smoothstep(0., .42, drop) * (1. - smoothstep(1.24, 1.43, u))
		var wrist := hand.lerp(contact, drop * drop) + Y * .37 * sin(PI * drop)
		var rot := Basis(Y, -.31) * Basis(X, .39 * (1. - drop))
		var heat := 1. - smoothstep(.02, .74, u)
		if u < .15:
			var trail := 1. - smoothstep(-.02, .15, u)
			for i in 7:
				var offset: Vector3 = f.dir(i * TAU / 7.) * .57
				f.taper(wrist + offset, wrist + offset * .67 + Y * (.78 + .24 * (i % 3)) - Z * .49,
						.143 * fade * trail, .0, GOLD if i % 2 else COPPER)
		_basalt(f, wrist, Vector3(.68, .56, .57), rot, heat, fade)
		for i in 4:
			var offset := Vector3(-.456 + .306 * i, -.025, .437 - .068 * absf(i - 1.5))
			_basalt(f, wrist + rot * offset, Vector3(.187, .367, .24), rot, heat, fade)
		_basalt(f, wrist + rot * Vector3(.52, .03, .15), Vector3(.18, .25, .255), rot, heat, fade)
	_impact(f, u, GOLD)


# 28 断层踏震. Both edges advance at 5 m/s. The crests fit inside
# the 0.60 m wave band, from ground to 0.60 m above it.
func _fault(f) -> void:
	var u: float = f.u
	if u < 0.:
		for i in 2:
			var p := fposmod(f.w * 1.59 + i * .5, 1.)
			var radius := .63 + 1.58 * p
			f.ring(Y * .05, radius, .091 * (1. - p), f.alpha(GOLD, .92 * sin(PI * p)))
		for i in 12:
			var dir: Vector3 = f.dir(i * TAU / 12.)
			var foot: Vector3 = f.floor_at(dir * 1.15 + Y * .065)
			var top: Vector3 = foot + dir * .18 + Y * f.w * (.15 + .105 * sin(4. * i + f.t * 14.))
			f.shard(foot, top, .11 * f.w, SLATE)
			f.star(top, .092 * f.w, AMBER)
		return
	if u < 1.32:
		var outer := minf(6., 5. * u)
		var inner := clampf(5. * u - .6, 0., 6.)
		var width := outer - inner
		var power := clampf(width / .6, 0., 1.)
		if not f.clipped_fault:
			f.ring(Y * .048, outer, width, Color("563244c4"))
			f.ring(Y * .052, outer, .098 * power, GOLD)
			f.ring(Y * .061, inner + .074 * power, .074 * power, COPPER)
		for i in 60:
			var edge := minf(outer,f.fault_limits[i])
			if edge<=inner: continue
			var a := i * TAU / 60.
			var b := a + TAU / 60.
			var d: Vector3 = f.dir(a)
			var e: Vector3 = f.dir(b)
			var mid: Vector3 = f.dir(a + .056)
			var height := (.367 + .092 * sin(i * 1.68) + .09 * sin(33. * u + i)) * power
			var crest: Vector3 = f.floor_at(mid * lerpf(inner,edge,.53) + Y * (.05 + height))
			var p: Vector3 = f.floor_at(d * inner + Y * .064)
			var q: Vector3 = f.floor_at(e * inner + Y * .064)
			var l: Vector3 = f.floor_at(d * edge + Y * .07)
			var r: Vector3 = f.floor_at(e * edge + Y * .07)
			if f.clipped_fault:
				f.quad(p,q,r,l,Color("563244c4"))
				f.line(p,q,.074*power,COPPER)
				f.line(l,r,.098*power,GOLD)
			var tone := SLATE.lerp(DUST, .146 * (i % 3))
			var cut := l.lerp(crest, .61) + (p - l) * .37
			f.quad(p, q, crest, cut, tone.lightened(.24))
			f.tri(l, p, cut, tone.darkened(.31))
			f.tri(r, q, crest, tone.lightened(.071))
			f.quad(l, r, crest, cut, tone.darkened(.14))
			f.taper(l, cut, .066 * power, .028 * power, AMBER)
			f.line(cut, crest, .04 * power, GOLD)
			f.line(l, r, .044 * power, CREAM)
			if i % 3 == 0:
				f.glow(crest, .49 * power, f.alpha(AMBER, .57))
				f.star(crest, .113 * power, GOLD)
	_impact(f, u - f.target.length() / 5., GOLD)
	var rest: float = u - f.flight
	if rest < 0. or rest >= 2.2:
		return
	var core: Vector3 = f.rest("spine", Vector3(0., 1.37, .82))
	var bright := smoothstep(0., .16, rest) * (1. - smoothstep(1.9, 2.2, rest))
	var pulse := (.79 + .21 * cos(rest * 7.)) * bright
	f.glow(core + Y * .26, 1.46, f.alpha(AMBER, .75 * pulse))
	f.taper(core, core + Y * .72 * bright, .083 * bright, .027 * bright, GOLD)
	for i in 3:
		var d := Y.rotated(Z, .94 * (i - 1))
		var tip := core + Y * (.24 if i != 1 else .48) * bright + d * .25 * bright
		f.leaf(tip, d, .54 * bright, AMBER)
		f.leaf(tip, d, .35 * bright, GOLD)
		f.star(tip + d * .19, .12 * pulse, CREAM)
	for i: int in f.count(8):
		var p := fposmod(rest * .84 + i * .18, 1.)
		var dir: Vector3 = f.dir(i * 2.4 + p)
		f.leaf(core + dir * (.26 + .6 * p) + Y * (.78 - 1.47 * p), dir + Y * sin(11. * p),
				.242 * sin(PI * p) * bright, GOLD)


# 29 拔岩投掷. Hold a fixed release point once the wind-up ends.
func _throw(f) -> void:
	var age: float = f.u - f.flight
	var release: Vector3 = f.muzzle
	var quarry := Vector3(1.53, .31, .97)
	var target: Vector3 = f.aim
	if age < 0.:
		var aim := clampf((f.t - .36) / (f.wind - .36), 0., 1.)
		if f.telegraphs and aim > 0.:
			f.warn(f.end, 1.6, aim, COPPER)
			_cracks(f, f.end, 1.52, aim, .87, .57)
		var lifting := smoothstep(.0, .82, f.w)
		var p := clampf(f.u / maxf(.001,f.flight), 0., 1.)
		var pos := quarry.lerp(release, lifting).lerp(target, p)
		pos.y += 1.68 * 4. * p * (1. - p)
		var shadow := Vector3(pos.x, .07, pos.z)
		f.ring(shadow, .53, .53, Color("24142066"))
		var size := Vector3(.62, .531, .57) * smoothstep(.0, .36, f.w)
		var rotation := Basis(Y, .49 + 1.52 * p) * Basis(X, 4.3 * p - .29 * lifting)
		if f.u < 0.:
			f.burst(quarry, f.t - .11, .62, .95, DUST, 10)
			if f.telegraphs:
				var hand: Vector3 = f.anchor("hand.L", release)
				f.taper(hand, pos, .159 * lifting, .087 * lifting, AMBER)
		else:
			for i: int in f.count(10):
				var q := maxf(0., p - .034 - (i % 5) * .032)
				var dir: Vector3 = f.dir(2.4 * i) * .36
				var tail := release.lerp(target, q) + Y * 6.72 * q * (1. - q) + dir
				f.taper(pos + dir, tail, .071, .0, f.alpha(DUST if i % 3 else GOLD, .64))
				if i % 2:
					f.shard(tail, tail + dir * .51 + Y * .12, .072, SLATE)
		if f.u >= 0. or f.telegraphs: f.glow(pos, 1.19 * lifting, f.alpha(AMBER, .48))
		_basalt(f, pos, size, rotation, lifting)
		for i in 3:
			var offset: Vector3 = rotation * (f.dir(i * TAU / 3.) * .498 + Y * (.19 - .19 * i))
			_basalt(f, pos + offset, size * .4, rotation, .31 * lifting)
	else:
		_rubble(f, f.end, age, 1.6, 1.06)
		_impact(f, age, COPPER)


# The three bell spells share a flared clapper glint and the colors
# of the gold embroidery and teal sash on the matron's robe.
func _bell(f, power: float) -> Vector3:
	var pos: Vector3 = f.rest("weapon_socket", Vector3(-.567, .34, .295))
	f.glow(pos, .59, f.alpha(AMBER, .91 * power))
	f.star(pos, .217 * power, CREAM)
	return pos


func _chime(f, origin: Vector3, normal: Vector3, radius: float, width: float, tint: Color) -> void:
	var right := normal.cross(Y).normalized()
	var up := right.cross(normal)
	var prev := origin + right * radius
	for i in range(1, 21):
		var a := TAU * i / 20.
		var next := origin + (right * cos(a) + up * sin(a)) * radius
		f.line(prev, next, width, tint)
		prev = next


# 30 骨铃圣矢. Lock the axis, then translate the tip at 6.5 m/s. The
# rings are normal to the flight direction, unlike the ground hazards.
func _bolt(f) -> void:
	var u: float = f.u
	var age: float = u - f.flight
	var target: Vector3 = f.aim
	var muzzle: Vector3 = f.muzzle
	var normal := muzzle.direction_to(target)
	if u < 0.:
		var heat := smoothstep(.04, .77, f.w)
		var clapper := _bell(f, heat)
		var point := clapper.lerp(muzzle, smoothstep(.28, .95, f.w))
		f.line(clapper, point, .042 * heat, GOLD)
		for i in 2:
			var p := fposmod(f.w * 1.13 + .5 * i, 1.)
			_chime(f, point + normal * .16, normal, .58 * (1. - p), .041 * heat, f.alpha(GOLD, sin(PI * p)))
		f.orb(point, .123 * heat, CREAM)
		for i in f.count(9):
			var p := fposmod(.23 * i + f.w * 1.91, 1.)
			var axis := Y.rotated(normal, i * 2.41 + p)
			var fleck := point + (axis * .59 + normal * .32) * (1. - p)
			f.star(fleck, .092 * heat * sin(PI * p), GOLD)
		return
	if u < .29:
		var fade := 1. - u / .29
		_chime(f, muzzle + normal * .29, normal, .68 - .45 * fade, .071 * fade, f.alpha(GOLD, fade))
		f.burst(muzzle, u, .29, .57, GOLD, 8)
	if age < 0.:
		var tip := muzzle.lerp(target,clampf(u/maxf(.001,f.flight),0.,1.))
		var core := tip - normal * .28
		var tail := tip - normal * minf(1.88, .4 + u * 6.5)
		f.glow(core, .86, f.alpha(AMBER, .87))
		f.taper(core, tail, .22, 0., AMBER)
		f.taper(core, tail, .086, 0., CREAM)
		for i in 4:
			var axis := Y.rotated(normal, PI * .5 * i + u * 7.)
			var wing := tip - normal * .64 + axis * .25
			f.tri(tip, wing, core, AMBER)
			f.taper(wing, tip, .069, .009, GOLD)
			f.shard(wing, wing.lerp(tail, .57), .049, CREAM)
		f.shard(tip - normal * .64, tip, .142, CREAM)
		f.star(core, .239, CREAM)
		_chime(f, core - normal * .24, normal, .248, .036, GOLD)
		for i: int in f.count(11):
			var p := fposmod(u * 2.1 + .196 * i, 1.)
			var axis := Y.rotated(normal, 2.4 * i)
			var pos := core.lerp(tail, p) + axis * (.13 + .14 * p)
			f.star(pos, .091 * sin(PI * p), CREAM if i % 2 else GOLD)
	elif f.hit and age < .42:
		var fade := 1. - age / .42
		_chime(f, target, normal, .31 + .56 * (1. - fade), .069 * fade, GOLD)
		_impact(f, age, GOLD)


# 31 摇篮庇护. A single gold cord leads to the chosen ally. The ward
# repeats the cradle's woven chevrons and the five leaves count seconds.
func _ward(f) -> void:
	var u: float = f.u
	if u >= 5.33:
		return
	var center: Vector3 = f.target
	var heart := center + Y * .71
	var charge := smoothstep(.0, .32, f.w)
	if u < 5.16:
		var power := charge * (1. - .41 * smoothstep(.0, .33, u)) * (1. - smoothstep(4.99, 5.16, u))
		var source := _bell(f, power)
		var prev := source
		var send := smoothstep(.02, .43, f.w)
		var arc := .88 - .39 * smoothstep(.46, 1., f.w) - .28 * smoothstep(.0, .36, u)
		for i in range(1, 21):
			var p := i / 20. * send
			var point := source.lerp(heart, p) + Y * sin(PI * p) * arc
			f.line(prev, point, .09 * power, f.alpha(BARK, .6))
			f.line(prev, point, .046 * power, GOLD)
			f.line(prev, point, .016 * power, CREAM)
			prev = point
		for i in 3:
			var p := fposmod(.33 * i + f.t * .99, 1.) * send
			var pos := source.lerp(heart, p) + Y * sin(PI * p) * arc
			f.glow(pos, .36, f.alpha(AMBER, .57 * power))
			f.star(pos, .137 * power, CREAM)
		f.glow(prev, .53, f.alpha(GOLD, power * .72))
		if u < 0.:
			f.ring(f.end + Y * .069, .67 * send, .036 * send, GOLD)
			return
	var fade := 1. - smoothstep(5., 5.33, u)
	var open := smoothstep(.0, .29, u)
	var radius := (.64 + .021 * sin(3.8 * u) + .082 * sin(PI * open)) * fade
	var cap := center + Y * (.16 + 1.44 * open * fade)
	var lift := maxf(.081, cap.y - center.y)
	f.ring(f.end + Y * .056, radius, .084 * fade, f.alpha(JADE, .8 * fade))
	f.burst(heart, u, .52, 1.09, GOLD, 14)
	for i in 10:
		var a := TAU * i / 10. + .149 * u
		var b := a + TAU / 10.
		var da: Vector3 = f.dir(a)
		var db: Vector3 = f.dir(b)
		var low_a := center + da * radius * .79 + Y * .067
		var low_b := center + db * radius * .79 + Y * .067
		var top_a := center + da * radius + Y * (.72 * lift)
		var top_b := center + db * radius + Y * (.72 * lift)
		var crown := top_a.lerp(top_b, .5) + Y * (.136 * lift)
		var highlight := .5 + .5 * sin(a * 2. + u * 4.)
		f.quad(low_a, low_b, top_b, top_a, f.alpha(JADE, (.072 + .1 * highlight) * fade))
		f.tri(top_a, top_b, cap, f.alpha(GOLD, .101 * fade))
		f.taper(low_a, top_a, .013 * fade, .031 * fade, f.alpha(JADE, .83 * fade))
		f.line(top_a, crown, .037 * fade, GOLD)
		f.line(crown, top_b, .037 * fade, GOLD)
		f.line(crown, cap, .018 * fade, f.alpha(CREAM, .69 * fade))
		f.line(low_a, low_b, .023 * fade, GOLD)
		if i % 2 == 0:
			var left := 1. - smoothstep(4.82 - i * .5, 5. - i * .5, u)
			var leaf := crown.lerp(cap, .51)
			f.leaf(leaf, cap - crown, .32 * open * left, GOLD)
			f.star(crown, .094 * left, CREAM)
	f.glow(cap, .39, f.alpha(AMBER, .57 * fade))
	f.star(cap, .173 * fade, CREAM)
	for i: int in f.count(9):
		var p := fposmod(i * .39 + u * .75, 1.)
		var dir: Vector3 = f.dir(i * 2.4 + .49 * u)
		var point := center + dir * radius * 1.07 + Y * (.09 + lift * .83 * p)
		f.star(point, .084 * sin(PI * p) * fade, GOLD if i % 3 else JADE)


# 32 送葬晚祷. The wreath opens upwards. Both rims stay within the
# 1.6–4.2 m annulus, leaving the protected center empty at every scale.
func _wreath(f) -> void:
	var u: float = f.u
	var rose := Color("f16a65")
	if u < 0.:
		f.warn(O, 4.2, f.w, rose, 360., 0., 1.6)
	if u >= 1.06:
		return
	var bright := smoothstep(.0, .73, f.w) * (1. - smoothstep(.15, .58, u))
	var open := smoothstep(-.06, .16, u)
	var fall := smoothstep(.13, .69, u)
	if u >= 0.:
		for rim: float in [1.6, 4.2]:
			var center := Y * (.042 + .33 * open * (1. - fall))
			var radius := rim + (.124 if rim < 2. else 0.)
			f.ring(center, radius, .124 * bright, f.alpha(rose, bright))
			f.ring(center, radius, .058 * bright, f.alpha(CREAM, bright))
	for i in 16:
		var a := TAU * i / 16.
		var d: Vector3 = f.dir(a)
		var side := Vector3(d.z, 0., -d.x)
		var p: Vector3 = f.floor_at(d * 1.78 + Y * .091)
		var axis := d + side * .65
		var angle := a + .19
		var branch: Vector3 = f.floor_at(f.dir(angle) * 2.03 + Y * .11)
		var next: Vector3 = f.floor_at(f.dir(a + PI / 8.) * 1.78 + Y * .091)
		f.line(p, branch, .074 * bright, GOLD)
		f.line(branch, next, .074 * bright, GOLD)
		f.leaf(branch + axis * .186, axis, .43 * bright, JADE)
		f.star(p, .144 * bright, CREAM)
		var height := (.107 + open * (1. - fall) * (1.33 if i % 2 else .84))
		var mid: Vector3 = f.floor_at(d * 3.13 + Y * height * .62)
		var tip: Vector3 = f.floor_at(d * (3.63 + open * .43) + Y * height)
		var left := mid - side * (.28 + .23 * open)
		var right := mid + side * (.28 + .23 * open)
		var color := rose if i % 2 else AMBER
		f.quad(p, left, tip, right, f.alpha(color, (.08 + open * .28) * bright))
		f.taper(p, left, .027 * bright, .083 * bright, color)
		f.taper(p, right, .027 * bright, .083 * bright, color)
		f.taper(left, tip, .083 * bright, .031 * bright, GOLD)
		f.taper(right, tip, .083 * bright, .031 * bright, GOLD)
		f.leaf(mid, tip - p, (.36 + .73 * open) * bright, GOLD)
		f.star(tip, (.104 + .16 * open) * bright, CREAM)
		if u >= 0.:
			var k := clampf(u / (.69 + .116 * (i % 4)), 0., 1.)
			var pos := d * (2.33 + k * 1.442) + Y * (.09 + sin(PI * k) * (1.14 + .19 * (i % 4)))
			f.leaf(pos, side + Y * cos(12. * k), .334 * sin(PI * k), CREAM if i % 3 else rose)
			f.glow(tip, .59, f.alpha(GOLD, bright * .57))
	_impact(f, u, GOLD)

