extends RefCounted
## Seat encounters on the finished terrain, using a separate random stream.
## Existing saves use the same sampler, treating every saved trunk as solid.
const Grid = preload("res://scripts/world/highlands.gd")
const Basin = preload("res://scripts/world/watershed.gd")
const N := Grid.N
const ARENA_HALF := preload("res://scripts/world/boss_arena.gd").FOREST
const LEGACY_COUNT := 180
const FIELD_COUNT := LEGACY_COUNT*2 # Excludes Morgas and temporary summons.
const Settings=preload("res://scripts/world/terrain_settings.gd")
const FIELD_CHESTS := ["oath_0","oath_1","oath_2"]
const CHEST_GAP := 40
const ORIGINAL_COUNT := 48
const FIRST_PATROLS := 72
const PATROL_GAP := 11
const CAMP_GAPS := [10,8,6,5,4]
const GUARDIANS := ["goblin_matron","briar_rider","broodmother","stone_giant"]
const ELITES := GUARDIANS + ["cursed_bear","bell_keeper"]
const ELITE_SITES := {"goblin_matron":"ruin","briar_rider":"cover","broodmother":"grove","stone_giant":"ridge","cursed_bear":"grove","bell_keeper":"ruin"}
const ESCORTS := {
	"cursed_bear":["leaf_mantis","forest_wolf","old_treant"],
	"bell_keeper":["cursed_scarecrow","cursed_raven","cursed_scarecrow"],
	"goblin_matron":["goblin_guard","goblin_archer","goblin_guard"],
	"briar_rider":["forest_wolf","cursed_raven","forest_wolf"],
	"broodmother":["venom_spider","toxic_mushroom","venom_spider"],
	"stone_giant":["old_treant","giant_hornet","old_treant"]
}
const CAMP_ORDER := GUARDIANS + ELITES
const MIST_COUNT := 6 # Per original 340 m forest.
const GROUPS := [
	["goblin_matron", "goblin_guard"],
	["briar_rider"], ["broodmother"], ["stone_giant"], ["cursed_bear"], ["bell_keeper"],
	["jade_serpent","thunder_newt"], ["goblin_berserker","goblin_archer"],
	["leaf_mantis"], ["cursed_scarecrow"],
	["venom_spider", "toxic_mushroom"], ["forest_wolf", "cursed_raven"],
	["goblin_guard", "goblin_archer"], ["giant_hornet", "moss_slime"],
	["forest_wolf", "cursed_raven"], ["venom_spider", "toxic_mushroom"],
	["fen_frog", "goblin_archer"], ["old_treant", "forest_wolf"]
]
const HABITATS := {
	"bank":["jade_serpent","thunder_newt","fen_frog", "toxic_mushroom", "moss_slime"],
	"grove":["leaf_mantis","venom_spider", "giant_hornet", "moss_slime", "toxic_mushroom"],
	"ruin":["goblin_guard", "goblin_archer", "goblin_berserker", "cursed_scarecrow"],
	"ridge":["cursed_scarecrow","forest_wolf", "old_treant", "cursed_raven"]
}
var rng := RandomNumberGenerator.new()
var height := PackedFloat32Array()
var wet := PackedByteArray()
var solid := PackedByteArray()
var avoid := PackedByteArray()
var shelter := PackedByteArray()
var roadside := PackedByteArray()
var previous := PackedInt32Array()
var reserved := PackedByteArray()
var occupied := PackedByteArray()
var sites := {"bank":[], "grove":[], "ruin":[], "ridge":[], "cover":[], "all":[]}
var limit: float
var spawns := []
var group := 0
var mixed_patrols := false
var spacing := 15
var _dense:bool
var taken := {}
var field_target:=FIELD_COUNT

static func population(layout:Dictionary)->int:
	return roundi(LEGACY_COUNT*Settings.area_factor(layout.get("terrain",{})))

func _init(dense:=false):
	_dense=dense
	if dense:spacing=PATROL_GAP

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
	for mask in [solid, wet, avoid, shelter, occupied, reserved, roadside]:
		mask.resize(N*N)
	for t in layout.tiles:
		if not t.has("cell") or t.kind=="hidden": continue
		var first:=Grid.at(t.pos)-4*N-4
		var stepped:bool=t.has("ground")
		var hill:bool=t.has("heights")
		var trail:PackedByteArray=t.get("trail",PackedByteArray())
		for z in 8:
			for x in 8:
				var i:=first+z*N+x
				var j:=(z+1)*10+x+1
				if stepped: height[i]=t.ground[j]
				elif hill: height[i]=Basin.floor_at(t,_pos(i))
				else: height[i]=t.pos.y+Vector2(x-3.5,z-3.5).dot(t.grade)
				if hill: wet[i]=int(t.depth[j]>0.)
				# The generator marks the routes to the shrine and services
				# with 88. Higher values belong to the optional summit hike.
				if not trail.is_empty() and trail[j]==88: _disk(roadside,i,5)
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
	# The corners of the square now reach beyond the circular spawn exclusion.
	var pad:=preload("res://scripts/world/boss_arena.gd").FOREST_PAD+1
	var shrine:=Grid.at(layout.boss)
	for z in range(-pad,pad):
		for x in range(-pad,pad):avoid[shrine+x+z*N]=1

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
	# The normal nine samples per parcel can miss entire terraces on
	# compact ridges. On a second pass check every metre of the same map.
	var offsets:=range(-4,4) if _dense else [-3,0,2]
	for t in layout.tiles:
		if t.kind!="field": continue
		for z in offsets:
			for x in offsets:
				var i:int=Grid.at(t.pos)+x+z*N
				if _pos(i).length_squared()<22.*22. or not _clear(i): continue
				sites.all.append(i)
				sites[_habitat(i,t.biome)].append(i)
				if shelter[i]: sites.cover.append(i)

func _add(kind:String, i:int):
	var number:=spawns.size()
	var id:="forest_%02d"%number
	while taken.has(id):
		number+=1
		id="forest_%02d"%number
	taken[id]=true
	spawns.append({"id":id,"kind":kind,"pos":_pos(i),"group":group})
	_disk(occupied,i,19 if kind in ELITES else spacing)
	_reserve_approach(i)

func _reserve_approach(i:int):
	# Leave a capsule-width approach and space to fight or interact.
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

func _lane(i:int, delta:int, steps:int) -> bool:
	var last:=i+steps*delta
	if not _clear(last) or absf(height[i]-height[last])>1.: return false
	for s in range(1,steps):
		var j:=i+s*delta
		if not _clear(j) or absf(height[j]-height[i])>1.: return false
		if absf(height[j]-height[j-delta])>limit: return false
	return true

func _pair(i:int, delta:int, steps:int) -> bool:
	if not _lane(i,delta,steps): return false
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
	if first in ELITE_SITES: return _camp(kinds,ELITE_SITES[first])
	for key in HABITATS:
		if first in HABITATS[key]: return _camp(kinds,key)
	return false

func finish_groves(layout:Dictionary):
	# Exclude only optional trees from the occupied cells. Neither the terrain
	# nor encounter positions depend on the configured vegetation density.
	for t in layout.tiles:
		if not t.has("forest"): continue
		for j in range(t.forest.size()-1,-1,-1):
			if reserved[Grid.at(t.pos+t.forest[j])]: t.forest.remove_at(j)

# Endpoints share a dry, walkable approach to the centre. Each spoke is
# short enough for the reserved discs to keep optional trees off the lane.
func _formation(preferred:Array, steps:int, spokes:int) -> Array[int]:
	for pool in [preferred,sites.all]:
		if pool.is_empty(): continue
		var start:=rng.randi_range(0,pool.size()-1)
		for offset in pool.size():
			var i:int=pool[(start+offset)%pool.size()]
			if not _clear(i): continue
			var cells:Array[int]=[i]
			var first:=rng.randi_range(0,3)
			for n in 4:
				var delta:int=Grid.DIR[(first+n)%4]
				if _lane(i,delta,steps): cells.append(i+delta*steps)
			if cells.size()>spokes: return cells
	return []

func _nightmare(layout:Dictionary, objects:Dictionary) -> bool:
	layout.guardians={}
	layout.camps=[]
	layout.mists=[]
	# Keep the entrance, services, shrine approach and jump landings clear.
	# Revealed 8 m parcels reach 28 m on each axis, including the corners.
	_disk(occupied,Grid.at(layout.spawn),40)
	for p:Vector3 in layout.objectives: _disk(occupied,Grid.at(p),13)
	for o in objects.values():
		if o.kind in ["chest","altar","shop","forge","wall"]:
			_disk(occupied,Grid.at(o.pos),15)
	# Every full cycle repeats the original species mix. Only the first
	# four camps own the shrine blessings, regardless of map area.
	var factor:=Settings.area_factor(layout.terrain)
	for index in roundi(CAMP_ORDER.size()*factor):
		var kind:String=CAMP_ORDER[index%CAMP_ORDER.size()]
		var cells:=_formation(sites[ELITE_SITES[kind]],3,3)
		if cells.is_empty(): return false
		var chest_cell:int=cells.pop_back()
		_disk(reserved,chest_cell,2)
		var ids:Array[String]=[]
		group+=1
		for j in cells.size():
			_add(kind if j==0 else ESCORTS[kind][j-1],cells[j])
			ids.append(spawns.back().id)
		if index<GUARDIANS.size(): layout.guardians[kind]=ids[0]
		var chest:="camp_%02d"%layout.camps.size()
		objects[chest]={"kind":"chest","pos":_pos(chest_cell),"used":false,"group":chest,"guards":ids.duplicate()}
		layout.camps.append({"pos":_pos(cells[0]),"ids":ids,"chest":chest})
	var trails:Array=sites.all.filter(func(i): return roadside[i]!=0)
	for n in roundi(MIST_COUNT*factor):
		# Four clear spokes leave space to evade the two opposing attackers.
		var cells:=_formation(trails,2,4)
		if cells.is_empty(): return false
		layout.mists.append(_pos(cells[0]))
		_disk(reserved,cells[0],4)
		group+=1
		for j in [1,3]:
			_add("venom_spider" if j==1 else "forest_wolf",cells[j])
			spawns.back().ambush=true
			spawns.back().mist=n
	return true

func _encounters(layout:Dictionary, objects:Dictionary, nightmare:bool) -> bool:
	if not _tutorial("moss_slime",Vector3(-8.5,0,.5)): return false
	if not _tutorial("goblin_guard",Vector3(8.5,0,-.5)): return false
	_candidates(layout)
	if not _bridge(layout) and not _camp(["fen_frog","goblin_archer"],"bank"): return false
	if nightmare and not _nightmare(layout,objects): return false
	for kinds in GROUPS:
		if nightmare and kinds[0] in ELITES: continue
		if not _choose(kinds): return false
	if not nightmare:
		var extra:=roundi((Settings.area_factor(layout.get("terrain",{}))-1.)*ELITES.size())
		for i in extra:
			if not _choose([ELITES[i]]):return false
	# Keep the original v7 seats and IDs stable for a given terrain seed.
	while spawns.size()<ORIGINAL_COUNT:
		var key:String=HABITATS.keys()[rng.randi_range(0,HABITATS.size()-1)]
		var kinds:Array=HABITATS[key]
		if not _camp([kinds[rng.randi_range(0,kinds.size()-1)]],key): return false
	return true

func _reserve_camps(layout:Dictionary, arrival:Vector3, enemies:Dictionary, gap:int):
	# Never re-use an old camp, even if its occupant is dead or chasing.
	spacing=gap
	occupied.fill(0)
	_disk(occupied,Grid.at(layout.spawn),12)
	if maxf(absf(arrival.x),absf(arrival.z))<Grid.MID:
		_disk(occupied,Grid.at(arrival),12)
	for s in spawns:
		_disk(occupied,Grid.at(s.pos),15 if s.kind in ELITES else spacing)
	for id in enemies:
		taken[id]=true
		var e:Dictionary=enemies[id]
		if e.has("pos"): _disk(occupied,Grid.at(e.pos),spacing)

func _patrols(layout:Dictionary, arrival:Vector3, enemies:Dictionary) -> bool:
	if not mixed_patrols and spawns.size()>=FIRST_PATROLS: return _outposts(layout,arrival,enemies)
	rng.seed=int(layout.tiles[0].seed)^0x2f91bd
	_reserve_camps(layout,arrival,enemies,PATROL_GAP)
	# The two existing fork encounters remain isolated. Add life to the
	# far side of the starting clearing, then spread out across biomes.
	if spawns.size()<field_target: _tutorial("venom_spider",Vector3(.5,0,-12.5))
	if spawns.size()<field_target: _tutorial("giant_hornet",Vector3(13.5,0,-12.5))
	var biomes:=HABITATS.keys()
	while spawns.size()<mini(field_target,FIRST_PATROLS):
		var key:String=biomes[spawns.size()%biomes.size()]
		var kinds:Array=HABITATS[key]
		if not _camp([kinds[rng.randi_range(0,kinds.size()-1)]],key): break
	return _outposts(layout,arrival,enemies)

func _outposts(layout:Dictionary, arrival:Vector3, enemies:Dictionary) -> bool:
	# Keep the original patrols intact. Prefer small encounters along
	# walkable routes, then fill the remaining gaps in the wider forest.
	rng.seed=int(layout.tiles[0].seed)^0x72eb1c
	# Only tighten the gaps on cramped maps. Keep the player, facilities
	# and elites clear on every pass, even on the old 240 m landscape.
	for gap:int in CAMP_GAPS:
		if spawns.size()>=field_target: break
		_reserve_camps(layout,arrival,enemies,gap)
		if gap==CAMP_GAPS[0]:
			_tutorial("moss_slime",Vector3(-13.5,0,-11.5))
			if spawns.size()<field_target: _tutorial("goblin_guard",Vector3(13.5,0,-11.5))
			if mixed_patrols:
				var outskirts:Array=sites.all.filter(func(i):
					var dist:=_pos(i).distance_to(layout.boss)
					return dist>=25. and dist<=34. and _pos(i).length()>40.)
				var patrol:=_formation(outskirts,3,2) if not outskirts.is_empty() else []
				if patrol and patrol[0] in outskirts:
					group+=1
					var pack:=["cursed_raven","forest_wolf","forest_wolf","old_treant"]
					for j in mini(pack.size(),patrol.size()): _add(pack[j],patrol[j])
		_scatter()
	return spawns.size()==field_target

func _scatter():
	var routes:=[]
	var forest:=[]
	var habitats:={}
	for key in HABITATS:
		for i:int in sites[key]:
			if occupied[i]: continue
			habitats[i]=key
			if roadside[i]: routes.append(i)
			else: forest.append(i)
	for pool in [routes,forest]:
		while not pool.is_empty() and spawns.size()<field_target:
			# Deterministic sampling without replacement or a global shuffle.
			var slot:=rng.randi_range(0,pool.size()-1)
			var i:int=pool[slot]
			pool[slot]=pool.back()
			pool.pop_back()
			if occupied[i]: continue
			var kinds:Array=HABITATS[habitats[i]]
			var pick:=rng.randi_range(0,kinds.size()-1)
			if mixed_patrols:
				# Spokes share a clear retreat to the centre even on steep hillsides.
				var deep:=_pos(i).length()>64.
				var cap:=mini(field_target-spawns.size(),rng.randi_range(3,5) if deep else rng.randi_range(2,3))
				var cells:=[i]
				var start:=rng.randi_range(0,3)
				for n in 4:
					if cells.size()>=cap: break
					var dir:int=Grid.DIR[(start+n)%4]
					if _pair(i,dir,3): cells.append(i+dir*3)
				if cells.size()==1 and cap>1 and spacing==CAMP_GAPS[0]: continue
				group+=1
				for j in cells.size(): _add(kinds[(pick+j)%kinds.size()],cells[j])
				continue
			var partner:=-1
			if spawns.size()+1<field_target and rng.randf()<.65:
				var first:=rng.randi_range(0,3)
				for n in 4:
					var delta:int=Grid.DIR[(first+n)%4]
					if _pair(i,delta,4):
						partner=i+4*delta
						break
			group+=1
			_add(kinds[pick],i)
			if partner>=0: _add(kinds[(pick+1)%kinds.size()],partner)

func _field_chests(layout:Dictionary, objects:Dictionary) -> bool:
	# Encounters are final. Reuse the occupancy mask with chest clearances.
	occupied.fill(0)
	_disk(occupied,Grid.at(layout.spawn),40)
	for s in spawns: _disk(occupied,Grid.at(s.pos),4)
	for p in layout.get("mists",[]): _disk(occupied,Grid.at(p),10)
	for id in objects:
		var o:Dictionary=objects[id]
		if id in FIELD_CHESTS: _disk(occupied,Grid.at(o.pos),CHEST_GAP)
		elif o.kind in ["chest","altar","wall"]: _disk(occupied,Grid.at(o.pos),10)
	# Centre the rotated chest on a flat 2 m square. Search every metre
	# within each parcel so even a crowded mountain map can fit three.
	var pool:Array[int]=[]
	for t in layout.tiles:
		if t.kind!="field": continue
		var center:=Grid.at(t.pos)
		for z in range(-3,4):
			for x in range(-3,4):
				var i:int=center+x+z*N
				if occupied[i] or height[i]!=height[i-1] or height[i]!=height[i-N] or height[i]!=height[i-N-1]: continue
				if _clear(i): pool.append(i)
	# Site the first two chests within alert distance of a patrol. They
	# still use the ordinary timed opening and can be stolen without a kill.
	var watched:Array[int]=[]
	if mixed_patrols:
		var watch:=PackedByteArray()
		watch.resize(N*N)
		for mob in spawns:
			if mob.kind in ELITES or mob.get("ambush",false): continue
			_disk(watch,Grid.at(mob.pos),8)
		for cell in pool:
			if watch[cell]: watched.append(cell)
	var roll:=RandomNumberGenerator.new()
	roll.seed=int(layout.tiles[0].seed)^0x436865
	for id in FIELD_CHESTS:
		if objects.has(id): continue
		while not pool.is_empty():
			var candidates:=watched if id!=FIELD_CHESTS.back() and not watched.is_empty() else pool
			var slot:=roll.randi_range(0,candidates.size()-1)
			var i:int=candidates[slot]
			candidates[slot]=candidates.back()
			candidates.pop_back()
			if occupied[i]: continue
			objects[id]={"kind":"chest","pos":_pos(i)-Vector3(.5,0,.5),"used":false,"group":id}
			_disk(occupied,i,CHEST_GAP)
			_reserve_approach(i)
			break
		if not objects.has(id): return false
	return true

func reinforce(layout:Dictionary, objects:Dictionary, arrival:Vector3, enemies:Dictionary) -> void:
	field_target=population(layout)
	var boss:Dictionary={}
	for s in layout.spawns:
		taken[s.id]=true
		group=maxi(group,s.get("group",0))
		if s.kind=="morgas": boss=s
		else: spawns.append(s)
	if spawns.size()>=field_target: return
	_survey(layout,objects,false)
	_flood(Grid.at(layout.spawn))
	_candidates(layout)
	if not _patrols(layout,arrival,enemies):
		push_warning("Preserved saved terrain, found room for %d field enemies"%spawns.size())
	if boss: spawns.append(boss)
	layout.spawns=spawns

func populate(layout:Dictionary, objects:Dictionary, fresh:=true, arrival:=Vector3.INF, nightmare:=true) -> bool:
	field_target=population(layout)
	mixed_patrols=fresh and nightmare
	rng.seed=int(layout.tiles[0].seed)^0x13fada
	_survey(layout,objects,fresh)
	_flood(Grid.at(layout.spawn))
	if maxf(absf(arrival.x),absf(arrival.z))<Grid.MID: _disk(avoid,Grid.at(arrival),8)
	if not _encounters(layout,objects,fresh and nightmare):
		if fresh: return false
		# Never reroll a saved landscape or strand the player without a boss.
		push_warning("Old field has room for only %d forest enemies before the shrine"%spawns.size())
	elif not _patrols(layout,arrival,{}):
		if fresh and (not layout.get("fallback",false) or not _dense): return false
		push_warning("Preserved terrain, found room for %d field enemies"%spawns.size())
	var center:Vector3=layout.boss
	if Vector2(arrival.x-center.x,arrival.z-center.z).length()<2.5:
		center+=Vector3.RIGHT*(-4. if arrival.x>center.x else 4.)
	spawns.append({"id":"morgas","kind":"morgas","pos":center,"group":group+1})
	if fresh:
		if not _field_chests(layout,objects): return false
	layout.spawns=spawns
	return true
