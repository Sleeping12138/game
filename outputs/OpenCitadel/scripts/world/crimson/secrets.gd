extends RefCounted
## The four rooms are streaming parcels, never part of the seeded map or
## its fog-of-war denominator. Each has a stable position for dropped items.
const Plan=preload("res://scripts/world/crimson/plan.gd")
const D=preload("res://scripts/world/crimson/districts.gd")
const X=D.RIGHT
const U=Vector3.UP
const Z=D.NEAR
const ROOMS={
	"veil":["冥婚密室", Vector3(96,0,-96),"展开婚书"],
	"spring":["沉没神社",Vector3(-96,0,-96),"开沉水宝匣"],
	"roots":["神树根窟",Vector3(96,0,96),"取神树心珀"],
	"chime":["失落钟室",Vector3(-96,0,96),"取钟室秘籍"]
}
const TONES=["花","月","渡"]
const SCORE=["渡","花","月"]
const FLAMES=["pier","market","wood"]
const SILKS=["a","b","c"]
const LORE="「世人替我写了婚书。我只在背面，写下自己的名字。」"
const CLUE="钟铭「渡水，拈花，望月」"

static func room_tiles()->Array:
	var rooms:=[]
	for key in ROOMS:
		var p:Vector3=ROOMS[key][1]
		var base:=PackedFloat32Array()
		base.resize(100)
		var mask:=PackedByteArray()
		mask.resize(100)
		var heights:=base.duplicate()
		var face:=base.duplicate()
		var rock:=mask.duplicate()
		for j in 100:
			var rim:=j%10<2 or j%10>7 or j<20 or j>=80
			heights[j]=7. if rim else .14
			face[j]=.41 if rim else .14
			rock[j]=255 if rim else 0
		rooms.append({"id":-101-rooms.size(),"vault":key,"cell":Plan.parcel(p),"pos":p,
			"size":Vector2(8,8),"grade":Vector2.ZERO,"kind":"field","field":true,
			"biome":"crimson","water":0.,"phase":0.,"seed":0,"surface":face,"ground":heights,
			"rock":rock,"trail":mask,"shade":mask,"levels":base,"depth":base,"decor":[],
			"falls":[],"edge_only":false,"background_only":true,"ornaments":[]})
	return rooms

# Find a real walkable patch when the grove, stairs or banks vary by seed.
# Large site furniture uses the same clearance as movement.
static func spot(garden,at:Vector3,wet:=false)->Vector3:
	var best:=Vector3.INF
	var score:=INF
	for dz in range(-4,5):
		for dx in range(-4,5):
			var p:=Vector3(floorf(at.x)+dx+.5,0.,floorf(at.z)+dz+.5)
			var gap:=Vector2(p.x-at.x,p.z-at.z).length_squared()
			if gap>=score:continue
			var t:Dictionary=garden.sections.get(Plan.parcel(p),{})
			if t.is_empty():continue
			var j:=int(p.z-t.pos.z+5)*10+int(p.x-t.pos.x+5)
			if t.rock[j] or (t.depth[j]>0.)!=wet:continue
			p.y=t.levels[j] if wet else t.ground[j]
			if not wet and garden.clear_return(p)!=p:continue
			if _clear(garden,p):
				best=p
				score=gap
	return best

# Include the neighbouring parcel: a root collider can cross a tile seam.
static func _clear(garden,p:Vector3)->bool:
	var parcel:=Plan.parcel(p)
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			var tile:Dictionary=garden.sections.get(parcel+Vector2i(x,z),{})
			if tile.is_empty() or absf(tile.pos.x-p.x)>7. or absf(tile.pos.z-p.z)>7.:continue
			for a in garden.tiles[tile.id].decor:
				var radius:=0.
				match a.kind:
					"god_tree":radius=1.9
					"maple":radius=.55*a.scale
					"veins":radius=1.13*a.scale
					_:continue
				var offset:Vector3=a.pos-p
				if Vector2(offset.x,offset.z).length()<radius+D.Motion.BODY_RADIUS+.27:return false
	return true

static func _add(d:Dictionary,id:String,p:Vector3,art:String,label:String,kind:="court"):
	if d.objects.has(id) or not p.is_finite():return
	d.objects[id]={"pos":p,"kind":kind,"art":art,"label":label,"used":false}

static func _door(d:Dictionary,key:String,p:Vector3,art:String,label:String):
	_add(d,"door_"+key,p,art,label)
	var center:Vector3=ROOMS[key][1]+U*.14
	_add(d,"exit_"+key,center+Z*2.51,"return","返回神庭")
	_add(d,"gift_"+key,center-Z*2.12,"gift_"+key,ROOMS[key][2])

static func install(d:Dictionary,garden):
	if d.objects.has("door_veil"):return
	var sites:Dictionary=garden.sites
	# Positions are measured relative to the three pads and the river itself.
	var falls:=Vector3.INF
	for t in garden.sections.values():
		for f in t.falls:
			if absf(f.at.x+.5)<absf(falls.x+.5):falls=f.at
	_door(d,"veil",falls+Vector3.FORWARD*.40,"veil","穿过血瀑")
	_door(d,"spring",spot(garden,Vector3(-1.5,0,-15.5),true),"diving","潜入沉没神社")
	var tree:=Vector3(Plan.TREE.x,.14,Plan.TREE.y)
	for side in [-1,1]:
		_add(d,"knot_"+str(side),spot(garden,tree+X*side*4.7+Z*.6),"knot","剜除寄生根瘤")
	_door(d,"roots",spot(garden,tree-X*.75+Z*3.3),"burrow","探查树根")
	var forge:Vector3=sites.forge
	for k in 3:
		_add(d,"note_"+str(k),spot(garden,forge+X*((k-1)*3.75)+Z*(5.45 if k==1 else 3.8)),
			"note_"+str(k),"叩钟 · "+TONES[k])
	_door(d,"chime",spot(garden,forge+X*5.16-Z*1.48),"tablet","读铸钟铭")
	for k in SILKS:
		_add(d,"silk_"+k,spot(garden,sites["cache_"+k]+X*3.8+Z*1.61),"ribbon","拾取嫁衣残片")
	_add(d,"nameless",spot(garden,sites.master-X*5.9-Z*1.56),"grave","祭拜无名新娘")
	for i in 3:
		var home:Vector3=[sites.cache_c,sites.shop,sites.master][i]
		_add(d,"lamp_"+FLAMES[i],spot(garden,home-X*4.66+Z*3.6),"wick","点燃引魂灯")
	for key in ["cache_a","shop","forge","master","cache_b","cache_c"]:
		for i in 2:
			var kind:String=["pot","crate"][(i+key.length())%2]
			var p:=spot(garden,sites[key]+X*(4.9*i-2.45)-Z*4.8)
			_add(d,"relic_"+key+str(i),p,["effigy","vessel","freight","old_lamp"][(i+["cache_a","shop","forge","master","cache_b","cache_c"].find(key))%4],"",kind)
	_add(d,"ferry",spot(garden,Vector3(12.8,0,3.4)),"boat_sign","读渡口留书")
	_add(d,"crossing",spot(garden,sites.cache_c-X*4.9-Z*1.7),"boat_sign","乘渡船回石桥")
	_add(d,"pale_bloom",spot(garden,sites.cache_a-X*5.14+Z*2.13),"pale","轻触白色彼岸花")
	_add(d,"trade_silk",spot(garden,sites.shop+X*4.7+Z*1.92),"spool","绯绡的寄卖匣")

static func _count(d:Dictionary,prefix:String,ids:Array)->int:
	var total:=0
	for key in ids:
		if d.objects[prefix+str(key)].used:total+=1
	return total

static func _travel(app,p:Vector3):
	var d:Dictionary=app.run.d
	app.pad.clear()
	app.player.position=p+U*.075
	app.player.velocity=Vector3.ZERO
	app.player.jumps=0
	d.pos=app.player.position
	d.motion=Vector3.ZERO
	d.safe_pos=d.pos
	d.jumps=0
	app.world.tick(.4,app.player)
	app.follow(0.,true)

static func _passage(app,key:String,leaving:bool)->String:
	var d:Dictionary=app.run.d
	var flags:Dictionary=d.choices
	if leaving:
		if flags.get("court_room")!=key:return ""
		var p:Vector3=flags.court_back
		flags.erase("court_room")
		flags.erase("court_back")
		_travel(app,p)
		return "回到血泣神庭"
	if key=="roots" and not flags.has("court_roots"):return "根须咬住了石门。神树两侧各有一枚根瘤。"
	if key=="chime" and not flags.has("court_chime"):return CLUE
	if key in ["veil","spring"] and not app.player.in_water():return "从下方的深潭游近蓝火。"
	if flags.has("court_room") or d.locked:return ""
	flags.court_room=key
	flags.court_back=app.player.position
	# Start just inside the relic's reach and beyond the return seal.
	_travel(app,ROOMS[key][1]-Z*.035+U*.14)
	return ROOMS[key][0]+" · "+("宝物已取" if d.objects["gift_"+key].used else ROOMS[key][2])

static func _reward(app,key:String,o:Dictionary)->String:
	var run=app.run
	if run.d.choices.get("court_room")!=key:return ""
	o.used=true
	var p:Vector3=o.pos+Z*.52
	match key:
		"veil":
			run.drop(run.make_gear("ring",2),p)
			run.d.choices.court_vow=LORE
			_add(run.d,"vow",o.pos,"letter","再读婚书")
			return LORE
		"spring":
			run.drop(run.trophy("river_orb",2),p)
			run.earn(64)
			return "沉水宝匣 · 镇河龙珠与六十四枚金币"
		"roots":
			if "神树心珀" not in run.profile.achievements:run.profile.achievements.append("神树心珀")
			run.drop(run.trophy("millennial_silk",2),p)
			return "收藏「神树心珀」 · 千年血绸落在根间"
		"chime":
			var pool:Array=run.book_pool()
			if pool.is_empty():
				for id in run.SKILLS:
					if run.SKILLS[id].hero==run.d.hero:pool.append(id)
			if not pool.is_empty():
				var book:Dictionary=run.book(pool[0])
				run.drop(book,p)
				return "钟腹中藏着 "+run.name_of(book)
			run.earn(80)
			return "钟室藏金 · 八十枚金币"
	return ""

static func _ring(app,id:String)->String:
	var d:Dictionary=app.run.d
	var tone:String=TONES[int(id.right(1))]
	var step:int=d.choices.get("court_note",0)
	d.objects[id].struck=d.elapsed
	if d.choices.has("court_chime"):return "钟室已开 · 寻右侧碑门"
	if SCORE[step]!=tone:
		d.choices.court_note=1 if tone==SCORE[0] else 0
		return "余音散去 · "+CLUE
	d.choices.court_note=step+1
	if step<2:return "%s   %d / 3 · %s"%[tone,step+1,CLUE]
	d.choices.court_chime=true
	d.objects.door_chime.label="进入失落钟室"
	d.objects.door_chime.art="gate"
	return "三钟共鸣 · 工坊右侧碑门已开"

static func _procession(app,o:Dictionary)->String:
	var d:Dictionary=app.run.d
	var p:Vector3=o.pos
	d.choices.night_parade=true
	if d.layout.get("procession",0)!=1 or d.boss_dead:
		app.run.drop(app.run.trophy("wedding_bell",1),p)
		return "百鬼过境 · 灯下留了一枚迎亲铜铃"
	# The bonus leader has its own identity. It cannot count as one of the
	# six authored elites or replace a spawn in the original save.
	var site:=spot(app.world._landscape.districts,p-X*3.1+Z*2.6)
	var mob:Dictionary=app.combat.spawn_enemy("night_parade","crimson_16",site if site.is_finite() else p)
	if not mob.is_empty():
		mob.group=-1
		mob.aggro=true
	return "百鬼夜行 · 迎亲队循灯而来"

static func use(app,id:String)->String:
	var d:Dictionary=app.run.d
	var o:Dictionary=d.objects[id]
	if o.used or d.hp<=0. or d.locked:return ""
	if id.begins_with("door_"):return _passage(app,id.substr(5),false)
	if id.begins_with("exit_"):return _passage(app,id.substr(5),true)
	if id.begins_with("gift_"):return _reward(app,id.substr(5),o)
	if id.begins_with("note_"):return _ring(app,id)
	if id.begins_with("knot_"):
		o.used=true
		if _count(d,"knot_",[-1,1])==1:return "根须松开了一半 · 寻找另一侧的根瘤"
		d.choices.court_roots=true
		d.objects.door_roots.label="进入神树根窟"
		d.objects.door_roots.art="open_root"
		return "树根分开了 · 神树跟前露出一道石门"
	if id.begins_with("silk_"):
		o.used=true
		var n:=_count(d,"silk_",SILKS)
		if n==3:return "嫁衣已齐 · 赤枫幽林，大师左侧有一座无名墓"
		return "嫁衣残片 %d / 3 · 寻花海、古渡、断墙旁的宝箱"%n
	if id.begins_with("lamp_"):
		o.used=true
		_add(d,"lit_"+id,o.pos,"lit","","beacon")
		var n:=_count(d,"lamp_",FLAMES)
		if n==3:return _procession(app,o)
		return "引魂灯 %d / 3 · 古渡、集市、枫林各有一盏"%n
	match id:
		"nameless":
			if _count(d,"silk_",SILKS)<3:return "残碑缺了姓名 · 三处宝箱旁散落着嫁衣残片"
			if not d.choices.has("court_grave"):
				d.choices.court_grave=true
				o.art="memorial"
				o.label="读绛离墓志"
				app.run.drop(app.run.trophy("scarlet_silk",1),o.pos+Z*.52)
			return "绛离「我本是铸钟人的女儿。钟响那夜，他们叫我新娘。」"
		"ferry","crossing":
			if id=="ferry" and not d.choices.has("court_ferry"):
				d.choices.court_ferry=true
				o.label="乘船前往古渡"
				return "「循灯可渡。」再碰一次渡牌，乘船去古渡。"
			_travel(app,d.objects["ferry" if id=="crossing" else "crossing"].pos)
			return "渡船靠岸"
		"pale_bloom":
			o.used=true
			d.objects.flower_cache={"pos":o.pos,"kind":"chest","group":"flower_cache","used":false}
			return "白花收拢 · 花阵下露出一只宝箱"
		"vow":return LORE
		"trade_silk":
			if not d.choices.has("court_trade"):
				d.choices.court_trade=true
				o.label="渡钱换千年血绸"
				return "绯绡「一枚冥河渡钱，换一束千年血绸。」"
			for item in d.bag:
				if item.id!="ferry_coin" or item.kind!="trophy":continue
				if item.get("count",1)>1:item.count-=1
				else:d.bag.erase(item)
				o.used=true
				app.run.drop(app.run.trophy("millennial_silk",2),o.pos)
				return "绯绡留下了一束千年血绸"
			return "绯绡还在等一枚冥河渡钱"
	return ""
