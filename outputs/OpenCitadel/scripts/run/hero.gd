extends RefCounted
## 英雄的即时状态和物品实例。所有会跨存档的值均落在 d 字典中。
const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Def = preload("res://data/adventure.gd")
const SKILLS = Def.SKILLS
const STATS = Def.STATS
const GROWTH = Def.GROWTH
const PASSIVES = Def.PASSIVES
const QUALITY = Def.QUALITY
const SLOTS = Def.SLOTS
const EQUIPMENT = Def.EQUIPMENT

var d: Dictionary = {}
var message: String = ""
var _loot := RandomNumberGenerator.new()

func _ok(text: String) -> bool:
	message = tr(text)
	return true

func _fail(text: String) -> bool:
	message = tr(text)
	return false

func _pick(pool: Array):
	return pool[_loot.randi_range(0, pool.size() - 1)]

func _create_hero(hero: String) -> void:
	var spec: Dictionary = Def.HEROES[hero]
	d.merge({
		"hero":hero, "base":spec.base.duplicate(), "level":1, "xp":0, "pending":0,
		"hp":spec.base.hp, "mp":spec.base.mp, "energy":0, "ult":0.0, "elapsed":0.0,
		"kills":0, "gold":0, "earned":0, "spent":0,
		"skills":[], "passives":[], "gear":{}, "bag":[], "serial":0
	}, true)
	d.gear.weapon = make_gear(spec.weapon, 0)

func tick(dt: float) -> Dictionary:
	d.elapsed += dt
	d.ult = maxf(0.0, d.ult - dt)
	if d.ult < 0.00001:
		d.ult = 0.0
	var sheet := stats()
	var regen:float=Def.REGEN
	if d.get("nightmare",false):
		regen=Nightmare.MANA_REGEN
		d.potion_cd=maxf(0.,d.get("potion_cd",0.)-dt)
		if d.potion_cd<.00001: d.potion_cd=0.
	d.mp = minf(sheet.mp, d.mp + dt * regen)
	for skill in d.skills:
		skill.cd = maxf(0.0, skill.cd - dt)
		if skill.cd < 0.00001:
			skill.cd = 0.0
	return sheet

func need_xp() -> int:
	return Def.XP_BASE + Def.XP_STEP * (d.level - 1)

func give_xp(amount: int) -> void:
	d.xp += maxi(0, amount)
	while d.xp >= need_xp():
		d.xp -= need_xp()
		d.level += 1
		d.pending += 1

func choose(key: String) -> bool:
	if d.pending <= 0 or not GROWTH.has(key):
		return _fail("没有可用属性点")
	d.base[key] += GROWTH[key]
	d.pending -= 1
	return _ok(tr(STATS[key]) + " +" + fmt_add(key, GROWTH[key]))

func bonus() -> Dictionary:
	var values := {}
	for key in STATS:
		values[key] = 0.0
	for item in d.gear.values():
		var adds := item_stats(item)
		for key in adds:
			values[key] += adds[key]
	return values

func stats() -> Dictionary:
	var s := bonus()
	for key in STATS:
		s[key] += d.base[key]
	s.crit = clampf(s.crit, 0.0, 1.0)
	s.reach = EQUIPMENT[d.gear.weapon.id].reach if d.gear.has("weapon") else 1.4
	s.atk *= 1.0 + Def.TALENT * (1.0 - clampf(d.hp / s.hp, 0.0, 1.0))
	if d.ult > 0.0:
		for k in ["atk","speed","haste","reach"]:
			s[k] *= Def.TACTIC[k]
	return s

func _limit_resources() -> void:
	var s := stats()
	d.hp = minf(d.hp, s.hp)
	d.mp = minf(d.mp, s.mp)

func hurt(raw: float, pure: bool = false) -> float:
	var amount := maxf(0.0, raw)
	if not pure:
		if Motion.evading(d.get("roll_cd",0.),Motion.cooldown(d)): return 0.
		amount *= Def.RESISTANCE / (Def.RESISTANCE + stats().def)
		if d.ult > 0.0:
			amount *= Def.TACTIC.incoming
	amount = minf(amount, d.hp)
	if amount > 0.0:
		d.hp -= amount
		if d.locked:
			d.flawless = false
	return amount

func charge() -> void:
	if d.ult <= 0.0:
		var gain := Def.ENERGY_GAIN + (Def.ECHO_GAIN if "echo" in d.passives else 0)
		d.energy = mini(Def.MAX_ENERGY, d.energy + gain)

func activate() -> bool:
	if d.energy < Def.MAX_ENERGY or d.ult > 0.0:
		return _fail("战神能量尚未蓄满")
	d.energy = 0
	d.ult = Def.TACTIC.duration
	return _ok("战神降临")

func double_jump() -> bool:
	return Def.HEROES[d.hero].double_jump or "feather" in d.passives or d.gear.get("feet", {}).get("id") == "wings"

func grant_passive(id: String) -> bool:
	if id not in PASSIVES or id in d.passives:
		return _fail("无法重复获得被动")
	d.passives.append(id)
	return _ok(tr("获得被动 · ") + tr(PASSIVES[id].title))

func cast(index: int) -> bool:
	if index < 0 or index >= d.skills.size():
		return _fail("此槽尚未学习技能")
	var skill: Dictionary = d.skills[index]
	var data: Dictionary = SKILLS[skill.id]
	if skill.cd > 0.0:
		return _fail("技能冷却中")
	if d.mp < data.mp:
		return _fail("魔法不足")
	d.mp -= data.mp
	skill.cd = data.cd
	return true

func _skill(id: String) -> Dictionary:
	for skill in d.skills:
		if skill.id == id:
			return skill
	return {}

func book_pool() -> Array:
	var available := []
	for id in Def.HEROES[d.hero].skills:
		var learned := _skill(id)
		if learned.is_empty():
			if d.skills.size() < Def.MAX_SKILLS:
				available.append(id)
		elif learned.level < Def.MAX_SKILL_LEVEL:
			available.append(id)
	return available

func _study(item: Dictionary) -> bool:
	if item.get("kind") != "book":
		return _fail("请选择技能书")
	var id: String = item.id
	if id not in SKILLS or SKILLS[id].hero != d.hero or item.get("hero", d.hero) != d.hero:
		return _fail("无法学习其他职业技能")
	var learned := _skill(id)
	if not learned.is_empty():
		if learned.level >= Def.MAX_SKILL_LEVEL:
			return _fail("技能已满级，书籍保留")
		learned.level += 1
	elif d.skills.size() >= Def.MAX_SKILLS:
		return _fail("技能槽已满，本局无法替换")
	else:
		learned = {"id": id, "level": 1, "cd": 0.0}
		d.skills.append(learned)
	return _ok(tr(SKILLS[id].title) + " Lv.%d" % learned.level)

func potion_count(id: String) -> int:
	var n := 0
	for item in d.bag:
		if item.kind == "potion" and item.id == id:
			n += 1
	return n

func potion_amount(id:String) -> int:
	return Nightmare.POTION_HP if id=="hp" and d.get("nightmare",false) else Def.POTIONS[id].amount

func drink(id: String, index: int = -1) -> bool:
	if id not in Def.POTIONS or d.hp <= 0:
		return _fail("无法使用药水")
	var limited:=id=="hp" and bool(d.get("nightmare",false))
	if limited and d.get("potion_cd",0.)>0.:
		return _fail("生命药水还需冷却 %.1f 秒"%(ceilf(d.potion_cd*10.)*.1))
	var cap: float = stats()[id]
	if d[id] >= cap:
		return _fail("已满，无需药水")
	for i in d.bag.size():
		if index != -1 and i != index: continue
		var item: Dictionary = d.bag[i]
		if item.kind == "potion" and item.id == id:
			d[id] = minf(cap, d[id] + potion_amount(id))
			if limited: d.potion_cd=Nightmare.POTION_DELAY
			d.bag.remove_at(i)
			return _ok(tr("使用") + name_of(item))
	return _fail("没有对应药水")

func _item(id: String, kind: String) -> Dictionary:
	d.serial += 1
	return {"uid": "%s.%d" % [d.run_id, d.serial], "id": id, "kind": kind, "slot": "", "quality": 0, "level": 0, "paid": 0, "affixes": {}}

func book(id: String) -> Dictionary:
	var item := _item(id, "book")
	item.hero = SKILLS.get(id, {}).get("hero", "")
	return item

func potion(id: String) -> Dictionary:
	return _item(id, "potion")

func quality_weights(luck: float) -> Array:
	var weights := Def.WEIGHTS.duplicate()
	var total: float = weights[0]
	for i in range(1, weights.size()):
		weights[i] *= 1.0 + maxf(luck, 0.0) * Def.LUCK_STEP
		total += weights[i]
	for i in weights.size():
		weights[i] /= total
	return weights

func _roll_quality() -> int:
	var toss := _loot.randf()
	var weights := quality_weights(stats().luck)
	for i in weights.size():
		toss -= weights[i]
		if toss <= 0.0:
			return i
	return weights.size() - 1

func make_gear(id: String, quality: int = -1) -> Dictionary:
	if id not in EQUIPMENT:
		return {}
	var item := _item(id, "gear")
	item.slot = EQUIPMENT[id].slot
	item.quality = _roll_quality() if quality < 0 else clampi(quality, 0, QUALITY.size() - 1)
	var pool := GROWTH.keys()
	for i in item.quality:
		var key = _pick(pool)
		pool.erase(key)
		item.affixes[key] = GROWTH[key] * _pick(Def.AFFIX_SCALE)
	return item

func item_stats(item: Dictionary, preview_upgrade: bool = false) -> Dictionary:
	if item.get("kind") != "gear":
		return {}
	var level := mini(Def.FORGE_COSTS.size(), item.level + int(preview_upgrade))
	var values: Dictionary = EQUIPMENT[item.id].base.duplicate()
	for key in values:
		values[key] *= 1.0 + level * Def.FORGE_STEP
	for key in item.affixes:
		values[key] = values.get(key, 0.0) + item.affixes[key]
	return values

func fmt(key: String, value: float) -> String:
	if key == "crit":
		return String.num(value * 100.0, 2) + "%"
	return String.num(value, 3)

func fmt_add(key: String, value: float) -> String:
	if key == "crit":
		return String.num(value * 100.0, 2) + tr(" 个百分点")
	return fmt(key, value)

func name_of(item: Dictionary) -> String:
	match item.get("kind"):
		"gear":
			return tr(EQUIPMENT[item.id].title) + (" +%d" % item.level if item.level > 0 else "")
		"book":
			return tr("书 · ") + tr(SKILLS.get(item.id, {}).get("title", "异域典籍"))
		"potion":
			return tr(Def.POTIONS[item.id].title)
	return tr("空")

func _format_stats(values: Dictionary) -> String:
	var text: PackedStringArray = []
	for key in values:
		var sign_text := "+" if values[key] >= 0.0 else ""
		text.append(tr(STATS[key]) + sign_text + fmt_add(key, values[key]))
	return "   ".join(text)

func describe(item: Dictionary) -> String:
	var id: String = item.get("id", "")
	match item.get("kind"):
		"gear":
			var data: Dictionary = EQUIPMENT[id]
			var attrs: Dictionary = data.base.duplicate()
			for key in attrs:
				attrs[key] *= 1.0 + item.level * Def.FORGE_STEP
			var title := "%s · %s · %s" % [tr(QUALITY[item.quality]), tr(SLOTS[data.slot]), tr("通用") if data.hero == "*" else tr("战士")]
			if data.has("reach"):
				title += tr("   攻距 %s 米") % fmt("reach", data.reach)
			var lines := [title, _format_stats(attrs)]
			if not item.affixes.is_empty():
				lines.append(tr("词条   ") + _format_stats(item.affixes))
			lines.append(tr(data.desc))
			return "\n".join(lines)
		"book":
			if id not in SKILLS:
				return tr("其他职业技能书")
			var info: Dictionary = SKILLS[id]
			var level: int = _skill(id).get("level", 0)
			return tr("%s\n耗魔 %d   冷却 %d 秒   当前 %d/3 级   剩余 %d 槽\n首次学习后本局不可替换。") % [tr(info.desc), info.mp, info.cd, level, Def.MAX_SKILLS - d.skills.size()]
		"potion":
			var info:=tr("恢复 %d 点%s。已满时不消耗。") % [potion_amount(id), tr("生命") if id == "hp" else tr("魔法")]
			if id=="hp" and d.get("nightmare",false): info+="冷却 %d 秒。"%Nightmare.POTION_DELAY
			return info
	return ""

func _bag_item(index: int) -> Dictionary:
	if index < 0 or index >= d.bag.size():
		return {}
	return d.bag[index]

func _can_wear(item: Dictionary) -> bool:
	return item.get("kind") == "gear" and EQUIPMENT[item.id].hero in ["*", d.hero]

# 背包仍以物品数组交易和存档，cell 记录显示位置。
# 先保留已指定格，再给新拾取的物品分配空位，查看时不写入存档。
func bag_grid() -> Array:
	var cells := []
	cells.resize(Def.BAG_SIZE)
	cells.fill(-1)
	var free_items := []
	for index in d.bag.size():
		var pos := int(d.bag[index].get("cell", -1))
		if pos >= 0 and pos < cells.size() and cells[pos] == -1:
			cells[pos] = index
		else:
			free_items.append(index)
	for index in free_items:
		var empty := cells.find(-1)
		if empty == -1: break
		cells[empty] = index
	return cells

func move_slot(index: int, cell: int) -> bool:
	var grid := bag_grid()
	var old := grid.find(index)
	if index < 0 or old < 0 or cell < 0 or cell >= grid.size() or old == cell:
		return false
	grid[old] = grid[cell]
	grid[cell] = index
	for pos in grid.size():
		if grid[pos] >= 0:
			d.bag[grid[pos]].cell = pos
	return true

func sort_bag() -> bool:
	var ranks := {"gear":0, "book":1, "potion":2}
	d.bag.sort_custom(func(a,b):
		if a.kind != b.kind: return ranks[a.kind] < ranks[b.kind]
		if a.quality != b.quality: return a.quality > b.quality
		if a.id != b.id: return a.id < b.id
		return a.uid < b.uid)
	for i in d.bag.size():
		d.bag[i].cell = i
	return _ok("背包已整理")

func unequip(slot: String, cell: int = -1) -> bool:
	if not d.gear.has(slot) or cell < -1 or cell >= Def.BAG_SIZE:
		return _fail("无法卸下")
	var grid := bag_grid()
	if cell >= 0 and grid[cell] >= 0:
		var other: Dictionary = d.bag[grid[cell]]
		if other.slot != slot or not _can_wear(other):
			return _fail("请选择空格或同部位装备")
		return equip(grid[cell])
	if slot == "weapon":
		return _fail("主武器只能替换")
	if cell == -1: cell = grid.find(-1)
	if cell == -1: return _fail("背包已满")
	var item: Dictionary = d.gear[slot]
	d.gear.erase(slot)
	item.cell = cell
	d.bag.append(item)
	_limit_resources()
	return _ok(tr("已卸下 · ") + name_of(item))

func equip(index: int) -> bool:
	var item := _bag_item(index)
	if not _can_wear(item):
		return _fail("无法穿戴该物品")
	if d.gear.has(item.slot):
		var cell := bag_grid().find(index)
		d.bag[index] = d.gear[item.slot]
		d.bag[index].cell = cell
	else:
		d.bag.remove_at(index)
	item.erase("cell")
	d.gear[item.slot] = item
	_limit_resources()
	return _ok(tr("已穿戴 · ") + name_of(item))

func learn(index: int) -> bool:
	if not _study(_bag_item(index)):
		return false
	d.bag.remove_at(index)
	return true

func drop(item: Dictionary, pos: Vector3) -> String:
	item.erase("cell")
	var key: String = "loot_" + item.uid
	d.objects[key] = {"kind":"loot", "pos":pos, "used":false, "item":item}
	return key

func _drop_point() -> Vector3:
	# 空中打开背包时不将物品遗留在悬崖上方。
	return d.pos if d.pos.distance_to(d.safe_pos) < 0.75 else d.safe_pos

func discard(index: int) -> bool:
	var item := _bag_item(index)
	if item.is_empty():
		return _fail("没有物品")
	d.bag.remove_at(index)
	drop(item, _drop_point())
	return _ok(tr("已放下 · ") + name_of(item))

func _available(id: String, kind: String) -> bool:
	var obj: Dictionary = d.objects.get(id, {})
	return obj.get("kind") == kind and not obj.used

func _consume_ground(id: String) -> void:
	# 已拾取物品只在背包/装备持有，地面保留已领标记，出售后不会残留副本。
	d.objects[id].used = true
	d.objects[id] = {"kind":"loot", "used":true, "pos":d.objects[id].pos}

func _store_item(item: Dictionary) -> void:
	item.cell = bag_grid().find(-1)
	d.bag.append(item)

func pickup(id: String) -> bool:
	if not _available(id, "loot"):
		return _fail("物品已取走")
	if d.bag.size() >= Def.BAG_SIZE:
		return _fail("背包已满")
	var obj: Dictionary = d.objects[id]
	var item: Dictionary = obj.item
	_store_item(item)
	_consume_ground(id)
	return _ok(tr("已拾取 · ") + name_of(item))

func wear_drop(id: String, allow_drop_old: bool = false) -> bool:
	if not _available(id, "loot") or not _can_wear(d.objects[id].item):
		return _fail("无法穿戴该物品")
	var item: Dictionary = d.objects[id].item
	var old: Dictionary = d.gear.get(item.slot, {})
	if not old.is_empty():
		if d.bag.size() < Def.BAG_SIZE:
			_store_item(old)
		elif allow_drop_old:
			drop(old, _drop_point())
		else:
			return _fail("背包已满，请确认放下原装备")
	item.erase("cell")
	d.gear[item.slot] = item
	_consume_ground(id)
	_limit_resources()
	return _ok(tr("已穿戴 · ") + name_of(item))

func learn_drop(id: String) -> bool:
	if not _available(id, "loot") or not _study(d.objects[id].item):
		return false
	_consume_ground(id)
	return true
