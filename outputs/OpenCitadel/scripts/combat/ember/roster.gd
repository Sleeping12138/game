extends RefCounted
## Base HP, armor, speed, hurt radius, height, aggro, trigger range, wind-up times.
## The blade twin is a second body of encounter 23, never a second reward.
const FEATHER_SITES=[Vector3(-2.08,0,-1.58),Vector3(0.,0.,-3.44),Vector3(2.08,0,-1.58)]
const ROWS = {
 1:[27,1,2.1,.36,1.18,7.,6.8,[.65,.55]],
 2:[50,5,2.2,.60,1.05,8.,3.1,[.85,.75,.8]],
 3:[34,2,2.3,.53,1.5,7.,6.,[.8,.6]],
 4:[65,6,3.0,.77,1.8,8.,3.45,[.7,1.]],
 5:[47,4,3.1,.61,2.12,9.,7.,[.95,.65]],
 6:[60,5,2.1,.54,2.,7.,2.5,[.55,1.25]],
 7:[33,3,2.,.45,1.5,7.,3.9,[.85,1.]],
 8:[46,8,1.7,.46,1.89,7.,1.8,[.8,2.4]],
 9:[44,6,1.9,.54,1.8,7.,2.,[.85,.85]],
 10:[54,12,2.1,.57,2.,7.,3.55,[.8,.45]],
 11:[41,3,2.9,.39,1.8,7.,1.9,[.75,.5]],
 12:[48,9,0.,.67,1.27,10.,10.,[1.15,.7]],
 13:[36,6,2.75,.5,.84,7.,2.7,[.85,.7]],
 14:[51,8,1.95,.51,1.9,7.,6.,[.9,.7]],
 15:[41,4,2.6,.41,2.19,7.,2.,[.75,1.3]],
 16:[48,4,1.9,.64,2.3,8.,4.9,[.85,1.,.8]],
 17:[175,13,1.95,.81,2.91,9.,4.9,[1.15,.95,.8,1.5]],
 18:[182,9,1.3,1.12,2.7,10.,7.,[1.5,1.1,1.2]],
 19:[160,11,2.2,.67,2.8,8.,5.95,[1.,.95,1.35,1.2]],
 20:[155,15,1.6,.74,2.7,8.,7.,[1.1,.9,1.25,.95]],
 21:[129,6,2.8,.5,1.96,9.,6.,[.85,1.,.9,1.3]],
 22:[191,18,1.4,1.,3.56,9.,4.45,[1.15,1.05,1.3,2.2]],
 23:[97,11,2.,.57,1.96,8.,4.,[.9,1.2,1.1,1.5]],
 24:[570,12,2.25,1.06,3.36,11.,9.,[1.05,1.,.8,1.,1.25,1.2,1.1,1.3,1.8,.95,1.65,1.4]],
 25:[87,5,2.8,.44,1.67,8.,4.,[.9,1.2,1.1,1.5]]
}
static var entries:={}
static func stats(kind:String)->Dictionary:
	if entries.is_empty():
		var book=JSON.parse_string(FileAccess.get_file_as_string("res://scripts/combat/ember/monsters.json"))
		for i in ROWS:
			var r:Array=ROWS[i]
			var data:Dictionary=book[str(i)]
			data.merge({"id":i,"rank":2 if i==24 else (1 if i>16 else 0),"hp":float(r[0]),"armor":float(r[1]),"speed":r[2],"r":r[3],"h":r[4],"sense":r[5],"reach":r[6],"wind":r[7]})
			entries[data.slug]=data
		for name in ["plume_circle","plume_fork","plume_gem"]:
			entries[name]={"id":26,"rank":0,"name":"供火尾羽","slug":name,"hp":2.,"armor":0.,"speed":0.,"r":.48,"h":1.52,"sense":0.}
	return entries.get(kind,{})
static func slug(i:int)->String:
	if entries.is_empty():stats("")
	for name in entries:
		if entries[name].id==i:return name
	return ""

# There is one field encounter per kind on each circuit. The second twin
# is a body, not a separate loot group. The phoenix never has a duplicate.
static func actor_id(i:int,outer:=false)->String:
	if i==24:return "ember_boss"
	return ("rim_%02d" if outer else "kiln_%02d")%i

static func twin_id(id:String,serial:int)->String:
	return actor_id(25 if serial==23 else 23,id.begins_with("rim_"))

static func complete(layout:Dictionary)->bool:
	if layout.get("biome")!="ember" or not layout.get("ember_encounters",false):return false
	if not layout.has_all(["ember_exit","ember_angel","boss","spawns"]) or layout.get("tiles",[]).is_empty():return false
	var required:={}
	for i in ROWS:
		required[actor_id(i)]=slug(i)
		if i!=24:required[actor_id(i,true)]=slug(i)
	for e in layout.spawns:
		if not e is Dictionary or not required.has(e.get("id")) or required[e.id]!=e.get("kind"):return false
		if not e.get("pos") is Vector3 or not e.pos.is_finite():return false
		if e.id=="ember_boss" and e.pos!=layout.boss:return false
		required.erase(e.id)
	return required.is_empty()
