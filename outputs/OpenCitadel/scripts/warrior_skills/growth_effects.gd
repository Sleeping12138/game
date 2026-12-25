extends RefCounted
## Branches which outlive a cast. Arts.fields is their entire persistent state.
## Only battle time advances it. No node, enemy or mutable live cast is serialized.
const Ink = preload("growth_ink.gd")
const UP = Vector3.UP
const EPS = 0.00001
var ink: Ink
var render_enabled := DisplayServer.get_name() != "headless"

func clear():
	if is_instance_valid(ink):
		ink.reset()

# Separate hit ledgers prevent a late hit from adopting a newer cast's bonuses
# or being mistaken for a direct hit that triggers another delayed attack.
func _field(s, kind: String, at: Vector3, span: float, source: Dictionary) -> Dictionary:
	var f := {
		"kind":kind, "at":at, "age":0.0, "span":span, "next":0.0,
		"id":source.id, "rank":source.rank, "branch":source.branch,
		"scale":source.scale, "serial":source.serial,
		"units":{}, "per":{}, "hits":0, "total":0.0
	}
	s.fields.append(f)
	return f

func _inside(s, e, at: Vector3, radius: float, height := 2.35) -> bool:
	return s.flat(e.pos - at).length_squared() <= (radius + s.radius(e) * 0.5) ** 2 and s.valid(e, at, height)

func _blast(s, f, at: Vector3, radius: float, power: float, beat := 101):
	for e in s.recipients():
		if not _inside(s, e, at, radius): continue
		var factor := power
		if f.kind == "cross" and s.flat(e.pos - at).length() <= 1.05:
			factor *= 2.0
		if s.apply(f, beat, e, factor, false) and not e.dead and f.kind == "slam" and f.rank == 3:
			s.c.cc.impulse(e, s.flat(e.pos - at).normalized(), 2.2, 2.9, 1.1)

# Find an unobstructed point on the ground in front of the hero.
func _front(s, distance: float) -> Vector3:
	var p: Vector3 = s.origin
	for i in range(1, ceili(distance * 4) + 1):
		var pt: Vector3 = s.origin + s.axis * minf(i * 0.25, distance)
		pt.y = s.c.world.ground(pt)
		if absf(pt.y - p.y) > 0.55 or not s.line(p, pt): break
		p = pt
	return p

func start(s):
	if s.id == 7 and s.ctx.branch == 2:
		s.ctx.shadows = [s.origin]
	if s.id == 11 and s.ctx.branch in [0, 1]:
		var focus := _front(s, 2.5)
		var nearest := INF
		for e in s.recipients():
			var delta: Vector3 = s.flat(e.pos - s.origin)
			if delta.length() >= nearest or delta.dot(s.axis) < delta.length() * 0.45: continue
			if not _inside(s, e, s.origin, 5.6, 1.74): continue
			focus = e.pos
			nearest = delta.length()
		s.ctx.focus = focus
		if s.ctx.branch == 1:
			var f := _field(s, "formation", focus, s.duration, s.ctx)
			f.axis = s.axis
			f.released = false
			f.next = 0.0

func step(s, _prev, _dt):
	if s.id != 7 or not s.ctx.has("shadows") or s.ctx.get("struck", false): return
	var points: Array = s.ctx.shadows
	if s.p.position.distance_to(points.back()) >= 1.6:
		points.append(s.p.position)
	if s.back > 0.0:
		s.ctx.struck = true
		if s.ctx.rank == 3:
			for pt in points:
				var f := _field(s, "echo", pt, 0.2, s.ctx)
				s.fx.evt("arc", f.at + UP * 0.85, s.axis, 2.3, 7, 0.22)
				_blast(s, f, f.at, 2.3, 0.46)

func finish(s, natural):
	if s.id == 11 and s.ctx.get("branch", -1) == 1:
		for f in s.fields:
			if f.kind == "formation" and f.serial == s.ctx.serial:
				f.released = true
				f.span = f.age + (2.0 if natural and f.rank == 3 else 0.0)
				f.next = f.age + 0.2
	if natural and s.id == 1 and s.ctx.get("branch", -1) == 0 and s.ctx.rank == 3:
		_field(s, "whirlwind", s.origin, 3.0, s.ctx)

func hit(s, instance, n, e, power):
	if e.dead or instance.get("branch", -1) != 1: return
	match instance.id:
		3:
			# Mirror each primary contact once per clone, including aerial cuts.
			for i in instance.rank - 1:
				s.apply(instance, 100 + n * 2 + i, e, power * 0.25, false)
		4:
			if s.c.cc.mobile(e):
				var f := _field(s, "slam", e.pos, 3.0, instance)
				f.target = e.id
		9:
			var cross: bool = instance.rank == 3 and e.get("rift_until", 0.0) > s.d.elapsed
			var f := _field(s, "rift", e.pos, 0.32, instance)
			f.target = e.id
			f.axis = s.axis
			if cross:
				e.erase("rift_until")
				s.fx.impact(e.pos, 2.1, 9)
				_blast(s, f, e.pos, 2.1, 1.0)
			elif instance.rank == 3:
				e.rift_until = s.d.elapsed + 2.0

func pulse(s, n, _power):
	var skill: Dictionary = s.ctx
	var path_id: int = skill.get("branch", -1)
	if path_id < 0: return
	var master: bool = skill.rank == 3
	var at: Vector3 = s.p.position
	match s.id:
		5:
			if path_id == 2 and master:
				_field(s, "gravity", at, 3.0, skill)
		8:
			if n != 3: return
			if path_id == 0 and master and skill.drop >= 3.0:
				_field(s, "meteor", at, 0.28, skill)
			if path_id == 1:
				var f := _field(s, "lightning", at, 0.68, skill)
				f.targets = []
				f.source = at
			if path_id == 2 and master:
				var f := _field(s, "cracks", at, 0.48, skill)
				f.tips = []
				f.axis = s.axis
				f.tips.resize(8)
				f.tips.fill(at)
		11:
			if path_id == 0 and master and n == 8:
				_field(s, "blade", skill.focus, 0.26, skill)
			if path_id == 1:
				for f in s.fields:
					if f.kind == "formation" and f.serial == skill.serial:
						_echoes(s, f, n)
		13:
			if path_id == 0 and master and n == 2:
				_field(s, "vortex", _front(s, 1.7), 2.0, skill)
			if path_id == 1:
				var center := _front(s, 1.75)
				s.fx.evt("cross_mark", center + UP * 0.9, s.axis, 1.31, 13, 0.91, n)
				if n == 2:
					_blast(s, _field(s, "scar", center, 0.28, skill), center, 1.6, 0.45)
					if master: _field(s, "cross", center, 0.5, skill)
		14:
			if path_id == 0:
				_stone_circle(s, skill, at, 1.65)
				if master: _field(s, "outer", at, 0.6, skill)

func flurry_offsets(s) -> Array:
	var side: Vector3 = s.p.face.cross(UP) * 0.95
	return [side, -side] if s.ctx.rank == 3 else [-s.p.face * 0.8]

# Distance sampling along the swept projectile keeps terrain spacing independent
# of frame rate. A wall ends the path before any new tiles beyond it can spawn.
func path(s, j):
	var source: Dictionary = j.instance
	if source.id != 6 or source.get("branch", -1) not in [1, 2]: return
	var next: float = j.get("next_tile", 0.56)
	while j.step >= next:
		var pt: Vector3 = j.at - j.dir * (j.step - next)
		pt.y = s.c.world.ground(pt)
		if source.branch == 1:
			var f := _field(s, "magma", pt, 3.0, source)
			f.axis = j.dir
			f.next = 0.24
		else:
			var f := _field(s, "rock", pt, 0.68, source)
			_blast(s, f, pt, 0.98, 0.32)
		next += 1.52
	j.next_tile = next

func _stone_circle(s, source, at: Vector3, radius: float):
	var f := _field(s, "spires", at, 0.57, source)
	var count := 8 if radius < 2.0 else 14
	f.points = []
	for i in count:
		var p: Vector3 = at + Vector3.RIGHT.rotated(UP, TAU * i / count) * radius
		p.y = s.c.world.ground(p)
		if absf(p.y - at.y) > 1.2 or not s.line(at, p): continue
		f.points.append(p)
		_blast(s, f, p, 1.02, 0.85)
	s.fx.evt("ring", at, Vector3.BACK, radius, 14, 0.31, 0, f.branch)

func _echoes(s, f, beat: int):
	var side: Vector3 = f.axis.cross(UP) * 1.34
	for i in 2:
		var pos: Vector3 = f.at + (side if i == 0 else -side)
		if not s.line(f.at, pos): continue
		s.fx.evt("arc", pos + UP * 0.95, (f.at - pos).normalized(), 1.98, 11, 0.17, beat + i, f.branch)
		_blast(s, f, pos, 2.05, 0.18, 101 + beat * 2 + i)

func _pull(s, f, ending: bool):
	if f.age + EPS < f.next and not ending: return
	if ending and f.kind != "gravity": return
	var slow: bool = f.kind == "gravity"
	f.next += 0.2
	for e in s.recipients():
		if not _inside(s, e, f.at, 5.0 if slow else 4.0, 3.4): continue
		if slow and not ending:
			e.get("court_owner",e).gravity_until = s.d.elapsed + minf(f.span - f.age, 0.3)
			continue
		if not slow and int(round(f.next * 5.0)) % 3 == 1:
			s.apply(f, 110 + roundi(f.next * 5.0), e, 0.19, false)
		if not e.dead:
			var delta: Vector3 = s.flat(e.pos - f.at)
			s.c.cc.pull(e.get("court_owner",e), f.at + delta.limit_length(0.7), 0.20 if slow else 0.33)

func _burn(s, f, end: bool):
	if not end and f.age + EPS < f.next: return
	f.next += 0.50
	if end:
		if f.rank != 3: return
		s.fx.evt("ring", f.at, f.axis, 1.65, 6, 0.24, 0, f.branch)
		for i in 6:
			s.fx.evt("rock", f.at, Vector3.RIGHT.rotated(UP, TAU * i / 6) * 1.5 + UP * 4.5, 0.11, 6, 0.53)
	for e in s.recipients():
		if not _inside(s, e, f.at, 1.65 if end else 1.17): continue
		# Adjacent pools overlap. Never count the same eruption twice.
		var key := "magma_burst_until" if end else "magma_hit_until"
		if e.get(key, 0.) > s.d.elapsed + EPS: continue
		e.get("court_owner",e)[key] = s.d.elapsed + 0.4
		s.apply(f, 110 + roundi(f.next * 2), e, 0.87 if end else 0.21, false)

func _lightning(s, f):
	if f.age + EPS < f.next: return
	var target
	var best := 4.0 if f.targets.is_empty() else 4.6
	var origin: Vector3 = f.source
	for e in s.recipients():
		if e.id in f.targets: continue
		var dist := origin.distance_to(e.pos)
		if dist >= best or not s.valid(e, origin, 2.5): continue
		target = e
		best = dist
	if target != null or f.targets.is_empty():
		var pt: Vector3 = target.pos + UP * (target.lift + 0.65) if target else origin
		var bolt := _field(s, "bolt", pt, 0.24, f)
		bolt.from = pt + UP * 6.0 if f.targets.is_empty() else origin + UP * 0.8
	if target != null:
		f.source = target.pos
		f.targets.append(target.id)
		s.apply(f, 110, target, 1.02, false)
	if target == null or f.targets.size() >= (5 if f.rank == 3 else 1):
		f.span = 0.0
	f.next += 0.098

func _cracks(s, f):
	for i in f.tips.size():
		if f.tips[i] == null: continue
		var ray: Vector3 = f.axis.rotated(UP, TAU * i / f.tips.size())
		var last: Vector3 = f.tips[i]
		var pos: Vector3 = f.at + ray * minf(5.8, f.age * 12.1)
		pos.y = s.c.world.ground(pos)
		if absf(pos.y - last.y) > 0.53 or not s.line(last, pos):
			f.tips[i] = null
			continue
		f.tips[i] = pos
		s.fx.evt("split", last + UP * 0.05, pos + UP * 0.05, 0.12, 8, 0.27, 0, f.branch)
		_blast(s, f, pos, 0.73, 0.87)

func _detonate(s, f):
	match f.kind:
		"blade", "cross", "meteor":
			var size: float = {"blade":2.8, "cross":2.6, "meteor":4.15}[f.kind]
			s.fx.impact(f.at, size, f.id, f.branch)
			_blast(s, f, f.at, size, 0.84 if f.kind == "cross" else 1.25)
		"outer":
			_stone_circle(s, f, f.at, 3.28)
		"rock":
			if f.rank == 3:
				for i in 7:
					var speed := Vector3.RIGHT.rotated(UP, TAU * i / 7) * 6.2 + UP * 3.25
					s.fx.evt("rock", f.at + UP * 0.4, speed, 0.14, 6, 0.45)
				_field(s, "shards", f.at, 0.37, f)
		"rift":
			var e = s.d.enemies.get(f.target)
			if not e or not _inside(s, e, f.at, 5.0): return
			var pos: Vector3 = e.pos + UP * (e.lift + 0.9)
			var ray: Vector3 = f.axis.cross(UP) + UP * 0.53
			s.fx.evt("split", pos - ray, pos + ray, 0.15, 9, 0.24, 0, f.branch)
			s.apply(f, 111, e, 0.63, false)

func _advance(s, f):
	var ending: bool = f.age + EPS >= f.span
	match f.kind:
		"slam":
			var e = s.d.enemies.get(f.target)
			if not e or e.dead: return true
			if e.lift <= EPS and e.v.y <= 0.0:
				s.fx.impact(e.pos, 2.5, 4, f.branch)
				_blast(s, f, e.pos, 2.5, 0.9)
				return true
		"whirlwind", "gravity", "vortex": _pull(s, f, ending)
		"magma": _burn(s, f, ending)
		"lightning": _lightning(s, f)
		"cracks": _cracks(s, f)
		"shards": _blast(s, f, f.at, 0.5 + f.age * 6.2, 0.32)
		"formation":
			if f.released and f.age + EPS >= f.next:
				f.next += 0.4
				_echoes(s, f, 10 + roundi(f.age * 10))
		_:
			if ending: _detonate(s, f)
	return ending

func tick(s, dt):
	# Iterate only jobs present at the start of this step. Secondary waves and
	# splinters spawned by an expiring job begin next step, even after restore.
	for i in range(s.fields.size() - 1, -1, -1):
		var f: Dictionary = s.fields[i]
		f.age += dt
		if _advance(s, f): s.fields.remove_at(i)
	if not render_enabled: return
	if not s.fields and s.return_time <= 0.0 and not s.route(3, 1) and not s.route(7, 2):
		clear()
		return
	if not is_instance_valid(ink):
		ink = Ink.new()
		s.fx.add_child(ink)
	ink.draw_world(s, flurry_offsets(s) if s.route(3, 1) else [])
