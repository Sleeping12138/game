extends RefCounted
## Nightmare is a property of one adventure. The saved guardian IDs are
## stable even if another elite of the same species is defeated first.
const HP_SCALE := [1.5,1.8]
const DAMAGE_SCALE := [1.6,1.8,1.8]
const BOSS_HP := 850.
const BOSS_ARMOR := 20.
const BOSS_PHASES := [.70,.35]
# Cooldowns start at windup. Recovery starts after the active hit or travel.
const SKILL_COOLDOWN := .56
const BOSS_COOLDOWN := .54
const RECOVERY := .58
const BOSS_RECOVERY := .60
const HEAL_PERIOD := 10.
const HEAL_FRACTION := .02
const MIST_RADIUS := 3.2
const POTION_HP := 25
const POTION_PRICE := 40
const POTION_DELAY := 5.
const POTION_DROP := .12
const MANA_REGEN := 1.2
const BLESSINGS := {
	"stone_giant": ["岩甲","防御提高 30%"],
	"broodmother": ["毒牙","命中时附加林毒"],
	"briar_rider": ["奔袭","冲锋伤害提高 30%"],
	"goblin_matron": ["回春","每 10 秒恢复 2% 生命"]
}

static func health(base_hp:float,rank:int) -> float:
	return BOSS_HP if rank==2 else base_hp*HP_SCALE[rank]

static func boss_armor(d:Dictionary) -> float:
	return BOSS_ARMOR*(1.3 if blessed(d,"stone_giant") else 1.)

static func blessed(d:Dictionary,kind:String) -> bool:
	if not d.get("nightmare",false) or d.boss_dead: return false
	var id:String=d.layout.get("guardians",{}).get(kind,"")
	return id!="" and not d.defeated.has(id)

static func remaining(d:Dictionary) -> int:
	var count:=0
	for kind in BLESSINGS:
		if blessed(d,kind): count+=1
	return count

static func guards_left(d:Dictionary,chest:Dictionary) -> int:
	var count:=0
	for id in chest.get("guards",[]):
		if not d.defeated.has(id): count+=1
	return count
