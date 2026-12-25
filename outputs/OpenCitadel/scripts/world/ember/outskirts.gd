extends RefCounted
## Cut new roads out of the rock outside the surveyed city. Original tiles,
## bridge, arena and encounter positions remain valid for a v1 checkpoint.
const City=preload("res://scripts/world/ember/city.gd")
const SITES={
	"quench":Vector2(-76,-68), "stamps":Vector2(-44,-82), "sentence":Vector2(-6,-84),
	"pyre":Vector2(35,-81), "coal":Vector2(71,-69), "landing":Vector2(83,-38),
	"stocks":Vector2(82,-1), "dike":Vector2(83,37), "wharf":Vector2(70,72),
	"winch":Vector2(33,83), "maw":Vector2(-5,85), "watch":Vector2(-42,85),
	"bastion":Vector2(-76,73), "race":Vector2(-83,36), "twin_rail":Vector2(-82,-2),
	"bellows":Vector2(-82,-38)}
const SPOKES={"quench":"cache_a","sentence":"shaft","pyre":"altar","coal":"quay",
	"stocks":"shop","dike":"depot","winch":"depot","maw":"cache_c","race":"forge",
	"twin_rail":"forge","bellows":"cache_a"}
const INLETS=["landing","wharf","dike"]
const BORDER=96
var old_rock:PackedByteArray
var old_height:PackedFloat32Array
var fringe:=PackedInt32Array()
var weight:=PackedByteArray()

# Join a reachable shelf that opens onto rock on the outward side. A road
# aimed at the district centre can end behind a lava cut or gatehouse.
func _landing(p,origin:Vector2,town:Vector2)->Vector2:
	var best:=INF
	var end:=Vector2.INF
	for x in range(-19,20):
		for z in range(-19,20):
			var pt:=town+Vector2(x,z)
			var i:int=p.index(pt)
			if not p.inner_seen[i] or pt.distance_to(p.hubs.cache_b)<15.:continue
			var cost:=pt.distance_to(origin)+pt.distance_to(town)*.38
			if cost>=best:continue
			var toward:=pt.direction_to(origin)
			var dir:=Vector2(signf(toward.x),0.) if absf(toward.x)>absf(toward.y) else Vector2(0.,signf(toward.y))
			if not p.solid[p.index(pt+dir)]:continue
			var good:=true
			for step in range(5):
				for lateral in [-1,0,1]:
					var j:int=p.index(pt+dir*step+dir.orthogonal()*lateral)
					if p.blocked[j] or (not p.solid[j] and not p.inner_seen[j]):good=false
			if good:
				best=cost
				end=pt
	return end

# Fit the whole foundation, including the collision margin, on new rock.
# A long inlet on a seed can protrude several metres past its nominal site.
func _fits(p,at:Vector2)->bool:
	if maxf(absf(at.x),absf(at.y))>88.5:return false
	if at.distance_to(p.summit)<27. or at.distance_to(p.hubs.cache_b)<22.:return false
	for x in range(-8,9):
		for z in range(-8,9):
			var i:int=p.index(at+Vector2(x,z))
			if not old_rock[i] or p.blocked[i]:return false
	return true

func _foundation(p,at:Vector2)->Vector2:
	if _fits(p,at):return at
	for radius in range(1,17):
		for offset in range(-radius,radius+1):
			for v in [Vector2(offset,radius),Vector2(offset,-radius),Vector2(radius,offset),Vector2(-radius,offset)]:
				if _fits(p,at+v):return at+v
	return Vector2.INF

func _roads(p)->bool:
	var sites:=SITES.keys()
	for key in sites:
		var at:Vector2=SITES[key]+Vector2(p.rng.randf_range(-3.,3.),p.rng.randf_range(-3.,3.))
		at=_foundation(p,at.floor()+Vector2(.5,.5))
		if not at.is_finite():return false
		p.hubs[key]=at
		p._carve(at,p.rng.randf_range(14.,18.))
		p._pad(at,7.8)
	for i in sites.size():
		var a:Vector2=p.hubs[sites[i-1]]
		var b:Vector2=p.hubs[sites[i]]
		p._avenue(a,b,1.49)
	for key in SPOKES:
		if key in ["winch","bellows","race"] and p.rng.randf()<.48:continue
		var origin:Vector2=p.hubs[key]
		var end:=_landing(p,origin,p.hubs[SPOKES[key]])
		if end.is_finite():p._avenue(origin,end,1.25)
	return true

func _terrain(p,inner_distance:PackedFloat32Array,inner_road:PackedByteArray):
	var coast:=PackedByteArray()
	coast.resize(p.N*p.N)
	# The three river stations face continuous lava. Keep their causeways
	# passable even if the inlet crosses a procedurally bent road.
	for key in INLETS:
		var hub:Vector2=p.hubs[key]
		for x in range(-14,15):
			for z in range(-14,15):
				var q:=Vector2(x,z)
				if absf(q.dot(p.R))<11. and absf(q.dot(p.T)-10.)<3.:
					coast[p.index(hub+q)]=1
	weight.resize(p.N*p.N)
	for i in p.solid.size():
		if not old_rock[i] or p.distance[i]<-3.:
			p.distance[i]=inner_distance[i]
			p.road[i]=inner_road[i]
			continue
		var pt:Vector2=p.point(i)
		if maxf(absf(pt.x),absf(pt.y))>BORDER or pt.distance_to(p.summit)<19. or pt.distance_to(p.hubs.cache_b)<13.5:
			p.distance[i]=inner_distance[i]
			p.road[i]=inner_road[i]
			continue
		var n:float=p.noise.get_noise_2d(pt.x,pt.y)
		var grit:float=p.noise.get_noise_2d(pt.x*2.3,pt.y*2.3)
		var bank:float=p.distance[i]+2.5*n+1.3*grit
		if bank<0. and not p.road[i]:continue
		p.solid[i]=0
		var seam:float=pt.length()+n*9.+grit*2.
		if not p.clear[i] and (coast[i] or absf(seam-76.)<2.6 or absf(seam-103.)<2.9):
			if not p.road[i]:
				p._lava(i)
				continue
			p.road[i]=255
		var lift:=clampf(roundf((2.1+2.7*n+grit)/p.STEP),3.,17.)
		p.height[i]=1.04 if p.clear[i] else (.78 if p.road[i]==255 else p.STEP*lift)
		fringe.append(i)
		if not p.clear[i] and not p.road[i]:
			weight[i]=clampi(roundi(130.-bank*8.),1,130)
	# Blend the first risers up to the old landings before grading down.
	for i in fringe:
		if not p.road[i] or p.clear[i]:continue
		for off in p.DIR:
			if p.inner_seen[i+off]:p.height[i]=p.height[i+off]
	# First lower the ridges, then lift the approaches to meet old ledges.
	# Both passes edit new ground only. One diagonal must fit one auto-step.
	for lift in [false,true]:
		for pass_id in 2:
			for sign_z in [1,-1]:
				for i in fringe:
					if p.clear[i]:continue
					for off in [1,p.N,p.N+1,p.N-1]:
						var j:int=i-sign_z*off
						if p.solid[j] or p.water[j]>0. or (not old_rock[j] and not p.inner_seen[j]):continue
						if lift:p.height[i]=maxf(p.height[i],p.height[j]-p.STEP)
						else:p.height[i]=minf(p.height[i],p.height[j]+p.STEP)
				fringe.reverse()

# The old flood is the area budget for this seed. Expand from it, prioritising
# street axes, bridge decks and building pads, then the broadest shoulders.
# Blocked geometry and molten channels never spend a walkable square metre.
func _grow(p,goal:int):
	var bands:=[]
	for k in 131:bands.append([])
	var queued:PackedByteArray=p.seen.duplicate()
	for i in p.seen.size():
		if p.seen[i]:bands[0].append(i)
	var parent:=PackedInt32Array()
	parent.resize(p.seen.size())
	var order:=PackedInt32Array()
	var count:=0
	var current:=0
	while current<bands.size():
		if bands[current].is_empty():
			current+=1
			continue
		if count>=goal and current>0:break
		var i:int=bands[current].pop_back()
		if not p.inner_seen[i]:order.append(i)
		p.seen[i]=1
		count+=1
		for off in p.DIR:
			var j:int=i+off
			if queued[j] or p.solid[j] or p.water[j]>0. or p.blocked[j]:continue
			if absf(p.height[i]-p.height[j])>.32:continue
			queued[j]=1
			parent[j]=i
			bands[weight[j]].append(j)
			current=mini(current,weight[j])
	# The last square can also open a whole pocket of existing dry land.
	# Keep every road, site and its path to town. Only peel optional leaves
	# in reverse traversal order, never a square with a retained child.
	if count>goal:
		var keep:=PackedByteArray()
		keep.resize(p.seen.size())
		order.reverse()
		for i in order:
			if not keep[i] and weight[i]>0:
				p.seen[i]=0
				count-=1
				if count==goal:break
			else:
				keep[parent[i]]=1
	for i in fringe:
		if not p.seen[i] and not p.blocked[i] and not p.clear[i]:
			p.solid[i]=1
			p.height[i]=old_height[i]
			p.road[i]=0

func _dress(p):
	for i in fringe:
		if not p.seen[i] or p.road[i] or p.clear[i]:continue
		var edge:=false
		for off in p.DIR:
			if p.solid[i+off] or p.water[i+off]>0.:
				edge=true
				break
		if p.rng.randf()<(.25 if edge else .046):
			p._place("rubble",p.point(i),p.rng.randf_range(.55,1.38),p.rng.randf()*TAU)

func build(p,goal:int)->bool:
	old_rock=p.solid.duplicate()
	old_height=p.height.duplicate()
	var inner_distance:PackedFloat32Array=p.distance.duplicate()
	var inner_road:PackedByteArray=p.road.duplicate()
	p.distance.fill(-99.)
	if not _roads(p):return false
	_terrain(p,inner_distance,inner_road)
	City.survey(p,true)
	_grow(p,goal)
	_dress(p)
	return true
