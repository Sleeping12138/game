extends RefCounted
## Rebuild the walking grid from persisted tiles, so a previously explored cave
## and a new cave use the same placement rules. No global RNG or scene nodes.
const Plan = preload("res://scripts/world/azure/plan.gd")
# Leave room for the largest exclusion disk outside the last parcel.
const W := Plan.N + 2*24
const MID := W/2
const DIR := [1,-1,W,-W]
const STEP := Plan.STEP
const TRACK := 7.05
const ARENA := preload("res://scripts/world/boss_arena.gd").AZURE
var rng := RandomNumberGenerator.new()
var h := PackedFloat32Array()
var water := PackedFloat32Array()
var rock := PackedByteArray()
var obstacles := PackedByteArray()
var route := PackedByteArray()
var reserved := PackedByteArray()
var avoid := PackedByteArray()
var bare := PackedByteArray()
var ore := PackedByteArray()
var cliff := PackedByteArray()
var bank := PackedByteArray()
var pool := PackedByteArray()
var falls := PackedByteArray()
var anchors := PackedInt32Array()
var wet := PackedInt32Array()
var fixed := PackedByteArray()
var tiles := {}
var works := []
var rail_centers:=PackedVector3Array()
var start:int
var heart:int
var regions:Dictionary={}

func district(key:String)->int:
	var center:Vector2=regions[key].center
	return cell(Vector3(center.x,0,center.y))

# Enumerate nearby candidates first without disturbing the pre-shuffled global
# fallback order used for legacy terrain. Ties follow the seed's shuffle.
func local_points(key:String,radius:int,source:PackedInt32Array)->PackedInt32Array:
	if not regions.has(key):return PackedInt32Array()
	var center:=pos(district(key))
	var rings:=[]
	for j in radius+1:rings.append(PackedInt32Array())
	for i in source:
		var q:=pos(i)-center
		var r:=ceili(sqrt(q.x*q.x+q.z*q.z))
		if r<=radius:rings[r].append(i)
	var out:=PackedInt32Array()
	for ring in rings:out.append_array(ring)
	return out


static func cell(p:Vector3)->int:
	return (floori(p.z)+MID)*W+floori(p.x)+MID

@warning_ignore("integer_division")
func pos(i:int)->Vector3:
	return Vector3(i%W-MID+.5,h[i],i/W-MID+.5)

static func disk(mask:PackedByteArray,i:int,r:int):
	for z in range(-r,r+1):
		var k:=floori(sqrt(r*r-z*z))
		for x in range(-k,k+1):
			mask[i+z*W+x]=1

# Check cell centres against the physical radii (the mine uses offset posts).
func _solid_decor(a:Dictionary):
	for part in Plan.shapes(a):
		var at:Vector3=part[0]
		var r:float=part[1]+.36
		var span:=ceili(r)
		var origin:=cell(at)
		var delta:=Vector2(floorf(at.x)+.5-at.x,floorf(at.z)+.5-at.z)
		for z in range(-span,span+1):
			for x in range(-span,span+1):
				if (delta+Vector2(x,z)).length_squared()<=r*r:
					obstacles[origin+z*W+x]=1

func _survey(layout:Dictionary,objects:Dictionary,arrival:Vector3):
	for a in [h,water,rock,obstacles,route,reserved,avoid,bare,ore,cliff,bank,pool,falls,fixed]:
		a.resize(W*W)
	rock.fill(1)
	regions=layout.get("regions",{})
	start=cell(layout.spawn)
	heart=cell(layout.boss)
	disk(avoid,start,14)
	disk(fixed,start,3)
	disk(avoid,heart,22)
	if arrival.is_finite() and maxf(absf(arrival.x),absf(arrival.z))<Plan.HALF-3:
		disk(avoid,cell(arrival),12)
	for pocket in layout.get("hollows",[]):
		for j in range(10):
			var k:=cell(pocket.mouth+pocket.axis*j)
			disk(avoid,k,4)
			# The gallery flares to three metres on both sides beyond
			# its neck. Grade neither edge through the intervening rock.
			disk(fixed,k,maxi(2,Plan.Hollows.half_width(j+1)))
	for o in objects.values():
		if not o.has("pos"):continue
		if o.kind!="loot":disk(fixed,cell(o.pos),2)
		match o.kind:
			"shop","forge","master":disk(avoid,cell(o.pos),14)
			"altar","angel":disk(avoid,cell(o.pos),7)
			"chest":disk(avoid,cell(o.pos),4)
			"dew_cap","ore_bloom","supply":disk(avoid,cell(o.pos),1)
	for t in layout.tiles:
		tiles[t.cell]=t
		var base:=cell(t.pos)-4*W-4
		for z in 8:
			for x in 8:
				var j:=11+x+10*z
				var i:=base+x+W*z
				h[i]=t.ground[j]
				rock[i]=t.rock[j]
				water[i]=t.depth[j]
		for f in t.falls:
			disk(avoid,cell(f.at),2)
			disk(falls,cell(f.at),7)
		for a in t.decor:
			if a.kind=="crystal":disk(ore,cell(a.pos),5)
			# Keep tall landmarks outside graded lanes, including the full
			# clearance for the crab's lateral run along the bank.
			if a.kind in ["canopy","amethyst","spire"]:
				disk(avoid,cell(a.pos),ceili(Plan.BODIES[a.kind].x*a.scale+1.06))
			if a.kind=="mine":
				disk(avoid,cell(a.pos),9)
				# Keep the timbers level. The next two metres belong to the ramp.
				disk(fixed,cell(a.pos),9)
			_solid_decor(a)
	_flood()
	for i in range(W*8,W*(W-8)):
		if water[i]>.0:
			if water[i]<.24:wet.append(i)
			disk(bank,i,4)
			if water[i]>1.4:disk(pool,i,6)
		if not route[i] or avoid[i]:continue
		anchors.append(i)
		for d in DIR:
			if rock[i+d]:
				disk(cliff,i,4)
				break
	_shuffle(anchors)
	_shuffle(wet)

func _shuffle(points:PackedInt32Array):
	for k in range(points.size()-1,0,-1):
		var slot:=rng.randi_range(0,k)
		var tmp:=points[k]
		points[k]=points[slot]
		points[slot]=tmp

func _flood()->int:
	route.fill(0)
	route[start]=1
	var queue:=PackedInt32Array([start])
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		for d:int in DIR:
			var j:=i+d
			if route[j] or rock[j] or water[j]>.0 or obstacles[j] or absf(h[i]-h[j])>.36:continue
			route[j]=1
			queue.append(j)
	return head

func _fits(i:int,xr:int,zr:int)->bool:
	for z in range(-zr,zr+1):
		for x in range(-xr,xr+1):
			var j:=i+x+W*z
			if rock[j] or water[j]>.0 or avoid[j] or reserved[j]:return false
	return true

func _works(kind:String,i:int,axis:int=1):
	works.append({"kind":kind,"pos":pos(i),"axis":(pos(i+axis)-pos(i))*Vector3(1,0,1)})

# Work only on the dry site and its transition steps. Clamp the elevation to
# the nearest shore and leave a one-step transition for each metre of apron.
# Walls and pools remain intact outside the dry heart and rail bed.
func _grade(i:int,rx:int,rz:int,circle:=false,strict:=false)->bool:
	var level:=h[i]
	var bottom:=-INF
	var top:=INF
	var span:=maxi(rx,rz)+16
	var offsets:=PackedInt32Array()
	var rings:=PackedInt32Array()
	for z in range(-span,span+1):
		for x in range(-span,span+1):
			var j:=i+z*W+x
			if j<0 or j>=W*W or absi(j%W-i%W)>span:continue
			var ring:=maxi(0,ceili(sqrt(x*x+z*z)-rx) if circle else maxi(absi(x)-rx,absi(z)-rz))
			if ring>15:continue
			if fixed[j] and not rock[j] and not water[j]:
				bottom=maxf(bottom,h[j]-ring*STEP)
				top=minf(top,h[j]+ring*STEP)
				level=clampf(level,h[j]-ring*STEP,h[j]+ring*STEP)
				continue
			if water[j]>0. and ring>0:
				top=minf(top,.14+(ring-1)*STEP)
				level=minf(level,.14+(ring-1)*STEP)
			elif not rock[j] or ring==0:
				offsets.append(j)
				rings.append(ring)
	# A shelf between water and a fixed doorway sometimes has no gradual
	# apron. Decline the candidate rather than cutting that doorway off.
	if bottom>top+.001:
		if strict:return false
		# A high, separated tunnel behind rock must not raise the authored
		# rail bed above its two-step approach. Keep the prepared floor.
		level=h[i]
	for k in offsets.size():
		var j:=offsets[k]
		var rise:=STEP*rings[k]
		h[j]=clampf(h[j],level-rise,level+rise)
		if rings[k]==0:
			fixed[j]=1
			rock[j]=0
			water[j]=0.
			bare[j]=1
	return true

func _rail_bed(outer:bool)->Array:
	if not outer and regions.has("mine"):
		# Check every cell, including both stops and the full landing width.
		var middle:=district("mine")+14*W
		if _fits(middle,9,4):return [middle,1]
		for i in local_points("mine",20,anchors):
			for axis:int in [1,W]:
				if _fits(i,9 if axis==1 else 4,4 if axis==1 else 9):return [i,axis]
	# Find a natural straight crossing, preferring the least earth work.
	var best:=INF
	var selected:=[]
	var n:=0
	# The outer siding must leave the assigned shore, geode and grove
	# available to their home encounters before those seats are booked.
	var protected_sites:=[pos(start)]
	if outer:
		for key in ["sink","lode","grove"]:
			if regions.has(key):protected_sites.append(pos(district(key)))
	for i in anchors:
		if reserved[i] or pos(i).length_squared()<28.*28.:continue
		if outer:
			var at:=pos(i)
			if at.distance_squared_to(rail_centers[0])<42.*42.:continue
			var overlaps:=false
			for site:Vector3 in protected_sites:
				if at.distance_squared_to(site)<35.*35.:
					overlaps=true
					break
			if overlaps:continue
		for axis:int in [1,W]:
			if not _fits(i,9 if axis==1 else 4,4 if axis==1 else 9):continue
			var value:=0.
			for j in range(-9,10,2):
				value+=absf(h[i+axis*j]-h[i])
			if value<best:
				best=value
				selected=[i,axis]
			n+=1
			if n>=28:return selected
	return selected

func _shape(lines:int)->Array:
	var rails:=[]
	for k in lines:
		var rail:=_rail_bed(k>0)
		if rail.is_empty():return []
		var i:int=rail[0]
		var axis:int=rail[1]
		if k==0:
			var pad:=ceili(ARENA+1.)
			_grade(heart,pad,pad,true)
			disk(bare,heart,pad+1)
		_grade(i,9 if axis==1 else 3,3 if axis==1 else 9)
		var across:=W if axis==1 else 1
		for z in range(-10,11):
			for x in range(-4,5):bare[i+axis*z+across*x]=1
		_works("rail",i,axis)
		rail_centers.append(pos(i))
		disk(reserved,i,14)
		rails.append(rail)
	_works("veins",heart)
	# Recheck the footprints of all remaining props after the sites are cleared.
	obstacles.fill(0)
	for t in tiles.values():
		for a in t.decor:
			var j:=cell(a.pos)
			if not bare[j]:_solid_decor(a)
	_flood()
	return rails

func _save_tiles():
	# Include the ghost cells on all four sides. A neighbour renders and
	# collides against the same edge, even after loading a compressed save.
	for t in tiles.values():
		var base:=cell(t.pos)-5*W-5
		for z in 10:
			for x in 10:
				var i:=base+x+z*W
				var j:=x+10*z
				if t.rock[j] and rock[i]:continue
				t.ground[j]=h[i]
				t.surface[j]=h[i]
				t.depth[j]=water[i]
				t.rock[j]=rock[i]
		for k in range(t.decor.size()-1,-1,-1):
			var a:Dictionary=t.decor[k]
			var i:=cell(a.pos)
			if bare[i]:t.decor.remove_at(k)
			else:a.pos.y=h[i]
		for k in range(t.falls.size()-1,-1,-1):
			var f:Dictionary=t.falls[k]
			var i:=cell(f.at)
			if bare[i] or not rock[cell(f.at-f.facing*.65)]:
				t.falls.remove_at(k)
			else:
				f.rise=minf(5.,f.rise+f.at.y-h[i])
				f.at.y=h[i]
				if f.has("surface"):f.surface=maxf(0.,h[i])
	for feature in works:
		var t:Dictionary=tiles[Plan.parcel(feature.pos)]
		if not t.has("works"):t.works=[]
		t.works.append(feature)
