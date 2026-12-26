extends "res://scripts/world/azure/footholds.gd"
## One roster per seed. Encounters use independent random streams and stable
## IDs; loading, walking back to a parcel and killing an actor never reroll it.
const IDS := [1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,19,20,21,22,23]
const ELITES := [16,17,19,20,21,22]
const AROUND := [-W-1,-W,-W+1,-1,1,W-1,W,W+1]
const VERSION := 1
# Original exploration saves retain one set of encounters on their old terrain.
var encounter_sets := 1
var seats := []
var tally := {}
var group := 0
var ore_patches := PackedInt32Array()

static func populate(layout:Dictionary,seed_value:int,nightmare:=false,objects:Dictionary={},arrival:=Vector3.INF,safe:=Vector3.INF)->bool:
	if layout.get("biome")!="azure":return false
	if layout.get("abyss_version",0)>=VERSION:return true
	var planner=new()
	return planner._populate(layout,seed_value,nightmare,objects,arrival,safe)

func _add(number:int,i:int,habitat:String,gap:int):
	var id:="abyss_boss" if number==23 else "abyss_%03d"%seats.size()
	seats.append({"id":id,"kind":"abyss_%02d"%number,"pos":pos(i),"group":group,"habitat":habitat})
	tally[number]=tally.get(number,0)+1
	disk(bare,i,2 if number in ELITES else 1)
	disk(reserved,i,gap)

func _clear(i:int)->bool:
	if not route[i] or avoid[i] or reserved[i]:return false
	for off:int in AROUND:
		var j:=i+off
		if not route[j] or absf(h[i]-h[j])>.53:return false
	return true

func _rail(rail:Array):
	var i:int=rail[0]
	var along:int=rail[1]
	var across:=1 if along==W else W
	var dir:Vector3=(pos(i+along)-pos(i))*(1. if rng.randi()&1 else -1.)
	group+=1
	_add(10,i,"tracks",13)
	seats.back().pos=pos(i)-dir*TRACK
	seats.back().rail_end=pos(i)+dir*TRACK
	_add(7,i+across*3,"tracks",9)

# A broad bank facing a pool, with a clear lateral run and a dry way out.
func _crab(outer:bool)->bool:
	var nearby:=PackedInt32Array() if outer else local_points("sink",19,anchors)
	for i in nearby+anchors:
		if not pool[i] or not bank[i] or reserved[i] or pos(i).length_squared()<30.*30.:continue
		for axis:int in DIR:
			if water[i+axis*2]<=0. and water[i+axis*3]<=0.:continue
			var side:=W if absi(axis)==1 else 1
			if not _fits(i-axis,4 if side==1 else 2,4 if side==W else 2):continue
			_grade(i-axis,4 if side==1 else 2,4 if side==W else 2)
			group+=1
			_add(22,i,"pool",14)
			seats.back().shore=Vector3.BACK if side==W else Vector3.RIGHT
			return true
	return false

func _fish(gap:int,at_entry:=false)->bool:
	var places:=local_points("entry",20,wet) if at_entry else PackedInt32Array()
	for i in places+wet:
		if reserved[i] or avoid[i] or water[i]<=0.:continue
		for d:int in DIR:
			# Fish must surface at a wadeable lip immediately beside dry land.
			var shore:=i+d
			if not route[shore] or avoid[shore] or absf(h[i]-h[shore])>.36:continue
			var otter:=i+3*d
			if not _clear(otter):continue
			group+=1
			_add(11,i,"shoal",gap)
			_add(12,otter,"bank",gap)
			return true
	return false

func _hall(number:int,habitat:String,width:int,local_only:=false)->bool:
	var candidates:=[]
	var points:=local_points("lode",18,anchors) if local_only else anchors
	for i in points:
		if reserved[i] or pos(i).length_squared()<36.*36. or not _fits(i,width,width):continue
		var value:=0.
		if number==17 and local_only and regions.has("lode"):value-=pos(i).distance_to(pos(district("lode")))*1.1
		if number in [17,19,21]:
			for d:int in AROUND:
				if ore[i+d*2]:value+=1.
		if number==20:value-=.1*pos(i).distance_to(rail_centers[tally.get(20,0)])
		if number==16 and (cliff[i+width] or cliff[i-width] or cliff[i+W*width] or cliff[i-W*width]):value+=4.
		value-=absf(h[i]-h[i+width])+absf(h[i]-h[i-width])+absf(h[i]-h[i+width*W])+absf(h[i]-h[i-width*W])
		candidates.append([i,value])
		if candidates.size()>=20:break
	candidates.sort_custom(func(a,b):return a[1]>b[1])
	var pick:=-1
	for option in candidates:
		if _grade(option[0],width,width,false,true):
			pick=option[0]
			break
	if pick<0:return false
	group+=1
	_add(number,pick,habitat,14)
	if number==20:_works("foundry",pick)
	if number in [17,19,21]:
		# Crystal alcoves rim the hall. Keep the playable centre entirely open.
		for d:int in DIR:
			ore_patches.append(pick+d*width)
	return true

func _mine(pack:Array,gap:int)->bool:
	for i in anchors:
		if reserved[i] or pos(i).length_squared()<23.*23. or not _fits(i,4,4):continue
		var axis:int=DIR[rng.randi_range(0,3)]
		var side:=W if absi(axis)==1 else 1
		group+=1
		_works("mine",i-axis*3,axis)
		disk(bare,i-axis*3,1)
		_add(pack[0],i,"mine",gap)
		for k in range(1,pack.size()):
			var j:=i+side*3*(1 if k==1 else -1)
			_add(pack[k],j,"mine",gap)
			for n in 3:bare[i+side*n*(1 if k==1 else -1)]=1
		if 13 in pack:ore_patches.append(i+axis*3)
		return true
	return false

func _habitat(i:int,hint:String)->bool:
	match hint:
		"wall":return cliff[i]>0
		"vein":return ore[i]>0
		"waterfall":return falls[i]>0
		"bank":return bank[i]>0
		"cache":
			for d:int in DIR:
				if h[i+d]!=h[i]:return false
			return cliff[i] or ore[i]
		"grotto":return not bank[i]
	return false

func _patrol(i:int,pack:Array,hint:String,gap:int)->bool:
	if not _habitat(i,hint) or not _clear(i):return false
	var partner:=-1
	if pack.size()>1:
		var first:=rng.randi_range(0,3)
		for k in 4:
			var d:int=DIR[(k+first)%4]
			var j:=i+d*3
			if not _clear(j) or not _clear(i+d) or not _clear(i+d*2):continue
			if pack[1] in [2,6] and not cliff[j]:continue
			if pack[1] in [3,5,13] and not ore[j]:continue
			partner=j
			break
		if partner<0:return false
	group+=1
	_add(pack[0],i,hint,gap)
	if partner>=0:_add(pack[1],partner,hint,gap)
	return true

func _choose(pack:Array,hint:String,gap:int)->bool:
	for i in anchors:
		if not reserved[i] and _patrol(i,pack,hint,gap):return true
	return false

func _scatter(target:int,nightmare:bool):
	# Reduce the inter-pack interval only on dense maps. This never relaxes
	# entrance, service, arena, elite or habitat exclusions.
	for gap:int in [11,9,7,6]:
		for i in anchors:
			if seats.size()>=target:return
			if reserved[i] or not _clear(i):continue
			var pair:=seats.size()+1<target and rng.randf()<(.82 if nightmare else .58)
			if cliff[i] and (not ore[i] or rng.randf()<.36) and tally.get(2,0)+tally.get(6,0)<20*encounter_sets:
				_patrol(i,[[2,6],[6,2],[6,14]][rng.randi()%3] if pair else [2 if rng.randi()&1 else 6],"wall",gap)
			elif ore[i]:
				_patrol(i,[[3,14],[5,13],[13,5],[5,3]][rng.randi()%4] if pair else [[3],[5],[13]][rng.randi()%3],"vein",gap)
			elif bank[i]:
				_patrol(i,[12],"bank",gap)
			elif not pair and tally.get(14,0)<10*encounter_sets:
				_patrol(i,[14],"grotto",gap)

func _population_target(nightmare:bool)->int:
	# Original terrain excluded a much larger share of the map around
	# services and the arena. Keep its original placement budget.
	if encounter_sets==1:
		return clampi(roundi(anchors.size()/(119. if nightmare else 147.)),80 if nightmare else 70,100 if nightmare else 86)
	# Preserve the measured density per reachable dry square metre. Count
	# elites in the budget and add the single boss only after filling it.
	var area_per_enemy:=166.5 if nightmare else 205.
	var target:=roundi(route.count(1)/area_per_enemy)
	return clampi(target,160,200) if nightmare else clampi(target,140,172)

func _roster(nightmare:bool)->bool:
	var rails:=_shape(encounter_sets)
	if rails.is_empty():return false
	for rail in rails:_rail(rail)
	for k in encounter_sets:
		if not _crab(k>0):return false
	# The initial shoal and grove are unique. The remaining packs are spread
	# over the whole dry network after the graded elite sites are reserved.
	if not _fish(10,true):return false
	for i in local_points("grove",16,anchors):
		if _patrol(i,[14],"grotto",8):break
	for k in encounter_sets:
		for item in [[17,"geode",4],[21,"gallery",5],[19,"vault",4],[16,"shelf",4],[20,"foundry",4]]:
			if k==0 and item[0]==17 and (_hall(17,"geode",4,true) or _hall(17,"geode",3,true)):continue
			if not _hall(item[0],item[1],item[2]) and not _hall(item[0],item[1],3):return false
	for k in encounter_sets:
		_choose([12],"waterfall",10)
		for pack in [[1,1,1],[4,13],[7,8],[15,7]]:
			if not _mine(pack,10):return false
		if not _choose([3,14],"vein",10):return false
		if not _choose([5],"vein",10):return false
		if not _choose([2,6],"wall",10):
			if not _choose([2],"wall",9) or not _choose([6],"wall",9):return false
		if not _choose([9],"cache",11):return false
		for j in (4 if k==0 else 5):_fish(10)
		for pack in [[8,4],[1,1],[15,7]]:_mine(pack,10)
		_choose([9],"cache",10)
	_scatter(_population_target(nightmare),nightmare)
	group+=1
	_add(23,heart,"heart",1)
	return tally.size()==IDS.size()

# Trimmed vegetation can remove the last ore fleck beside a patrol. Replace
# just that missing clue with a low, non-colliding shard on its own dry cell.
func _replace_ore():
	ore.fill(0)
	for i in ore_patches:
		bare[i]=1
		disk(ore,i,5)
	for t in tiles.values():
		for a in t.decor:
			if a.kind=="crystal" and not bare[cell(a.pos)]:disk(ore,cell(a.pos),5)
	for s in seats:
		if s.kind not in ["abyss_03","abyss_05","abyss_13"]:continue
		var i:=cell(s.pos)
		if ore[i]:continue
		for d:int in AROUND:
			var j:=i+2*d
			if bare[j] or not route[j] or avoid[j] or fixed[j]:continue
			ore_patches.append(j)
			bare[j]=1
			disk(ore,j,5)
			break

# A legacy save may be standing on the old inert crystal landmark. Move only
# those occupants outside the new seal and only when upgrading that save.
func _outside(p:Vector3,loot:=false)->Vector3:
	var best:=INF
	var nearest:=pos(start)
	var inner:=ceili(ARENA+1.)
	var outer:=inner+3
	for z in range(-outer,outer+1):
		for x in range(-outer,outer+1):
			var r:=x*x+z*z
			if r<inner*inner or r>outer*outer:continue
			var i:=heart+x+z*W
			if not route[i] or (bare[i] and r>inner*inner):continue
			var ok:=true
			for d:int in AROUND:
				if not route[i+d]:ok=false
			if not ok:continue
			var q:=pos(i)
			for seat in seats:
				if seat.kind!="abyss_23" and q.distance_squared_to(seat.pos)<144.:
					ok=false
					break
			if not ok:continue
			var cost:=q.distance_squared_to(p)+.08*q.distance_to(pos(start))
			if cost<best:
				best=cost
				nearest=q
	if loot:bare[cell(nearest)]=1
	return nearest

func _restore(layout:Dictionary,objects:Dictionary,arrival:Vector3,safe:Vector3):
	if not arrival.is_finite():return
	for key in ["abyss_arrival","abyss_safe"]:
		var at:=arrival if key=="abyss_arrival" else safe
		if not at.is_finite() or maxf(absf(at.x),absf(at.z))>=Plan.HALF-3:continue
		if Vector2(at.x-layout.boss.x,at.z-layout.boss.z).length()<ARENA+1.2:
			layout[key]=_outside(at)
		elif at.y<h[cell(at)]-.04 and not rock[cell(at)]:
			layout[key]=Vector3(at.x,h[cell(at)],at.z)
	for o in objects.values():
		if o.kind!="loot" or o.get("used",false):continue
		var i:=cell(o.pos)
		if Vector2(o.pos.x-layout.boss.x,o.pos.z-layout.boss.z).length()<ARENA+1.2:
			o.pos=_outside(o.pos,true)
		elif i>=0 and i<h.size() and not rock[i] and water[i]<=0.:
			o.pos.y=h[i]

# Compress high foreground growths only where they obscure the initial
# engagement. Do this on saved decoration so collision follows the new size.
func _sightlines():
	var low:=PackedByteArray()
	low.resize(W*W)
	for s in seats:
		var number:=int(s.kind.trim_prefix("abyss_"))
		if number==23:continue
		var focus:=cell(s.pos)
		var width:=4.5 if number in ELITES else (3.2 if number in [10,11,12] else 1.45)
		var cap:=9 if number in ELITES else (7 if number in [10,11,12] else 4)
		for z in range(-cap,cap+1):
			for x in range(-cap,cap+1):
				var delta:=Vector2(x,z)
				var front:float=-delta.dot(Plan.FRONT)
				if front<0. or front>cap or absf(delta.dot(Plan.RIGHT))>width:continue
				low[focus+x+z*W]=1
	for t in tiles.values():
		for a in t.decor:
			if not low[cell(a.pos)]:continue
			if a.kind=="crystal":a.scale=minf(a.scale,.316+(a.seed&3)*.027)
			elif a.kind=="mushroom":a.scale=minf(a.scale,.531)

func _populate(layout:Dictionary,seed_value:int,nightmare:bool,objects:Dictionary,arrival:Vector3,safe:=Vector3.INF)->bool:
	encounter_sets=2 if layout.get("cave_version",1)>=Plan.EXPANDED_VERSION else 1
	rng.seed=seed_value^0x17ca61
	_survey(layout,objects,arrival)
	if safe.is_finite() and maxf(absf(safe.x),absf(safe.z))<Plan.HALF-3:disk(avoid,cell(safe),11)
	if not _roster(nightmare):return false
	_restore(layout,objects,arrival,safe)
	_replace_ore()
	_save_tiles()
	for i in ore_patches:
		var tile:Dictionary=tiles[Plan.parcel(pos(i))]
		tile.decor.append({"kind":"crystal","pos":pos(i),"scale":rng.randf_range(.36,.47),"seed":rng.randi()})
	_sightlines()
	layout.spawns=seats
	layout.abyss=true
	layout.abyss_version=VERSION
	layout.boss=pos(heart)
	layout.arena_radius=ARENA
	layout.abyss_exit=pos(heart)+Vector3.BACK*3.4
	layout.abyss_angel=pos(heart)+Vector3(-4.2,0,-4.2)
	return true
