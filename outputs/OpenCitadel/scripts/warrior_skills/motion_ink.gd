extends RefCounted
## World-space cutouts for launches, dashes and the vanishing sword dance.
## No frame history here. A blocked dash or a restored cast uses the actual
## distance travelled and the same pose clock as the hero.
const UP = Vector3.UP
const PAIR: Array[float] = [-1.0, 1.0]

func cast(g, s, b: int, m: bool):
	match s.id:
		4: _launch(g, s, b, m)
		7: _charge(g, s, b, m)
		9: _flash(g, s, b, m)
		11: _dance(g, s, b, m)
		12: _step(g, s, b, m)

func beat(g, e):
	var up: Vector3 = e.at + UP * 0.88
	var side: Vector3 = e.axis.cross(UP)
	var u: float = e.u
	var k: float = e.k
	var reach := 1.0 - (1.0 - u) ** 3
	match e.id:
		4:
			if e.b == 0:
				# A helical climb with a crest on each actual follow-up.
				var angle: float = e.n * 2.4 + reach * 2.5
				var ray: Vector3 = e.axis.rotated(UP, angle)
				var plane := (ray.cross(UP) + UP * 0.52).normalized()
				g.sickle(up + UP * reach, ray, plane, 1.18 + reach * 0.94, 0.24, 3.7, k, 0.64)
			elif e.b == 1:
				var dir: Vector3 = e.axis * cos(u * PI) + UP * sin(u * PI)
				g.sickle(up, dir, side.cross(dir), 1.87, 0.27, 2.48, k)
				if e.m:
					for h in PAIR:
						_dart(g, up + dir * 2.1 + side * h * 0.68, side.cross(dir), 0.72, k)
			else:
				# The two halves shear apart along the rising edge.
				var pos: Vector3 = up + e.axis * 1.38 + UP * reach * 0.8
				for h in PAIR:
					var v := side * h
					var a := pos + v * (0.07 + reach * 0.75) + UP * h * reach * 0.28
					var edge := a + v * 0.66 + UP * (0.49 - u)
					g.tri(a - UP * 0.64, a + UP * 0.72, edge, Color(g.dark, k), Color(g.ember, k), Color(g.amber, k))
					g.stroke(a - UP * 0.64, a + UP * 0.72, 0.038, 0.068, Color(g.hot, k))
					for i in (4 if e.m else 2):
						var shard := a + v * reach * (0.23 + i * 0.2) + UP * sin(i * 2.4) * 0.58
						_dart(g, shard, (v + UP * cos(i)).normalized(), 0.34, k)
				if e.m: g.sickle(pos, UP, side, 0.47 + reach, 0.16, 2.83, k)
		7:
			if e.b == 0:
				for h in PAIR:
					var v: Vector3 = side * h - e.axis * 0.41
					_dart(g, up + v * (0.5 + reach), v.normalized(), 0.83, k)
					if e.m: g.glint(up + v * (0.73 + reach) + UP * 0.37, 0.39, k)
			elif e.b == 1:
				if e.n == 4:
					g.sickle(up, e.axis, -UP, 2.52, 0.43, 2.3, k, 0.5)
					g.glint(e.at + e.axis * 2.25 + UP * 0.18, 0.94, k)
				else:
					var h := -1.0 if e.n == 2 else 1.0
					_vane(g, up + e.axis * h * reach, e.axis * h, side, 0.49 + reach, k)
					if e.m: _vane(g, up + e.axis * h * (reach - 0.64), e.axis * h, side, 0.4 + reach, k * 0.72)
			else:
				for h in PAIR:
					g.rune(up + side * h * (0.62 + reach * 0.8), UP, 0.38, k)
					if e.m: g.chip(up + side * h * (1.14 + reach * 0.8), 0.086, g.hot, k)
		9, 12:
			# Only the launch point persists. Never project a trail past a wall.
			var fly: Vector3 = -e.axis * reach
			var count := 4 if g.reduced else 8
			for i in count:
				var ray := side.rotated(e.axis, i * TAU / count + e.b * 0.71)
				var point: Vector3 = up + fly * (0.24 + 0.56 * g.hash01(i)) + ray * (0.34 + reach * 0.81)
				if e.b == 0:
					g.chip(point, 0.04 + 0.035 * g.hash01(i), g.amber, k)
				elif e.b == 1:
					_dart(g, point, -ray, 0.4, k)
				else:
					g.stroke(point + fly * 0.58, point, 0.0, 0.036, Color(g.hot, k))
				if e.m and i % 2 == 0: g.chip(point + ray * 0.26, 0.047, g.hot, k)
		11:
			var center: Vector3 = e.focus + UP * 0.92
			if e.b == 0:
				var ray: Vector3 = e.axis.rotated(UP, e.n * 2.4)
				var fall := (ray + UP * 1.18).normalized()
				_dart(g, center + fall * (1.91 - reach * 2.1), -fall, 1.7, k, true)
				if e.m: g.glint(center + ray * 0.4, 0.51, k)
			elif e.b == 1:
				for h in PAIR:
					var v := side * h
					var tilt := UP.rotated(v, (0.68 if e.n % 2 else -0.68))
					_dart(g, center + v * (0.98 - reach), -v + tilt * 0.28, 1.1, k)
					if e.m: g.glint(center + tilt * 0.72, 0.32, k)
			else:
				var ray := (side + UP * (0.72 if e.n % 2 else -0.72)).normalized()
				_scar(g, center, ray, 1.0 + reach * 0.84, k)
				if e.m: _scar(g, center - UP * 0.39, ray, 0.88 + reach * 0.72, k * 0.67)

func _launch(g, s, b: int, m: bool):
	var w: float = smoothstep(0.0, 0.22, s.t) * (1.0 - smoothstep(0.56, 0.74, s.t))
	var v: float = smoothstep(0.18, 0.58, s.t)
	var side: Vector3 = s.axis.cross(UP)
	var center: Vector3 = s.p.position + s.axis * 0.98 + UP * 0.61
	if b == 0:
		for h in PAIR:
			var ray := (side * h).rotated(UP, s.t * 11.0)
			var head: Vector3 = s.p.position + ray * 0.86 + UP * (0.26 + v * 1.5)
			_dart(g, head, (ray.cross(UP) + UP * 1.6).normalized(), 0.93, w)
			if m:
				for i in 3:
					g.chip(head - UP * (i + 1) * 0.26 - ray.cross(UP) * i * 0.17, 0.05, g.amber, w)
	elif b == 1:
		var a := v * 2.2 - 0.25
		var ray: Vector3 = s.axis * cos(a) + UP * sin(a)
		for h in PAIR:
			_vane(g, s.p.position + UP + ray * 1.26 + side * h * 0.81, side.cross(ray), side, 0.36, w)
			if m: _vane(g, s.p.position + UP + ray * 1.71 + side * h * 0.81, side.cross(ray), side, 0.24, w)
	else:
		for h in PAIR:
			var pt := center + side * h * (0.88 - 0.67 * v) + UP * 0.44
			_vane(g, pt, -side * h, UP, 0.53, w)
		if m: g.rune(center + UP * 0.44, UP, 0.5, w)

func _charge(g, s, b: int, m: bool):
	var d: Vector3 = s.axis
	var side := d.cross(UP)
	var p: Vector3 = s.p.position + UP * 0.85
	var t: float = s.t - s.back + 0.59 if s.back else s.t
	var k: float = smoothstep(0.0, 0.11, t) * (1.0 - smoothstep(1.05, 1.25, t))
	if b == 0:
		# Armoured prow. The forward plates fold away as guard expires.
		k *= 1.0 - smoothstep(0.59, 0.7, t)
		if k <= 0.0: return
		var tip := p + d * 1.23
		for h in PAIR:
			var edge := p + side * h * 0.83 + d * 0.44
			var top := edge + UP * 0.72
			var low := edge - UP * 0.24
			g.q(top, tip + UP * 0.39, tip - UP * 0.68, low, Color(g.ember, 0.62 * k), Color(g.amber, k), Color(g.dark, k), Color(g.dark, 0.31 * k))
			g.stroke(top, tip + UP * 0.39, 0.049, 0.03, Color(g.hot, k))
			g.stroke(low, tip - UP * 0.68, 0.02, 0.043, Color(g.amber, k))
			if m:
				_dart(g, top + d * 1.0, (d + UP * 0.38).normalized(), 1.26, k)
				g.stroke(low, low - d * minf(2.0, s.traveled), 0.085, 0.0, Color(g.amber, k))
	elif b == 1:
		var sign_d := -1.0 if s.back else 1.0
		var force := 1.4 if s.ctx.get("again", false) else 1.0
		for h in PAIR:
			var at := p + side * h * force * 0.71
			_dart(g, at + d * sign_d * 0.46, d * sign_d, 1.82, k)
			if m: _dart(g, at + side * h * 0.4 - UP * 0.38, d * sign_d, 1.22, k)
	else:
		for point in s.ctx.get("shadows", []):
			var mid: Vector3 = point + UP * 0.88
			var cut := smoothstep(0.55, 0.87, t)
			for h in PAIR:
				var ray := (side * h).rotated(UP, cut * 2.86)
				g.rune(mid + ray * 0.73, UP, 0.22, k)
				if m: _dart(g, mid + ray * 1.42, ray, 0.87, k, true)

func _flash(g, s, b: int, m: bool):
	var d: Vector3 = s.axis
	var side := d.cross(UP)
	var p: Vector3 = s.p.position + UP * 0.86
	var k := smoothstep(0.0, 0.066, s.t) * (1.0 - smoothstep(0.19, 0.32, s.t))
	if b == 0:
		# Three orbiting needles echo the three charge slots.
		for i in 3:
			var ray := side.rotated(d, TAU * i / 3.0 + s.t * 8.0)
			var tip := p + ray * 0.76 + d * minf(0.9, s.tip - s.traveled)
			_dart(g, tip, d, 1.42, k)
			if m:
				g.glint(tip, 0.34, k)
				_dart(g, tip - d * 1.62, d, 0.72, k)
	elif b == 1:
		for i in (2 if m else 1):
			var ray := (side + UP * (0.81 if i == 0 else -0.81)).normalized()
			var at: Vector3 = s.origin.lerp(s.p.position, 0.48 + 0.23 * i) + UP * 0.91
			_scar(g, at, ray, 1.47 * k, k)
			g.rune(at + ray * k * 1.54, ray, 0.27, k)
	else:
		var r := 2.4 if s.ctx.get("draw_cut", false) else 1.45
		for h in PAIR:
			var tip := p + side * h * r
			_dart(g, tip, side * h, r, k)
			if m: g.stroke(tip, tip - d * minf(2.75, s.traveled), 0.062, 0.0, Color(g.hot, k))
			if r > 2.0: g.glint(tip, 0.67, k)

func _dance(g, s, b: int, m: bool):
	var k := smoothstep(0.03, 0.19, s.t) * (1.0 - smoothstep(0.99, 1.25, s.t))
	var d: Vector3 = s.axis
	var side := d.cross(UP)
	var focus: Vector3 = s.ctx.get("focus", s.p.position + d * 2.5)
	if b == 0:
		# Eight blades fall away from the crown in the actual beat order.
		for i in range(s.stage, 8):
			var ray := d.rotated(UP, i * TAU / 8.0 + s.t * 1.22)
			var at := focus + UP * (2.36 + 0.14 * sin(9.0 * s.t + i)) + ray * 1.73
			_dart(g, at, -(ray + UP * 1.64).normalized(), 1.14, k, true)
			if m: g.chip(at + UP * 1.31, 0.061, g.hot, k)
		if m: g.rune(focus + UP * 3.76, UP, 0.48 + s.t * 0.15, k)
	elif b == 1:
		for h in PAIR:
			var at := focus + side * h * 1.34 + UP * 0.11
			var ray := d.rotated(UP, h * s.t * 3.8)
			g.sickle(at, ray, ray.cross(UP), 0.84, 0.12, 4.57, k)
			if m:
				g.rune(at + UP * 2.1, UP, 0.33, k)
				for signum in PAIR: g.chip(at + ray * signum * 0.86 + UP * 0.29, 0.049, g.hot, k)
	else:
		var target = s.d.enemies.get(s.ctx.get("target"))
		var weak: bool = target and not target.dead and target.hp < target.max_hp * 0.25
		if target and not target.dead: focus = target.pos + UP * target.lift
		var center := focus + UP * 0.96
		var gap := 1.21 - 0.59 * smoothstep(0.2, 0.98, s.t)
		for h in PAIR:
			var ray: Vector3 = g.cam_x * h
			_vane(g, center + ray * gap, -ray, g.cam_y, 0.5, k)
			if m:
				var offset := ray * (gap + 0.28)
				_vane(g, center + offset, -ray, g.cam_y, 0.37, k)
				if weak: _dart(g, center + ray * 0.14, -ray, gap, k)
		if m and weak: g.glint(center + UP * 0.91, 0.42, k)

func _step(g, s, b: int, m: bool):
	var d: Vector3 = s.axis
	var side := d.cross(UP)
	var at: Vector3 = s.p.position
	var k := smoothstep(0.0, 0.05, s.t) * (1.0 - smoothstep(0.18, 0.25, s.t))
	if b == 0:
		# Narrow the gate at the origin as the shadow emerges.
		var entry: Vector3 = s.origin + UP * 0.93
		var spin: float = s.t * 5.0 * (-1.0 if s.ctx.get("again", false) else 1.0)
		for h in PAIR:
			var ray := side.rotated(d, spin) * h
			g.sickle(entry, ray, ray.cross(d), 1.03 - 0.33 * s.t, 0.22, 2.57, k)
			if m:
				g.sickle(at + UP * 0.91, -ray, ray.cross(d), 0.87, 0.14, 2.12, k)
				g.rune(entry + ray * 1.27, ray, 0.26, k)
	elif b == 1:
		var target = s.d.enemies.get(s.ctx.get("target"))
		for h in PAIR:
			var pos := at + UP * 0.53 + side * h * 0.59
			_dart(g, pos + d * 0.54, (d - side * h * 0.41).normalized(), 1.41, k)
			if m: _dart(g, pos - d * 0.83, d, 0.84, k)
			if target and not target.dead:
				var focus: Vector3 = target.pos + UP * (target.lift + 0.9)
				var v: Vector3 = g.cam_x * h
				_vane(g, focus + v * (1.18 - 2.35 * s.t), -v, g.cam_y, 0.37, k)
	else:
		_wings(g, at, d, k, m, 1.0)

func aura(g, s):
	if not s.p.body.visible: return
	var remain: float = s.c.state.get("wind_until", 0.0) - s.d.elapsed
	if remain > 0.0:
		g.style(12, 2, true)
		var speed: float = s.flat(s.p.velocity).length()
		_wings(g, s.p.position, s.p.face, minf(remain * 3.0, 0.64), false, 0.41 + minf(speed * 0.046, 0.22))
	if s.c.state.get("hunt_crit", false):
		g.style(12, 1, true)
		var frame: Transform3D = s.p.blade_frame()
		var tip: Vector3 = frame.origin + frame.basis.y * s.p.avatar.blade_reach
		g.rune(tip, frame.basis.y, 0.21, 0.84)
		g.glint(tip, 0.22 + 0.11 * sin(g.clock * 8.0), 0.78)

func _wings(g, at: Vector3, d: Vector3, k: float, m: bool, scale: float):
	var side := d.cross(UP)
	for h in PAIR:
		for j in (4 if m else 2):
			var v := side * h
			var high := 0.49 + sin(g.clock * 13.0 + j) * 0.08
			var tip := at + (v * (0.47 + 0.22 * j) + UP * high + d * (0.23 - 0.29 * j)) * scale
			var dir := (d - v * 0.45 - UP * (0.15 + j * 0.12)).normalized()
			_dart(g, tip, dir, (2.04 - j * 0.26) * scale, k)
			g.chip(tip - dir * (2.31 - j * 0.26) * scale, 0.056 * scale, g.hot, k)

# Layered, flat-colour facets. Use camera-relative thickness so a sword edge
# still reads when the hero turns along the view axis.
func _dart(g, tip: Vector3, dir: Vector3, size: float, k: float, guard := false):
	var tail := tip - dir * size
	var ridge := tip.lerp(tail, 0.66)
	var edge: Vector3 = g.perp(dir) * size * 0.093
	g.tri(tail, ridge - edge, tip, Color(g.dark, k), Color(g.ember, k), Color(g.amber, k))
	g.tri(tail, ridge + edge, tip, Color(g.ember, k), Color(g.amber, k), Color(g.hot, k))
	g.stroke(ridge + edge, tip, size * 0.018, 0.004, Color(g.hot, k))
	if guard:
		var grip := tip.lerp(tail, 0.72)
		g.stroke(grip - edge * 2.3, grip + edge * 2.3, 0.035, 0.035, Color(g.hot, k))
		g.stroke(grip, tail, 0.025, 0.031, Color(g.amber, k))

func _vane(g, tip: Vector3, dir: Vector3, side: Vector3, size: float, k: float):
	for h in PAIR:
		var outer := tip + (side * h - dir * 0.86) * size
		g.tri(tip, outer, tip - dir * size * 0.45, Color(g.amber, k), Color(g.ember, k), Color(g.dark, k))
		g.stroke(tip, outer, 0.032, 0.011, Color(g.hot, k))

func _scar(g, mid: Vector3, axis: Vector3, size: float, k: float):
	var gap: Vector3 = g.perp(axis) * 0.14 * k
	for h in PAIR:
		var end := mid + axis * h * size
		g.tri(mid + gap, mid - gap, end, Color(g.dark, k))
		g.stroke(mid + gap, end, 0.048, 0.011, Color(g.amber, k), Color(g.hot, k))
		g.stroke(mid - gap, end, 0.027, 0.008, Color(g.hot, k))
