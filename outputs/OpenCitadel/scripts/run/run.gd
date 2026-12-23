extends "res://scripts/run/hero.gd"
## 本局边界。调用方负责世界快照同步和交互距离，运行时不持有任何节点引用。
const Storage = preload("res://scripts/run/store.gd")
const EnemyData = preload("res://data/enemies.gd")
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
	_create_hero(hero)
	_next_floor()
	_catalog(hero)

func _next_floor() -> void:
	d.floor += 1
	d.merge({
		"pos":Vector3.ZERO, "safe_pos":Vector3.ZERO, "face":Vector3.FORWARD,
		"motion":Vector3.ZERO, "jumps":0, "roll_cd":0., "ult":0.0,
		"objects":{}, "layout":{}, "enemies":{}, "seen":{}, "combat":{}, "defeated":{},
		"locked":false, "boss_dead":false, "flawless":false, "angel":false,
		"choices":{}, "refreshes":0, "stock":[], "angel_rolled":false
	}, true)
	_stock()

func can_exit_floor() -> bool:
	if d.is_empty() or not d.boss_dead or d.locked or d.pending > 0 or d.hp <= 0.0:
		return false
	return _available("portal", "portal")

func advance_floor() -> bool:
	if not can_exit_floor():
		return false
	_next_floor()
	return true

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

func save() -> bool:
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
	profile.active = {"id":d.run_id, "floor":d.floor}
	if not _write_profile():
		return _fail("档案写入失败，请检查存储空间")
	# 新局首次存盘清除上局备份，保证修订号只在同一个 run_id 内比较。
	if d.revision == 1:
		_store.clear("run")
	if not _store.write("run", d):
		return _fail("存档写入失败，请检查存储空间")
	return true

func _snapshot() -> Dictionary:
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
	for skill in d.skills:
		var cap: int = SKILLS[skill.id].cap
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
	if d.is_empty() or d.run_id in profile.ended or reason not in ["death", "portal", "restart"]:
		return false
	if reason == "portal" and not can_exit_floor():
		return false
	var row := {
		"reason":reason, "run_id":d.run_id, "level":d.level, "kills":d.kills,
		"gold":d.gold, "earned":d.earned, "spent":d.spent, "elapsed":d.elapsed,
		"skills":d.skills.size(), "seed":d.seed, "flawless":d.flawless, "boss_dead":d.boss_dead,
		"nightmare":d.get("nightmare",false)
	}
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
	d.skills.append({"id":id, "level":1, "cd":0.0, "charges":info.cap})
	return _ok(tr("学会 · ") + tr(info.title))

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

func kill(id: String, kind: String, rank: int, pos: Vector3, angel_chance: float = Def.ANGEL_CHANCE) -> bool:
	if id in d.defeated or rank < 0 or rank > 2 or (rank == 2 and d.boss_dead):
		return false
	d.defeated[id] = true
	d.kills += 1
	_catalog(kind)
	give_xp(Def.XP[rank])
	var bounds: Array = Def.COINS[rank]
	var coins := _loot.randi_range(bounds[0], bounds[1])
	earn(coins)
	message = tr("+%d 金币   +%d 经验") % [coins, Def.XP[rank]]
	if rank == 2:
		d.boss_dead = true
		d.locked = false
		if d.flawless:
			d.angel_rolled = true
			d.angel = angel_chance >= 1.0 or (angel_chance > 0.0 and _loot.randf() < angel_chance)
			if "无伤守望" not in profile.achievements:
				profile.achievements.append("无伤守望")
	# Forest enemies make one mutually exclusive roll. Boss rewards are separate.
	if rank < 2 and EnemyData.TYPES.has(kind):
		var result := ForestLoot.reward(kind, _loot.randi_range(0, 99))
		if not result.is_empty():
			var item := make_gear(result[0], 3) if result[1] == 3 else trophy(result[0], result[1])
			drop(item, pos)
		return true
	if _loot.randf() < Def.DROP_GEAR[rank]:
		drop(_random_gear(), pos)
	var potion_chance:float=Nightmare.POTION_DROP if rank==0 and d.get("nightmare",false) else Def.DROP_POTION[rank]
	if _loot.randf() < potion_chance:
		drop(potion("hp" if _loot.randf() < 0.75 else "mp"), pos + Vector3(0.45,0,0))
	if rank > 0 and _loot.randf() < Def.DROP_BOOK[rank]:
		_drop_book(pos - Vector3(0.45,0,0))
	return true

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
