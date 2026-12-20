extends RefCounted
## Seat encounters on the finished terrain, using a separate random stream.
## Existing saves use the same sampler, treating every saved trunk as solid.
const Grid = preload("res://scripts/world/highlands.gd")
const Basin = preload("res://scripts/world/watershed.gd")
const N := Grid.N
const ARENA_HALF := 8.8
const ELITES := ["goblin_matron","briar_rider","broodmother","stone_giant"]
const GROUPS := [
	["goblin_matron", "goblin_guard"],
	["briar_rider"], ["broodmother"], ["stone_giant"],
	["venom_spider", "toxic_mushroom"], ["forest_wolf", "cursed_raven"],
	["goblin_guard", "goblin_archer"], ["giant_hornet", "moss_slime"],
	["forest_wolf", "cursed_raven"], ["venom_spider", "toxic_mushroom"],
	["fen_frog", "goblin_archer"], ["old_treant", "forest_wolf"]
]
const HABITATS := {
	"bank":["fen_frog", "toxic_mushroom", "moss_slime"],
	"grove":["venom_spider", "giant_hornet", "moss_slime", "toxic_mushroom"],
	"ruin":["goblin_guard", "goblin_archer"],
	"ridge":["forest_wolf", "old_treant", "cursed_raven"]
}
var rng := RandomNumberGenerator.new()
var height := PackedFloat32Array()
var wet := PackedByteArray()
var solid := PackedByteArray()
var avoid := PackedByteArray()
var shelter := PackedByteArray()
var previous := PackedInt32Array()
var reserved := PackedByteArray()
var occupied := PackedByteArray()
var sites := {"bank":[], "grove":[], "ruin":[], "ridge":[], "cover":[], "all":[]}
var limit: float
var spawns := []
var group := 0

func _pos(i:int) -> Vector3:
	return Vector3(Grid.x_of(i)+.5,height[i],Grid.z_of(i)+.5)

func _disk(mask:PackedByteArray, i:int, radius:int):
	var column:=i%N
	@warning_ignore("integer_division")
	var row:=i/N
	for z in range(maxi(-radius,-row),mini(radius+1,N-row)):
		var reach:=floori(sqrt(radius*radius-z*z))
		for x in range(maxi(-reach,-column),mini(reach+1,N-column)):
			mask[i+z*N+x]=1

func _block(p:Vector3, rx:float, rz:float):
	for z in range(floori(p.z-rz), ceili(p.z+rz)):
		for x in range(floori(p.x-rx), ceili(p.x+rx)):
			if absf(x+.5-p.x)<rx and absf(z+.5-p.z)<rz:
				solid[Grid.idx(x,z)]=1

func _survey(layout:Dictionary, objects:Dictionary, fresh:bool):
	limit=layout.get("terrain",{}).get("auto_step_height",Basin.MAX_RISE)+.001
	height.resize(N*N)
	height.fill(Grid.EMPTY)
	for mask in [solid, wet, avoid, shelter, occupied, reserved]:
		mask.resize(N*N)
	for t in layout.tiles:
		if not t.has("cell") or t.kind=="hidden": continue
		var first:=Grid.at(t.pos)-4*N-4
		var stepped:bool=t.has("ground")
		var hill:bool=t.has("heights")
		for z in 8:
			for x in 8:
				var i:=first+z*N+x
				var j:=(z+1)*10+x+1
				if stepped: height[i]=t.ground[j]
				elif hill: height[i]=Basin.floor_at(t,_pos(i))
				else: height[i]=t.pos.y+Vector2(x-3.5,z-3.5).dot(t.grade)
				if hill: wet[i]=int(t.depth[j]>0.)
				if t.kind!="field" or not hill: avoid[i]=1
		if t.has("block"):
			_block(t.pos+t.block,.99,.99)
			_disk(shelter,Grid.at(t.pos+t.block),6)
		for p in t.get("remnants",[]): _block(t.pos+p,1.,1.)
		if not fresh:
			for p in t.get("forest",[]): solid[Grid.at(t.pos+p)]=1
	for o in objects.values():
		match o.kind:
			"shop","forge": _disk(avoid,Grid.at(o.pos),12)
			"pot","crate","barrel": _block(o.pos,.94,.94)
			"wall": _block(o.pos,1.1 if o.normal.x else 4.6,1.1 if o.normal.z else 4.6)
			"spike","altar","chest": _disk(avoid,Grid.at(o.pos),2)
	# Optional encounters may never require crossing the locked arena.
	_block(layout.boss,ARENA_HALF,ARENA_HALF)
	# The player can cross the deck, but no one spawns on it.
	for z in range(4,14):
		for x in 3: avoid[Grid.idx(x,z)]=1
	_disk(avoid,Grid.at(layout.boss),21)

func _flood(start:int):
	previous.resize(N*N)
	previous.fill(-1)
	previous[start]=start
	var queue:=PackedInt32Array([start])
	var cursor:=0
	while cursor<queue.size():
		var i:=queue[cursor]
		cursor+=1
		for delta:int in Grid.DIR:
			var j:=i+delta
			if previous[j]<0 and not solid[j] and absf(height[i]-height[j])<=limit:
				previous[j]=i
				queue.append(j)

func _clear(i:int) -> bool:
	if previous[i]<0 or occupied[i] or avoid[i] or wet[i]: return false
	for delta:int in Grid.AROUND:
		var j:=i+delta
		if previous[j]<0 or wet[j] or solid[j] or avoid[j]: return false
		if absf(height[i]-height[j])>limit*(1 if delta in Grid.DIR else 2): return false
	return true

func _habitat(i:int, biome:String) -> String:
	for d:int in Grid.AROUND:
		if wet[i+d*3] or wet[i+d*5]: return "bank"
	if biome=="ruin": return "ruin"
	if height[i]>1.45 or biome=="ash": return "ridge"
	return "grove"

func _candidates(layout:Dictionary):
	for t in layout.tiles:
		if t.kind!="field": continue
		for z in [-3,0,2]:
			for x in [-3,0,2]:
				var i:int=Grid.at(t.pos)+x+z*N
				if _pos(i).length_squared()<22.*22. or not _clear(i): continue
				sites.all.append(i)
				sites[_habitat(i,t.biome)].append(i)
				if shelter[i]: sites.cover.append(i)

func _add(kind:String, i:int):
	var id:="forest_%02d"%spawns.size()
	spawns.append({"id":id,"kind":kind,"pos":_pos(i),"group":group})
	_disk(occupied,i,19 if kind in ELITES else 15)
	# Leave a capsule-width approach and a clear square for the first attack.
	_disk(reserved,i,2)
	while previous[i]!=i:
		reserved[i]=1
		i=previous[i]

func _tutorial(kind:String, target:Vector3):
	var best:=INF
	var chosen:=-1
	# A returning hero can already occupy one of the forks. In this case
	# search further along that fork before considering the opposite side.
	for z in range(-22,5):
		for x in range(-22,22):
			var i:=Grid.idx(x,z)
			var p:=_pos(i)
			var radius:=Vector2(p.x,p.z).length()
			if radius<8. or radius>22. or not _clear(i): continue
			var score:=p.distance_squared_to(target)
			if p.x*target.x<0.: score+=100.
			if score<best:
				best=score
				chosen=i
	if chosen<0: return false
	group+=1
	_add(kind,chosen)
	return true

func _pair(i:int, delta:int, steps:int) -> bool:
	var last:=i+steps*delta
	if not _clear(last) or absf(height[i]-height[last])>1.: return false
	for s in range(1,steps):
		var j:=i+s*delta
		if not _clear(j) or absf(height[j]-height[i])>1.: return false
		if absf(height[j]-height[j-delta])>limit: return false
	for s in range(1,steps): _disk(reserved,i+s*delta,1)
	return true

func _bridge(layout:Dictionary) -> bool:
	# Try the far end of the ford, then the two gorge crossings when a
	# pond leaves too little room. Keep a gap on both sides of the landing.
	var banks:=[[Grid.idx(1,14),N,1]]
	for t in layout.tiles:
		if t.kind!="bridge": continue
		var axis:int=t.axis.x+t.axis.y*N
		var side:int=t.axis.y+t.axis.x*N
		for direction in [-axis,axis]:
			banks.append([Grid.at(t.pos)+4*direction,direction,side])
	for bank in banks:
		for ahead in range(3,8):
			var mid:int=bank[0]+ahead*bank[1]
			for width in [3,4]:
				var i:int=mid-width*bank[2]
				if _clear(i) and _pair(i,bank[2],2*width):
					group+=1
					_add("fen_frog",i)
					_add("goblin_archer",mid+width*bank[2])
					return true
	return false

func _camp(kinds:Array, habitat:String) -> bool:
	for key in [habitat,"all"]:
		var pool:Array=sites[key]
		var start:=rng.randi_range(0,maxi(0,pool.size()-1))
		for offset in pool.size():
			var i:int=pool[(offset+start)%pool.size()]
			if occupied[i]: continue
			if kinds.size()==1:
				group+=1
				_add(kinds[0],i)
				return true
			var first:=rng.randi_range(0,3)
			for n in 4:
				var d:int=Grid.DIR[(first+n)%4]
				if _pair(i,d,4):
					group+=1
					_add(kinds[0],i)
					_add(kinds[1],i+4*d)
					return true
	return false

func _choose(kinds:Array) -> bool:
	var first:String=kinds[0]
	match first:
		"goblin_matron": return _camp(kinds,"ruin")
		"briar_rider": return _camp(kinds,"cover")
		"broodmother": return _camp(kinds,"grove")
		"stone_giant": return _camp(kinds,"ridge")
	for key in HABITATS:
		if first in HABITATS[key]: return _camp(kinds,key)
	return false

func _groves(layout:Dictionary):
	# Exclude only optional trees from the occupied cells. Neither the terrain
	# nor encounter positions depend on the configured vegetation density.
	for t in layout.tiles:
		if not t.has("forest"): continue
		for j in range(t.forest.size()-1,-1,-1):
			if reserved[Grid.at(t.pos+t.forest[j])]: t.forest.remove_at(j)

func _encounters(layout:Dictionary) -> bool:
	if not _tutorial("moss_slime",Vector3(-8.5,0,.5)): return false
	if not _tutorial("goblin_guard",Vector3(8.5,0,-.5)): return false
	_candidates(layout)
	if not _bridge(layout) and not _camp(["fen_frog","goblin_archer"],"bank"): return false
	for kinds in GROUPS:
		if not _choose(kinds): return false
	while spawns.size()<48:
		var key:String=HABITATS.keys()[rng.randi_range(0,HABITATS.size()-1)]
		var kinds:Array=HABITATS[key]
		if not _camp([kinds[rng.randi_range(0,kinds.size()-1)]],key): return false
	return true

func populate(layout:Dictionary, objects:Dictionary, fresh:=true, arrival:=Vector3.INF) -> bool:
	rng.seed=int(layout.tiles[0].seed)^0x13fada
	_survey(layout,objects,fresh)
	_flood(Grid.at(layout.spawn))
	if maxf(absf(arrival.x),absf(arrival.z))<Grid.MID: _disk(avoid,Grid.at(arrival),8)
	if not _encounters(layout):
		if fresh: return false
		# Never reroll a saved landscape or strand the player without a boss.
		push_warning("Old field has room for only %d forest enemies before the shrine"%spawns.size())
	var center:Vector3=layout.boss
	if Vector2(arrival.x-center.x,arrival.z-center.z).length()<2.5:
		center+=Vector3.RIGHT*(-4. if arrival.x>center.x else 4.)
	spawns.append({"id":"morgas","kind":"morgas","pos":center,"group":group+1})
	if fresh: _groves(layout)
	layout.spawns=spawns
	return true
