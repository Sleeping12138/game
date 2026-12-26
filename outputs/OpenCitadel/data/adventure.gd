extends RefCounted
## 战士、装备、成长与经济的共享定义。ID 为存档协议，文本用 tr() 查表。
const Arts = preload("res://scripts/warrior_skills/book.gd")

# Save stable string IDs. Animation, combat and the master's prices share one table.
static func _skill_table() -> Dictionary:
	var table := {}
	for i in range(1, Arts.U):
		table[Arts.IDS[i]] = {
			"hero":"warrior", "title":Arts.NAMES[i], "desc":Arts.HINT[i],
			"mp":Arts.COST[i], "cd":Arts.COOLDOWN[i],
			"price":Arts.PRICE[i], "cap":Arts.CAP.get(i, 1)
		}
	return table

static var SKILLS := _skill_table()
static var HEROES := {
	"warrior": {
		"title": "见习骑士",
		"weapon": "rust",
		"double_jump": true,
		"base": {"hp": 70.0, "mp": 50.0, "atk": 6.0, "def": 5.0, "speed": 5.0, "haste": 1.0, "crit": 0.05, "mult": 1.5, "luck": 0.0},
		"skills": Arts.IDS.slice(1, Arts.U)
	}
}
const STATS = {"hp":"生命上限", "mp":"魔法上限", "atk":"基础攻击", "def":"防御", "speed":"移动速度", "haste":"攻击速度", "crit":"暴击率", "mult":"暴击倍率", "luck":"幸运"}
const GROWTH = {"hp":10.0, "mp":5.0, "atk":3.0, "def":2.0, "haste":0.05, "crit":0.03, "mult":0.1, "luck":2.0}
const XP_BASE = 20
const XP_STEP = 10
const XP = [10, 30, 50]
const PASSIVES = {
	"feather": {"title":"轻羽", "desc":"赋予二段跳，不与天生二段跳或翼靴叠加。"},
	"echo": {"title":"余响", "desc":"普攻击中时额外获得 3 点怒气。"}
}
const MAX_SKILLS = Arts.POLICY.limit
const MAX_SKILL_LEVEL = 3
const SKILL_POINT_INTERVAL := 3
const SKILL_UPGRADE_COST := [0, 60, 100]
const MANUAL_PRICE := 120
const MAX_ENERGY = Arts.ULT.cost
const ENERGY_GAIN = 5
const ECHO_GAIN = 3
const TACTIC = {"duration":Arts.DURATION[Arts.U], "incoming":1.0 - Arts.ULT.reduction}
const RESISTANCE = 100.0
const TALENT = 0.5
const REGEN = 2.0
const POTIONS = {"hp":{"title":"生命药水","amount":30,"price":25}, "mp":{"title":"魔法药水","amount":20,"price":15}}
const SLOTS = {"weapon":"主武器", "head":"头", "chest":"胸", "hands":"手", "legs":"腿", "feet":"脚", "neck":"项链", "ring":"戒指"}
# 初始化时由质量和回转半径填入主武器的基础攻击与固定攻速修正。
static var EQUIPMENT := {
	# 血泣神庭。专属装备只从对应怪物及本层清剿保底获得。
	"shade_boots":{"title":"踏阴鬼履","slot":"feet","hero":"warrior","base":{"speed":0.65},"sale":120,"desc":"翻滚穿过敌人时留下鬼影。0.5 秒后，\n鬼影冲锋，造成攻击力 60% 的伤害。","summary":"翻滚穿敌，鬼影延迟冲锋"},
	"bridal_robe":{"title":"千层嫁衣","slot":"chest","hero":"warrior","base":{"def":8.0,"hp":16.0},"sale":120,"desc":"遭受致命伤害时留下替身，恢复至\n最大生命的 25%。每层只能触发一次。","summary":"致命伤害时替身救命，每层一次"},
	"envoy_ring":{"title":"黑白无常戒","slot":"ring","hero":"*","base":{"crit":0.06},"sale":120,"desc":"普攻命中积蓄阴气。下次技能命中时\n消耗阴气，追加该击 30% 的伤害，\n并恢复 3 点魔法。","summary":"普攻蓄阴，招式追加伤害并回魔"},
	"river_trident":{"title":"镇河三叉戟","slot":"weapon","hero":"warrior","mass_kg":2.60,"gyration_m":0.52,"reach":3.2,"base":{},"sale":200,"desc":"满蓄重击放出三道血色水刃，\n各造成攻击力 60% 的伤害。\n同一敌人最多被一道水刃击中。","summary":"满蓄重击放出三道血色水刃"},
	"lotus_heart":{"title":"百目莲心","slot":"neck","hero":"*","base":{"mp":18.0},"sale":120,"desc":"连续直击同一目标，每击增伤 4%，\n最多五层。换目标或 3 秒未命中重置。","summary":"连续直击同一目标，最多增伤 20%"},
	"fate_brush":{"title":"判命朱笔","slot":"weapon","hero":"warrior","mass_kg":0.45,"gyration_m":0.20,"reach":2.8,"base":{},"sale":200,"desc":"普攻命中叠加朱砂印，最多五层。\n重击引爆全部印记，每层额外造成\n攻击力 25% 的伤害。","summary":"普攻叠印，重击引爆朱砂印"},
	"phoenix_crown":{"title":"泣血凤冠","slot":"head","hero":"warrior","base":{"def":5.0,"hp":14.0},"sale":120,"desc":"生命低于 30% 时进入血月状态，\n攻速提高 25%，减伤 20%。\n持续 6 秒，冷却 45 秒。","summary":"低生命触发血月，攻速提高并减伤"},
	"vow_knot":{"title":"冥婚同心结","slot":"neck","hero":"*","base":{"mp":16.0,"hp":10.0},"sale":120,"desc":"命中时牵起红线，3 秒内翻滚扯断，\n对目标造成攻击力 100% 的额外伤害。\n冷却 5 秒。","summary":"命中结线，翻滚扯断造成额外伤害"},
	"moon_blade":{"title":"血月嫁刃","slot":"weapon","hero":"warrior","mass_kg":1.20,"gyration_m":0.35,"reach":2.8,"base":{},"sale":200,"desc":"连续五次普攻命中，下一次普攻\n放出穿透敌人的血色月牙剑气，\n造成攻击力 150% 的伤害。","summary":"普攻连中五次，下一击放出月牙"},
	"forge_gloves": {"title":"开炉护手","slot":"hands","hero":"warrior","base":{"haste":0.1},"sale":120,"summary":"重击满蓄时间缩短 20%","desc":"重击达到满蓄的时间缩短 20%。\n起蓄门槛和最高伤害倍率不变。"},
	"whale_plate": {"title":"鲸脊重铠","slot":"chest","hero":"warrior","base":{"def":8.0,"hp":15.0},"sale":120,"summary":"抵御重创，单次减伤 35%","desc":"护甲减免后，单次敌方伤害达到生命\n上限的 15% 时，该击伤害降低 35%。\n冷却 8 秒。"},
	"chain_blade": {"title":"断锁重剑","slot":"weapon","hero":"warrior","mass_kg":2.20,"gyration_m":0.47,"base":{},"reach":2.8,"sale":200,"summary":"重劈后接风火轮追加斩击","desc":"第四段重劈命中后，2 秒内首次用空中\n风火轮击中同一目标，追加攻击力 80%\n的斩击。无需目标浮空。"},
	"return_sword": {"title":"回锋剑","slot":"weapon","hero":"warrior","mass_kg":1.00,"gyration_m":0.27,"base":{},"reach":2.5,"sale":200,"summary":"招式后普攻发出折返飞剑","desc":"主动技能后 3 秒内，下一次普攻发出\n飞剑。遇墙折返，每程对每个敌人造成\n一次攻击力 30% 的伤害。冷却 4 秒。"},
	"mirage_neck": {"title":"魅影坠饰","slot":"neck","hero":"warrior","base":{"mp":15.0},"sale":120,"summary":"精准翻滚回魔，招式首击增伤","desc":"翻滚避开攻击时回复 5 点魔法。3 秒内\n下一次主动技能首击伤害提升 25%。\n冷却 5 秒。"},
	"maw_helm": {"title":"吞火面甲","slot":"head","hero":"warrior","base":{"def":6.0,"hp":10.0},"sale":120,"summary":"怒气蓄满时获得护盾","desc":"怒气蓄满时获得生命上限 12% 的护盾，\n持续 5 秒。仅刷新，不叠加。\n冷却 12 秒。"},
	"twins_ring": {"title":"双生戒指","slot":"ring","hero":"warrior","base":{"crit":0.05},"sale":120,"summary":"翻滚后触发刃印与盾印","desc":"翻滚后 2 秒内首次普攻命中追加该击\n25% 的伤害。随后 3 秒内首次受敌人\n伤害降低 25%。双印完成后冷却 6 秒。"},
	"phoenix_sword": {"title":"烬翎剑","slot":"weapon","hero":"warrior","mass_kg":1.10,"gyration_m":0.30,"base":{},"reach":2.6,"sale":200,"summary":"三羽归炉 · 重劈释放火羽","desc":"前三击各蓄一羽，断连或换剑清空。\n重劈射出 4 米，每羽攻击力 40%，\n每个目标最多两羽。"},
	# 紫晶矿渊精英专属。这六件不进入商店、宝箱或首领的随机装备池。
	"roll_plate": {"title":"滚岩胸甲", "slot":"chest", "hero":"warrior", "base":{"def":7.0, "hp":15.0}, "sale":120, "desc":"翻滚结束后 1.5 秒内首次受到的敌方伤害\n降低 25%。冷却 5 秒。", "summary":"翻滚后首次受击减伤 25%"},
	"sting_lance": {"title":"蝎尾刺枪", "slot":"weapon", "hero":"warrior", "mass_kg":1.70, "gyration_m":0.43, "base":{}, "sale":200, "desc":"普攻命中距离自身至少 2.5 米的目标时，\n该次伤害提高 25%。", "reach":3.2, "summary":"普攻距离达到 2.5 米时增伤 25%"},
	"quake_gloves": {"title":"震岩护手", "slot":"hands", "hero":"warrior", "base":{"haste":0.1}, "sale":120, "desc":"连续普攻命中三次，第三击引发震波，\n造成该击实际伤害的 30%。每挥计一次，\n3 秒未续击则清零。", "summary":"普攻连续命中三次，引发震波"},
	"ember_maul": {"title":"熔芯重锤", "slot":"weapon", "hero":"warrior", "mass_kg":2.75, "gyration_m":0.54, "base":{}, "sale":200, "desc":"满蓄重击命中后留下 2 秒熔区，每秒造成\n攻击力 20% 的伤害。余震不重复触发。", "reach":2.2, "summary":"满蓄重击命中后留下熔区"},
	"prism_neck": {"title":"折光坠饰", "slot":"neck", "hero":"*", "base":{"mp":15.0}, "sale":120, "desc":"主动招式首次命中后，向 4 米内另一名\n可见敌人折射该击实际伤害的 40%。\n冷却 3 秒，单个目标不计冷却。", "summary":"招式首击向另一名敌人折射"},
	"tide_axe": {"title":"潮钳战斧", "slot":"weapon", "hero":"warrior", "mass_kg":2.00, "gyration_m":0.45, "base":{}, "sale":200, "desc":"从侧面普攻命中时追加一次夹击，\n造成该击实际伤害的 35%。\n同一目标冷却 2 秒。", "reach":2.4, "summary":"侧面普攻追加一次夹击"},
	"tusk_lance": {"title":"獠牙骑士枪", "slot":"weapon", "hero":"warrior", "mass_kg":1.85, "gyration_m":0.42, "reach":3.2, "base":{"speed":0.2}, "sale":200, "desc":"象牙枪尖，擅长远距离突刺。"},
	"spider_sword": {"title":"蛛牙长剑", "slot":"weapon", "hero":"warrior", "mass_kg":0.85, "gyration_m":0.23, "reach":2.5, "base":{}, "sale":200, "desc":"普攻有 25% 概率使敌人中毒 3 秒。"},
	"mountain_maul": {"title":"碎山巨锤", "slot":"weapon", "hero":"warrior", "mass_kg":3.00, "gyration_m":0.55, "reach":2.2, "base":{}, "sale":200, "desc":"沉重的锤头提高普通攻击的击退力度。"},
	"blood_greatsword": {"title":"血祭重剑", "slot":"weapon", "hero":"warrior", "mass_kg":2.05, "gyration_m":0.47, "reach":2.8, "base":{}, "sale":200, "desc":"普攻击中时吸取实际伤害的 5% 恢复生命。"},
	"bear_axe": {"title":"熊王战斧", "slot":"weapon", "hero":"warrior", "mass_kg":2.40, "gyration_m":0.49, "reach":2.4, "base":{"crit":0.05}, "sale":200, "desc":"生命低于 30% 时，攻击力额外提高 35%。"},
	"bell_scythe": {"title":"丧钟巨镰", "slot":"weapon", "hero":"warrior", "mass_kg":2.50, "gyration_m":0.51, "reach":3.0, "base":{"mult":0.25}, "sale":200, "desc":"长柄弧刃，适合横扫成群的敌人。"},
	"rust": {"title":"生锈铁剑", "slot":"weapon", "hero":"warrior", "mass_kg":1.25, "gyration_m":0.40, "reach":2.3, "base":{}, "sale":6, "desc":"锈斑下依稀可见旧卫队的羽徽。"},
	"sword": {"title":"卫队长剑", "slot":"weapon", "hero":"warrior", "mass_kg":1.15, "gyration_m":0.33, "reach":2.5, "base":{}, "sale":70, "desc":"城门卫兵曾用这柄剑叩响换岗钟。"},
	"greatsword": {"title":"铁誓巨剑", "slot":"weapon", "hero":"warrior", "mass_kg":2.40, "gyration_m":0.48, "reach":2.8, "base":{}, "sale":130, "desc":"铸在剑脊上的誓词，比城门还重。"},
	"axe": {"title":"工兵斧", "slot":"weapon", "hero":"warrior", "mass_kg":1.45, "gyration_m":0.42, "reach":2.25, "base":{"crit":0.05}, "sale":105, "desc":"最后一队工兵把退路凿在钟楼下。"},
	"hammer": {"title":"破钟锤", "slot":"weapon", "hero":"warrior", "mass_kg":1.85, "gyration_m":0.45, "reach":2.1, "base":{"mult":0.3}, "sale":110, "desc":"锤面残留的青铜，来自一口哑钟。"},
	"spear": {"title":"巡夜枪", "slot":"weapon", "hero":"warrior", "mass_kg":1.50, "gyration_m":0.43, "reach":3.1, "base":{"speed":0.2}, "sale":95, "desc":"枪头镂空，风过时会发出夜哨声。"},
	"royal": {"title":"王城遗刃", "slot":"weapon", "hero":"warrior", "mass_kg":1.25, "gyration_m":0.36, "reach":2.7, "base":{"def":3.0}, "sale":200, "desc":"王城旧藏的佩剑。持剑者继承守望的誓言。"},
	"helm": {"title":"火羽盔", "slot":"head", "hero":"warrior", "base":{"def":3.0, "hp":10.0}, "sale":50, "desc":"火羽向来是信使的标记。"},
	"plate": {"title":"钟塔胸甲", "slot":"chest", "hero":"warrior", "base":{"def":7.0, "hp":15.0}, "sale":80, "desc":"背甲刻着一份褪色的值勤表。"},
	"gloves": {"title":"缠丝护手", "slot":"hands", "hero":"warrior", "base":{"haste":0.12}, "sale":55, "desc":"握柄处缠着灯芯般的金线。"},
	"legs": {"title":"禁军护腿", "slot":"legs", "hero":"warrior", "base":{"def":5.0}, "sale":40, "desc":"护膝上刻着王城外墙的垛口。"},
	"boots": {"title":"哨兵皮靴", "slot":"feet", "hero":"warrior", "base":{"speed":0.6}, "sale":45, "desc":"鞋帮磨得很薄，像是走了许多年的夜路。"},
	"wings": {"title":"信使翼靴", "slot":"feet", "hero":"warrior", "base":{"speed":0.4}, "sale":90, "desc":"提升移动速度，跳跃次数仍为两次。"},
	"neck": {"title":"月井坠饰", "slot":"neck", "hero":"*", "base":{"mp":15.0, "luck":4.0}, "sale":60, "desc":"远离月光，井水也在吊坠中发亮。"},
	"ring": {"title":"岗哨戒指", "slot":"ring", "hero":"*", "base":{"crit":0.05}, "sale":55, "desc":"一枚小小的铜铃，是哨所的通行证。"}
}
const START_POOL = ["sword","greatsword","axe","hammer","spear","helm","plate","gloves","legs","boots","neck","ring"]
const BAG_SIZE = 20
const QUALITY = ["普通", "稀有", "史诗", "传说"]
const WEIGHTS = [65.0, 25.0, 8.0, 2.0]
const LUCK_STEP = 0.01
# 装备词条保留原有数值及抽取顺序，英雄升级选项可独立调整。
const AFFIX_BASE = {"hp":10.0, "mp":5.0, "atk":3.0, "def":2.0, "speed":0.2, "haste":0.05, "crit":0.03, "mult":0.1, "luck":2.0}
const AFFIX_SCALE = [0.6, 0.8, 1.0, 1.2]
const FORGE_COSTS = [100, 200, 400, 800, 1600]
const FORGE_STEP = 0.1
const REFUND = 0.5
const REFRESH_STEP = 25
const BOOK_TO_GOLD = 55
const ANGEL_CHANCE = 0.5
const COINS = [[10,18], [52,80], [130,170]]
const DROP_GEAR = [0.25, 0.8, 1.0]
const DROP_POTION = [0.24, 0.5, 1.0]
const DROP_BOOK = [0.0, 0.16, 1.0]

# 挥击惯量的游戏估值（kg·m²）。回转半径从握点算起，锤头越靠外，同重时越费力。
const ARM_INERTIA := 0.40
const REFERENCE_WEAPON_ATK := 7.0

static func _swing_inertia(weapon: Dictionary) -> float:
	return ARM_INERTIA + weapon.mass_kg * weapon.gyration_m * weapon.gyration_m

# 以铁剑为基准。挥击耗时随惯量的平方根增加，单击威力按惯量补偿。
# 两项都只取武器自身的参数，避免加速词条或临时增益反过来削弱伤害。
static func _static_init() -> void:
	var reference := _swing_inertia(EQUIPMENT.rust)
	for item in EQUIPMENT.values():
		if item.slot != "weapon":
			continue
		var ratio := _swing_inertia(item) / reference
		var attack := snappedf(REFERENCE_WEAPON_ATK * ratio, 0.1)
		item.base = {"atk":attack}.merged(item.base)
		item.swing_haste = snappedf(1.0 / sqrt(ratio) - 1.0, 0.01)
