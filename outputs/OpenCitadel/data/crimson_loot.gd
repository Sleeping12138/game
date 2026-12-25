extends RefCounted
## One percentile per victim. Gold and XP remain on the run's kill ledger.
const TROPHIES = {
	"soul_paper":"引魂符纸", "broken_guard":"残破刀镡", "scarlet_silk":"血染绢布",
	"lily_petal":"彼岸花瓣", "ferry_coin":"冥河渡钱", "dream_incense":"凝梦香珠", "blood_bead":"凝血泪珠",
	"wedding_bell":"迎亲铜铃", "soul_needle":"断魂银针", "death_token":"勾魂令牌",
	"yaksha_fang":"夜叉獠牙", "lotus_stamen":"肉莲花蕊", "torn_ledger":"残缺命簿",
	"palanquin_seal":"百鬼轿印", "millennial_silk":"千年血绸", "yin_jade":"阴阳魂玉",
	"river_orb":"镇河龙珠", "hundred_eye":"百目魔瞳", "fate_ink":"生死玄墨", "bride_tear":"绛离的血泪"
}
const NORMAL = {
	"crimson_01":["soul_paper",20], "crimson_02":["broken_guard",20],
	"crimson_03":["scarlet_silk",15], "crimson_04":["lily_petal",25],
	"crimson_05":["ferry_coin",30], "crimson_07":["dream_incense",20],
	"crimson_08":["scarlet_silk",20], "crimson_09":["blood_bead",20],
	"crimson_10":["scarlet_silk",15], "crimson_11":["dream_incense",25],
	"crimson_12":["ferry_coin",20], "crimson_13":["soul_paper",20],
	"crimson_14":["blood_bead",20], "crimson_15":["soul_paper",20]
}
const ELITES = {
	"crimson_16":["wedding_bell","palanquin_seal","shade_boots"],
	"crimson_17":["soul_needle","millennial_silk","bridal_robe"],
	"crimson_18":["death_token","yin_jade","envoy_ring"],
	"crimson_19":["yaksha_fang","river_orb","river_trident"],
	"crimson_20":["lotus_stamen","hundred_eye","lotus_heart"],
	"crimson_21":["torn_ledger","fate_ink","fate_brush"]
}
const BRIDE = ["phoenix_crown","vow_knot","moon_blade"]

static func draw(kind:String, roll:int) -> Array:
	if kind in NORMAL:
		var row:Array=NORMAL[kind]
		return [row[0],0] if roll<row[1] else []
	if kind in ELITES and roll<70:
		var quality:=1 if roll<35 else 2 if roll<60 else 3
		return [ELITES[kind][quality-1],quality]
	return []

static func bride(roll:int) -> String:
	return BRIDE[floori(roll/15.)] if roll<45 else ""

# Spawn IDs match the stable regional IDs. Pre-update saves also have this ledger.
static func clear_count(d:Dictionary) -> int:
	var n:=0
	for key in ELITES:
		if d.defeated.has(key):n+=1
	return n

static func active(d:Dictionary) -> bool:
	return d.get("floor",0)==4 and d.layout.get("biome")=="crimson" and d.layout.get("procession",0)==1

static func eligible(d:Dictionary) -> bool:
	return active(d) and clear_count(d)==ELITES.size() and not d.choices.has("court_legend")
