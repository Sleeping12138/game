extends RefCounted
## Presentation follows the authored biome. The saved shop and master IDs stay unchanged.
const SHOP := {
	"azure": [preload("res://assets/npc/floor_visitors/taideng.glb"), "苔灯商人"],
	"ember": [preload("res://assets/npc/floor_visitors/tongli.glb"), "铜栗商人"],
	"crimson": [preload("res://assets/npc/floor_visitors/feixiao.glb"), "绯绡商人"],
}
const MASTER := {
	"azure": [preload("res://assets/npc/floor_visitors/lingshi.glb"), "泠石大师"],
	"ember": [preload("res://assets/npc/floor_visitors/yuelie.glb"), "岳烈大师"],
	"crimson": [preload("res://assets/npc/floor_visitors/xuanji.glb"), "玄寂大师"],
}

static func scene(roster: Dictionary, biome: String, fallback: PackedScene) -> PackedScene:
	return roster[biome][0] if roster.has(biome) else fallback

static func label(roster: Dictionary, biome: String, fallback: String) -> String:
	return roster[biome][1] if roster.has(biome) else fallback
