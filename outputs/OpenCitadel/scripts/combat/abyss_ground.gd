extends RefCounted
## The same 1 m cells and prop cylinders used by Azure's streamed colliders.
## Queries stay valid outside the currently loaded physics window.
const Plan=preload("res://scripts/world/azure/plan.gd")
const STEP=.361
const BANK=-.45
const UP=Vector3.UP
var blocks=[]
var map
var d:Dictionary
var floors:=PackedFloat32Array()
var solids:=PackedByteArray()
var obstacles:Dictionary={}
var rails:Dictionary={}
var banks:Dictionary={}
var shoals:Dictionary={}
var active_fish:Vector3
var bank_target=Vector3.INF
var bank_cell:Vector2i

func _init(combat):
	map=combat.world
	d=combat.d
	floors.resize(Plan.N*Plan.N)
	floors.fill(-99.)
	solids.resize(Plan.N*Plan.N)
	solids.fill(1)
	for tile in d.layout.tiles:
		var start:=Plan.cell(tile.cell.x*8-4,tile.cell.y*8-4)
		for z in 8:
			for x in 8:
				var slot:=11+z*10+x
				var index:=start+z*Plan.N+x
				floors[index]=tile.ground[slot]
				solids[index]=int(tile.rock[slot]==255)
		for a in tile.decor:
			for shape in Plan.shapes(a):
				_obstacle(shape[0],shape[1],shape[2])
	for o in d.objects.values():
		if o.kind in ["master","shop","forge","altar","chest"]:
			_obstacle(o.pos,.62,1.52)
		elif o.kind=="supply":_obstacle(o.pos,.56,.82,o)
		elif o.kind=="shutter":
			for j in range(-2,3):_obstacle(o.pos+o.axis.cross(UP)*j*.6,.35,4.,o)
	for spawn in d.layout.spawns:
		if spawn.has("shore"):banks[spawn.pos]=spawn.shore
		if spawn.has("rail_end"):rails[spawn.pos]=spawn.rail_end
		if spawn.kind=="abyss_11":_channel(spawn.pos)

func _obstacle(at:Vector3,r:float,h:float,prop:Dictionary={}):
	var shape:=[at,r,at.y+h,prop]
	for z in range(floori(at.z-r-1.),floori(at.z+r+1.)+1):
		for x in range(floori(at.x-r-1.),floori(at.x+r+1.)+1):
			var i:=Plan.cell(x,z)
			if not obstacles.has(i):obstacles[i]=[]
			obstacles[i].append(shape)

func _channel(at:Vector3):
	var first:=_cell(at)
	var cells:={first:true}
	var queue:=[first]
	var points:=PackedVector3Array()
	# Stop at deep water. A fish cannot swim across one pond to another
	# to chase a hero on the far side of the mine.
	for i in queue:
		var p:=Plan.point(i)
		points.append(Vector3(p.x,floors[i],p.y))
		for dir in Plan.DIR:
			var j:int=i+dir
			if not cells.has(j) and j>=0 and j<floors.size() and floors[j]<0. and floors[j]>=BANK:
				queue.append(j)
				cells[j]=true
	shoals[at]=points

func rail_target(u)->Vector3:
	var end:Vector3=rails.get(u.spawn,u.spawn)
	return u.spawn if length2(u.p,end)<length2(u.p,u.spawn) else end

static func flat(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
static func length2(a:Vector3,b:Vector3)->float:
	return (a.x-b.x)*(a.x-b.x)+(a.z-b.z)*(a.z-b.z)
static func _cell(p:Vector3)->int:
	if maxf(absf(p.x),absf(p.z))>=Plan.HALF-1:return 0
	return Plan.cell(floori(p.x),floori(p.z))

func ground(p:Vector3)->float:return floors[_cell(p)]
func snap(p:Vector3)->Vector3:
	p.y=ground(p)
	return p
func surface(p:Vector3)->Vector3:
	p.y=maxf(.056,ground(p))+.058
	return p
func wet(p:Vector3)->bool:
	var h:=ground(p)
	return h<0. and h>=BANK
func solid(p:Vector3)->bool:
	var i:=_cell(p)
	return solids[i] or floors[i]<BANK

func _free(p:Vector3,r:float,include_blocks:=true)->bool:
	var cell:=_cell(p)
	if obstacles.has(cell):
		for a in obstacles[cell]:
			if not a[3].is_empty() and a[3].used:continue
			if p.y<=a[2] and length2(p,a[0])<(a[1]+r)*(a[1]+r):return false
	if include_blocks:
		for a in blocks:
			if length2(p,a.p)<(a.r+r)*(a.r+r):return false
	return true

func open(p:Vector3,r:=.28)->bool:
	var i:=_cell(p)
	if solids[i] or floors[i]<BANK or not _free(p,r):return false
	# Cover the actual support disc, including the diagonals of a step.
	var low:=floori(p.z-r)
	var high:=floori(p.z+r)
	for z in range(low,high+1):
		for x in range(floori(p.x-r),floori(p.x+r)+1):
			var j:=Plan.cell(x,z)
			if solids[j] or absf(floors[j]-floors[i])>.56 or floors[j]<BANK:
				var dx:=p.x-clampf(p.x,x,x+1.)
				var dz:=p.z-clampf(p.z,z,z+1.)
				if dx*dx+dz*dz<r*r-.0001:return false
	return true

func permitted(p:Vector3)->bool:
	if map.is_safe(p):return false
	return d.boss_dead or d.locked or length2(p,d.layout.boss)>pow(d.layout.arena_radius,2.)

func travel(origin:Vector3,dest:Vector3,r:=.28,dry:=false,level:=false)->Vector3:
	var a:=snap(origin)
	var n:=maxi(1,ceili(flat(dest-a).length()/.15))
	var stop:=a
	for j in range(1,n+1):
		var p:=snap(a.lerp(dest,float(j)/n))
		if not open(p,r) or not permitted(p) or absf(p.y-stop.y)>STEP:break
		if (dry and p.y<0.) or (level and absf(p.y-a.y)>.51):break
		stop=p
	return stop

func ray(a:Vector3,b:Vector3,elevation:=.65,bridge:=false)->Vector3:
	var n:=maxi(1,ceili(flat(b-a).length()/.15))
	var h:=ground(a)
	var result:=snap(a)
	for i in range(1,n+1):
		var p:=snap(a.lerp(b,float(i)/n))
		if solids[_cell(p)] or p.y>h+elevation:break
		if not bridge and (p.y<BANK or p.y<h-elevation):break
		if not _free(p,0.):break
		result=p
	return result

func clear(a:Vector3,b:Vector3,elevation:=.65,bridge:=false)->bool:
	return length2(ray(a,b,elevation,bridge),b)<.0036

func nearest(p:Vector3,r:=.32,bank:=false)->Vector3:
	var base:=snap(p)
	if bank:
		var cell:=Vector2i(floori(p.x),floori(p.z))
		if bank_target!=Vector3.INF and bank_cell==cell:return bank_target
		bank_cell=cell
		bank_target=active_fish
		var best:=INF
		for q:Vector3 in shoals.get(active_fish,[]):
			var dist:=length2(q,p)
			if dist<best and open(q,r):
				bank_target=q
				best=dist
		return bank_target
	if open(base,r):return base
	for j in range(1,21):
		for i in 16:
			var v:=Vector3(sin(i*PI/8.),0,cos(i*PI/8.))
			var b:=snap(base+v*(j*.36))
			if open(b,r):return b
	return base
