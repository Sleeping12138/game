extends RefCounted
## Shape vocabulary for the warrior's enchantments, ground arts and diving moves.
## Positions are world space. Only the simulation decides when buffs and hits fire.
const Y = Vector3.UP
const X = Vector3.RIGHT
const MANA = Color("85cbef")

# A cut stone with one bright leading edge and a dark, stepped heel.
func _shard(g, a: Vector3, z: Vector3, w: float, k: float):
	var rib: Vector3 = g.perp(z - a) * w
	var mid := a.lerp(z, .34)
	g.tri(a, mid + rib, z, Color(g.dark, k), Color(g.ember, k), Color(g.amber, k))
	g.tri(a, z, mid - rib, Color(g.ember, k), Color(g.hot, k), Color(g.amber, k))
	g.stroke(mid - rib, z, w * .127, .001, Color(g.hot, k))

# Open chevrons point in the direction of travel without filling the attack area.
func _barb(g, tip: Vector3, back: Vector3, half: Vector3, k: float):
	for side in [half, -half]:
		g.tri(tip, tip + back + side, tip + back * .45,
				Color(g.hot, k), Color(g.amber, k), Color(g.ember, .76 * k))

func _shield(g, o: Vector3, size: float, k: float, master: bool):
	var x: Vector3 = g.cam_x * size
	var y: Vector3 = g.cam_y * size
	var top := o + y
	var tip := o - y * 1.2
	for side in [x, -x]:
		var corner: Vector3 = o + side * .87 + y * .66
		var elbow: Vector3 = o + side * .69 - y * .43
		g.q(top, corner, elbow, tip, Color(g.dark, k * .64))
		g.stroke(top, corner, size * .12, size * .075, Color(g.hot, k))
		g.stroke(corner, elbow, size * .10, size * .11, Color(g.amber, k))
		g.stroke(elbow, tip, size * .11, size * .04, Color(g.hot, k))
		if master:
			_shard(g, corner, o + side * 1.58 + y * 1.01, size * .21, k)
	g.rune(o, g.cam_y, size * .54, k)

# Short angular chains hug the moving sword. The longer lightning between
# real targets, including the first strike from the sky, lives in growth_ink.
func _arc(g, a: Vector3, z: Vector3, seed_i: int, k: float):
	var n: Vector3 = g.perp(z - a)
	var p := a
	for i in range(1, 6):
		var q := a.lerp(z, i * .2)
		if i < 5:
			q += n * (.065 + .19 * g.hash01(seed_i + i)) * (-1 if i % 2 else 1)
		g.stroke(p, q, .055, .031, Color(g.ember, .82 * k))
		g.stroke(p, q, .026, .013, Color(g.hot, k))
		p = q

func active(s) -> bool:
	if s.d.combat.get("roar_shield", 0.) > 0. or s.d.combat.get("roar_until", 0.) > s.d.elapsed:
		return true
	if s.d.blood <= 0. or s.c.run.disarmed(): return false
	var blood: Dictionary = s.c.run._skill("blood")
	return blood.get("branch", -1) >= 0 and blood.level >= 2

func aura(g, s):
	var o: Vector3 = s.p.position
	if s.d.blood > 0. and not s.c.run.disarmed():
		var blood: Dictionary = s.c.run._skill("blood")
		var b: int = blood.get("branch", -1)
		if b >= 0 and blood.level >= 2:
			g.style(2, b, blood.level == 3)
			_blood(g, s, b, blood.level == 3, false, minf(1., s.d.blood * 3.))
	if s.d.combat.get("roar_shield", 0.) > 0.:
		var master: bool = s.c.run.branch_rank("roar", 1) == 3
		g.style(5, 1, master)
		var fraction: float = clampf(s.d.combat.roar_shield / maxf(1., s.c._sheet.hp * .2), 0., 1.)
		# Leave the forward half open, so the arms and blade stay visible.
		for signum in [-1., 1.]:
			var ray: Vector3 = s.p.face.rotated(Y, signum * 1.36 + .24 * sin(g.clock * 2.))
			_shield(g, o + ray * .85 + Y * .72, .19 + .077 * fraction, .52 + .32 * fraction, master)
	if s.d.combat.get("roar_until", 0.) > s.d.elapsed:
		var master: bool = s.c.run.branch_rank("roar", 0) == 3
		g.style(5, 0, master)
		var k: float = minf(1., (s.d.combat.roar_until - s.d.elapsed) * 2.5)
		for signum in [-1., 1.]:
			var p: Vector3 = o + Y * .94 - s.p.face * .30 + g.cam_x * .37 * signum
			var h := .46 + .097 * sin(9. * g.clock)
			_shard(g, p, p + Y * h + g.cam_x * .22 * signum, .091, k * .81)
			if master:
				_shard(g, p, p + Y * h * .48 + g.cam_x * .33 * signum, .076, k * .71)

func _blood(g, s, b: int, m: bool, drawing: bool, k: float):
	var o: Vector3 = s.p.position
	var t: float = g.clock
	var pulse := .5 + .5 * cos(t * 8.7)
	# The casting seal must read even at the wide camera distance. Collapse it
	# before sustained mode so the smaller marks leave the sword arm free.
	if drawing:
		var rise := smoothstep(.05,.43,s.t)
		var fade := k*(1.-smoothstep(.58,.7,s.t))
		var at := o + Y*.89
		for signum in [-1.,1.]:
			var dir: Vector3 = g.cam_x*signum
			match b:
				0:
					var plane: Vector3 = (dir-Y*.33).normalized()
					g.sickle(at,plane,g.cam_y,2.08-.83*rise,.27,2.47,fade,-.48)
					if m: g.sickle(at,dir,g.cam_y,2.35-.78*rise,.12,1.74,fade,-.35)
				1:
					var joint: Vector3 = at+dir*(.95+.45*rise)+Y*.57
					_shard(g,at+dir*.39-Y*.22,joint,.26,fade)
					_shard(g,joint,joint+(Y*1.13+dir*.28)*rise,.23,fade)
					if m: _shard(g,joint+dir*.22,joint+dir*.88+Y*.35,.16,fade)
				2:
					g.sickle(at,dir,g.cam_y*signum,1.43,.17,2.66,fade,.49)
		if b==2:
			for i in 5:
				var axis: Vector3 = g.cam_y.rotated(g.cam_z,i*TAU/5.+t*2.35)
				g.rune(at+axis*1.77,axis,.32,fade)
				if m: g.chip(at+axis*2.27,.073,MANA,fade)
	match b:
		0: # Blood drops follow contracting spirals to the chest.
			var count := 6 if m else 4
			for i in count:
				var f := fposmod(t * 1.19 + i * .382, 1.)
				var d := X.rotated(Y, i * 2.4 + f * 1.7)
				var radius := lerpf(1.42 if drawing else .92, .23, f)
				var p := o + d * radius + Y * (.18 + f * .9)
				var opacity := sin(f * PI) * k
				_shard(g, p, p + (d - Y * .72) * .23, .07, opacity)
				if m:
					g.chip(p + d * .26 - Y * .18, .036, g.hot, opacity)
		1: # Rage horns flare at the actual attack and protection thresholds.
			var ratio: float = s.d.hp / maxf(1., s.c._sheet.hp)
			var r := (1. if ratio < .5 or drawing else .57) * (.87 + .13 * pulse)
			for signum in [-1., 1.]:
				var x: Vector3 = g.cam_x * signum
				var a := o + Y * 1.04 + x * .31
				var knee := a + (x * .44 + Y * .27) * r
				_shard(g, a, knee, .135 * r, k)
				_shard(g, knee, knee + (Y * .71 - x * .06) * r, .116 * r, k)
				if m:
					_shard(g, a, a + (x * .22 + Y * .57) * r, .083, k)
					if ratio < .25:
						_barb(g, knee + Y * .82, -Y * .21, x * .15, k)
		2: # The five slots light up with the actual bonus seconds earned.
			var earned: int = 0 if drawing else s.d.get("blood_bonus", 0)
			for i in 5:
				var d := X.rotated(Y, t * 2.14 + TAU * i / 5.)
				var p := o + d * (.81 + .11 * pulse) + Y * (.32 + .14 * sin(t * 5. + i))
				var size := .23 if i < earned else .14
				_shard(g, p - Y * size * .4, p + Y * size, size * .53, k if i < earned or drawing else k * .56)
				if m:
					g.chip(p + Y * (size + .092), .048, MANA, k)

func cast(g, s, b: int, m: bool):
	var t: float = s.t
	var o: Vector3 = s.p.position
	var d: Vector3 = s.axis
	var side := d.cross(Y)
	# Roar works even if the warrior has lost their sword.
	var frame: Transform3D = Transform3D.IDENTITY if s.id == 5 else s.p.blade_frame()
	var tip: Vector3 = frame.origin + frame.basis.y * s.p.avatar.blade_reach
	match s.id:
		2:
			_blood(g, s, b, m, true, smoothstep(.01, .2, t))
			if t >= .39:
				g.glint(tip, (.53 if m else .35) * smoothstep(.39, .65, t), .89)
		5:
			if t >= .34: return
			var f := smoothstep(0., .34, t)
			match b:
				0:
					for signum in [-1., 1.]:
						var a: Vector3 = o + Y * .5 + side * signum * .43
						_shard(g, a, a + (side * signum * .65 + Y) * f, .13, f)
						if m: _shard(g, a, a + (side * signum + Y * .42) * f, .1, f)
				1:
					_shield(g, o + d * .74 + Y * .87, .46 * f, f, m)
				2:
					for i in (5 if m else 3):
						var v := d.rotated(Y, t * 6. + TAU * i / (5 if m else 3))
						var a := o + v * (1.61 - f) + Y * .41
						_barb(g, a, v * .47, v.cross(Y) * .21, f)
		6:
			if t >= .47: return
			var f := smoothstep(.02, .29, t)
			if b == 0:
				for i in [-1, 0, 1]:
					var v := d.rotated(Y, i * .46)
					var pt := tip + v * (.32 + f * .35)
					_barb(g, pt, -v * .35, v.cross(Y) * .23, f)
					if m: g.chip(pt + v * .125, .055, g.hot, f)
			elif b == 1:
				for i in (7 if m else 4):
					var u := fposmod(i * .381 + t * 3., 1.)
					var a := frame.origin.lerp(tip, g.hash01(i + 4)) + side * (i % 3 - 1) * .14
					_shard(g, a, a + Y * (.57 - .38 * u) - d * .21, .088, f * (1. - u))
					if m: g.chip(a + Y * (.44 + u * .35), .04, g.hot, f * (1. - u))
			else:
				for i in (5 if m else 3):
					var v := X.rotated(Y, t * 9. + i * 2.4)
					var a := tip + v * (.68 - f * .28)
					_shard(g, a, a + (Y - v) * .34, .128, f)
		8:
			if s.land >= 0.: return
			var f := smoothstep(.03, .27, t)
			var core := o + Y * .88
			if b == 0:
				var trail := (-d + Y * clampf(-s.p.velocity.y * .16, -.63, 2.)).normalized()
				for i in (7 if m else 4):
					var v := side.rotated(trail, i * 2.4 + 6. * t)
					var a := core + v * .60
					var u := fposmod(t * 3.4 + .382 * i, 1.)
					_shard(g, a + trail * u * .5, a + trail * (1.9 - u * .65) + v * .12, .14, f * (1. - u))
				if m: g.sickle(core, -trail, side, .81, .14, 2.56, f)
			elif b == 1:
				var tick := floori(t * 16.)
				_arc(g, tip, core - d + Y * .8, tick, f)
				if m:
					_arc(g, tip, core + side * .92 + Y * 1.3, tick + 15, f)
			else:
				for i in (8 if m else 4):
					var ray := d.rotated(side, t * 8. + i * TAU / (8 if m else 4))
					_shard(g, core + ray * .70, core + ray * 1.18, .127, f)
		14:
			if s.land >= 0. and not s.ctx.get("bounce", false): return
			var f := smoothstep(.12, .34, t)
			var up := 1. if s.land >= 0. else -1.
			if b == 0:
				for i in (8 if m else 4):
					var v := d.rotated(Y, t * 5. + i * TAU / (8 if m else 4))
					var a := o + v * .68 + Y * (.63 + .23 * sin(i + t * 9.))
					_shard(g, a, a - Y * .62 + v * .25, .085, f)
			elif b == 1:
				for signum in [-1., 1.]:
					var wing: Vector3 = side * signum - d * .47
					for i in (4 if m else 2):
						var base := o + Y * (1.24 - i * .22) + wing * .37
						_shard(g, base, base + wing * (1.12 - i * .18) - Y * (up * .71), .124, f)
					if m and s.ctx.again: g.glint(tip + wing * .36, .32, f)
			else:
				var axis := frame.basis.y.normalized()
				var flank: Vector3 = g.perp(axis)
				for i in (3 if m else 2):
					var a := tip - axis * (.21 + i * .29)
					_barb(g, a, -axis * .33, flank * (.22 + .12 * i), f)

func beat(g, e):
	var o: Vector3 = e.at + Y * .12
	var d: Vector3 = e.axis
	var k: float = e.k
	var u: float = e.u
	var f := 1. - pow(1. - u, 3.)
	var m: bool = e.m
	var count := 6 if g.reduced else 10
	match e.id:
		2:
			# The last charging frame is followed by a seal snapping shut.
			for signum in [-1., 1.]:
				var flank: Vector3 = g.cam_x * signum
				var p := o + Y * 1.1 + flank * (1.06 - .88 * f)
				_barb(g, p, flank * .49, Y * (.53 if m else .36), k)
				if m: g.glint(p, .35, k)
		5:
			if e.b == 1 and e.n == 1:
				for i in (6 if m else 4):
					var v := d.rotated(Y, i * TAU / (6 if m else 4))
					_shield(g, o + v * (.43 + .93 * f) + Y * (.39 + .48 * f), .34, k, m)
				return
			for i in count:
				var ray := d.rotated(Y, TAU * i / count)
				var radius := lerpf(.86, 4.64, f)
				if e.b == 0:
					var base := o + ray * radius
					var tip := base + ray * .57 + Y * (.48 + sin(u * PI) * .61)
					_shard(g, base, tip, .16 * k, k)
					if m: _barb(g, tip + Y * .36, -Y * .28, ray.cross(Y) * .25, k)
				elif e.b == 1: # Mastery shield breaking on an actual hit.
					var base := o + ray * radius + Y * (.4 + .65 * sin(PI * f))
					_shard(g, base, base + ray * .96 + Y * .31, .19 * k, k)
					g.chip(base + Y * .47, .088 * k, g.hot, k)
				else:
					var base := o + ray * lerpf(4.77, .54, f) + Y * .22
					_barb(g, base, ray * .73, ray.cross(Y) * .39, k)
					if m: g.stroke(base, base + ray * 1.15, .065, .008, Color(g.amber, k), Color(g.ember, 0.))
		6:
			# Send short strokes out from the blade. Live projectiles own
			# the path beyond this point, including walls and elevation changes.
			var base := o + d * .54
			if e.b == 0:
				for i in [-1, 0, 1]:
					var ray := d.rotated(Y, i * .46)
					var p := base + ray * (.28 + f * 1.06)
					_barb(g, p, -ray * .71, ray.cross(Y) * .32, k)
					if m: _barb(g, p - ray * .46, -ray * .44, ray.cross(Y) * .28, k)
			else:
				var fire: bool = e.b == 1
				for i in (7 if m else 5):
					var r := d.rotated(Y, i * 2.4)
					var a := base + r * (.28 + f * .57)
					var height: float = .38 + .68 * g.hash01(i + 2)
					if fire:
						_shard(g, a, a + (Y * height + r * .38) * (1. + .4 * f), .131, k)
						g.chip(a + Y * (height + f * 1.34), .061 * k, g.hot, k)
					else:
						var p := a + Y * (.34 + sin(u * PI) * height)
						_shard(g, p, p + (r - Y * f) * .53, .155, k)
						if m: g.chip(a + Y * .34, .047, g.amber, k)
		8:
			if e.n < 3:
				# A short, oriented beat trails each of the two somersaults.
				var v := d.rotated(d.cross(Y), .88 - 2.31 * u)
				g.sickle(o + Y * .82, v, d.cross(Y).cross(v), 1.2, .115, 1.85, k)
				if m: g.chip(o + Y * .82 + v * 1.33, .064, g.hot, k)
				return
			if e.b == 0:
				var boost: bool = m and e.drop >= 3.
				var height := 1. + clampf(e.drop / 6., 0., 1.)
				for i in count:
					var ray := d.rotated(Y, i * TAU / count)
					var p := o + ray * (.4 + f * (3.2 if boost else 2.2))
					var tip := p + Y * height * (.34 + .76 * sin(PI * u)) + ray * .60
					_shard(g, p, tip, .213 * k, k)
					if m: g.chip(tip + Y * (.15 + u * 1.12), .065 * k, g.hot, k)
			elif e.b == 1:
				for i in (5 if m else 3):
					var v := d.rotated(Y, i * TAU / (5 if m else 3))
					var z := o + v * (.52 + 1.57 * f)
					_arc(g, o + Y * .37 + v * .36, z, i + floori(e.age * 19.), k)
					g.glint(z, .22, k)
			else:
				for i in 8:
					var v := d.rotated(Y, i * PI * .25)
					var p := o + v * (.69 + 3.42 * f)
					_shard(g, p, p + Y * .63 + v * .42, .213, k)
					if m: _barb(g, p + v * .48, -v * .61, v.cross(Y) * .35, k)
		14:
			match e.b:
				0: # A separate ring of actual rocks rises in growth_ink.
					for i in 8:
						var ray := X.rotated(Y, i * PI * .25)
						var a := o + ray * (.87 + f * .79)
						_shard(g, a, a + Y * (1.75 - f) + ray * .53, .14, k)
						if m: g.rune(o + ray * 2.34, Y, .25, k)
				1:
					for i in (3 if m else 2):
						var ray := d.rotated(Y, i * TAU / (3 if m else 2) + f * 3.2)
						var p := o + Y * (.46 + f * 1.17)
						g.sickle(p, ray, ray.cross(Y) * .79 + Y * .61, .89, .163, 2.75, k)
				2:
					for i in count:
						var v := d.rotated(Y, i * TAU / count)
						var a := o + v * (.42 + f * 1.76) + Y * sin(u * PI) * .69
						var z := a + v * .52 + Y * (.52 - f)
						_shard(g, a, z, .25 * k, k)
						if m: _shard(g, z, z + v * .48, .143 * k, k)
