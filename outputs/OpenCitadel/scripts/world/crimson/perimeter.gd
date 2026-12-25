extends RefCounted
## Grow the outer roads only after the original court has passed its flood
## test. Keep the old ground, bodies, services and random sequence intact.
const Grid=preload("res://scripts/world/terraced_plan.gd")
const N=Grid.N
const STEP=Grid.STEP
# World-space bends, clockwise from the foundry side. Corners are reserved
# for the four off-map rooms at (+/-96,+/-96).
const BENDS=[
	Vector2(-79,-38),Vector2(-63,-61),Vector2(-38,-77),Vector2(-12,-83),
	Vector2(14,-78),Vector2(39,-81),Vector2(63,-60),Vector2(78,-37),
	Vector2(82,-12),Vector2(76,13),Vector2(81,38),Vector2(60,59),
	Vector2(37,77),Vector2(12,82),Vector2(-13,78),Vector2(-38,83),
	Vector2(-60,72),Vector2(-79,53),Vector2(-76,31),Vector2(-83,9),Vector2(-78,-14)
]
const LINKS={0:"forge",2:"bend",5:"cache_c",7:"ford",9:"shop",12:"cache_a",14:"altar",19:"cache_b"}
const POOLS=[5,8,12,18]
const PATROL=[11,2,13,7,1,12,9,3,5,8,15,4,10,14,3,4,8,11,9,2,13]
var bends:=PackedVector2Array()
var mask:=PackedByteArray()
var original:=PackedByteArray()
var _field:=PackedFloat32Array()
var _ordered:=PackedInt64Array()
var _cursor:=0
var _rng:=RandomNumberGenerator.new()

static func kind(index:int)->String:
	return "crimson_%02d"%PATROL[index]

static func actor_id(index:int)->String:
	return "court_road_%02d"%(index+1)

# Stamp an irregular clearing or a section of trail into a distance field.
func _stamp(p:Grid,at:Vector2,r:float,paved:bool):
	var reach:=ceili(r+3.)
	var left:=maxi(-94,floori(at.x)-reach)
	var right:=mini(94,ceili(at.x)+reach)
	var solid:=p.solid
	var road:=p.road
	for z in range(maxi(-94,floori(at.y)-reach),mini(94,ceili(at.y)+reach)):
		var start:=Grid.cell(0,z)
		for x in range(left,right):
			var i:=start+x
			if not solid[i]:continue
			var dist:=Vector2(x+.5,z+.5).distance_to(at)
			_field[i]=maxf(_field[i],r-dist)
			if paved and dist<2.35:road[i]=160

func _trail(p:Grid,a:Vector2,b:Vector2):
	var steps:=maxi(1,ceili(a.distance_to(b)/2.45))
	var bend:=a.direction_to(b).orthogonal()*_rng.randf_range(-5.5,5.5)
	var width:=_rng.randf_range(7.2,9.4)
	for n in steps+1:
		var t:=float(n)/steps
		_stamp(p,a.lerp(b,t)+bend*sin(t*PI),width+sin(t*TAU),true)

func _pool(p:Grid,anchor:Vector2):
	# The water follows one side of the road. Keep the paved bank intact.
	var center:=(anchor+anchor.normalized()*5.2).floor()+Vector2(.5,.5)
	var radius:=_rng.randf_range(3.6,4.5)
	for z in range(-5,6):
		for x in range(-5,6):
			var at:=center+Vector2(x,z)
			var i:=Grid.index(at)
			var depth:=radius-at.distance_to(center)+p.noise.get_noise_2dv(at*3.)
			if depth<=0. or p.road[i] or not p.solid[i] or _field[i]<.2:continue
			p.solid[i]=0
			p.water[i]=minf(2.04,.16+floorf(depth)*.47)
			p.height[i]=-p.water[i]
			mask[i]=1
	p.ponds.append([center,radius])

func _height(p:Grid,i:int)->float:
	var at:=Grid.point(i)
	var rise:=1.42+1.12*p.noise.get_noise_2dv(at)+.58*p.noise.get_noise_2dv(at*2.)
	rise+=maxf(0.,4.-_field[i])*.25
	for side in Grid.DIR:
		if p.water[i+side]>0.:return .14
	return .14+STEP*clampf(roundf(rise/STEP),0.,15.)

func _open(p:Grid,i:int,y:float):
	p.solid[i]=0
	p.height[i]=y
	p.distance[i]=_field[i]
	mask[i]=1

# A bend may touch an old tree stand on unusually wide seeds. Route around
# its intact collision footprint, keeping a clear three-metre centre.
func _bend(p:Grid,guess:Vector2)->Vector2:
	for radius in range(15):
		for z in range(-radius,radius+1):
			for x in range(-radius,radius+1):
				if maxi(absi(x),absi(z))!=radius:continue
				var at:=guess+Vector2(x,z)
				if maxf(absf(at.x),absf(at.y))>87.:continue
				var i:=Grid.index(at)
				var clear:=true
				for dz in range(-2,3):
					for dx in range(-2,3):
						var k:=i+dz*N+dx
						if not p.solid[k] or p.blocked[k]:clear=false
				if clear:return at
	return guess

func carve(p:Grid,hubs:Dictionary,budget:int):
	_rng.seed=p.rng.seed^0x564347
	original=p.seen.duplicate()
	mask.resize(N*N)
	mask.fill(0)
	_field.resize(N*N)
	_field.fill(-99.)
	_ordered.clear()
	bends.clear()
	for at:Vector2 in BENDS:
		var center:=(at+Vector2(_rng.randf_range(-3.,3.),_rng.randf_range(-3.,3.))).floor()+Vector2(.5,.5)
		center=_bend(p,center)
		bends.append(center)
		_stamp(p,center,_rng.randf_range(11.,13.8),false)
	for n in bends.size():
		_trail(p,bends[n],bends[(n+1)%bends.size()])
		if LINKS.has(n):_trail(p,bends[n],hubs[LINKS[n]])
	for n in POOLS:_pool(p,bends[n])
	# Rank uncut rock by distance to the trails, with a noisy forest edge.
	# The cell index breaks ties deterministically, including on save upgrade.
	for i in N*N:
		if not p.solid[i] or _field[i]< -4.:continue
		var at:=Grid.point(i)
		var weight:=_field[i]+p.noise.get_noise_2dv(at)*3.5+p.noise.get_noise_2dv(at*2.)
		if p.road[i]:weight+=16.
		_ordered.append((-roundi(weight*1000.)<<16)|i)
	_ordered.sort()
	_cursor=mini(_ordered.size(),floori(budget*.94))
	for j in _cursor:
		var i:=_ordered[j]&65535
		_open(p,i,_height(p,i))
	_join_banks(p)
	_grade_shores(p)
	for j in _cursor:
		var i:=_ordered[j]&65535
		if p.road[i] or p.reserved[i] or _rng.randf()>.065:continue
		var safe:=true
		for dz in range(-2,3):
			for dx in range(-2,3):
				var k:=i+dz*N+dx
				if (not p.solid[k] and not mask[k]) or p.water[k]>0. or p.road[k]:safe=false
		if safe:p._tree(Grid.point(i),_rng.randf_range(.76,1.27))

# Keep a sloping dry landing around each pond. A propagated ridge from the
# old cliffs must not leave boatmen or loot out of melee reach.
func _grade_shores(p:Grid):
	var bank:=PackedInt32Array()
	for i in N*N:
		if mask[i] and p.water[i]>0.:bank.append(i)
	var head:=0
	while head<bank.size():
		var i:=bank[head]
		head+=1
		var ceiling:=.14 if p.water[i]>0. else p.height[i]+STEP
		for side in Grid.DIR:
			var k:int=i+side
			if not mask[k] or p.water[k]>0. or p.height[k]<=ceiling+.001:continue
			p.height[k]=ceiling
			bank.append(k)

# Propagate the minimum height required by each cliff lip. Relax *all*
# adjacent pairs, including the seam where two climbing paths meet.
func _join_banks(p:Grid):
	var queue:=PackedInt32Array()
	for j in _cursor:
		var i:=_ordered[j]&65535
		for side in Grid.DIR:
			var k:int=i+side
			if original[k]:p.height[i]=maxf(p.height[i],p.height[k]-STEP)
		queue.append(i)
	var head:=0
	while head<queue.size():
		var i:=queue[head]
		head+=1
		var minimum:=p.height[i]-STEP
		for side in Grid.DIR:
			var k:int=i+side
			if not mask[k] or p.water[k]>0. or p.height[k]>=minimum-.001:continue
			p.height[k]=minimum
			queue.append(k)

func widen(p:Grid,remaining:int):
	# Fill the area lost to colliders one reachable metre at a time. Avoid
	# opening an isolated pocket whose uncounted floor would overshoot.
	while remaining>0:
		var before:=remaining
		for j in range(_cursor,_ordered.size()):
			var i:=_ordered[j]&65535
			if not p.solid[i] or p.blocked[i]:continue
			var low:=INF
			var high:=-INF
			var island:=false
			for side in Grid.DIR:
				var k:int=i+side
				if p.seen[k]:
					low=minf(low,p.height[k])
					high=maxf(high,p.height[k])
				elif not p.solid[k] and not p.blocked[k] and p.water[k]==0.:island=true
			if island or not is_finite(low) or high-low>2.*STEP+.001:continue
			_open(p,i,clampf(_height(p,i),high-STEP,low+STEP))
			p.seen[i]=1
			remaining-=1
			if remaining==0:break
		if before==remaining:break
	for i in N*N:
		if not mask[i] or p.blocked[i] or p.water[i]>0.:continue
		if p.road[i]:
			if _rng.randf()<.11:p._addition("leaves",Grid.point(i),_rng.randf_range(.58,1.1))
			continue
		var edge:=false
		for side in Grid.DIR:
			if p.solid[i+side] or p.water[i+side]>0.:edge=true
		if _rng.randf()<(.67 if edge else .27):
			var decor:=["lily","fern","fern","stone","leaves","lily","leaves"]
			p._addition(decor[_rng.randi()%decor.size()],Grid.point(i),_rng.randf_range(.58,1.17))
	_ordered.clear()
	_field.clear()
