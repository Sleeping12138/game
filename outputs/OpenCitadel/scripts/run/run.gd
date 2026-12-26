extends "res://scripts/run/hero.gd"
## 本局边界。调用方负责世界快照同步和交互距离，运行时不持有任何节点引用。
const EmberRoster = preload("res://scripts/combat/ember/roster.gd")
const Storage = preload("res://scripts/run/store.gd")
const EnemyData = preload("res://data/enemies.gd")
const OuterCourt = preload("res://scripts/world/crimson/perimeter.gd")
const VERSION = 1

# The combat controller snapshots active gestures before the store serializes d.
signal saving

var settings := {"revision":0, "keys":{}, "volume":0.65, "shake":true, "fullscreen":false, "language":"zh_CN"}
var profile := {"revision":0, "heroes":["warrior"], "unlocks":[], "achievements":[], "history":[], "ended":{}, "active":{}, "catalog":{}, "difficulty":1}
var _store
var _last_profile: Dictionary
var _combat := RandomNumberGenerator.new()
var _world := RandomNumberGenerator.new()

func _init(path: String = "user://citadel") -> void:
	_store = Storage.new(path)
	settings.merge(_store.latest("settings"), true)
	profile.merge(_store.latest("profile"), true)
	_last_profile = profile.duplicate(true)
	_recover_result()

func new_game(run_seed: int, hero: String = "warrior") -> void:
	flush_autosave()
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	_loot.seed = run_seed ^ 0x62ae17
	_combat.seed = run_seed ^ 0x4b16fb
	_world.seed = run_seed ^ 0x12a170
	var pool := Def.START_POOL.duplicate()
	for key in profile.unlocks:
		if key in EQUIPMENT and key not in pool:
			pool.append(key)
	d = {"run_id":id, "revision":0, "version":VERSION, "seed":run_seed, "pool":pool, "floor":0, "nightmare":true, "forest_balance":2}
	message = ""
	d.phoenix_due = EmberLoot.SWORD not in profile.unlocks
	d.white_flame = EmberLoot.WHITE in profile.unlocks
	_create_hero(hero)
	_next_floor()
	_catalog(hero)

func new_azure_preview(run_seed: int) -> void:
	new_preview(run_seed, 2)

func new_preview(run_seed: int, target_floor: int) -> void:
	# Reset the floor-local state without simulating a victory, unlock or reward.
	new_game(run_seed)
	while d.floor < target_floor:
		_next_floor()

func _next_floor() -> void:
	d.floor += 1
	d.erase("ember_drawbridge")
	d.merge({
		"pos":Vector3.ZERO, "safe_pos":Vector3.ZERO, "face":Vector3.FORWARD,
		"motion":Vector3.ZERO, "jumps":0, "roll_cd":0., "ult":0.0,
		"objects":{}, "layout":{}, "enemies":{}, "seen":{}, "combat":{}, "defeated":{},
		"locked":false, "boss_dead":false, "flawless":false, "angel":false,
		"ember_groups":{}, "choices":{}, "refreshes":0, "stock":[], "angel_rolled":false
	}, true)
	_stock()

func can_exit_floor() -> bool:
	if d.is_empty() or not d.boss_dead or d.locked or d.pending > 0 or d.hp <= 0.0:
		return false
	if d.layout.get("abyss", false) and not d.defeated.has("abyss_boss"):
		return false
	if d.floor==3 and (not d.layout.get("ember_encounters",false) or not d.defeated.has("ember_boss")):return false
	if d.floor==4 and (not d.has("ember_clear") or d.layout.get("procession")!=1 or not d.defeated.has("crimson_boss")):return false
	return _available("portal", "portal")

func advance_floor() -> bool:
	# Campaign portals use the transactional transitions below.
	if not can_exit_floor() or d.layout.get("abyss", false) or d.floor>=3:
		return false
	_next_floor()
	return true

# Keep the live scene on its original dictionary until the complete destination
# is durable. _next_floor replaces root fields and draws the next shop stock.
func _descend(prepare:Callable,clear_key:String,validate:Callable,error:String,preview:=false)->bool:
	var previous:=d
	var loot_before:=_loot.state
	d=previous.duplicate()
	d[clear_key]={"flawless":d.flawless,"kills":d.kills,"elapsed":d.elapsed}
	if preview:d[clear_key].preview=true
	_next_floor()
	if prepare.call(d) and validate.call(d.layout):
		if save():return true
	else:
		_fail(error)
	d=previous
	_loot.state=loot_before
	return false

func descend_to_azure(prepare:Callable)->bool:
	if d.is_empty() or d.floor!=1 or not can_exit_floor():return false
	var ready:=func(layout:Dictionary)->bool:
		return layout.get("biome")=="azure" and not layout.get("tiles",[]).is_empty() \
			and layout.get("abyss",false) and layout.has_all(["abyss_exit","abyss_angel"]) \
			and layout.get("spawns",[]).any(func(s):return s.id=="abyss_boss" and s.kind=="abyss_23")
	return _descend(prepare,"forest_clear",ready,"紫晶矿渊生成失败，仍停留在幽暗森林")

func descend_to_ember(prepare:Callable)->bool:
	if d.is_empty() or d.floor!=2 or not d.layout.get("abyss",false) or not can_exit_floor():return false
	return _descend(prepare,"mine_clear",EmberRoster.complete,"赤焰熔都生成失败，仍停留在紫晶矿渊")

static func valid_crimson_layout(layout:Dictionary)->bool:
	if layout.get("biome")!="crimson" or layout.get("procession")!=1 or layout.get("tiles",[]).is_empty():
		return false
	for key in ["spawn","boss","crimson_exit"]:
		if not layout.get(key) is Vector3 or not layout[key].is_finite():return false
	var rows=layout.get("spawns",[])
	var expected:={}
	for key in EnemyData.Crimson:
		expected["crimson_boss" if key=="crimson_22" else key]=key
	if layout.get("court_expansion",0)==1:
		for slot in OuterCourt.PATROL.size():
			expected[OuterCourt.actor_id(slot)]=OuterCourt.kind(slot)
	if not rows is Array or rows.size()!=expected.size():return false
	for spawn in rows:
		if not spawn is Dictionary or not expected.has(spawn.get("id")) or expected[spawn.id]!=spawn.get("kind"):return false
		if not spawn.get("pos") is Vector3 or not spawn.pos.is_finite():return false
		if spawn.id=="crimson_boss" and spawn.pos!=layout.boss:return false
		expected.erase(spawn.id)
	return expected.is_empty()

func descend_to_crimson(prepare:Callable,preview:=false)->bool:
	if d.is_empty() or d.floor!=3 or d.layout.get("biome")!="ember" or not can_exit_floor():return false
	var ready:=func(layout:Dictionary)->bool:
		return layout.get("court_expansion")==1 and valid_crimson_layout(layout) and not d.objects.has("portal")
	return _descend(prepare,"ember_clear",ready,"血泣神庭生成失败，仍停留在赤焰熔都",preview)

func randf_combat() -> float:
	return _combat.randf()

func roll_world() -> float:
	return _world.randf()

func _catalog(id: String) -> void:
	profile.catalog[id] = true

func _unlock(id: String, title: String) -> void:
	if id not in profile.unlocks:
		profile.unlocks.append(id)
	if title not in profile.achievements:
		profile.achievements.append(title)

func save_settings() -> bool:
	settings.revision += 1
	return _store.write("settings", settings)

func _write_profile() -> bool:
	if _last_profile == profile:
		return true
	profile.revision += 1
	if not _store.write("profile", profile):
		return false
	_last_profile = profile.duplicate(true)
	return true

# Main thread owns both fields. Only detached data crosses to the disk thread.
# Keep the active transaction and the newest not-yet-started snapshot. A
# burst of kills cannot build an unlimited queue or commit an old revision last.
var _writer := Thread.new()
var _queued := {}

func _write_later(frozen: Dictionary) -> bool:
	if frozen.is_empty(): return false
	if _writer.is_started():
		_queued = frozen
		return true
	if _writer.start(_store.commit.bind("run", frozen)) == OK:
		return true
	# Thread creation can fail on resource-constrained systems.
	return _store.commit("run", frozen)

func poll_autosave() -> bool:
	if not _writer.is_started() or _writer.is_alive(): return true
	return _finish_write(false)

func flush_autosave() -> bool:
	if not _writer.is_started(): return true
	return _finish_write(true)

func _finish_write(block: bool) -> bool:
	var ok: bool = _writer.wait_to_finish() == true
	if not _queued.is_empty():
		var next := _queued
		_queued = {}
		var accepted: bool = _store.commit("run", next) if block else _write_later(next)
		ok = accepted and ok
	if not ok: return _fail("存档写入失败，请检查存储空间")
	return true

func _notification(what: int) -> void:
	# Normal owners drain explicitly. A RefCounted at zero references can
	# no longer call methods on itself, so join its dependencies directly.
	if what==NOTIFICATION_PREDELETE and _writer.is_started():
		if _writer.wait_to_finish()!=true: push_error("Background save failed on release")
		if not _queued.is_empty() and not _store.commit("run",_queued):
			push_error("Pending save failed on release")

# True for an automatic request means a frozen snapshot was accepted.
# Manual, first, and cross-floor saves always wait for durable storage.
func save(automatic := false) -> bool:
	var background: bool = automatic and d.get("floor")==1 and d.get("revision",0)>0 \
			and profile.active.get("id")==d.get("run_id") and profile.active.get("floor")==1
	if background: poll_autosave()
	else: flush_autosave()
	if d.is_empty() or d.run_id in profile.ended or d.hp <= 0.0:
		return false
	saving.emit()
	d.revision += 1
	d.rng = [_loot.state, _combat.state, _world.state]
	for group in [d.bag, d.gear.values(), d.skills]:
		for item in group:
			_catalog(item.id)
	for key in d.passives:
		_catalog(key)
	# On a descent, never raise the profile floor before the corresponding
	# world exists on disk. A crash between writes can resume the newer world.
	if profile.active.get("id","")==d.run_id and profile.active.floor<d.floor:
		if not _store.write("run", d):
			# A rename can fail after the new temporary file was verified.
			# Use the same recovery rule as restore() so disk and UI agree.
			var disk: Dictionary = _store.latest("run")
			if disk.get("run_id")!=d.run_id or disk.get("revision")!=d.revision or disk.get("floor")!=d.floor:
				return _fail("换层存档失败，请检查存储空间")
		profile.active = {"id":d.run_id, "floor":d.floor}
		if not _write_profile():
			# The new world is already committed. Mount it and retry the profile
			# in the post-mount save instead of returning to the previous floor.
			message = "已保存新楼层，玩家档案待重试"
		return true
	profile.active = {"id":d.run_id, "floor":d.floor}
	if not _write_profile():
		return _fail("档案写入失败，请检查存储空间")
	# 新局首次存盘清除上局备份，保证修订号只在同一个 run_id 内比较。
	if d.revision == 1:
		_store.clear("run")
	if background:
		if not _write_later(_store.freeze_run(d)):
			return _fail("存档写入失败，请检查存储空间")
	elif not _store.write("run", d):
		return _fail("存档写入失败，请检查存储空间")
	return true

func _snapshot() -> Dictionary:
	flush_autosave()
	var saved: Dictionary = _store.latest("run")
	if saved.get("version") != VERSION or not saved.get("run_id") or saved.get("hp", 0) <= 0.0:
		return {}
	if not profile.active.is_empty() and (saved.run_id != profile.active.id or saved.floor < profile.active.floor):
		return {}
	if saved.run_id in profile.ended or FileAccess.file_exists(_store.folder.path_join("ended_" + saved.run_id + ".sav")):
		return {}
	return saved

func can_continue() -> bool:
	return not _snapshot().is_empty()

func restore() -> bool:
	var saved := _snapshot()
	if saved.is_empty():
		return false
	d = saved
	if not d.has("ember_groups"): d.ember_groups = {}
	if not d.has("phoenix_due"): d.phoenix_due = EmberLoot.SWORD not in profile.unlocks
	d.white_flame = EmberLoot.WHITE in profile.unlocks
	_restore_growth_ranks()
	_restore_skills()
	EnemyData.discard_retired(d)
	_loot.state = d.rng[0]
	_combat.state = d.rng[1]
	_world.state = d.rng[2]
	message = ""
	return true

func _restore_skills() -> void:
	# Old wave/spin/dash/roar IDs map directly to the corresponding new moves.
	# Never turn the discarded timed transformation into a free storm.
	var active: int = d.combat.get("arts", {}).get("id", 0)
	if active != Arts.U:
		d.ult = 0.0
	if active != 11 and d.combat.get("art_invincible", false):
		d.combat.erase("art_invincible")
	d.blood = maxf(0.0, d.get("blood", 0.0))
	if not d.has("skill_points"):
		d.skill_points = floori(float(d.level) / Def.SKILL_POINT_INTERVAL)
	if active != 7: d.combat.erase("charge_guard")
	for skill in d.skills:
		if not skill.has("branch") or skill.level < 2 or skill.branch not in [0, 1, 2]:
			skill.branch = -1
		var cap := skill_cap(skill)
		skill.charges = clampi(skill.get("charges", cap), 0, cap)
		if cap > 1 and skill.charges < cap and skill.cd <= 0.0:
			skill.cd = cooldown(skill)

func _recover_result() -> void:
	# 若上一次在写完终态、写入档案前退出，重放未完成结算。
	if profile.active.is_empty() or profile.active.id in profile.ended:
		return
	var marker: Dictionary = _store.latest("ended_" + profile.active.id)
	if marker.is_empty() or marker.result.run_id != profile.active.id:
		return
	_record(marker)

func _record(marker: Dictionary) -> bool:
	var row: Dictionary = marker.result
	if row.run_id in profile.ended:
		return false
	for key in ["unlocks", "achievements"]:
		for entry in marker.get(key, []):
			if entry not in profile[key]:
				profile[key].append(entry)
	profile.ended[row.run_id] = row.reason
	profile.history.push_front(row)
	if not _write_profile():
		profile.ended.erase(row.run_id)
		profile.history.pop_front()
		return _fail("无法写入战绩")
	return true

func end_run(reason: String) -> bool:
	flush_autosave()
	if d.is_empty() or d.run_id in profile.ended or reason not in ["death", "portal", "restart"]:
		return false
	if reason == "portal" and (not can_exit_floor() or d.floor==3):
		return false
	var row := {
		"reason":reason, "run_id":d.run_id, "level":d.level, "kills":d.kills,
		"gold":d.gold, "earned":d.earned, "spent":d.spent, "elapsed":d.elapsed,
		"skills":d.skills.size(), "seed":d.seed, "flawless":d.flawless, "boss_dead":d.boss_dead,
		"nightmare":d.get("nightmare",false)
	}
	row.floor = d.floor
	for key in ["forest_clear","mine_clear","ember_clear"]:
		if d.has(key):row[key]=d[key]
	# 先永久写终态，再失效本局及备份。即使档案回退，复原旧 run.sav 也不可续玩。
	var marker := {"revision":d.revision+1, "result":row, "unlocks":profile.unlocks, "achievements":profile.achievements}
	if not _store.write("ended_" + d.run_id, marker):
		return _fail("无法写入本局结算")
	if not _record(marker):
		return false
	_store.clear("run")
	return true

func earn(coins: int) -> void:
	d.gold += maxi(coins, 0)
	d.earned += maxi(coins, 0)

func _pay(coins: int) -> bool:
	if coins < 0 or coins > d.gold:
		return _fail("金币不足")
	d.gold -= coins
	d.spent += coins
	return true

# Like the shop, distance and visibility are checked by the interaction controller.
func study(id: String) -> bool:
	if id not in SKILLS or SKILLS[id].hero != d.hero:
		return _fail("此招无法学习")
	if not _skill(id).is_empty():
		return _fail("已学会此招")
	if d.skills.size() >= Def.MAX_SKILLS:
		return _fail("四个技能槽已满，本局无法替换")
	var info: Dictionary = SKILLS[id]
	if not _pay(info.price):
		return false
	d.skills.append({"id":id, "level":1, "branch":-1, "cd":0.0, "charges":info.cap})
	return _ok(tr("学会 · ") + tr(info.title))

func manual_block(id: String) -> String:
	var skill := _skill(id)
	if skill.is_empty() or not Paths.PATHS.has(id): return "请先学会此招"
	if skill.level >= Def.MAX_SKILL_LEVEL: return "已满级"
	if skill.level + manual_count(id) >= Def.MAX_SKILL_LEVEL: return "秘籍已足够升满"
	if d.bag.size() >= Def.BAG_SIZE: return "背包已满"
	if d.gold < manual_price(id): return "还缺 %d 金币" % (manual_price(id) - d.gold)
	return ""

func buy_manual(id: String) -> bool:
	var reason := manual_block(id)
	if not reason.is_empty(): return _fail(reason)
	if not _pay(manual_price(id)): return false
	_store_item(book(id))
	return _ok("已购入%s秘籍，可在技能加点页直升" % SKILLS[id].title)

# Validate the quoted rank and branch again before committing any resources.
# The UI supplies a drop ID only after checking the player's reach.
func upgrade_skill(id: String, branch: int, method: String, expected: int, drop_id := "", bag_index := -1) -> bool:
	var skill := _skill(id)
	if skill.is_empty() or id not in Paths.PATHS or SKILLS[id].hero != d.hero:
		return _fail("请先学会此招")
	if skill.level != expected or branch < 0 or branch >= Paths.PATHS[id].size():
		return _fail("请选择有效的进阶路线")
	var path: int = skill.get("branch", -1)
	var legacy: bool = path < 0 and skill.level >= 2
	if path >= 0 and path != branch: return _fail("进阶路线已固定")
	if legacy != (method == "legacy"): return _fail("请先选择进阶路线")
	if not legacy and skill.level >= Def.MAX_SKILL_LEVEL: return _fail("技能已满级")
	var old_cap := skill_cap(skill)
	match method:
		"points":
			if d.skill_points < 1: return _fail("技能点不足")
			if not _pay(skill_cost(id)): return false
			d.skill_points -= 1
			skill.level += 1
		"book":
			if not drop_id.is_empty():
				if not _available(drop_id, "loot") or not matches_manual(d.objects[drop_id].item, id):
					return _fail("找不到对应秘籍")
				if not learn_drop(drop_id): return false
			else:
				if bag_index < 0:
					bag_index = d.bag.find_custom(func(it): return matches_manual(it, id))
				if bag_index < 0 or not matches_manual(_bag_item(bag_index), id):
					return _fail("缺少对应秘籍")
				if not learn(bag_index): return false
		"legacy":
			pass
		_:
			return _fail("无效的升级方式")
	skill.branch = branch
	var cap := skill_cap(skill)
	if cap > old_cap:
		# A formerly single-use step may already be recharging.
		var available: int = int(skill.cd <= 0.) if old_cap == 1 else skill.charges
		skill.charges = available + cap - old_cap
	return _ok("%s · %s  Lv.%d" % [SKILLS[id].title, Paths.PATHS[id][branch][0], skill.level])

func _random_gear() -> Dictionary:
	return make_gear(_pick(d.pool))

func _stock() -> void:
	d.stock = [potion("hp"), potion("hp"), potion("mp"), _random_gear(), _random_gear(), _random_gear()]

func price(item: Dictionary) -> int:
	if item.kind == "potion":
		if item.id=="hp" and d.get("nightmare",false): return Nightmare.POTION_PRICE
		return Def.POTIONS[item.id].price
	return int(ceil(sale_price(item) * 1.4))

func sale_price(item: Dictionary) -> int:
	if item.get("kind") == "trophy":
		return ForestLoot.PRICES[item.quality] * item.count
	if item.get("kind") != "gear":
		return 0
	return EQUIPMENT[item.id].sale + floori(item.paid * Def.REFUND)

func refresh_cost() -> int:
	return d.refreshes * Def.REFRESH_STEP

func refresh() -> bool:
	if not _pay(refresh_cost()):
		return false
	d.refreshes += 1
	_stock()
	return _ok("商人更换了货物")

func buy(index: int) -> bool:
	if index < 0 or index >= d.stock.size():
		return _fail("货物已售罄")
	if d.bag.size() >= Def.BAG_SIZE:
		return _fail("背包已满")
	var item: Dictionary = d.stock[index]
	if not _pay(price(item)):
		return false
	_store_item(item)
	d.stock.remove_at(index)
	return _ok(tr("买入 · ") + name_of(item))

func sell(index: int) -> bool:
	var item := _bag_item(index)
	if item.get("kind") not in ["gear", "trophy"]:
		return _fail("商店收购装备和战利品")
	var value := sale_price(item)
	d.bag.remove_at(index)
	earn(value)
	return _ok(tr("售出 · +%d 金币") % value)

func forge_cost(item: Dictionary) -> int:
	if item.get("kind") != "gear" or item.level >= Def.FORGE_COSTS.size():
		return -1
	return Def.FORGE_COSTS[item.level]

func forge(item: Dictionary) -> bool:
	if disarmed() and is_same(item, d.gear.weapon):
		return _fail("请先拾回武器")
	var cost := forge_cost(item)
	if cost < 0:
		return _fail("已达强化上限")
	var found := false
	for owned in d.bag + d.gear.values():
		if is_same(item, owned):
			found = true
			break
	if not found:
		return _fail("装备已移出背包")
	if not _pay(cost):
		return false
	item.level += 1
	item.paid += cost
	_limit_resources()
	return _ok(tr("强化成功 · ") + name_of(item))

func _drop_book(pos: Vector3, preferred: String = "") -> void:
	var pool := book_pool()
	if pool.is_empty():
		earn(Def.BOOK_TO_GOLD)
		return
	drop(book(preferred if preferred in pool else _pick(pool)), pos)

func _available_passives() -> Array:
	var available := PASSIVES.keys()
	for id in d.passives:
		available.erase(id)
	if double_jump():
		available.erase("feather")
	return available

func _bonus(pos: Vector3) -> void:
	var available := _available_passives()
	if available.is_empty():
		_drop_book(pos)
	else:
		grant_passive(_pick(available))

# randf includes 1.0. Retain the established draw order even for guaranteed boss drops.
func _roll_drop(chance: float) -> bool:
	var sample := _loot.randf()
	return chance >= 1.0 or sample < chance

func kill(id: String, kind: String, rank: int, pos: Vector3, angel_chance: float = Def.ANGEL_CHANCE, secondary := false) -> bool:
	if id in d.defeated or rank < 0 or rank > 2 or (rank == 2 and d.boss_dead):
		return false
	var crimson:bool=d.layout.get("biome")=="crimson"
	if crimson or kind.begins_with("crimson_"):
		var unit:Dictionary=d.enemies.get(id,{})
		if not crimson or d.floor!=4 or not EnemyData.allowed(d.layout,kind) or EnemyData.stats(kind).rank!=rank:return false
		if unit.get("kind")!=kind or unit.get("rank")!=rank or not unit.get("dead",false) or unit.get("owner","")!="":return false
		if rank==2 and (not d.locked or id!="crimson_boss" or kind!="crimson_22"):return false
		if rank<2 and id!=kind:
			if unit.get("id")!=id:return false
			if id=="night_parade":
				# This event cannot stand in for an elite at the smith.
				if kind!="crimson_16" or not d.choices.get("night_parade",false):return false
			elif rank!=0 or not d.layout.get("spawns",[]).any(func(s):return s.id==id and s.kind==kind):
				return false
	var abyss: bool = d.layout.get("abyss", false)
	var ember: bool = d.layout.get("ember_encounters",false)
	var outer:=ember and id.begins_with("rim_")
	if ember or d.layout.get("biome")=="ember" or not EmberRoster.stats(kind).is_empty():
		var who:Dictionary=d.enemies.get(id,{})
		if not ember or d.floor!=3 or not EnemyData.allowed(d.layout,kind) or EnemyData.stats(kind).rank!=rank or who.get("kind")!=kind or not who.get("dead",false) or who.get("owner","")!="":return false
		var serial:int=EnemyData.stats(kind).id
		if outer and d.layout.get("ember_city",0)<2:return false
		if id!=EmberRoster.actor_id(serial,outer):return false
		var key := EmberLoot.group(serial)
		if key > 24 or who.get("id") != id or who.get("rank") != rank or who.get("egg",false): return false
		if rank == 1 and d.get("ember_groups",{}).has(EmberLoot.encounter(key,outer)): return false
		if key == 23 and not d.enemies.get(EmberRoster.twin_id(id,serial),{}).get("dead",false):return false
		if rank==2 and (not d.locked or id!="ember_boss" or kind!="ashcrown_phoenix"):return false
	if abyss or kind.begins_with("abyss_") or d.layout.get("biome") == "azure":
		# Only the matching campaign actor can pay out. Decoys, summons and
		# breakable crystals have no independent entry in the kill ledger.
		var enemy: Dictionary = d.enemies.get(id, {})
		if not abyss or d.floor != 2 or not EnemyData.allowed(d.layout,kind) or EnemyData.stats(kind).rank != rank \
				or enemy.get("kind") != kind or enemy.get("id", id) != id \
				or not enemy.get("dead", false) or enemy.get("rank") != rank or enemy.get("owner", "") != "":
			return false
		if rank == 2 and (not d.locked or id != "abyss_boss" or kind != "abyss_23"):
			return false
	d.defeated[id] = true
	d.kills += 1
	if not secondary: skill_kill()
	_catalog(kind)
	give_xp(Def.XP[rank])
	var bounds: Array = Def.COINS[rank]
	var coins := _loot.randi_range(bounds[0], bounds[1])
	var regional: bool = rank < 2 and (abyss or EnemyData.TYPES.has(kind))
	var result := []
	if regional:
		var roll := 0 if abyss and kind in AbyssLoot.FIXED else _loot.randi_range(0, 99)
		if abyss:
			coins += AbyssLoot.extra_gold(kind, roll)
			result = AbyssLoot.reward(kind, roll)
		else:
			result = ForestLoot.reward(kind, roll)
	earn(coins)
	message = tr("+%d 金币   +%d 经验") % [coins, Def.XP[rank]]
	if rank == 2:
		d.boss_dead = true
		d.locked = false
		if d.flawless and not crimson:
			d.angel_rolled = true
			d.angel = angel_chance >= 1.0 or (angel_chance > 0.0 and _loot.randf() < angel_chance)
			if "无伤守望" not in profile.achievements:
				profile.achievements.append("无伤守望")
		if crimson and d.has("ember_clear"):
			d.objects.portal={"kind":"portal","pos":d.layout.crimson_exit,"used":false}
		if ember:
			d.objects.portal={"kind":"portal","pos":d.layout.ember_exit,"used":false}
			if d.angel:d.objects.angel={"kind":"angel","pos":d.layout.ember_angel,"used":false}
		if abyss:
			# Only introduce these objects once the encounter has actually ended.
			d.objects.portal = {"kind":"portal", "pos":d.layout.abyss_exit, "used":false}
			if d.angel:
				d.objects.angel = {"kind":"angel", "pos":d.layout.abyss_angel, "used":false}
	if crimson:
		if id=="night_parade":
			drop(trophy("wedding_bell",1),pos)
			message+="   百鬼夜行 · 迎亲铜铃"
			return true
		_court_reward(kind,rank,pos)
		return true
	# 区域掉落和通用掉落互斥。金币已自动结算，空签也不再追加物品。
	if regional:
		if not result.is_empty():
			var item := make_gear(result[0], 3) if result[1] == 3 else trophy(result[0], result[1])
			drop(item, pos)
		return true
	if ember:
		if rank == 2:
			_phoenix_reward(d.enemies[id],pos)
		else:
			if not d.has("ember_groups"): d.ember_groups = {}
			result = EmberLoot.reward(EnemyData.stats(kind).id,_loot.randi_range(0,99),d.ember_groups,outer)
			if not result.is_empty():
				drop(make_gear(result[0],3) if result[1] == 3 else trophy(result[0],result[1]),pos)
	elif _roll_drop(Def.DROP_GEAR[rank]):
		drop(_random_gear(), pos)
	var potion_chance:float=Nightmare.POTION_DROP if rank==0 and d.get("nightmare",false) else Def.DROP_POTION[rank]
	if _roll_drop(potion_chance):
		drop(potion("hp" if _loot.randf() < 0.75 else "mp"), pos + Vector3(0.45,0,0))
	if rank > 0 and _roll_drop(Def.DROP_BOOK[rank]):
		_drop_book(pos - Vector3(0.45,0,0))
	return true

func _court_reward(kind:String,rank:int,pos:Vector3) -> void:
	var roll:=_loot.randi_range(0,99)
	if rank==2:
		# Align the row across the court. The rooted boss dies in the open
		# centre of the belfry. All four rewards are in reach from the same point.
		var side:=Vector3(-1.,0.,-1.).normalized()
		var exclusive:=CourtLoot.bride(roll)
		drop(make_gear(exclusive,3) if exclusive!="" else _random_gear(),pos-side*.53)
		drop(trophy("bride_tear",2),pos+side*.53)
		drop(potion("hp" if _loot.randf()<.75 else "mp"),pos-side*1.54)
		# Court guarantees a physical manual even for a new or fully trained hero.
		var pool:=book_pool()
		if pool.is_empty():
			for id in SKILLS:
				if SKILLS[id].hero==d.hero and _skill(id).is_empty():pool.append(id)
		if pool.is_empty():
			for id in SKILLS:
				if SKILLS[id].hero==d.hero:pool.append(id)
		drop(book(_pick(pool)),pos+side*1.54)
		return
	var row:=CourtLoot.draw(kind,roll)
	if not row.is_empty():
		if row[1]==3:
			d.choices.court_legend="drop"
			drop(make_gear(row[0],3),pos)
		else:
			drop(trophy(row[0],row[1]),pos)
	if rank==1 and CourtLoot.eligible(d):
		message+="   可找守夜铁匠免费重铸"

func court_reforge(smith:String) -> bool:
	if not CourtLoot.eligible(d) or d.hp<=0. or not _available(smith,"forge"):
		return _fail("当前无法重铸")
	if d.bag.size()>=Def.BAG_SIZE:
		return _fail("请先腾出一格背包")
	var row:Array=_pick(CourtLoot.ELITES.values())
	var item:=make_gear(row[2],3)
	_store_item(item)
	d.choices.court_legend="forge"
	return _ok("免费重铸 · "+name_of(item))

func _phoenix_reward(boss:Dictionary, pos:Vector3) -> void:
	var first:bool = d.get("phoenix_due", EmberLoot.SWORD not in profile.unlocks)
	if boss.get("laid",false) and boss.get("remaining",3) == 0 and not boss.get("revived",false):
		if EmberLoot.WHITE not in profile.unlocks:
			_unlock(EmberLoot.WHITE, "断羽者 · 白焰")
			message += "   解锁白焰"
		d.white_flame = true
		for item in d.gear.values() + d.bag + d.stock:
			if item.id == EmberLoot.SWORD: item.white = true
		for obj in d.objects.values():
			if obj.get("item",{}).get("id") == EmberLoot.SWORD: obj.item.white = true
	if first:
		_unlock(EmberLoot.SWORD, "三羽归炉 · 烬翎剑")
		d.phoenix_due = false
		message += "   解锁烬翎剑"
		drop(make_gear(EmberLoot.SWORD,3),pos)
	elif _roll_drop(Def.DROP_GEAR[2]):
		drop(_random_gear(),pos)

func broken(id: String) -> bool:
	var obj: Dictionary = d.objects.get(id, {})
	if obj.get("kind") not in ["crate", "barrel", "pot", "wall"] or obj.used:
		return false
	obj.used = true
	var coins := _loot.randi_range(4, 15)
	earn(coins)
	if _loot.randf() < 0.23:
		drop(potion("hp" if _loot.randf() < 0.8 else "mp"), obj.pos)
	return _ok(tr("发现 %d 枚金币") % coins)

func open_chest(id: String) -> bool:
	if not _available(id, "chest"): return false
	var chest: Dictionary = d.objects[id]
	if Nightmare.guards_left(d,chest)>0 or chest.group in d.choices: return false
	d.choices[chest.group] = id
	chest.used = true
	# Only a saved, pre-scatter clearing still has a shared seal.
	if chest.group == "oath":
		for obj in d.objects.values():
			if obj.kind == "chest" and obj.group == "oath":
				obj.used = true
	earn(_loot.randi_range(30, 60))
	match _loot.randi_range(0, 4):
		0:
			# A passive from a chest is silent. Preserve unrelated combat messages.
			var previous:=message
			_bonus(chest.pos)
			message=previous
		1:
			drop(_random_gear(), chest.pos)
		_:
			_drop_book(chest.pos)
	return true

func _altar_offer(id: String) -> Dictionary:
	var obj: Dictionary = d.objects[id]
	if obj.has("offer"):
		# A saved, unclaimed offer may predate the warrior's innate second jump.
		if obj.offer.reward == "feather" and double_jump():
			obj.offer.reward = "book"
		return obj.offer
	var options := ["hp", "max_hp", "gold"]
	var old := []
	for item in d.bag:
		if item.kind == "gear":
			old.append(item)
	if not old.is_empty():
		options.append("gear")
	var deal := {"cost":_pick(options)}
	match deal.cost:
		"hp": deal.amount = _loot.randi_range(12, 25)
		"max_hp": deal.amount = _loot.randi_range(5, 12)
		"gold": deal.amount = _loot.randi_range(35, 65)
		"gear":
			var equipment: Dictionary = _pick(old)
			deal.uid = equipment.uid
			deal.item_name = name_of(equipment)
	var rewards := ["book"]
	rewards.append_array(_available_passives())
	deal.reward = _pick(rewards)
	obj.offer = deal
	return deal

func _reward_text(deal: Dictionary) -> String:
	if deal.reward == "book":
		if book_pool().is_empty():
			return tr("%d 金币") % Def.BOOK_TO_GOLD
		return tr("一本随机战士技能书")
	var ability: Dictionary = PASSIVES[deal.reward]
	return tr(ability.title) + " · " + tr(ability.desc)

func offer(id: String) -> String:
	if not _available(id, "altar"):
		return tr("祭坛已经沉寂")
	var deal := _altar_offer(id)
	var text := ""
	match deal.cost:
		"hp": text = tr("%d 点当前生命") % deal.amount
		"max_hp": text = tr("%d 点生命上限") % deal.amount
		"gold": text = tr("%d 枚金币") % deal.amount
		"gear": text = tr("背包中的 %s") % deal.item_name
	return tr("献出 %s\n获得 %s") % [text, _reward_text(deal)]

func accept(id: String) -> bool:
	if not _available(id, "altar"):
		return _fail("祭坛已经沉寂")
	var deal := _altar_offer(id)
	if deal.reward in d.passives:
		return _fail("已有此被动，献祭取消")
	match deal.cost:
		"hp":
			if d.hp <= deal.amount:
				return _fail("必须保留生命")
			hurt(deal.amount, true)
		"max_hp":
			if d.base.hp <= deal.amount:
				return _fail("必须保留生命上限")
			d.base.hp -= deal.amount
			_limit_resources()
		"gold":
			if not _pay(deal.amount):
				return false
		"gear":
			var index: int = d.bag.find_custom(func(item): return item.uid == deal.uid)
			if index < 0:
				return _fail("祭品已不在背包")
			d.bag.remove_at(index)
	d.objects[id].used = true
	if deal.reward == "book":
		message = _reward_text(deal)
		_drop_book(d.objects[id].pos)
		return true
	return grant_passive(deal.reward)

func bless(id: String) -> bool:
	if not d.angel or not _available(id, "angel"):
		return _fail("天使已经离去")
	d.objects[id].used = true
	var cap := stats()
	d.hp = cap.hp
	d.mp = cap.mp
	message = tr("天使赐福 · 生命和魔法已满")
	_bonus(d.objects[id].pos)
	return true

func read_letter(id: String) -> bool:
	if not _available(id, "letter"):
		return false
	d.objects[id].used = true
	_unlock("wings", "迟到的换岗令")
	return _ok("发现换岗令 · 后续冒险中可获得信使翼靴")
