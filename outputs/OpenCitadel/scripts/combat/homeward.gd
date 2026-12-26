extends RefCounted
## Shared retreat for streamed encounters. The save holds only the waypoints
## still to walk. Collision queries and unfinished searches belong to the scene.
const Stats = preload("res://data/enemies.gd")
const UP = Vector3.UP
const CELL = 0.6
const LIMIT = 640
const DIRS = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
var jobs := {}
var probes := 0

func begin(e: Dictionary) -> void:
	if e.rank == 2 or e.owner in ["morgas", "ember_boss"] or e.dead:
		return
	# The two water-bound court creatures already swim back in _timers.
	if e.get("court_id", 0) in [5, 12]:
		return
	if e.has("moving"):
		e.moving = false
	if not e.pos.is_equal_approx(e.home) and not e.has("homeward"):
		e.homeward = [e.home]

func clear(e: Dictionary) -> void:
	e.erase("homeward")
	e.erase("homeward_landing")
	jobs.erase(e.id)

func _floor_at(c, p: Vector3) -> Vector3:
	return c.abyss.world.snap(p) if c.abyss else c.rules.ground(p)

func _open(c, e: Dictionary, a: Vector3, b: Vector3) -> bool:
	if c.abyss:
		var mine = c.abyss
		var u = mine.by_id.get(e.id)
		if u == null:
			# Unloaded units use the same terrain and footprint checks.
			u = {"serial": e.abyss_id, "spawn": e.home, "radius": Stats.stats(e.kind).r}
		return absf(a.y - b.y) <= mine.world.STEP and mine.director._walkable(u, b)
	return c.rules.can_walk_from(e, a, b)

func _segment(c, e: Dictionary, a: Vector3, b: Vector3) -> bool:
	var previous := a
	var count := maxi(1, ceili(c.flat(b - a).length() / 0.2))
	for i in range(1, count + 1):
		var p := _floor_at(c, a.lerp(b, float(i) / count))
		if not _open(c, e, previous, p):
			return false
		previous = p
	return true

func _plan(c, e: Dictionary, dt: float) -> void:
	# Only search after a blocked stride. Cap work across the entire encounter.
	var job: Dictionary = jobs[e.id]
	if job.has("retry"):
		job.retry -= dt
		if job.retry <= 0.0:
			jobs.erase(e.id)
		return
	if job.is_empty():
		job.origin = e.pos
		job.points = {Vector2i.ZERO: e.pos}
		job.parent = {}
		job.frontier = {Vector2i.ZERO: 0.0}
		job.cost = {Vector2i.ZERO: 0.0}
	for _i in 8:
		if job.frontier.is_empty() or job.points.size() > LIMIT:
			jobs[e.id] = {"retry": 1.25}
			return
		if probes >= 24:
			return
		probes += 1
		var best := Vector2i.ZERO
		var score := INF
		for key in job.frontier:
			if job.frontier[key] < score:
				best = key
				score = job.frontier[key]
		job.frontier.erase(best)
		var p: Vector3 = job.points[best]
		if c.flat(e.home - p).length() <= CELL and _segment(c, e, p, e.home):
			while best != Vector2i.ZERO:
				e.homeward.append(job.points[best])
				best = job.parent[best]
			jobs.erase(e.id)
			return
		for dir in DIRS:
			var key: Vector2i = best + dir
			var cost: float = job.cost[best] + CELL
			if cost >= job.cost.get(key, INF):
				continue
			var to := _floor_at(c, job.origin + Vector3(key.x, 0, key.y) * CELL)
			if not _segment(c, e, p, to):
				continue
			job.points[key] = to
			job.parent[key] = best
			job.cost[key] = cost
			job.frontier[key] = cost + 1.3 * c.flat(to - e.home).length()

func _move(c, e: Dictionary, motion: Vector3) -> bool:
	if c.abyss:
		var at := _floor_at(c, e.pos + motion)
		if not _open(c, e, e.pos, at):
			return false
		c.rules.place(e, at)
		return true
	if c.rules.walk(e, motion):
		return true
	return e.get("court_id", 0) == 19 and c.rules._shore_step(e, motion)

func step(c, e: Dictionary, dt: float) -> bool:
	if not e.has("homeward"):
		return false
	if e.has("homeward_landing"):
		var landing: Vector3 = e.homeward_landing
		c.rules.place(e, e.pos.move_toward(landing, 5.0 * dt))
		if e.pos.is_equal_approx(landing):
			e.erase("homeward_landing")
		return true
	if e.aggro:
		# A fresh player hit can pull a retreating enemy back into battle.
		clear(e)
		return false
	if e.stun > 0.0 and c.actors.has(e.id):
		return true
	if jobs.has(e.id):
		_plan(c, e, dt)
		return true
	var target: Vector3 = e.homeward.back()
	var delta: Vector3 = c.flat(target - e.pos)
	var speed := clampf(Stats.stats(e.kind).speed, 1.8, 4.2)
	if e.get("gravity_until", 0.0) > c.d.elapsed:
		speed *= 0.5
	if delta.length_squared() > 0.000001:
		var motion := delta.limit_length(speed * dt)
		var heading := delta.normalized()
		var angle: float = e.face.signed_angle_to(heading, UP)
		e.face = e.face.rotated(UP, clampf(angle, -dt * 12.0, dt * 12.0)) if not e.face.is_zero_approx() else heading
		if absf(angle) > 0.65:
			e.stride = 0.0
			return true
		if not _move(c, e, motion):
			e.homeward = [e.home]
			e.stride = 0.0
			jobs[e.id] = {}
			return true
		if c.procession:
			e.steps += motion.length() / (1.36 if e.rank else 1.05)
			e.stride = 1.0
		else:
			e.stride = fposmod(e.stride + motion.length() * 0.61, 1.0)
		if c.ember:
			e.moving = true
	if c.flat(target - e.pos).length_squared() <= 0.000001:
		# Remove sub-millimetre roundoff only after a legal, complete stride.
		if absf(target.y - e.pos.y) < 0.001:
			c.rules.place(e, target)
		e.homeward.pop_back()
		if e.homeward.is_empty():
			clear(e)
			e.stride = 0.0
			e.patrol_pause = 0.45
			if c.ember:
				e.moving = false
	return true
