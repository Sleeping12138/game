extends "res://scripts/world/terraced_plan.gd"
## 月下血河. The hero faces up the middle pilgrims' stair. Coordinates of
## the three exits and the river stay fixed while the two outer loops vary.
const NORTH:=Vector2(-.70710678,.70710678)
const EAST:=Vector2(-.70710678,-.70710678)
const TREE:=Vector2(1.5,9.5)
const GATE:=Vector2(-10.,-1.4)
const GATE_YAW:=PI*.59
const POOL:=Vector2(-1.,-13.)
const BRIDGE:=Rect2(4.,-2.,8.,4.)
const POST_X:=2.4
const LAMP_X:=2.6
const WET:=[Vector2(2.,6.),Vector2(5.,5.5),Vector2(8.,2.),
	Vector2(8.,-1.),Vector2(6.5,-4.5),Vector2(3.,-7.),Vector2(1.,-9.5),POOL]
const SITES:={"master":Vector2(0,31),"shop":Vector2(-35,-27),"forge":Vector2(36,12),
	"cache_a":Vector2(-52,19),"cache_b":Vector2(42,47),"cache_c":Vector2(17,-57),
	"altar":Vector2(-33,53),"belfry":Vector2(3,72),"bend":Vector2(55,-26),
	"ford":Vector2(-16,-55),"grove":Vector2(-26,11)}
var hubs:={}
var river:=PackedFloat32Array()

func _init():
	biome="crimson"

static func local(u:float,v:float)->Vector2:
	return EAST*u+NORTH*v

func _way(a:Vector2,b:Vector2,r:float,bend:float):
	var steps:=ceili(a.distance_to(b)/1.3)
	var side:=a.direction_to(b).orthogonal()*bend
	for k in steps+1:
		var t:=float(k)/steps
		var c:=a.lerp(b,t)+side*sin(t*PI)
		_carve(c,r+sin(t*TAU)*1.1)
		for x in range(floori(c.x)-3,floori(c.x)+4):
			for z in range(floori(c.y)-3,floori(c.y)+4):
				if Vector2(x+.5,z+.5).distance_squared_to(c)<4.8:
					road[cell(x,z)]=160

func _paths():
	hubs.clear()
	river.resize(N*N)
	river.fill(-10.)
	_carve(Vector2.ZERO,20.)
	_carve(POOL+Vector2(0,-4),10.)
	# Keep a wide return path from the lower pool to the bridge approach.
	_way(POOL+Vector2(0,-7),Vector2(13.,-4.),6.8,-2.)
	for key in SITES:
		var p:Vector2=SITES[key]+Vector2(rng.randf_range(-4.,4.),rng.randf_range(-4.,4.))
		var at:=local(p.x,p.y).floor()+Vector2(.5,.5)
		hubs[key]=at
		_carve(at,rng.randf_range(11.8,15.7))
		_pad(at,5.)
	summit=hubs.belfry
	# Keep the established belfry clearing and the map's decoration stream.
	# Set the combat floor after smoothing, without cutting a wider island.
	_carve(summit,19.)
	_pad(summit,18.)
	# Follow the high road to the bell or loop behind the weeping tree.
	_way(Vector2.ZERO,hubs.master,8.,2.8)
	_way(GATE,hubs.forge,8.,-2.3)
	_way(Vector2(12,0),hubs.shop,8.5,2.)
	for path in [["shop","grove","cache_a","altar","belfry","cache_b","forge"],
			["shop","ford","cache_c","bend","forge"],["grove","master","cache_b"],
			["master","altar"],["master","belfry"]]:
		for k in path.size()-1:
			var a:Vector2=hubs[path[k]]
			var b:Vector2=hubs[path[k+1]]
			_way(a,b,rng.randf_range(6.5,9.),rng.randf_range(-8.,8.))
			if a.distance_to(b)>28. and rng.randf()<.83:
				var pool:=a.lerp(b,.5)+a.direction_to(b).orthogonal()*rng.randf_range(-10.,10.)
				if pool.length()>25.:
					_carve(pool,10.3)
					ponds.append([pool,rng.randf_range(3.2,6.1),a.direction_to(b)])
	for pond in ponds:
		# Some of the tributaries run alongside the trail, others fill a hollow.
		var spine:Vector2=pond[2]
		var origin:Vector2=pond[0]
		var axis:=spine*float(pond[1])
		_channel(origin-axis,origin+axis*.52,pond[1]*.63)
		_channel(origin,origin+axis+spine.orthogonal()*3.,pond[1]*.51)
	for k in WET.size()-1:
		_channel(WET[k],WET[k+1],1.72 if k==0 else 2.35)
	_channel(POOL,POOL,4.9)
	# Two rocky teeth split the lip into separate channels.
	for x in [-2,1,4]:
		river[cell(x,-9)]=-1.
	river[cell(4,-8)]=-1.
	river[cell(7,-4)]=-1.
	river[cell(4,6)]=-1.
	ponds.append([POOL,4.9])

func _channel(a:Vector2,b:Vector2,r:float):
	var box:=Rect2(a,Vector2.ZERO).expand(b).grow(r+1.)
	for z in range(floori(box.position.y),ceili(box.end.y)):
		for x in range(floori(box.position.x),ceili(box.end.x)):
			var p:=Vector2(x+.5,z+.5)
			var d:=p.distance_to(a if a==b else Geometry2D.get_closest_point_to_segment(p,a,b))
			var i:=cell(x,z)
			river[i]=maxf(river[i],r-d+.45*noise.get_noise_2d(3*x,3*z))

func _relief():
	for z in range(-100,100):
		for x in range(-100,100):
			var i:=cell(x,z)
			var p:=Vector2(x+.5,z+.5)
			var n:=noise.get_noise_2d(x,z)
			var f:=noise.get_noise_2d(2*x,2*z)
			var border:=distance[i]+n*3.5+f
			if border<0.:
				height[i]=maxf(6.4,7.8+floorf(n*4.+rng.randf_range(-1.,2.))*.46)
				continue
			solid[i]=0
			var u:=p.dot(EAST)
			var v:=p.dot(NORTH)
			var radius:=p.length()
			var outside:=smoothstep(12.,32.,radius)
			var rise:float=outside*(1.45+1.56*n+.88*f)+maxf(0.,5.-border)*.43
			if clear[i]:rise=1.04
			if radius<18.:
				# Quiet central disc, raised tree beds and a winding staircase.
				rise+=smoothstep(5.,15.,v)*(.98 if road[i] else 2.3+1.1*n)
				if x<=-5 and z>=-5 and z<3:
					rise=.26*clampf(floorf(-p.x)-3.,0.,5.)
					if z>=-4 and z<0:road[i]=160
				if radius<5.5:road[i]=160
				if v>4. and absf(u)<4. and road[i]:rise=STEP*clampf(floorf((maxf(-p.x,p.y)-4.)*.91),0.,6.)
				if TREE.distance_squared_to(p)<5.1:rise=.26
			if BRIDGE.has_point(p):
				road[i]=255
				rise=STEP*minf(3.,floorf(4.5-absf(p.x-8.)))
			elif river[i]>0. and not clear[i]:
				# Only the eastern sink is lower. A gently shoaling back bank
				# lets swimmers leave it on foot without jumping up the falls.
				var lower:=z< -9 and p.distance_to(POOL)<5.55
				waterline[i]=-1.44 if lower else 0.
				water[i]=minf(2.36,.16+floorf(1.15*river[i])*.47)
				if lower:water[i]=minf(2.25,.16+floorf(maxf(0.,4.9-p.distance_to(POOL)))*.52)
				height[i]=waterline[i]-water[i]
				road[i]=0
				continue
			height[i]=.14+STEP*clampf(roundf(rise/STEP),0.,16.)
	# Dry routes stay within auto-step tolerance. The arch and sinkhole
	# retain their vertical banks. Other banks can be climbed from water.
	for sweep in 2:
		for way in [1,-1]:
			for i in range(N+1,N*N-N-1) if way==1 else range(N*N-N-2,N,-1):
				if solid[i] or water[i]>0. or road[i]==255:continue
				for j in [i-way,i-way*N]:
					if water[j]>0.:
						if waterline[j]>-.35:height[i]=.14
						elif point(i).y< -14.:height[i]=-1.3
					else:height[i]=minf(height[i],height[j]+STEP)
	# The outer two metres previously sloped down to the pools.
	var court:=preload("res://scripts/world/boss_arena.gd").CRIMSON+1.1
	var bound:=ceili(court)
	var level:=height[index(summit)]
	for dz in range(-bound,bound+1):
		for dx in range(-bound,bound+1):
			var offset:=Vector2(dx,dz)
			if offset.length()>court:continue
			var i:=index(summit+offset)
			solid[i]=0
			height[i]=level
			water[i]=0.
			waterline[i]=0.
	# A ribbon belongs only to the upstream cell at each actual drop.
	for x in range(-6,6):
		var i:=cell(x,-9)
		if water[i]>0. and water[i-N]>0. and waterline[i-N]<-1.:
			cascades.append({"at":Vector3(x+.5,waterline[i-N],-9.04),"rise":-waterline[i-N],"facing":Vector3.FORWARD})

func _sites():
	for key in ["master","shop","forge","altar","cache_a","cache_b","cache_c"]:
		# The optional altar never consumes the stream used for terrain or props.
		if key=="altar" and rng.seed%4==0:continue
		var chest:bool=key.begins_with("cache")
		objects[key]={"kind":"chest" if chest else key,"pos":_xyz(hubs[key]),"used":false}
		if chest:objects[key].group=key

func _addition(kind:String,p:Vector2,s:=1.,yaw:=0.):
	additions.append({"kind":kind,"pos":_xyz(p),"scale":s,"seed":rng.randi(),"yaw":yaw})
	reserved[index(p)]=1

func _body(p:Vector2,r:float):
	var reach:=ceili(r+.65)
	for z in range(floori(p.y)-reach,floori(p.y)+reach+1):
		for x in range(floori(p.x)-reach,floori(p.x)+reach+1):
			if Vector2(x+.5,z+.5).distance_to(p)<r+.72:blocked[cell(x,z)]=1

func _tree(p:Vector2,s:float):
	_addition("maple",p,s,rng.randf()*TAU)
	_body(p,.55*s)
	for z in range(-3,4):
		for x in range(-3,4):
			if x*x+z*z<10:reserved[index(p)+x+N*z]=1

func _gate(p:Vector2,yaw:float):
	_addition("bell_gate",p,1.,yaw)
	for sign_x in [-1.,1.]:
		_body(p+Vector2(POST_X*sign_x,0.).rotated(-yaw),.32)
		_body(p+Vector2(LAMP_X*sign_x,1.45).rotated(-yaw),.44)

func _dress():
	_addition("god_tree",TREE,1.,PI*.75)
	_body(TREE,1.9)
	_gate(GATE,GATE_YAW)
	_gate(summit+NORTH*3.5,PI*.75)
	_addition("bridge",BRIDGE.get_center())
	_addition("veins",Vector2(-5.5,-9.5),1.35,PI*.36)
	_addition("veins",Vector2(-7.5,-10.5),.94,PI*.44)
	_addition("veins",Vector2(2.5,-18.5),.91,PI*.09)
	for pos in [Vector2(-3,12),Vector2(-7,15),Vector2(-12,13),Vector2(-15,5),Vector2(-18,-2),
			Vector2(-14,-8),Vector2(-12,-12),Vector2(7,12),Vector2(11,8),Vector2(14,5),Vector2(16,4)]:
		_tree(pos+Vector2(.5,.5),rng.randf_range(.93,1.24))
	for z in range(-96,97):
		for x in range(-96,97):
			var i:=cell(x,z)
			if solid[i] or water[i]>0. or clear[i] or road[i]==255:continue
			var p:=point(i)
			var near:=p.length_squared()<240.
			var foreground:=p.length_squared()<440. and absf(p.dot(EAST))<10. and p.dot(NORTH)<0.
			if not near and not foreground and not reserved[i] and not road[i] and rng.randf()<.076:
				_tree(p,rng.randf_range(.73,1.35))
			if blocked[i] or (near and (p.length()<4. or p.distance_to(GATE)<3.6)):continue
			if near and p.dot(NORTH)>4. and not road[i] and p.distance_to(GATE)>3.4:
				if rng.randf()<.55:
					_addition("fern" if rng.randf()<.72 else "stone",p,rng.randf_range(.96,1.67))
					continue
			var rim:=false
			for j in DIR:
				if solid[i+j] or water[i+j]>0.:rim=true
			if not near and rim and not reserved[i] and rng.randf()<.044:
				_addition("veins",p,rng.randf_range(.55,.9),rng.randf()*TAU)
			elif road[i] or (near and p.length()<5.4):
				if rng.randf()<.13:_addition("leaves",p,rng.randf_range(.6,1.))
			elif rng.randf()<(.74 if rim else .34):
				var choices:=["lily","fern","fern","fern","leaves","stone","stone","fern","leaves","fern","fern","fern"]
				_addition(choices[rng.randi()%choices.size()],p,rng.randf_range(.55,1.16))
	for pos in [Vector2(-1.5,-8.5),Vector2(1.5,-8.5),Vector2(4.5,-8.5),Vector2(7.5,-3.5),Vector2(4.5,6.5)]:
		_addition("stone",pos,rng.randf_range(1.4,1.8))
	for a in [[-5,6],[-4,5],[-8,2],[-10,1],[-2,7],[5,5],[8,0],[5,-4],[-9,-9],[-10,7]]:
		var p:=local(a[0],a[1]).floor()+Vector2(.5,.5)
		if not water[index(p)] and road[index(p)]!=255 and p.distance_to(GATE)>3.35:_addition("lily",p,.92)
	# Keep the tangled roots solid without blocking the small trailing tips.
	# Mark them last so a change to the collider cannot reshuffle decoration.
	for a in additions:
		if a.kind=="veins":_body(Vector2(a.pos.x,a.pos.z),1.13*a.scale)

# Preserve the seed's original, validated court, then double connected dry
# ground, excluding water, cliff tops, solid roots and inaccessible pockets.
var outer:=preload("res://scripts/world/crimson/perimeter.gd").new()

func _check()->bool:
	if not super._check():return false
	var before:int=metrics.walkable
	outer.carve(self,hubs,before)
	seen.fill(0)
	if not super._check():return false
	outer.widen(self,2*before-metrics.walkable)
	seen.fill(0)
	if not super._check():return false
	metrics.inner_walkable=before
	metrics.ok=metrics.walkable==2*before
	return metrics.ok

func generate(seed_value:int)->Dictionary:
	var layout:=super.generate(seed_value)
	if not layout.is_empty():
		layout.court_expansion=1
		layout.outer_road=outer.bends.duplicate()
	return layout
