extends RefCounted
## Times are absolute run seconds. Cooldowns belong to the individual item.
const EPS = .00001
static func slot(d:Dictionary,key:String,id:String)->Dictionary:
	var it:Dictionary=d.gear.get(key,{})
	return it if it.get("id") == id else {}

static func remove(d:Dictionary,key:String):
	var item:Dictionary=d.gear.get(key,{})
	match key:
		"weapon":
			for name in ["plumes","feather_swing","links","return_until","fired_swing"]:
				item.erase(name)
		"neck":item.erase("mirage_until")
		"head":item.erase("barrier")
		"ring":
			d.combat.erase("twin_roll")
			item.erase("edge_end")
			item.erase("ward_end")

static func fury(d:Dictionary,maximum:float):
	var mask:=slot(d,"head","maw_helm")
	if mask.is_empty() or mask.get("mask_ready",0.)>d.elapsed+EPS:return
	mask.barrier=maximum*.12
	mask.barrier_end=d.elapsed+5.
	mask.mask_ready=d.elapsed+12.
	mask.flare=d.elapsed+.3

static func barrier(d:Dictionary)->float:
	var mask:=slot(d,"head","maw_helm")
	return mask.get("barrier",0.) if mask.get("barrier_end",0.)>d.elapsed+EPS else 0.

static func absorb(d:Dictionary,amount:float)->float:
	var shield:=barrier(d)
	if shield<=0.:return amount
	var absorbed:=minf(amount,shield)
	d.gear.head.barrier-=absorbed
	return amount-absorbed

# Gate the chest against the hit after armour. Other shields still consume
# damage first so a fully absorbed blow does not spend a one-hit effect.
static func guard(d:Dictionary,amount:float,post_armor:float,maximum:float)->float:
	if amount<=0.:return 0.
	var chest:=slot(d,"chest","whale_plate")
	if not chest.is_empty() and post_armor+EPS>=.15*maximum and chest.get("whale_ready",0.)<=d.elapsed+EPS:
		amount*=.65
		chest.whale_ready=d.elapsed+8.
		chest.brace_end=d.elapsed+.38
	var ring:=slot(d,"ring","twins_ring")
	if ring.get("ward_end",0.)>d.elapsed+EPS:
		amount*=.75
		ring.erase("ward_end")
		ring.twin_ready=d.elapsed+6.
		ring.flash_end=d.elapsed+.27
	return amount
