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
const GROWTH = {"hp":10.0, "mp":5.0, "atk":3.0, "def":2.0, "speed":0.2, "haste":0.05, "crit":0.03, "mult":0.1, "luck":2.0}
const XP_BASE = 20
const XP_STEP = 10
const XP = [10, 30, 50]
const PASSIVES = {
	"feather": {"title":"轻羽", "desc":"赋予二段跳，不与天生二段跳或翼靴叠加。"},
	"echo": {"title":"余响", "desc":"普攻击中时额外获得 3 点怒气。"}
}
const MAX_SKILLS = Arts.POLICY.limit
const MAX_SKILL_LEVEL = 3
const MAX_ENERGY = Arts.ULT.cost
const ENERGY_GAIN = 5
const ECHO_GAIN = 3
const TACTIC = {"duration":Arts.DURATION[Arts.U], "incoming":1.0 - Arts.ULT.reduction}
const RESISTANCE = 100.0
const TALENT = 0.5
const REGEN = 2.0
const POTIONS = {"hp":{"title":"生命药水","amount":30,"price":25}, "mp":{"title":"魔法药水","amount":20,"price":15}}
const SLOTS = {"weapon":"主武器", "head":"头", "chest":"胸", "hands":"手", "legs":"腿", "feet":"脚", "neck":"项链", "ring":"戒指"}
const EQUIPMENT = {
	"tusk_lance": {"title":"獠牙骑士枪", "slot":"weapon", "hero":"warrior", "reach":3.2, "base":{"atk":10.0,"speed":0.2}, "sale":200, "desc":"象牙枪尖，擅长远距离突刺。"},
	"spider_sword": {"title":"蛛牙长剑", "slot":"weapon", "hero":"warrior", "reach":2.5, "base":{"atk":9.0,"haste":0.16}, "sale":200, "desc":"普攻有 25% 概率使敌人中毒 3 秒。"},
	"mountain_maul": {"title":"碎山巨锤", "slot":"weapon", "hero":"warrior", "reach":2.2, "base":{"atk":15.0,"haste":-0.12}, "sale":200, "desc":"沉重的锤头提高普通攻击的击退力度。"},
	"blood_greatsword": {"title":"血祭重剑", "slot":"weapon", "hero":"warrior", "reach":2.8, "base":{"atk":12.0}, "sale":200, "desc":"普攻击中时吸取实际伤害的 5% 恢复生命。"},
	"bear_axe": {"title":"熊王战斧", "slot":"weapon", "hero":"warrior", "reach":2.4, "base":{"atk":12.0,"crit":0.05}, "sale":200, "desc":"生命低于 30% 时，攻击力额外提高 35%。"},
	"bell_scythe": {"title":"丧钟巨镰", "slot":"weapon", "hero":"warrior", "reach":3.0, "base":{"atk":11.0,"mult":0.25}, "sale":200, "desc":"长柄弧刃，适合横扫成群的敌人。"},
	"rust": {"title":"生锈铁剑", "slot":"weapon", "hero":"warrior", "reach":2.3, "base":{"atk":2.0}, "sale":6, "desc":"锈斑下依稀可见旧卫队的羽徽。"},
	"sword": {"title":"卫队长剑", "slot":"weapon", "hero":"warrior", "reach":2.5, "base":{"atk":7.0}, "sale":70, "desc":"城门卫兵曾用这柄剑叩响换岗钟。"},
	"greatsword": {"title":"铁誓巨剑", "slot":"weapon", "hero":"warrior", "reach":2.8, "base":{"atk":11.0, "haste":-0.12}, "sale":130, "desc":"铸在剑脊上的誓词，比城门还重。"},
	"axe": {"title":"工兵斧", "slot":"weapon", "hero":"warrior", "reach":2.25, "base":{"atk":8.0, "crit":0.05}, "sale":105, "desc":"最后一队工兵把退路凿在钟楼下。"},
	"hammer": {"title":"破钟锤", "slot":"weapon", "hero":"warrior", "reach":2.1, "base":{"atk":10.0, "mult":0.3}, "sale":110, "desc":"锤面残留的青铜，来自一口哑钟。"},
	"spear": {"title":"巡夜枪", "slot":"weapon", "hero":"warrior", "reach":3.1, "base":{"atk":6.0, "speed":0.2}, "sale":95, "desc":"枪头镂空，风过时会发出夜哨声。"},
	"royal": {"title":"王城遗刃", "slot":"weapon", "hero":"warrior", "reach":2.7, "base":{"atk":10.0, "def":3.0}, "sale":200, "desc":"王城旧藏的佩剑。持剑者继承守望的誓言。"},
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
