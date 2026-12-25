extends RefCounted
## Roster indices, independent of translated names and twin kill order.
const TROPHIES = {
	"kiln_cog":"赤铜零件","cast_scale":"熔铸甲片","cinder_shard":"余火结晶","rite_coin":"祭火铜钱",
	"hound_collar":"三首断环","blaze_shoe":"炽蹄铁","kiln_ingot":"熔纹钢锭",
	"anvil_horn":"断裂砧角","whale_bone":"巨鲸脊骨","marked_chain":"铭刑断链",
	"blade_spring":"百刃机簧","scarlet_wing":"绯焰翼膜","maw_ring":"吞火铜环","sun_seal":"合日徽记"
}
const NORMAL = {
	1:"cinder_shard",2:"cast_scale",3:"cinder_shard",4:"hound_collar",5:"blaze_shoe",6:"cinder_shard",
	7:"kiln_cog",8:"cast_scale",9:"kiln_cog",10:"cast_scale",11:"rite_coin",12:"kiln_cog",
	13:"kiln_cog",14:"cast_scale",15:"cinder_shard",16:"rite_coin"
}
const ELITES = {
	17:["anvil_horn","forge_gloves"],18:["whale_bone","whale_plate"],19:["marked_chain","chain_blade"],
	20:["blade_spring","return_sword"],21:["scarlet_wing","mirage_neck"],22:["maw_ring","maw_helm"],
	23:["sun_seal","twins_ring"]
}
const SWORD = "phoenix_sword"
const WHITE = "phoenix_white"

static func group(id:int) -> int:
	return 23 if id == 25 else id

# Preserve the original numeric keys in existing saves. The outer pair has
# one distinct key, independent of which brother landed the final blow.
static func encounter(source:int,outer:=false)->int:
	return group(source)+(100 if outer else 0)

static func guaranteed(ledger:Dictionary) -> bool:
	return ledger.size() == 4 and not ledger.values().has(true)

# Each elite has one entry, true only if that encounter paid equipment.
static func reward(source:int, percentile:int, ledger:Dictionary, outer:=false) -> Array:
	var id := group(source)
	if NORMAL.has(id):
		if id in [4,5]: return [NORMAL[id],1]
		return [NORMAL[id],0] if percentile < 20 else []
	var key:=encounter(id,outer)
	if not ELITES.has(id) or ledger.has(key): return []
	var gear := guaranteed(ledger) or (percentile >= 60 and percentile < 70)
	ledger[key] = gear
	if gear: return [ELITES[id][1],3]
	if percentile < 35: return ["kiln_ingot",1]
	if percentile < 60: return [ELITES[id][0],2]
	return []
