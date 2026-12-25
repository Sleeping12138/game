extends "res://scripts/world/terraced_generator.gd"
## Expand the map in metres, never the physical scale of a step or a prop.
const EXPANDED_VERSION:=4
const PARCEL_RADIUS:=17
const HALF:=PARCEL_RADIUS*TILE+BORDER
const N:=HALF*2
const DIR:=[1,-1,N,-N]

func _parcel_radius()->int:return PARCEL_RADIUS

static func cell(x:int,z:int)->int:
	return (z+HALF)*N+x+HALF

static func index(p:Vector2)->int:
	return cell(floori(p.x),floori(p.y))

@warning_ignore("integer_division")
static func point(i:int)->Vector2:
	return Vector2(i%N-HALF+.5,i/N-HALF+.5)

const FRONT:=Vector2(-.898794,.438371)
const RIGHT:=Vector2(-.438371,-.898794)
const HUB_POOL:=Vector2(9.5,2.5)

const River=preload("res://scripts/world/azure/river.gd")
var rivers:Array=[]
var sink:Vector2
var regions:Dictionary
const Hollows=preload("hollows.gd")
var hollows:Array
var mine:Vector2
var grove:Vector2
var lode:Vector2
const Relics=preload("relics.gd")
const BODIES={"crystal":Vector2(.69,2.48),"canopy":Vector2(.65,2.9),
	"amethyst":Vector2(1.,3.3),"spire":Vector2(.87,2.9)}
# One physical footprint for map validation, streamed actors and navigation.
static func shapes(a:Dictionary)->Array:
	if a.kind in ["mine","heart"]:
		var result:=[]
		for o in Relics.obstacles(a.kind):
			result.append([a.pos+Vector3(o[0].x,0.,o[0].y),o[1],o[2]])
		return result
	if not BODIES.has(a.kind) or (a.kind=="crystal" and a.scale<=.48):return []
	var shape:Vector2=BODIES[a.kind]*a.scale
	return [[a.pos,shape.x,shape.y]]

func generate(seed_value:int)->Dictionary:
	var result:=super(seed_value)
	if result.is_empty():return {}
	result.cave_version=EXPANDED_VERSION
	result.rivers=rivers
	result.sink=sink
	result.regions=regions
	result.hollows=hollows
	return result

# Use the ordinary seed retry if a rare layout cannot fit both dry
# galleries or a safe approach to each of the six breakables.
func _check()->bool:
	if not super():return false
	metrics.ok=false
	if metrics.walkable<24000 or hollows.size()!=2:return false
	for pocket in hollows:
		var p:Vector3=pocket.prize
		if not seen[index(Vector2(p.x,p.z))]:return false
	for kind in ["dew_cap","supply","ore_bloom"]:
		if not objects.has(kind+"_a") or not objects.has(kind+"_b"):return false
	metrics.ok=true
	return true

func _init():
	biome="azure"

# Radii, passage widths and spans grow by approximately sqrt(2). Keep
# the entry camera, combat footprints and the bank of the deep pool fixed.
func _paths():
	# The arrival lagoon is a hand-composed landmark in the starting camera.
	_carve(Vector2.ZERO,22.)
	_carve(-FRONT*16.,13.5)
	for k in 8:
		var angle:=k*PI*.25+rng.randf_range(-.091,.091)
		var dir:=FRONT.rotated(angle)
		var p:Vector2=(dir*rng.randf_range(88.,108.)).floor()+Vector2(.5,.5)
		anchors.append(p)
		_carve(p,rng.randf_range(17.,25.5))
		_pad(p,4.3)
		if k%2==0:
			_pass(Vector2.ZERO,p,rng.randf_range(8.5,13.5))
		else:
			var c:=p*.62+dir.orthogonal()*rng.randf_range(-9.,9.)
			_carve(c,rng.randf_range(14.8,21.2))
			_pass(c,p,rng.randf_range(7.8,9.9))
			_pass(c,anchors[k-1]*.57,7.8)
			if rng.randf()<.6: _pass(c,Vector2.ZERO,8.9)
			var pool:=c+dir.orthogonal()*rng.randf_range(-4.,4.)
			ponds.append([pool,rng.randf_range(6.6,9.9),rng.randf_range(.73,1.17)])
	for k in 8:
		var p:=anchors[k]
		var q:=anchors[(k+1)%8]
		_pass(p,q,rng.randf_range(7.9,12.7))
		var bend:Vector2=p.lerp(q,rng.randf_range(.35,.68))
		_carve(bend,rng.randf_range(14.1,21.2))
		if rng.randf()<.88: ponds.append([bend,rng.randf_range(5.1,9.8),rng.randf_range(.66,1.12)])
	# The route to the travelling master runs behind the starting shelf.
	var mentor:=(-FRONT*30.).floor()+Vector2(.5,.5)
	_carve(mentor,8.)
	_pad(mentor,4.)
	summit=anchors[0]
	_carve(summit,24.)
	_pad(summit,12.1)
	mine=point(index(anchors[2]-anchors[2].normalized()*23.))
	grove=point(index(anchors[6]*.615+FRONT*4.))
	lode=point(index(anchors[1]*.815))
	for center in [mine,grove,lode]:_carve(center,21.8)
	# A level crosscut on the entrance side of the old, parked ore cart.
	# Keep the new line clear of the timber posts and the blacksmith.
	for s in [-8.,0.,8.]:_carve(mine+Vector2(s,14.),8.)
	_pad(mine,11.4)
	_pad(grove,3.1)
	_pad(lode,5.3)
	_pad(grove,4.2)
	for x in range(-11,12):
		for z in range(9,20):clear[index(mine+Vector2(x,z))]=1
	ponds.push_front([HUB_POOL,5.68,.94])
	# The third inner bend always lies on the southwest spoke. Keep the
	# source composed for the entry camera, then vary the valley per seed.
	sink=anchors[5]*.775
	var bend:=Vector2(ponds[3][0]).lerp(sink*.69,.42)
	ponds[3]=[bend,7.5,.88]
	ponds.append([sink,9.85,.90])
	rivers=River.make(HUB_POOL,sink,bend)
	River.open_valley(self,rivers)
	# Broken ring of shallows under the rear walls of the heart chamber.
	# There are always dry gaps in front and on both flanks.
	for sign_x:float in [-1.,1.]:
		var at:=summit+FRONT*9.8+RIGHT*sign_x*9.9
		ponds.append([at,4.54,.97])
	regions={
		"entry":{"title":"幽蓝浅滩","center":Vector2.ZERO,"view":Vector2.ZERO},
		"grove":{"title":"荧光菌林","center":grove,"view":grove},
		"mine":{"title":"废弃矿场","center":mine,"view":mine-FRONT*3.3},
		"lode":{"title":"紫晶矿脉","center":lode,"view":lode},
		"sink":{"title":"无底深潭","center":sink,"view":sink-FRONT*11.2},
		"heart":{"title":"晶核大厅","center":summit,"view":summit-FRONT*2.85}
	}
	_pad(Vector2.ZERO,3.35)

func _relief():
	for z in range(1-HALF,HALF-1):
		for x in range(1-HALF,HALF-1):
			var i:=cell(x,z)
			var p:=Vector2(x+.5,z+.5)
			var n:=noise.get_noise_2d(x,z)
			var fine:=noise.get_noise_2d(2.3*x,2.3*z)
			var span:=distance[i]+n*3.4+.95*fine
			var u:=p.dot(RIGHT)
			var v:=p.dot(FRONT)
			# Fractured basalt fins enclose the twin falls and quartz outcrop.
			if v>0. and v<26.:
				span=minf(span,(p-Vector2(-9.5,17.5)).length()-6.3+fine)
				span=minf(span,(p-Vector2(-15.5,15.7)).length()-6.25+fine)
				span=minf(span,(p-Vector2(-17.,-7.)).length()-6.4+fine)
			if x>=-7 and x<=-4 and z>=13 and z<=16:span=-1.
			if x>=-3 and x<=0 and z>=12 and z<=14:span=1.
			if x>=-12 and x<=-10 and z>=11 and z<=14:span=-1.
			if x>=-12 and x<=-10 and z>=8 and z<=10:span=2.
			if span<0.:
				solid[i]=1
				height[i]=8.+floorf((n+.44)*3.+rng.randf()*2.6)*.55
				continue
			solid[i]=0
			var high:=smoothstep(19.,47.,p.length())
			var elevation:=.14+high*(1.45+2.5*n+.73*fine)
			elevation+=maxf(0.,6.-span)*.29
			if v>0. and v<22.:
				elevation+=maxf(0.,absf(u)-6.)*.14*smoothstep(0.,7.,v)
			if v>0. and v<22. and u<0.:
				elevation*=.56
				elevation+=fine*.25
			if p.distance_squared_to(Vector2(-3.,13.5))<7.:elevation=.4
			if p.distance_squared_to(Vector2(-10.5,10.))<4.5:elevation=.66
			if clear[i]:
				elevation=.14 if p.length()<4. or p.distance_squared_to(mine)<132. or p.distance_squared_to(summit)<148. else 1.18
			# The approach between the first two buttresses is a worn ramp.
			if v>5. and v<23. and absf(u-.045*v)<2.7:
				elevation=.14+smoothstep(10.,23.,v)*.83
			height[i]=.14+STEP*clampf(roundf((elevation-.14)/STEP),0.,15.)
	# Preserve a dry ring, a shallow stone lip and a stepped swimmable basin.
	for params in ponds:
		var p:Vector2=params[0]
		var r:float=params[1]
		var scale_y:float=params[2]
		var ext:=ceili(r*1.36)+3
		for z in range(floori(p.y)-ext,floori(p.y)+ext):
			for x in range(floori(p.x)-ext,floori(p.x)+ext):
				var i:=cell(x,z)
				if solid[i] or clear[i]: continue
				var delta:=Vector2(x+.5,z+.5)-p
				delta.y/=scale_y
				var f:=r-delta.length()+noise.get_noise_2d(x*2.5,z*2.5)*.77
				if f<=0.: continue
				var depth:=minf(3.45,River.SHOAL+floorf(f*1.38)*River.TREAD)
				water[i]=maxf(water[i],depth)
				height[i]=-water[i]
	# Lower the rail bed before smoothing nearby rock so new doorways
	# inherit an approach compatible with the fixed floor of the mine.
	for dz in range(11,18):
		for dx in range(-9,10):
			var i:=index(mine)+dx+N*dz
			if not solid[i] and not water[i]:height[i]=minf(height[i],.14+STEP)
	# A shelf by the outer bank leaves room for a crab to run parallel to
	# the water. Keep the opposite (swimming) approach open.
	for dz in range(-6,7):
		for dx in range(10,17):
			var i:=index(sink)+dx+N*dz
			solid[i]=0
			water[i]=0.
			height[i]=.14
			clear[i]=1
	River.cut(self,rivers)
	# A two-sweep envelope limits dry shore and shelf steps. Sheer rock
	# stays solid, deep water uses the controller's existing bank reach.
	for pass_id in 2:
		for dir in [1,-1]:
			for i in range(N+1,N*N-N-1) if dir==1 else range(N*N-N-2,N,-1):
				if solid[i] or water[i]>0.: continue
				for j in [i-dir,i-dir*N,i-dir*(N+1),i-dir*(N-1)]:
					height[i]=minf(height[i],.14 if water[j]>0. else height[j]+STEP)
	for at in [Vector2(-3.5,13.5),Vector2(-10.5,11.5)]:
		_fall(at,true)
	# Locate outlets at actual wall boundaries and provide a lip at their feet.
	for p in anchors:
		_fall(p+p.normalized()*18.,false)

func _fall(target:Vector2,front:bool):
	var best:=INF
	var cell_id:=-1
	var side:=0
	for z in range(floori(target.y)-9,floori(target.y)+10):
		for x in range(floori(target.x)-9,floori(target.x)+10):
			var i:=cell(x,z)
			if not solid[i]:continue
			for j in DIR:
				if (front and j not in [1,-N]) or solid[i+j] or solid[i+j*2] or (not front and water[i+j]>0.) or clear[i+j]: continue
				var cost:=point(i).distance_squared_to(target)
				if cost>=best: continue
				best=cost
				cell_id=i
				side=j
	if cell_id<0: return
	var from:=point(cell_id)
	var outward:=point(cell_id+side)-from
	var foot:=from+outward*.6
	var h:=height[cell_id+side]
	cascades.append({"at":Vector3(foot.x,h,foot.y),"surface":maxf(0.,h),"rise":minf(height[cell_id]-maxf(h,0.)-.1,(5.25 if target.x>-5. else 3.65) if front else 5.),"facing":Vector3(outward.x,0,outward.y)})
	for x in [-1,0,1]:
		for z in [-1,0,1]:reserved[cell_id+side+x+z*N]=1

func _sites():
	var master:=(-FRONT*30.).floor()+Vector2(.5,.5)
	var spots:={"master":master,"shop":anchors[6],"forge":anchors[2],"cache_a":anchors[1],"cache_b":anchors[4],"cache_c":anchors[7]}
	if rng.randf()<.68:
		var altar:=anchors[3 if rng.randf()<.5 else 5]
		if altar.distance_to(sink+Vector2(12.,0.))<14.:altar=anchors[3]
		spots.altar=altar
	for id in spots:
		var p:Vector2=spots[id]
		var chest:bool=id.begins_with("cache")
		objects[id]={"kind":"chest" if chest else id,"pos":_xyz(p),"used":false}
		if chest: objects[id].group=id
	hollows=Hollows.carve(self)

func _prop(kind:String,p:Vector2,s:float,force:=false):
	var i:=index(p)
	if solid[i] or water[i]>0. or (not force and (clear[i] or reserved[i])):return
	var obj:={"kind":kind,"pos":_xyz(p),"scale":s}
	var forms:=shapes(obj)
	for form in forms:
		var origin:Vector3=form[0]
		var center:=index(Vector2(origin.x,origin.z))
		var r:=ceili(form[1]+.45)
		for dz in range(-r,r+1):
			for dx in range(-r,r+1):
				var j:=center+dx+dz*N
				if point(j).distance_squared_to(Vector2(origin.x,origin.z))>(form[1]+.41)**2:continue
				if not force and (reserved[j] or clear[j] or water[j]>0. or blocked[j]):return
				if not force and not solid[j] and absf(height[j]-height[i])>.27:return
	for form in forms:
		var origin:Vector3=form[0]
		var pos:=Vector2(origin.x,origin.z)
		var center:=index(pos)
		var r:=ceili(form[1]+.42)
		for dz in range(-r,r+1):
			for dx in range(-r,r+1):
				var j:=center+dx+dz*N
				if point(j).distance_squared_to(pos)<=(form[1]+.41)**2:blocked[j]=1
	for j in DIR: reserved[i+j]=1
	reserved[i]=1
	obj.seed=rng.randi()
	additions.append(obj)

# Seat a feature on actual dry ground near the bank even when the noise
# profile or another pool has moved its ideal position into the water.
func _cluster(kind:String,origin:Vector2,size:float):
	for r in 5:
		for dz in range(-r,r+1):
			for dx in range(-r,r+1):
				if maxi(absi(dx),absi(dz))!=r:continue
				var j:=index(origin)+dx+N*dz
				if solid[j] or clear[j] or water[j]>0. or reserved[j] or blocked[j]:continue
				var shore:=point(j)-sink
				if shore.x>7. and absf(shore.y)<7.5:continue
				if point(j).distance_to(lode)<7.8:continue
				if point(j).distance_to(mine+Vector2(0,14))<13. and point(j).y>=mine.y+7.:continue
				var at:=point(j)
				var free:=true
				for site in [grove,lode,regions.sink.view]:
					if at.distance_to(site)<3.35:free=false
				for a in additions:
					if a.kind==kind and Vector2(a.pos.x,a.pos.z).distance_to(at)<3.98:free=false
				if not free:continue
				var count:=additions.size()
				_prop(kind,at,size)
				if additions.size()>count:return

func _landmarks():
	_prop("heart",summit,1.,true)
	_prop("mine",mine,1.,true)
	# In each alcove keep a low central corridor between tall silhouette groups.
	for a in [[-7.2,1.3,1.14],[-4.4,6.,1.41],[1.5,8.8,.95],[6.,4.3,1.32],
			[8.7,-.94,.92],[-10.2,-5.2,.81],[11.,7.4,1.15],[-8.3,10.3,.86]]:
		_cluster("canopy",grove+RIGHT*a[0]+FRONT*a[1],a[2])
	for a in [[-7.35,2.,.94],[-3.1,7.,1.27],[2.5,8.9,1.56],[7.15,3.,1.08],
			[-9.,-4.,.74],[9.,-3.,.87],[10.,8.,.83]]:
		_cluster("amethyst",lode+RIGHT*a[0]+FRONT*a[1],a[2])
	for i in 12:
		var ray:=FRONT.rotated(i*TAU/12.)
		if ray.dot(-FRONT)>.79:continue
		_cluster("spire",sink+ray*(10.7+sin(i*1.68)),1.08+.44*cos(i*1.67))
	for side in [-1.,1.]:
		_cluster("spire",sink-FRONT*10.5+RIGHT*side*8.9,.92)
		_cluster("amethyst",summit+FRONT*4.2+RIGHT*side*12.6,1.03)
		_cluster("spire",mine+FRONT*9.4+RIGHT*side*8.6,1.17)

func _ecology(p:Vector2,rim:bool)->String:
	var mist:=noise.get_noise_2d(p.x-93.,p.y+132.)
	var u:=p.dot(RIGHT)
	var v:=p.dot(FRONT)
	if p.length()<20.:return "entry"
	if p.distance_to(summit)<32.+mist*5.:return "heart"
	if p.distance_to(sink)<33.+mist*6. or v< -32. and u<13.:return "sink"
	if p.distance_to(grove)<32.+mist*5. or u< -21. and v> -20.:return "grove"
	if p.distance_to(mine)<30.+mist*4. or u>17. and v<6.:return "mine"
	if p.distance_to(lode)<34.+mist*5. or v>27. and u>1.:return "lode"
	if rim and u<0.:return "grove"
	return "entry"

const ECOLOGY={
	"grove":["fern","mushroom","tube","mushroom","fern","mushroom","coral","fern","canopy"],
	"lode":["stone","tube","amethyst","crystal","stone","tube","crystal","fern","amethyst"],
	"mine":["stone","tube","stone","crystal","stone","fern","tube","crystal"],
	"sink":["stone","fern","spire","tube","stone","fern","spire","crystal"],
	"heart":["crystal","stone","amethyst","fern","tube","crystal"],
	"entry":["stone","fern","fern","fern","mushroom","tube","coral","fern","crystal","tube"]
}

func _dress():
	for a in [["crystal",7.65,5.15,1.14],["crystal",6.6,11,.47],["crystal",-6,18,.44],
			["mushroom",10.8,-2.7,1.18],["coral",-12.9,2.6,1.32],["coral",-4.95,4.65,1.07],["coral",-3.1,11.65,.8],["fern",-6.1,.4,.96],["coral",-12.,-3.6,1.14],
			["tube",7,-10,1.24],["star",3,-8,.94],["star",-9,1,.89],["tube",-5,4,1.],
			["fern",8.,-5,1.2],["fern",-9,9,1.19],["fern",4,-7,.9],["tube",-14,8,1.2],
			["fern",9.75,5.7,1.2],["fern",10.4,1.2,1.],["fern",-8.,8.,1.4],["fern",-3.,-4.,.92],
			["tube",4.,-11.,1.44],["crystal",-12.,6.,.42],["fern",4.8,10.2,1.2],["fern",6.7,3.1,1.17],["fern",-8.1,11.8,1.3],
			["fern",10.,-4.6,1.],["fern",7.,-9.6,1.4],["tube",-12.1,-2.,1.25]]:
		_prop(a[0],(RIGHT*a[1]+FRONT*a[2]).floor()+Vector2(.5,.5),a[3],true)
	_landmarks()
	Hollows.place(self)
	for z in range(4-HALF,HALF-3):
		for x in range(4-HALF,HALF-3):
			var i:=cell(x,z)
			if solid[i] or water[i]>0. or clear[i] or reserved[i] or blocked[i]:continue
			var p:=point(i)
			if p.length_squared()<350. and absf(p.dot(RIGHT))<6.6:continue
			var rim:=false
			for j in DIR:
				if solid[i+j] or water[i+j]>0.:rim=true
			var area:=_ecology(p,rim)
			var chance:=.43 if rim else .078
			if area=="grove":chance*=1.36
			elif area in ["mine","sink"]:chance*=.74
			if rng.randf()>chance:continue
			var types:Array=ECOLOGY[area]
			var kind:String=types[rng.randi()%types.size()]
			var s:=rng.randf_range(.57,1.16)
			if kind in ["canopy","amethyst","spire"]:
				if not rim or p.distance_to(regions[area].center)<14. or p.length()<25.:kind="fern" if area=="grove" else "stone"
				else:s*=.84
			if kind=="crystal" and not rim:s*=.56
			if p.length_squared()<406.:
				s*=.63
				if kind in ["crystal","mushroom"]:kind="fern" if rim else "stone"
			var axis:=summit.normalized()
			var ahead:=p.dot(axis)
			if ahead>0. and ahead<summit.length() and absf(p.dot(axis.orthogonal()))<2.35:continue
			if p.distance_to(regions.sink.view)<3.4:continue
			_prop(kind,p,s)
