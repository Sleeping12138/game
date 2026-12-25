extends RefCounted
## Store expiry times on each item in simulation seconds.
## Direct hits enter once through Combat.weapon_damage. Bonus hits bypass that
## path completely, so there is no critical roll, charge, siphon or recursion.
const UP = Vector3.UP
const EPS = .00001
const AREA_RADIUS = 1.5
const FLANK_LIMIT = .70710678 # 45 degrees either side of the lateral axis.
const Motion = preload("res://data/movement.gd")

static func _gear(c, slot: String, id: String) -> Dictionary:
	var item: Dictionary = c.d.gear.get(slot, {})
	return item if item.get("id", "") == id else {}

static func begin(c) -> void:
	var plate := _gear(c, "chest", "roll_plate")
	if plate.is_empty() and not c.state.has("cave_rolling"): return
	var period := Motion.cooldown(c.d)
	var cd: float = c.d.get("roll_cd", 0.)
	if Motion.phase(cd, period) >= 0. and not plate.is_empty():
		c.state.cave_rolling = plate.uid
	elif c.state.has("cave_rolling"):
		if not plate.is_empty() and plate.uid == c.state.cave_rolling:
			# Preserve the fraction of a frame that elapsed after the roll ended.
			var since := maxf(0., period - cd - Motion.DURATION)
			plate.guard_end = c.d.elapsed - since + 1.5
		c.state.erase("cave_rolling")

static func incoming(c, raw: float, source: String) -> float:
	var plate := _gear(c, "chest", "roll_plate")
	var now: float = c.d.elapsed
	if source == "spike" or plate.get("guard_end", 0.) <= now + EPS or plate.get("guard_ready", 0.) > now + EPS:
		return c.run.hurt(raw,false,1.,source!="spike")
	# Only damage reaching HP consumes the one-hit guard.
	var dealt: float = c.run.hurt(raw, false, .75)
	if dealt > 0.:
		plate.erase("guard_end")
		plate.guard_ready = now + 5.
		c.fx.burst(c.player.global_position + UP * .82, Color("ffcc73"), 7)
	return dealt

static func basic(c, ordinary: bool) -> bool:
	# The controller also flags the charged and airborne attacks as "ordinary".
	# Only the four basic combo cuts and legacy basic attacks qualify here.
	return ordinary and c.state.get("v3", {}).get("action", 0) in [0, 1, 2, 3, 4] and not c.run.disarmed()

static func lance(c, e: Dictionary, ordinary: bool) -> bool:
	return basic(c, ordinary) and not _gear(c, "weapon", "sting_lance").is_empty() and c.flat(e.pos - c.player.global_position).length_squared() >= 6.25

static func _bonus(c, e: Dictionary, amount: float, same_target := false) -> void:
	if not e.dead and amount > 0. and c._target(e, -INF, INF):
		# Pay the normal kill reward, but do not activate player hit or kill bonuses.
		var kind = c.DamageKind.ECHO if same_target else c.DamageKind.SECONDARY
		c._damage_enemy(e, c.rules.defend(e, amount, false), false, true, 0, kind)

static func _area(c, center: Vector3, power: float, height: float, origin_id := "") -> void:
	for other in c.near:
		if not c._target(other, center.y - .45, center.y + height): continue
		if c.flat(other.pos - center).length_squared() > AREA_RADIUS * AREA_RADIUS: continue
		if c.melee_line(center + UP * .54, other.pos + UP * (.54 + other.lift)):
			_bonus(c, other, power, other.id == origin_id)

static func _gloves(c, e: Dictionary, loss: float, serial: int) -> void:
	var item := _gear(c, "hands", "quake_gloves")
	if item.is_empty() or item.get("quake_swing", -1) == serial: return
	var now: float = c.d.elapsed
	# A missing serial means the previous swing missed, or a heavy cut intervened.
	var consecutive: bool = item.get("quake_swing", -1) + 1 == serial
	item.quake_swing = serial
	var count: int = item.get("quake_count", 0) if consecutive and item.get("quake_end", 0.) > now + EPS else 0
	item.quake_count = (count + 1) % 3
	item.quake_end = now + 3.
	if item.quake_count != 0: return
	c.fx.arc(e.pos + UP * .13, AREA_RADIUS, .14, Color("ffcd73"))
	c.fx.burst(e.pos + UP * .2, Color("e6bf84"), 9)
	_area(c, e.pos, loss * .30, 1.6, e.id)

static func _pincer(c, e: Dictionary, loss: float) -> void:
	var item := _gear(c, "weapon", "tide_axe")
	if item.is_empty() or e.dead: return
	var toward: Vector3 = c.flat(c.player.global_position - e.pos).normalized()
	if toward.is_zero_approx() or absf(toward.dot(e.face)) > FLANK_LIMIT + EPS: return
	var now: float = c.d.elapsed
	var expiry: Dictionary = item.get("clamps", {})
	if expiry.get(e.id, 0.) > now + EPS: return
	for id in expiry.keys():
		if expiry[id] <= now + EPS: expiry.erase(id)
	expiry[e.id] = now + 2.
	item.clamps = expiry
	c.fx.burst(e.pos + UP * (e.lift + .7), Color("ff8247"), 7)
	_bonus(c, e, loss * .35, true)

static func _refract(c, e: Dictionary, loss: float, cast: Dictionary) -> void:
	# Projectile arts share the original cast's hit ledger even though they
	# do not use its melee-only primary flag. Ignore delayed growth fields.
	if cast.is_empty() or cast.has("kind") or cast.get("hits", 0) != 0: return
	var item := _gear(c, "neck", "prism_neck")
	if item.is_empty() or item.get("prism_ready", 0.) > c.d.elapsed + EPS: return
	var origin: Vector3 = e.pos + UP * (.7 + e.lift)
	var best := 16.
	var chosen: Dictionary = {}
	for other in c.near:
		if other.id == e.id or not c._target(other, -INF, INF): continue
		var at: Vector3 = other.pos + UP * (.7 + other.lift)
		var dist := origin.distance_squared_to(at)
		if dist > best or not c.world.visible_at(other.pos) or not c.clear_line(origin, at): continue
		chosen = other
		best = dist
	if chosen.is_empty(): return
	item.prism_ready = c.d.elapsed + 3.
	var tip: Vector3 = chosen.pos + UP * (.7 + chosen.lift)
	c.fx.beam(origin, tip, .051, Color("92eeff"))
	c.fx.burst(tip, Color("b597ff"), 8)
	_bonus(c, chosen, loss * .40)

static func contact(c, e: Dictionary, loss: float, ordinary: bool, cast: Dictionary) -> void:
	if not ordinary:
		_refract(c, e, loss, cast)
		return
	var attack: Dictionary = c.state.get("v3", {})
	var serial: int = attack.get("serial", c.state.get("cave_swing", 0))
	if basic(c, ordinary):
		_pincer(c, e, loss)
		_gloves(c, e, loss, serial)
		return
	if c.run.disarmed() or _gear(c, "weapon", "ember_maul").is_empty(): return
	if attack.get("action", 0) != 5 or attack.ratio < 1. or attack.slam_step != 1: return
	if c.state.get("cave_impact", -1) == serial: return
	# The first successful primary contact fixes the impact point and attack
	# power. Other contacts, knockback, weapon swaps and tremors cannot move it.
	c.state.cave_impact = serial
	var at: Vector3 = e.pos
	at.y = c.world.ground(at)
	if not c.state.has("cave_pools"): c.state.cave_pools = []
	c.state.cave_pools.append({"at":at, "next":c.d.elapsed + 1., "left":2, "power":c._sheet.atk * .2})

static func pools(c) -> void:
	if not c.state.has("cave_pools"): return
	var active: Array = c.state.cave_pools
	for i in range(active.size() - 1, -1, -1):
		var pool: Dictionary = active[i]
		while pool.left > 0 and c.d.elapsed + EPS >= pool.next:
			_area(c, pool.at, pool.power, .85)
			pool.left -= 1
			pool.next += 1.
		if pool.left == 0:
			active.remove_at(i)
		elif c.world.visible_at(pool.at):
			c.fx.arc(pool.at + UP * .06, AREA_RADIUS, AREA_RADIUS, Color(.96,.24,.06,.24))
			c.fx.arc(pool.at + UP * .08, AREA_RADIUS, .063, Color(1.,.61,.21,.86))
	if active.is_empty(): c.state.erase("cave_pools")
