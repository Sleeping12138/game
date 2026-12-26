extends RefCounted
## 英雄的即时状态和物品实例。所有会跨存档的值均落在 d 字典中。
const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const CourtLoot = preload("res://data/crimson_loot.gd")
const ForestLoot = preload("res://data/forest_loot.gd")
const Traits = preload("res://scripts/run/ember_traits.gd")
const EmberLoot = preload("res://data/ember_loot.gd")
const AbyssLoot = preload("res://data/abyss_loot.gd")
const Def = preload("res://data/adventure.gd")
const Arts = Def.Arts
const Paths = preload("res://scripts/warrior_skills/growth.gd")
var SKILLS: Dictionary = Def.SKILLS
const STATS = Def.STATS
const GROWTH = Def.GROWTH
const PASSIVES = Def.PASSIVES
const QUALITY = Def.QUALITY
const SLOTS = Def.SLOTS
static var EQUIPMENT := Def.EQUIPMENT
const WEAPON_LABELS = {"atk":"攻击", "haste":"攻速"}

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
		"hero":hero, "base":spec.base.duplicate(), "level":1, "xp":0, "pending":0, "growth_ranks":{},
		"hp":spec.base.hp, "mp":spec.base.mp, "energy":0, "ult":0.0, "elapsed":0.0,
		"kills":0, "gold":0, "earned":0, "spent":0,
		"skills":[], "skill_points":0, "blood":0.0, "passives":[], "gear":{}, "bag":[], "serial":0
	}, true)
	d.gear.weapon = make_gear(spec.weapon, 0)

# Charging is sequential. Spending a second charge never restarts the first timer.
func _tick_skill(skill: Dictionary, dt: float) -> void:
	if skill.cd <= 0.0:
		return
	skill.cd -= dt
	if skill.cd > 0.00001:
		return
	var cap := skill_cap(skill)
	if cap > 1:
		while skill.cd <= 0.00001 and skill.charges < cap:
			skill.charges += 1
			if skill.charges < cap:
				skill.cd += cooldown(skill)
				if skill.cd > 0.00001:
					return
	skill.cd = 0.0

func tick(dt: float) -> Dictionary:
	d.elapsed += dt
	d.ult = maxf(0.0, d.ult - dt)
	if d.ult < 0.00001:
		d.ult = 0.0
	for skill in d.skills:
		_tick_skill(skill, dt)
	if d.get("blood", 0.0) > 0.0:
		var active := minf(dt, d.blood)
		var cost: float = stats().hp * Arts.BUFF.drain * active
		# Drain bypasses armor/ultimate, never heals a wounded or dead hero.
		var floor_hp := 0.0 if Arts.POLICY.blood_lethal else 1.0
		d.hp -= minf(cost, maxf(0.0, d.hp - floor_hp))
		d.blood -= active
		if d.blood < 0.00001:
			d.blood = 0.0
			var learned := _skill("blood")
			if not learned.is_empty():
				learned.cd = cooldown(learned)
				_tick_skill(learned, dt - active)
	_check_crown()
	var sheet := stats()
	var regen:float=Def.REGEN
	if d.get("nightmare",false):
		regen=Nightmare.MANA_REGEN
		d.potion_cd=maxf(0.,d.get("potion_cd",0.)-dt)
		if d.potion_cd<.00001: d.potion_cd=0.
	d.mp = minf(sheet.mp, d.mp + dt * regen)
	return sheet

func need_xp() -> int:
	return Def.XP_BASE + Def.XP_STEP * (d.level - 1)

func give_xp(amount: int) -> void:
	d.xp += maxi(0, amount)
	while d.xp >= need_xp():
		d.xp -= need_xp()
		d.level += 1
		d.pending += 1
		if d.level % Def.SKILL_POINT_INTERVAL == 0:
			d.skill_points += 1

func next_skill_level() -> int:
	return d.level - d.level % Def.SKILL_POINT_INTERVAL + Def.SKILL_POINT_INTERVAL

func growth_rank(key: String) -> int:
	return d.growth_ranks.get(key, 0) if key in GROWTH else 0

func _restore_growth_ranks() -> void:
	if d.has("growth_ranks"):
		return
	# 旧局的移速可由基础值反推。献祭会扣除生命上限，生命投入用总点数减去其余投入。
	const OLD_SPEED_STEP := 0.2
	var start: Dictionary = Def.HEROES[d.hero].base
	var spent := maxi(0, d.level - 1 - d.pending)
	var previous_speed := maxi(0, roundi((d.base.speed - start.speed) / OLD_SPEED_STEP))
	var remaining := maxi(0, spent - previous_speed)
	d.growth_ranks = {}
	for key in GROWTH:
		if key == "hp":
			continue
		var rank := clampi(roundi((d.base[key] - start[key]) / GROWTH[key]), 0, remaining)
		d.growth_ranks[key] = rank
		remaining -= rank
	d.growth_ranks.hp = remaining

func choose(key: String) -> bool:
	if d.pending <= 0:
		return _fail("没有可用属性点")
	if key not in GROWTH:
		return _fail("无法提升此属性")
	d.base[key] += GROWTH[key]
	d.growth_ranks[key] = growth_rank(key) + 1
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
	if blood_moon():s.haste*=1.25
	s.crit = clampf(s.crit, 0.0, 1.0)
	s.reach = EQUIPMENT[d.gear.weapon.id].reach if d.gear.has("weapon") else 1.4
	s.atk *= 1.0 + Def.TALENT * (1.0 - clampf(d.hp / s.hp, 0.0, 1.0))
	if d.gear.get("weapon", {}).get("id") == "bear_axe" and d.hp < s.hp * .30:
		s.atk *= 1.35
	if d.get("blood", 0.0) > 0.0:
		for k in ["atk","speed","haste"]:
			s[k] *= Arts.BUFF[k]
		s.crit = minf(1.0, s.crit + Arts.BUFF.crit)
		if d.hp < s.hp * .5 and branch_rank("blood", 1):
			s.atk *= 1.2
	var combat: Dictionary = d.get("combat", {})
	if combat.get("roar_until", 0.) > d.elapsed:
		s.atk *= 1.2
	if combat.get("wind_until", 0.) > d.elapsed:
		s.speed *= 1.35
	return s

func blood_moon() -> bool:
	var head:Dictionary=d.gear.get("head",{})
	return head.get("id")=="phoenix_crown" and head.get("moon_end",0.)>d.elapsed

func _check_crown() -> void:
	var head:Dictionary=d.gear.get("head",{})
	if head.get("id")=="phoenix_crown" and d.hp>0. and head.get("moon_ready",0.)<=d.elapsed and d.hp<stats().hp*.30:
		head.moon_end=d.elapsed+6.
		head.moon_ready=d.elapsed+45.

func roar_buff() -> void:
	if branch_rank("roar", 0):
		d.combat.roar_until = d.elapsed + 6.
	elif branch_rank("roar", 1):
		d.combat.roar_shield = stats().hp * .2

func frenzy_guard() -> bool:
	return d.blood > 0. and branch_rank("blood", 1) == 3 and d.hp < stats().hp * .25

func armored() -> bool:
	return d.ult > 0. or d.combat.get("charge_guard", false) or (
		d.combat.get("roar_shield", 0.) > 0. and branch_rank("roar", 1) == 3) or frenzy_guard()

# Use effective HP damage after defense and overkill. The cap follows simulation time.
func blood_leech(damage: float, ordinary: bool, max_hp: float) -> void:
	if d.blood <= 0. or d.hp <= 0. or damage <= 0.: return
	var rank := branch_rank("blood", 0)
	if rank == 0 or (not ordinary and rank < 3): return
	var gain := minf(damage * .05, max_hp - d.hp)
	if rank == 3:
		if d.elapsed >= d.get("leech_reset", 0.):
			d.leech_reset = d.elapsed + 1.
			d.leeched = 0.
		gain = minf(gain, maxf(0., max_hp * .06 - d.leeched))
		d.leeched += gain
	d.hp += gain

func skill_kill() -> void:
	if d.blood > 0. and branch_rank("blood", 2):
		if d.get("blood_bonus", 0) < 5:
			d.blood_bonus = d.get("blood_bonus", 0) + 1
			d.blood += 1.
		if branch_rank("blood", 2) == 3:
			d.mp = minf(stats().mp, d.mp + 3.)
	if branch_rank("blink", 0) == 3 and d.elapsed >= d.get("blink_refill", 0.):
		var skill := _skill("blink")
		if skill.charges < skill_cap(skill):
			skill.charges += 1
			d.blink_refill = d.elapsed + 2.
			if skill.charges == skill_cap(skill): skill.cd = 0.

func _limit_resources() -> void:
	var s := stats()
	d.hp = minf(d.hp, s.hp)
	d.mp = minf(d.mp, s.mp)

func hurt(raw: float, pure: bool = false, after_shield: float = 1.0, enemy: bool = true) -> float:
	var amount := maxf(0.0, raw)
	if not pure:
		if d.get("combat", {}).get("art_invincible", false): return 0.0
		if Motion.evading(d.get("roll_cd",0.),Motion.cooldown(d)): return 0.
		var sheet := stats()
		amount *= Def.RESISTANCE / (Def.RESISTANCE + sheet.def)
		var post_armor := amount
		if d.ult > 0.0:
			amount *= Def.TACTIC.incoming
		if frenzy_guard(): amount *= .7
		if d.combat.get("charge_guard", false): amount *= .5
		if d.combat.get("roar_shield", 0.) > 0.:
			var absorb := minf(amount, d.combat.roar_shield)
			amount -= absorb
			d.combat.roar_shield -= absorb
			if d.combat.roar_shield <= 0. and branch_rank("roar", 1) == 3:
				d.combat.shield_burst = true
		amount = Traits.absorb(d,amount)
		if enemy: amount = Traits.guard(d,amount,post_armor,sheet.hp)
		amount *= after_shield
	if blood_moon():amount*=.8
	amount = minf(amount, d.hp)
	if amount > 0.0:
		d.hp -= amount
		if d.hp<=0. and d.gear.get("chest",{}).get("id")=="bridal_robe" and not d.choices.has("court_robe"):
			d.choices.court_robe=true
			d.hp=stats().hp*.25
			d.combat.court_substitute=true
		_check_crown()
		if d.locked:
			d.flawless = false
	return amount

func charge() -> void:
	if d.ult <= 0.0:
		var gain := Def.ENERGY_GAIN + (Def.ECHO_GAIN if "echo" in d.passives else 0)
		add_energy(gain)

func add_energy(gain:int) -> void:
	var prior:int = d.energy
	d.energy = mini(Def.MAX_ENERGY, prior + gain)
	if prior < Def.MAX_ENERGY and d.energy == Def.MAX_ENERGY:
		Traits.fury(d,stats().hp)

func activate() -> bool:
	if disarmed():
		return _fail("请先拾回武器")
	if d.energy < Def.MAX_ENERGY or d.ult > 0.0:
		return _fail("怒气尚未蓄满")
	d.energy = 0
	d.ult = Def.TACTIC.duration
	return _ok("狂刃风暴")

# The equipped instance still owns its UID, upgrades and affixes. Only its
# position is saved in combat while it is out of the hero's hand.
func disarmed() -> bool:
	return d.get("combat", {}).has("dropped_weapon")

func needs_weapon(skill_id: String) -> bool:
	return skill_id not in ["roar", "step"] and disarmed()

func double_jump() -> bool:
	return Def.HEROES[d.hero].double_jump or "feather" in d.passives or d.gear.get("feet", {}).get("id") == "wings"

func grant_passive(id: String) -> bool:
	if id not in PASSIVES or id in d.passives:
		return _fail("无法重复获得被动")
	d.passives.append(id)
	return _ok(tr("获得被动 · ") + tr(PASSIVES[id].title))

# Damage skills gain power in the hit calculation. Non-damaging skills gain uptime.
func cooldown(skill: Dictionary) -> float:
	var seconds: float = SKILLS[skill.id].cd
	if skill.id in ["blood", "step"]:
		seconds *= 1.0 - 0.1 * (skill.level - 1)
	return seconds

func cast(index: int) -> bool:
	if index < 0 or index >= d.skills.size():
		return _fail("此槽尚未学习技能")
	var skill: Dictionary = d.skills[index]
	if needs_weapon(skill.id):
		return _fail("请先拾回武器")
	var data: Dictionary = SKILLS[skill.id]
	if skill.id == "blood" and d.blood > 0.0:
		return _fail("血嗜生效中")
	var cap := skill_cap(skill)
	if cap > 1:
		if skill.get("charges", cap) <= 0:
			return _fail("充能尚未恢复")
	elif skill.cd > 0.0:
		return _fail("技能冷却中")
	if d.mp + 0.00001 < data.mp:
		return _fail("魔法不足")
	d.mp = maxf(0.0, d.mp - data.mp)
	if cap > 1:
		skill.charges = skill.get("charges", cap) - 1
	if skill.id not in ["blood", "triple"] and skill.cd <= 0.0:
		skill.cd = cooldown(skill)
	return true

func finish_cast(id: String, natural: bool) -> void:
	if id == "blood" and natural:
		d.blood = Arts.BUFF.time
		d.blood_bonus = 0
		d.leech_reset = 0.
	elif id == "triple":
		var learned := _skill(id)
		if not learned.is_empty():
			learned.cd = cooldown(learned)

func _skill(id: String) -> Dictionary:
	for skill in d.skills:
		if skill.id == id:
			return skill
	return {}

func branch_rank(id: String, branch: int) -> int:
	var skill := _skill(id)
	return skill.level if skill.get("branch", -1) == branch and skill.level >= 2 else 0

func skill_cap(skill: Dictionary) -> int:
	var cap: int = SKILLS[skill.id].cap
	if skill.level >= 2 and ((skill.id == "blink" and skill.get("branch", -1) == 0)
			or (skill.id == "step" and skill.get("branch", -1) == 2)):
		cap += 1
	return cap

func skill_cost(id: String) -> int:
	var level: int = _skill(id).get("level", 0)
	return Def.SKILL_UPGRADE_COST[level] if level > 0 and level < Def.MAX_SKILL_LEVEL else -1

func manual_price(id: String) -> int:
	return Def.MANUAL_PRICE if id in SKILLS else -1

func matches_manual(item: Dictionary, id: String) -> bool:
	return item.get("kind") == "book" and item.id == id and item.get("hero", d.hero) == d.hero

func manual_count(id: String) -> int:
	var count := 0
	for item in d.bag:
		if matches_manual(item, id): count += 1
	return count

func book_pool() -> Array:
	var available := []
	for learned in d.skills:
		if learned.level < Def.MAX_SKILL_LEVEL:
			available.append(learned.id)
	return available

func _study(item: Dictionary) -> bool:
	if item.get("kind") != "book":
		return _fail("请选择技能书")
	var id: String = item.id
	if id not in SKILLS or SKILLS[id].hero != d.hero or item.get("hero", d.hero) != d.hero:
		return _fail("无法学习其他职业技能")
	var learned := _skill(id)
	if learned.is_empty():
		return _fail("请先向武功大师学会此招，技能书可用于升级")
	if learned.level >= Def.MAX_SKILL_LEVEL:
		return _fail("技能已满级，书籍保留")
	# Non-UI callers may leave a path unassigned, like a pre-branch save.
	# The board then offers the same free choice without charging a second time.
	learned.level += 1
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

func trophy(id: String, quality: int) -> Dictionary:
	var item := _item(id, "trophy")
	item.quality = quality
	item.count = 1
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
	if id == EmberLoot.SWORD:
		quality = 3
		item.white = d.get("white_flame",false)
	item.quality = _roll_quality() if quality < 0 else clampi(quality, 0, QUALITY.size() - 1)
	var pool := Def.AFFIX_BASE.keys()
	for i in item.quality:
		var key = _pick(pool)
		pool.erase(key)
		item.affixes[key] = Def.AFFIX_BASE[key] * _pick(Def.AFFIX_SCALE)
	return item

func _gear_base(item: Dictionary, preview_upgrade: bool = false) -> Dictionary:
	var data: Dictionary = EQUIPMENT[item.id]
	var level := mini(Def.FORGE_COSTS.size(), item.level + int(preview_upgrade))
	var values: Dictionary = data.base.duplicate()
	for key in values:
		values[key] *= 1.0 + level * Def.FORGE_STEP
	# 强化不改变武器的质量分布。固定攻速修正与随机词条分开显示。
	if data.slot == "weapon" and data.swing_haste != 0.0:
		values.haste = data.swing_haste
	return values

func item_stats(item: Dictionary, preview_upgrade: bool = false) -> Dictionary:
	if item.get("kind") != "gear":
		return {}
	var values := _gear_base(item, preview_upgrade)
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
			return tr(SKILLS.get(item.id, {}).get("title", "异域典籍")) + tr("秘籍")
		"potion":
			return tr(Def.POTIONS[item.id].title)
		"trophy":
			var amount := int(item.count)
			if item.id in CourtLoot.TROPHIES:
				return CourtLoot.TROPHIES[item.id] + (" ×%d" % amount if amount > 1 else "")
			var title: String = EmberLoot.TROPHIES[item.id] if item.id in EmberLoot.TROPHIES else AbyssLoot.TROPHIES[item.id] if item.id in AbyssLoot.TROPHIES else ForestLoot.Art.INDEX[item.id][0]
			return title + (" ×%d" % amount if amount > 1 else "")
	return tr("空")

func _format_stats(values: Dictionary, labels: Dictionary = {}) -> String:
	var text: PackedStringArray = []
	for key in values:
		var sign_text := "+" if values[key] >= 0.0 else ""
		text.append(tr(labels.get(key, STATS[key])) + sign_text + fmt_add(key, values[key]))
	return "   ".join(text)

func describe(item: Dictionary) -> String:
	var id: String = item.get("id", "")
	match item.get("kind"):
		"trophy":
			return "%s · 战利品    %d / %d\n可出售给商人，每个 %d 金币。\n整组售价 %d 金币。" % [
				QUALITY[item.quality], item.count, ForestLoot.STACK_LIMIT,
				ForestLoot.PRICES[item.quality], item.count * ForestLoot.PRICES[item.quality]]
		"gear":
			var data: Dictionary = EQUIPMENT[id]
			var attrs := _gear_base(item)
			var title := "%s · %s · %s" % [tr(QUALITY[item.quality]), tr(SLOTS[data.slot]), tr("通用") if data.hero == "*" else tr("战士")]
			if data.slot == "weapon":
				title += tr("  攻距 %s 米  %.2f kg") % [fmt("reach", data.reach), data.mass_kg]
			var lines := [title, _format_stats(attrs, WEAPON_LABELS if data.slot == "weapon" else {})]
			if not item.affixes.is_empty():
				lines.append(tr("词条   ") + _format_stats(item.affixes))
			# The manual breaks fit the 308 px bag panel. Wider comparison
			# panels wrap these traits using their own text width.
			var effect := tr(data.desc)
			lines.append(effect.replace("\n", "") if data.has("summary") else effect)
			return "\n".join(lines)
		"book":
			if id not in SKILLS:
				return tr("其他职业技能书")
			var info: Dictionary = SKILLS[id]
			var level: int = _skill(id).get("level", 0)
			return tr("%s\n耗魔 %d   冷却 %d 秒   当前 %d/3 级   剩余 %d 槽\n向武功大师学会此招后可用本书升级。") % [tr(info.desc), info.mp, info.cd, level, Def.MAX_SKILLS - d.skills.size()]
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
	var ranks := {"gear":0, "book":1, "potion":2, "trophy":3}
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
	Traits.remove(d,slot)
	d.gear.erase(slot)
	item.cell = cell
	d.bag.append(item)
	_limit_resources()
	return _ok(tr("已卸下 · ") + name_of(item))

func equip(index: int) -> bool:
	var item := _bag_item(index)
	if not _can_wear(item):
		return _fail("无法穿戴该物品")
	if item.slot == "weapon" and disarmed():
		return _fail("请先拾回武器")
	if d.gear.has(item.slot):
		var cell := bag_grid().find(index)
		d.bag[index] = d.gear[item.slot]
		d.bag[index].cell = cell
	else:
		d.bag.remove_at(index)
	item.erase("cell")
	Traits.remove(d,item.slot)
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

func _partial_stack(item: Dictionary) -> Dictionary:
	if item.kind == "trophy":
		for owned in d.bag:
			if owned.id == item.id and owned.kind == "trophy" and owned.count < ForestLoot.STACK_LIMIT:
				return owned
	return {}

func can_pickup(id: String) -> bool:
	return _available(id, "loot") and (d.bag.size() < Def.BAG_SIZE or not _partial_stack(d.objects[id].item).is_empty())

func pickup(id: String) -> bool:
	if not _available(id, "loot"):
		return _fail("物品已取走")
	if not can_pickup(id):
		return _fail("背包已满")
	var item: Dictionary = d.objects[id].item
	var label := name_of(item)
	if item.kind == "trophy":
		var stack := _partial_stack(item)
		if not stack.is_empty():
			var moved := mini(ForestLoot.STACK_LIMIT - stack.count, item.count)
			stack.count += moved
			item.count -= moved
			if item.count == 0:
				_consume_ground(id)
				return _ok(tr("已拾取 · ") + label)
			if d.bag.size() >= Def.BAG_SIZE:
				return _ok("已拾取 %d 个，剩余 %d 个留在原地" % [moved, item.count])
	_store_item(item)
	_consume_ground(id)
	return _ok(tr("已拾取 · ") + label)

func wear_drop(id: String, allow_drop_old: bool = false) -> bool:
	if not _available(id, "loot") or not _can_wear(d.objects[id].item):
		return _fail("无法穿戴该物品")
	var item: Dictionary = d.objects[id].item
	if item.slot == "weapon" and disarmed():
		return _fail("请先拾回武器")
	var old: Dictionary = d.gear.get(item.slot, {})
	if not old.is_empty():
		if d.bag.size() < Def.BAG_SIZE:
			_store_item(old)
		elif allow_drop_old:
			drop(old, _drop_point())
		else:
			return _fail("背包已满，请确认放下原装备")
	item.erase("cell")
	Traits.remove(d,item.slot)
	d.gear[item.slot] = item
	_consume_ground(id)
	_limit_resources()
	return _ok(tr("已穿戴 · ") + name_of(item))

func learn_drop(id: String) -> bool:
	if not _available(id, "loot") or not _study(d.objects[id].item):
		return false
	_consume_ground(id)
	return true
