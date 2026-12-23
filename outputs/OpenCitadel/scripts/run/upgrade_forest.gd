extends RefCounted
## Upgrade a resumed run in place. The old terrain, roster and loot stay authoritative.
const Enemies=preload("res://data/enemies.gd")
const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const OLD_ROLL_PERIOD:=.90

static func upgrade(d:Dictionary) -> void:
	var previous:bool=d.get("nightmare",false)
	if previous and d.get("forest_balance",0)>=2: return
	d.forest_balance=2
	d.nightmare=true
	# Keep elapsed roll time, including the original invulnerability window.
	if not previous and d.get("roll_cd",0.)>0.:
		d.roll_cd+=Motion.cooldown(d)-OLD_ROLL_PERIOD
	if not previous and not d.boss_dead and d.layout.get("open_field",false):
		d._bind_forest_guardians=true
	for id in d.enemies:
		var e:Dictionary=d.enemies[id]
		if d.defeated.has(id) or (d.boss_dead and id=="morgas"): e.dead=true
		if e.dead: continue
		if id in ["forest_00","forest_01"]:
			e.tutorial=true
			continue
		var stats:Dictionary=Enemies.TYPES[e.kind]
		var base:float=stats.hp*(1.+Enemies.LEVEL_STEP*(d.floor-1))
		var health:=Nightmare.health(base,stats.rank)
		if e.max_hp==health: continue
		var fraction:=float(e.hp)/maxf(1.,e.max_hp)
		e.max_hp=health
		e.hp=e.max_hp*fraction

static func bind_guardians(d:Dictionary) -> void:
	# World.setup may have restored an older roster. Bind its original IDs
	# before Combat.setup mounts survivors or creates any missing actors.
	if not d.erase("_bind_forest_guardians") or d.layout.has("guardians"): return
	var guardians:={}
	for s in d.layout.get("spawns",[]):
		if s.kind not in Nightmare.BLESSINGS or guardians.has(s.kind): continue
		var e:Dictionary=d.enemies.get(s.id,{})
		if e.get("dead",false) and not d.defeated.has(s.id): continue
		guardians[s.kind]=s.id
		if not e.is_empty() and not d.defeated.has(s.id): e.guardian=true
	# The v7 compressed map cache is keyed by dictionary identity.
	d.layout=d.layout.duplicate()
	d.layout.guardians=guardians
