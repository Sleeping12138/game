extends RefCounted
## One roll per kill. Columns are rare trophy, epic trophy and personal weapon.
const Art = preload("res://data/forest_icons.gd")
const STACK_LIMIT := 20
const PRICES := [10, 30, 80]
const NORMAL := {
	"moss_slime": ["slime_gel", 20],
	"giant_hornet": ["hornet_sting", 20],
	"old_treant": ["ancient_bark", 20],
	"goblin_guard": ["rusted_badge", 15],
	"goblin_berserker": ["broken_fang_necklace", 15],
}
const ELITES := {
	"briar_rider": ["boar_tusk", "golden_tusk", "tusk_lance"],
	"broodmother": ["venom_sac", "brood_eye", "spider_sword"],
	"stone_giant": ["ancient_ore", "earth_core", "mountain_maul"],
	"goblin_matron": ["ritual_coin", "golden_mask", "blood_greatsword"],
	"cursed_bear": ["bear_claws", "king_pelt", "bear_axe"],
	"bell_keeper": ["cracked_bell", "soul_crystal", "bell_scythe"],
}

# Percentile is zero based. Return the item ID and inventory quality together.
static func reward(kind: String, percentile: int) -> Array:
	if NORMAL.has(kind):
		var spec: Array = NORMAL[kind]
		return [spec[0], 0] if percentile < spec[1] else []
	if ELITES.has(kind) and percentile < 70:
		var tier := 1 if percentile < 35 else 2 if percentile < 60 else 3
		return [ELITES[kind][tier - 1], tier]
	return []
