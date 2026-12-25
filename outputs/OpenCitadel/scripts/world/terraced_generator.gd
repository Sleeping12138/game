@abstract
extends RefCounted
## One metre samples shared by rendering, collision, chart and swimming.
## The rock volume starts solid. Curved passages and shelves are excavated
## in world space first, then split into the same 8 m parcels as the forest.
const STEP:=.26
const TILE:=8
const MAX_TRIES:=4
const BORDER:=TILE/2+1

# The four cells from parcel centre to edge and one ghost sample on each
# side are also used by meshes, the light atlas and the combat grid.
@abstract func _parcel_radius()->int
var _half:int
var _stride:int
var _directions:Array[int]

var biome:String
var waterline:=PackedFloat32Array()
var road:=PackedByteArray()
var rng:=RandomNumberGenerator.new()
var noise:=FastNoiseLite.new()
var distance:=PackedFloat32Array()
var height:=PackedFloat32Array()
var water:=PackedFloat32Array()
var solid:=PackedByteArray()
var blocked:=PackedByteArray()
var clear:=PackedByteArray()
var reserved:=PackedByteArray()
var seen:=PackedByteArray()
var objects:={}
var parcels:={}
var cascades:=[]
var anchors:=PackedVector2Array()
var ponds:=[]
var additions:=[]
var summit:Vector2
var metrics:Dictionary

func _cell(x:int,z:int)->int:
	return (z+_half)*_stride+x+_half

func _index(p:Vector2)->int:
	return _cell(floori(p.x),floori(p.y))

func _xyz(p:Vector2)->Vector3:
	return Vector3(p.x,height[_index(p)],p.y)

func _reset(s:int):
	rng.seed=s
	noise.seed=rng.randi()>>1
	noise.frequency=.067
	noise.fractal_octaves=3
	noise.fractal_gain=.38
	objects={}
	anchors.clear()
	cascades.clear()
	ponds.clear()
	parcels.clear()
	additions.clear()
	for a in [waterline,road,distance,height,water,solid,blocked,clear,reserved,seen]:
		a.resize(_stride*_stride)
		a.fill(0)
	distance.fill(-99.)
	solid.fill(1)

func _carve(at:Vector2,r:float):
	var f:=ceilf(r+3.)
	var limit:=_half-3
	for z in range(maxi(-limit,int(at.y-f)),mini(limit+1,int(at.y+f+1))):
		for x in range(maxi(-limit,int(at.x-f)),mini(limit+1,int(at.x+f+1))):
			var i:=_cell(x,z)
			distance[i]=maxf(distance[i],r-Vector2(x+.5,z+.5).distance_to(at))

func _pass(a:Vector2,b:Vector2,width:float):
	var bend:=a.direction_to(b).orthogonal()*rng.randf_range(-10.,10.)
	var cap:=ceili(a.distance_to(b)/3.)
	for k in cap+1:
		var f:=float(k)/cap
		_carve(a.lerp(b,f)+bend*sin(f*PI),width+.94*sin(f*TAU))

func _pad(at:Vector2,r:float):
	for z in range(floori(at.y-r),ceili(at.y+r)):
		for x in range(floori(at.x-r),ceili(at.x+r)):
			if Vector2(x+.5,z+.5).distance_squared_to(at)<=r*r:
				clear[_cell(x,z)]=1

@abstract func _paths()
@abstract func _relief()
@abstract func _sites()
@abstract func _dress()

func _check()->bool:
	var queue:=PackedInt32Array([_cell(0,0)])
	seen[queue[0]]=1
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for j in _directions:
			var k:int=i+j
			if seen[k] or solid[k] or water[k]>0. or blocked[k] or absf(height[k]-height[i])>.32:continue
			seen[k]=1
			queue.append(k)
	metrics={"ok":false,"walkable":head,"pools":ponds.size(),"falls":cascades.size()}
	if not seen[_index(summit)] or head<7600:return false
	for o in objects.values():
		if not seen[_index(Vector2(o.pos.x,o.pos.z))]:return false
	metrics.ok=true
	return true

func _parcel(q:Vector2i,tiles:Array):
	var ground:=PackedFloat32Array()
	var depth:=PackedFloat32Array()
	var shade:=PackedByteArray()
	var cards:=PackedByteArray()
	var trail:=PackedByteArray()
	var levels:=PackedFloat32Array()
	for a in [ground,depth,shade,cards,trail,levels]: a.resize(100)
	var origin:=_cell(q.x*8-5,q.y*8-5)
	var open:=false
	var rim:=false
	for z in 10:
		for x in 10:
			var slot:=z*10+x
			var i:=origin+z*_stride+x
			ground[slot]=height[i]
			depth[slot]=water[i]
			levels[slot]=waterline[i]
			trail[slot]=road[i]
			if solid[i]:
				cards[slot]=255
			else:
				rim=true
				if x>0 and x<9 and z>0 and z<9: open=true
				shade[slot]=clampi(int((6.-distance[i])*27.),0,155)
	if not rim and biome!="ember":return
	var t:={"id":tiles.size(),"cell":q,"pos":Vector3(q.x*8,0,q.y*8),"size":Vector2(8,8),"grade":Vector2.ZERO,
		"kind":"field","field":true,"biome":biome,"water":0.,"phase":0.,"seed":rng.randi(),
		"surface":ground,"ground":ground,"rock":cards,"trail":trail,"shade":shade,"levels":levels,"depth":depth,
		"decor":[],"falls":[],"edge_only":not open}
	if not rim:t.background_only=true
	tiles.append(t)
	parcels[q]=t

static func parcel(at:Vector3)->Vector2i:
	return Vector2i(floori((at.x+4.)/8.),floori((at.z+4.)/8.))

func generate(seed_value:int)->Dictionary:
	var radius:=_parcel_radius()
	_half=radius*TILE+BORDER
	_stride=_half*2
	_directions=[1,-1,_stride,-_stride]
	var retries:=[]
	for attempt in MAX_TRIES+1:
		_reset(seed_value+attempt*104729 if attempt<MAX_TRIES else 354)
		_paths()
		_relief()
		_sites()
		_dress()
		if _check():break
		retries.append(seed_value+attempt*104729)
	if not metrics.ok:
		push_error("Unreachable sites in "+biome)
		return {}
	var tiles:=[]
	for z in range(-radius,radius+1):
		for x in range(-radius,radius+1): _parcel(Vector2i(x,z),tiles)
	for a in additions: parcels[parcel(a.pos)].decor.append(a)
	for a in cascades:
		var key:=parcel(a.at)
		if parcels.has(key):parcels[key].falls.append(a)
	return {"version":7,"biome":biome,"cave_version":1,"open_field":true,"tiles":tiles,"links":[],
		"spawns":[],"guardians":{},"mists":[],"spawn":_xyz(Vector2.ZERO),"boss":_xyz(summit),"retries":retries,
		"fallback":retries.size()>=MAX_TRIES,"rng_state":rng.state,"validation":metrics,
		"terrain":{"chunk_size":8.,"auto_step_height":.36,"height_step":STEP,"world_seed":seed_value,"water_level":0.}}

