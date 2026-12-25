extends RefCounted
## Meter units, action durations in seconds. Nothing scales with the player's level or elapsed time.
const TYPES = {
	"moss_slime":{"name":"苔藓史莱姆","hp":22.0,"armor":0.0,"speed":1.65,"rank":0,"r":0.44,"h":0.93,"sense":6.4},
	"fen_frog":{"name":"沼泽巨蛙","hp":36.0,"armor":2.0,"speed":2.0,"rank":0,"r":0.55,"h":0.88,"sense":7.5},
	"toxic_mushroom":{"name":"剧毒蘑菇怪","hp":28.0,"armor":0.0,"speed":1.55,"rank":0,"r":0.46,"h":1.15,"sense":7.5},
	"venom_spider":{"name":"剧毒蜘蛛","hp":26.0,"armor":1.0,"speed":2.85,"rank":0,"r":0.51,"h":0.85,"sense":7.5},
	"goblin_guard":{"name":"哥布林战士","hp":42.0,"armor":6.0,"speed":2.35,"rank":0,"r":0.4,"h":1.3,"sense":6.4},
	"goblin_archer":{"name":"哥布林弓箭手","hp":30.0,"armor":2.0,"speed":1.9,"rank":0,"r":0.39,"h":1.3,"sense":8.5},
	"forest_wolf":{"name":"幽暗狼人","hp":48.0,"armor":4.0,"speed":3.45,"rank":0,"r":0.44,"h":1.37,"sense":7.5},
	"old_treant":{"name":"枯木树精","hp":56.0,"armor":8.0,"speed":1.20,"rank":0,"r":0.61,"h":2.22,"sense":7.5},
	"giant_hornet":{"name":"巨型毒蜂","hp":22.0,"armor":0.0,"speed":3.20,"rank":0,"r":0.36,"h":1.78,"sense":7.5},
	"cursed_raven":{"name":"诅咒乌鸦","hp":24.0,"armor":0.0,"speed":3.0,"rank":0,"r":0.37,"h":1.54,"sense":8.5},
	"briar_rider":{"name":"荆棘野猪骑士","hp":132.0,"armor":14.0,"speed":2.65,"rank":1,"r":0.63,"h":2.0,"sense":8.5},
	"broodmother":{"name":"剧毒蛛母","hp":116.0,"armor":6.0,"speed":2.10,"rank":1,"r":0.7,"h":1.44,"sense":8.5},
	"stone_giant":{"name":"岩石巨人","hp":156.0,"armor":22.0,"speed":1.35,"rank":1,"r":0.8,"h":2.45,"sense":8.5},
	"goblin_matron":{"name":"哥布林圣母","hp":108.0,"armor":5.0,"speed":1.95,"rank":1,"r":0.48,"h":1.44,"sense":8.5},
	"morgas":{"name":"幽林鹿神·莫尔加斯","hp":390.0,"armor":12.0,"speed":2.75,"rank":2,"r":0.85,"h":2.84,"sense":8.5},
	"jade_serpent":{"name":"翡翠双头蛇","hp":38.0,"armor":3.0,"speed":2.6,"rank":0,"r":0.46,"h":1.47,"sense":7.8},
	"goblin_berserker":{"name":"哥布林狂战士","hp":46.0,"armor":3.0,"speed":3.1,"rank":0,"r":0.41,"h":1.34,"sense":7.6},
	"leaf_mantis":{"name":"枯叶螳螂","hp":32.0,"armor":2.0,"speed":3.6,"rank":0,"r":0.41,"h":1.55,"sense":7.8},
	"thunder_newt":{"name":"雷纹蝾螈","hp":40.0,"armor":4.0,"speed":2.1,"rank":0,"r":0.45,"h":1.12,"sense":8.0},
	"cursed_scarecrow":{"name":"诅咒稻草人","hp":34.0,"armor":1.0,"speed":1.5,"rank":0,"r":0.39,"h":1.52,"sense":8.0},
	"cursed_bear":{"name":"诅咒熊王","hp":175.0,"armor":16.0,"speed":2.8,"rank":1,"r":0.77,"h":2.01,"sense":8.5},
	"bell_keeper":{"name":"丧钟守林人","hp":145.0,"armor":12.0,"speed":2.2,"rank":1,"r":0.54,"h":2.46,"sense":8.5},
	"spiderling":{"name":"幼蛛","hp":8.0,"armor":0.0,"speed":2.95,"rank":0,"r":.21,"h":.42,"sense":7.5}
}
# Keep the forest bestiary and its per-species loot table independent.
# The cavern uses the same metre-scale rig, timings and body data as the trial.
const AbyssRoster=preload("res://scripts/combat/abyss/roster.gd")
static var _cavern:Dictionary={}

const Crimson=preload("res://scripts/combat/crimson/roster.gd").ROWS
static func stats(kind:String)->Dictionary:
	if Crimson.has(kind):return Crimson[kind]
	if TYPES.has(kind):return TYPES[kind]
	if not kind.begins_with("abyss_"):return preload("res://scripts/combat/ember/roster.gd").stats(kind)
	if _cavern.is_empty():
		var entries=JSON.parse_string(FileAccess.get_file_as_string("res://scripts/combat/abyss/monsters.json"))
		if not entries is Dictionary:return {}
		for i in AbyssRoster.IDS:
			var row:Array=AbyssRoster.ROWS[i]
			var info:Dictionary=entries[str(i)]
			var rank:=2 if i==23 else (1 if i>15 else 0)
			info.merge({"id":i,"hp":float(row[0]),"armor":float(row[1]),"speed":row[2],
				"r":row[3],"h":row[4],"rank":rank,"sense":8.5 if rank else 7.5})
			_cavern["abyss_%02d"%i]=info
	return _cavern.get(kind,{})

static func health(kind:String,floor_number:int,nightmare:bool,tutorial:=false)->float:
	var row:=stats(kind)
	if Crimson.has(kind):return float(row.hp)
	var hp:float=row.hp*(1.+LEVEL_STEP*(floor_number-1))
	if not nightmare or tutorial:return hp
	# The stag's fixed health cap is specific to the first floor.
	if row.rank==2 and kind=="abyss_23":return hp
	return preload("res://data/nightmare.gd").health(hp,row.rank)

static func allowed(layout:Dictionary,kind:String)->bool:
	if layout.get("biome")=="crimson":return layout.get("procession",0)==1 and Crimson.has(kind)
	if layout.get("biome")=="ember":
		return layout.get("ember_encounters",false) and not preload("res://scripts/combat/ember/roster.gd").stats(kind).is_empty()
	if layout.get("biome","")=="azure":
		return layout.get("abyss",false) and kind.begins_with("abyss_") and not stats(kind).is_empty()
	return TYPES.has(kind) and layout.get("biome","") not in ["ember","crimson"]

const LEVEL_STEP = .18
const SWING_BEGIN = .12
const SWING_END = .34
const SWORD_HEIGHT = 1.65
const SWORD_BASE = .16
const SWORD_DOT = .26
const SPIKE_DAMAGE = 14.0
const SPIKE_COOLDOWN = 1.05
const SPIKE_RADIUS = .95
const SPIKE_HEIGHT = .75
const WAVE_SPEED = 12.0
const WAVE_RANGE = [5.6,8.4,8.4]
const WAVE_DAMAGE = 1.5
const SPIN_RANGE = [2.68,2.68,3.8]
const SPIN_TIME = [1.35,2.18,2.18]
const SPIN_INTERVAL = .36
const SPIN_DAMAGE = .56
const DASH_RANGE = [3.45,5.3,5.3]
const DASH_DAMAGE = 1.33
const DASH_SPEED = 15.0
const STUN = 1.24
const ROAR_TIME = [5.0,7.0,7.0]
const ROAR_RANGE = 5.0
const ROAR_POWER = .56
const ROAR_ARMOR = .25

## Uniform rig scale and unscaled overhead clearance in metres. The later
## floors use independently sized rigs (including both bodies of the twins).
## Keep these out of the combat stats, spawn tables and saved enemy state.
const ELITE_SIZE = {
	"abyss_16": Vector2(1.70, 1.62),
	"abyss_17": Vector2(1.17, 3.20),
	"abyss_19": Vector2(1.12, 3.90),
	"abyss_20": Vector2(1.08, 3.94),
	"abyss_21": Vector2(1.22, 4.28),
	"abyss_22": Vector2(1.16, 2.10),
	"anvil_minotaur": Vector2(1.36, 4.15),
	"caldera_whale": Vector2(1.05, 3.86),
	"shackle_executioner": Vector2(1.40, 3.11),
	"arsenal_coffer": Vector2(1.23, 3.80),
	"infernal_succubus": Vector2(1.70, 2.12),
	"firemaw_gate": Vector2(1.14, 3.90),
	"ember_twins": Vector2(1.62, 2.19),
	"ember_twins_blades": Vector2(1.85, 1.86),
	"crimson_16": Vector2(1.23, 3.00),
	"crimson_17": Vector2(1.35, 3.28),
	"crimson_18": Vector2(1.38, 2.96),
	"crimson_19": Vector2(1.21, 3.91),
	"crimson_20": Vector2(1.29, 3.15),
	"crimson_21": Vector2(1.36, 3.31),
}

static func visual_top(kind:String,base_height:float) -> float:
	if ELITE_SIZE.has(kind):
		var size:Vector2=ELITE_SIZE[kind]
		return size.x*size.y
	return base_height*visual_scale(kind)

static func visual_scale(kind:String) -> float:
	if ELITE_SIZE.has(kind):return ELITE_SIZE[kind].x
	if not TYPES.has(kind):return 1.
	match TYPES[kind].rank:
		1: return 1.7
		2: return 2.0
		_: return 1.

## Clean the live snapshot only. Never award kills, reroll loot or regenerate terrain.
static func discard_retired(d: Dictionary) -> void:
	var layout: Dictionary = d.layout
	if not layout.get("spawns",[]).is_empty():
		layout.spawns = layout.spawns.filter(func(s): return allowed(layout,s.get("kind","")))
	var state: Dictionary = d.combat
	for id in d.enemies.keys():
		var kind = d.enemies[id].get("kind","")
		if allowed(layout,kind):
			continue
		if kind != "" and state.get("cause","") == kind:
			state.cause = ""
			state.knock = Vector3.ZERO
		d.enemies.erase(id)
	for key in ["hit","contacts"]:
		for id in state.get(key,{}).keys():
			if not d.enemies.has(id):
				state[key].erase(id)
	var boss_id:="abyss_boss" if layout.get("abyss",false) else ("ember_boss" if layout.get("ember_encounters",false) else "morgas")
	if layout.get("procession",0)==1:boss_id="crimson_boss"
	if d.get("locked",false) and not d.enemies.has(boss_id):
		d.locked = false
		if not d.get("boss_dead",false):
			d.flawless = false
	state.erase("boss_cause")
	if not state.has("casts"): state.erase("sequence")
	if state.has("bolts"):
		state.bolts = state.bolts.filter(func(b): return b.get("kind","") == "wave")
		for wave in state.bolts:
			wave.erase("arena")
			for id in wave.get("hit",{}).keys():
				if not d.enemies.has(id):
					wave.hit.erase(id)
