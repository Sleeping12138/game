extends RefCounted
## 英雄的打法不参与掉落。普通与精英每次击杀至多判定一次，首领沿用本局随机池。
const TROPHIES := {
	"old_copper": "旧矿铜件",
	"violet_shard": "紫晶碎片",
	"shell_chip": "硬壳残片",
	"float_sac": "透明浮囊",
	"radiant_ore": "辉晶原石",
	"spine_plate": "完整脊甲",
	"violet_sting": "紫晶尾针",
	"mane_bone": "白鬃晶骨",
	"ember_core": "不熄炉芯",
	"mirror_core": "无瑕镜芯",
	"deep_claw": "深潭巨钳",
}
const NORMAL := {
	"abyss_01": ["old_copper", 15],
	"abyss_02": ["violet_shard", 20],
	"abyss_03": ["shell_chip", 20],
	"abyss_04": ["shell_chip", 15],
	"abyss_06": ["shell_chip", 15],
	"abyss_07": ["old_copper", 20],
	"abyss_08": ["old_copper", 20],
	"abyss_10": ["violet_shard", 100],
	"abyss_11": ["float_sac", 15],
	"abyss_12": ["violet_shard", 20],
	"abyss_13": ["violet_shard", 20],
	"abyss_14": ["float_sac", 20],
	"abyss_15": ["old_copper", 20],
}
const ELITES := {
	"abyss_16": ["spine_plate", "roll_plate"],
	"abyss_17": ["violet_sting", "sting_lance"],
	"abyss_19": ["mane_bone", "quake_gloves"],
	"abyss_20": ["ember_core", "ember_maul"],
	"abyss_21": ["mirror_core", "prism_neck"],
	"abyss_22": ["deep_claw", "tide_axe"],
}

# 宝箱怪和矿车的额外收益固定，跳过抽签，保留下一次随机状态。
const FIXED := ["abyss_09", "abyss_10"]

static func extra_gold(kind: String, percentile: int) -> int:
	if kind == "abyss_09": return 30
	if kind == "abyss_05" and percentile < 25: return 10
	return 0

# 与第一层相同的返回格式 [物品 ID, 品质]。percentile 范围 0 至 99。
static func reward(kind: String, percentile: int) -> Array:
	if NORMAL.has(kind):
		var spec: Array = NORMAL[kind]
		return [spec[0], 0] if percentile < spec[1] else []
	if ELITES.has(kind):
		if percentile < 35: return ["radiant_ore", 1]
		if percentile < 60: return [ELITES[kind][0], 2]
		if percentile < 70: return [ELITES[kind][1], 3]
	return []
