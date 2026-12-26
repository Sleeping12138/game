extends RefCounted
## v7. The persistent unit is a parcel, the working lattice is global. There is
## no edit API. Terrain, encounter and vegetation streams never consume each other.
const Settings:=preload("res://scripts/world/terrain_settings.gd")
const N:=Settings.GRID_SIZE
const MID:=N >> 1
const DIR:=[1,N,-1,-N]
const AROUND:=[-N-1,-N,-N+1,-1,1,N-1,N,N+1]
const EMPTY:=-99.
const Deck=preload("res://scripts/world/watershed.gd").DECK
var cfg:Dictionary
var layer:Dictionary
var rng:=RandomNumberGenerator.new()
var hills:=FastNoiseLite.new()
var ridge:=FastNoiseLite.new()
var detail:=FastNoiseLite.new()
var h:=PackedFloat32Array()
var base:=PackedFloat32Array()
var water:=PackedFloat32Array()
var wet:=PackedByteArray()
var deck:=PackedByteArray()
var land:=PackedByteArray()
var editable:=PackedByteArray()
var plain:=PackedByteArray()
var cliff:=PackedByteArray()
var path:=PackedByteArray()
var shade:=PackedByteArray()
var rock:=PackedByteArray()
var apron:=PackedByteArray()
var blocked:=PackedByteArray()
var dist:=PackedInt32Array()
var prev:=PackedInt32Array()
var cells:=PackedInt32Array()
var origins:={}
var gates:=PackedInt32Array()
var step:float
var span:float
var repairs:=0
var lookout:=-1
var start:=0
var basin:=-1

static func idx(x:int,z:int) -> int:
	return (z+MID)*N+x+MID

static func at(p:Vector3) -> int:
	return idx(floori(p.x),floori(p.z))

static func x_of(i:int) -> int: return i%N-MID
@warning_ignore("integer_division")
static func z_of(i:int) -> int: return i/N-MID

func pos(i:int) -> Vector3:
	return Vector3(x_of(i)+.5,h[i],z_of(i)+.5)

func prepare(layout:Dictionary,options:Dictionary):
	layer=layout
	cfg=options
	rng.seed=int(layout.tiles[0].seed)^0x7839e2
	for noise in [hills,ridge,detail]:
		noise.seed=rng.randi()>>1
		noise.fractal_octaves=3
		noise.fractal_gain=.38
	hills.frequency=cfg.hill_frequency
	ridge.frequency=cfg.mountain_frequency
	detail.frequency=.147
	step=minf(cfg.height_step,cfg.auto_step_height-.005)
	span=cfg.height_step
	start=idx(0,0)
	h.resize(N*N)
	h.fill(EMPTY)
	water.resize(N*N)
	water.fill(cfg.water_level)
	for mask in [wet,deck,land,editable,plain,cliff,path,shade,rock,blocked,apron]:
		mask.resize(N*N)
	for t in layout.tiles:
		if not t.has("cell"): continue
		var ox:=roundi(t.pos.x)-4
		var oz:=roundi(t.pos.z)-4
		var terrain:bool=t.has("heights")
		origins[t.cell]=t
		for z in 8:
			for x in 8:
				var i:=idx(ox+x,oz+z)
				cells.append(i)
				land[i]=1
				if terrain:
					editable[i]=1
					var j:=(z+1)*10+x+1
					wet[i]=int(t.depth[j]>0.)
					deck[i]=int(Deck.has_point(Vector2(ox+x+.5,oz+z+.5)))
					h[i]=maxf(0.,-.52-t.depth[j])
				else:
					h[i]=t.pos.y+Vector2(x-3.5,z-3.5).dot(t.grade)
					plain[i]=1
					if t.kind in ["hidden","boss","high","stairs","ramp"]: blocked[i]=1
					if t.kind=="bridge":
						var lateral:=absf(x-3.5) if t.axis.y else absf(z-3.5)
						if lateral>1.:blocked[i]=1
	# Fit the slopes to the new seal before computing climbable routes.
	# The outer row is reserved for the wide navigation capsule.
	var pad:=preload("res://scripts/world/boss_arena.gd").FOREST_PAD
	var shrine:=at(layer.boss)
	for z in range(-pad,pad):
		for x in range(-pad,pad):
			var i:=shrine+x+N*z
			if not editable[i]:continue
			apron[i]=1
			plain[i]=1
			wet[i]=0
	# Keep the exit clearing free of trees and route repairs.
	for z in range(-8,8):
		for x in range(-8,8): blocked[at(layer.boss)+x+N*z]=1
	for link in layout.links:
		var t=layout.tiles[link[0]]
		if layout.tiles[link[1]].kind=="platform" and t.has("cell"):
			gates.append(at(t.pos))
	for t in layout.tiles:
		if t.has("axis"):
			# The two old fissure crossings and the ruined stairways need
			# enough straight run-up on both ends, even next to a lake.
			var along:=Vector3(t.axis.x,0,t.axis.y)
			var lateral:=Vector3(t.axis.y,0,t.axis.x)
			for a in range(-9,9):
				if a>=-4 and a<4:continue
				for b in range(-2,2):
					var j:=at(t.pos+along*(a+.5)+lateral*(b+.5))
					if editable[j]:
						plain[j]=1
						apron[j]=1
						wet[j]=0
		if t.get("kind")=="hidden":
			# Include the wall's outside half and the two pilasters before
			# testing access. The hero must be able to reach the attack side.
			gates.append(at(t.pos-t.normal*5.5))
			var side:=Vector3(t.normal.z,0,t.normal.x)
			for j in range(-5,5):
				blocked[at(t.pos-t.normal*4.5+side*(j+.5))]=1
		for q in t.get("remnants",[]):
			var p:Vector3=t.pos+q
			for dz in range(-2,3):
				for dx in range(-2,3):
					var i:=at(p)+dx+N*dz
					plain[i]=1
					wet[i]=0
					if absf(x_of(i)+.5-p.x)<1. and absf(z_of(i)+.5-p.z)<1.:blocked[i]=1
	for i in cells:
		if not editable[i]:continue
		var x:=x_of(i)
		var z:=z_of(i)
		if (maxf(absf(x+.5),absf(z+.5))<4.1 or (x>=-2 and x<=4 and z in [3,14])):
			plain[i]=1
			wet[i]=0
		for delta in AROUND:
			if land[i+delta] and not editable[i+delta]:
				plain[i]=1
				wet[i]=0
				break

# Chebyshev clearance from water, critical pads and the void, in metres.
func clearances():
	dist.resize(N*N)
	dist.fill(0)
	for i in cells:
		if editable[i] and not wet[i] and not plain[i] and not deck[i]:
			dist[i]=128
	for z in range(1,N-1):
		var i:=z*N+1
		for x in range(1,N-1):
			if dist[i]:
				dist[i]=1+mini(mini(dist[i-1],dist[i-N]),mini(dist[i-N+1],dist[i-N-1]))
			i+=1
	for z in range(N-2,0,-1):
		var i:=z*N+N-2
		for x in range(N-2,0,-1):
			if dist[i]:
				dist[i]=mini(dist[i],1+mini(mini(dist[i+1],dist[i+N]),mini(dist[i+N+1],dist[i+N-1])))
			i-=1

func _pools():
	if cfg.lake_density<=0.:return
	# Pick a fully contained upland bowl before growing the rocky massifs.
	var best:=-INF
	for i in cells:
		if dist[i]<8 or (x_of(i)*x_of(i)+z_of(i)*z_of(i))<32*32:continue
		var score:=h[i]+hills.get_noise_2d(x_of(i),z_of(i))*1.7+minf(11,dist[i])*.15
		if score>best:
			best=score
			basin=i
	if basin<0:return
	var level:=step*maxi(1,mini(roundi(1.45/step),floori((dist[basin]-5)*.65)))-.1
	for z in range(-8,9):
		for x in range(-8,9):
			var i:=basin+x+z*N
			var d:=Vector2(x,z*1.35).length()+detail.get_noise_2d(x,z)*1.3
			if d>=6. or plain[i] or not editable[i]:continue
			if d<2.2+cfg.lake_density:
				wet[i]=1
				water[i]=level
			else:
				h[i]=maxf(h[i],level+.65)
				water[i]=level
	# A few irregular puddles sit in separate depressions.
	for j in roundi(cfg.lake_density*4.):
		for attempt in 40:
			var i:=cells[rng.randi_range(0,cells.size()-1)]
			if dist[i]<4 or h[i]>1.3 or pos(i).length()<22. or pos(i).distance_to(pos(basin))<13.: continue
			for k in [0,1,N,N+1,-1]:
				wet[i+k]=1
			break

func _valleys():
	clearances()
	_pools()
	for i in cells:
		if not editable[i]:continue
		var x:=x_of(i)
		var z:=z_of(i)
		# River flows west to east with a stationary ford. Dry terrain near the
		# surface is graded along the same contour, including both chunk edges.
		if water[i]<0.:
			water[i]=minf(-.21,cfg.water_level-.06*roundf(signf(x)*maxf(0.,absf(x)-14.)/7.5))
		if plain[i]:
			h[i]=0.
			continue
		if wet[i]:
			var bank:=false
			for d in DIR:
				if not wet[i+d]:
					bank=true
					break
			var bed:=water[i]-(.08 if bank else .44)
			h[i]=maxf(cfg.min_height,floorf(bed/step)*step)
			continue
		var u:=hills.get_noise_2d(x,z)
		var w:=ridge.get_noise_2d(x-45,z+51)
		var height:float=(h[i]*.72+maxf(0.,u*3.2+w*1.3+.65))*cfg.terrain_amplitude
		height*=smoothstep(cfg.flat_area_ratio-.36,cfg.flat_area_ratio+.20,w*.5+.53)
		if x*x+z*z<460:
			var bluff:=maxf(0.,4.65-.35*Vector2(x+12.,z+5.).length())
			height=maxf(height,bluff*minf(1.,cfg.terrain_amplitude))
		h[i]=snappedf(clampf(height,0.,cfg.max_height),step)
		if water[i]>0.:h[i]=maxf(h[i],ceilf(water[i]/step)*step)
	# An exact Manhattan lower envelope gives broad, organically stepped
	# approach slopes. Cliff geometry is added after this pass, never smoothed.
	for direction in [1,-1]:
		var k:int=direction
		var first:=1 if k==1 else N-2
		var last:=N-1 if k==1 else 0
		for z in range(first,last,k):
			var i:=z*N+first
			for x in range(first,last,k):
				if editable[i] and not plain[i]:
					if editable[i-k]:h[i]=minf(h[i],h[i-k]+step)
					if editable[i-N*k]:h[i]=minf(h[i],h[i-N*k]+step)
				i+=k
	for i in cells:
		if not editable[i]: continue
		var x:=x_of(i)
		var z:=z_of(i)
		var q:=Vector2(x+.5,z+.5)
		var off:=(q-q.clamp(Deck.position+Vector2.ONE*.5,Deck.end-Vector2.ONE*.5)).abs()
		if off.x+off.y<7.:
			h[i]=maxf(h[i],-step*(off.x+off.y))
			if deck[i]:
				wet[i]=int(z>=5 and z<=12)
				h[i]=0.
		if not deck[i]:
			if x in [-1,3] and z>=6 and z<=11:
				h[i]=floorf((water[i]-.024)/step)*step
			wet[i]=int(h[i]<water[i]-.006)
			if not wet[i] and h[i]<water[i]+.04: h[i]=water[i]+.04
		if plain[i]: h[i]=0.
	base=h.duplicate()
	clearances()

func _site(avoid:Array, min_radius:int, near_spawn:bool) -> int:
	var best:=-INF
	var choice:=-1
	for t in origins.values():
		if not t.has("heights"):continue
		var i:=at(t.pos)
		if dist[i]<min_radius or t.pos.length()<26.:continue
		var separation:=100.
		for other:int in avoid:
			separation=minf(separation,pos(i).distance_to(pos(other)))
		if separation<32.:continue
		var v:=minf(dist[i],18.)+ridge.get_noise_2d(t.pos.x,t.pos.z)*4.
		if near_spawn: v-=absf(t.pos.length()-35.)*.33
		else: v+=separation*.046
		if v>best:
			best=v
			choice=i
	return choice

func _massif(center:int,ordinal:int):
	var peak:float=cfg.mountain_height*(1. if ordinal==0 else rng.randf_range(.37,.80))
	var radius:float=clampf(16.+peak*.28,15.,39.)*rng.randf_range(.91,1.1)
	var angle:=rng.randf_range(0.,TAU)
	var c:=Vector2(x_of(center),z_of(center))
	var width:float=cfg.terrace_width
	var pitch:float=cfg.cell_size
	var reach:=ceili(radius*1.4)
	for z in range(maxi(-MID+2,int(c.y)-reach),mini(MID-2,int(c.y)+reach)):
		for x in range(maxi(-MID+2,int(c.x)-reach),mini(MID-2,int(c.x)+reach)):
			var i:=idx(x,z)
			if dist[i]<3 or x*x+z*z<16*16: continue
			var q:=Vector2(x,z)
			q=(q/pitch).floor()*pitch
			var relative:=(q-c).rotated(angle)
			var broad:=ridge.get_noise_2d(q.x,q.y)
			var ledge:=detail.get_noise_2d(q.x,q.y)
			var v:=relative*Vector2(.78,1.14)
			var secondary:=(v-Vector2(radius*.39,-radius*.16)).length()+radius*.17
			var d:=minf(v.length(),secondary)
			var grain:float=(broad*5.2+ledge*2.7)*cfg.terrain_roughness
			d+=grain*minf(1.,d*.2)
			if d>=radius:continue
			var f:=clampf(1.-(d-2.5)/maxf(1.,radius-2.5),0.,1.)
			var terraces:=floorf(f*radius/width)*width/radius
			var profile:=lerpf(f*f,terraces*terraces,.43+cfg.plateau_density*.46)
			var fault:=smoothstep(.23,.265,f+.12*broad)
			var altitude:float=peak*profile+fault*(1.-profile)*cfg.cliff_height*cfg.cliff_density
			# Offset a winding slot canyon from the principal summit.
			var ravine:=absf(v.y+radius*.32+sin(v.x*.19)*2.+broad*3.)
			var canyon:float=cfg.canyon_depth*(1.-smoothstep(1.7,3.5,ravine))
			altitude=maxf(0.,altitude-canyon)
			if ordinal==0 and d<=2.3: altitude=peak
			var mask:=smoothstep(2.,6.5,float(dist[i]))*smoothstep(14.,21.,q.length())
			if altitude*mask<.48:continue
			var y:=snappedf(base[i]+altitude*mask,span)
			if y>h[i]:
				h[i]=minf(y,cfg.max_height)
				cliff[i]=1
				rock[i]=clampi(roundi(90+135*profile+ledge*48),35,255)

# A climbable neighbouring mountain. The walk winds inward, gaining one
# riser every one or two metres. Each bend shares a landing with the next run.
func _switchbacks(c:int):
	var r:=mini(19,dist[c]-2)
	if r<7:return
	var center:=Vector2i(x_of(c),z_of(c))
	var route:Array[Vector2i]=[]
	var q:=Vector2i(-r,-r)
	var dirs:=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
	var length:=2*r
	var turn:=0
	while length>=5:
		var n:=length if turn<2 else length-4
		if n<4:break
		for j in n:
			route.append(center+q)
			q+=dirs[turn%4]
		if turn>=2 and turn%2==1:length-=4
		turn+=1
	# Round the corners into the mountainside, then rasterise the bends
	# again so that a zig-zag can never skip a one metre landing.
	var bent:Array[Vector2i]=[]
	for anchor in route:
		var v:=Vector2(anchor-center)
		var t:=v.abs()/float(r)
		var shrink:=1.-.235*t.x*t.y
		var warp:=Vector2(ridge.get_noise_2d(anchor.x*2,anchor.y*2),hills.get_noise_2d(anchor.x,anchor.y))
		var a:=center+Vector2i((v*shrink+warp*1.6).round().clamp(Vector2(-r,-r),Vector2(r,r)))
		if not bent.is_empty():
			var b:Vector2i=bent[-1]
			if b==a:continue
			while (b-a).length_squared()>1:
				var diff:=a-b
				if absi(diff.x)>absi(diff.y):b.x+=signi(diff.x)
				else:b.y+=signi(diff.y)
				bent.append(b)
		bent.append(a)
	route.clear()
	var visited:={}
	for v in bent:
		if visited.has(v):
			while route[-1]!=v:visited.erase(route.pop_back())
		else:
			visited[v]=true
			route.append(v)
	var first:=idx(route[0].x,route[0].y)
	var target:=minf(cfg.max_height,minf(cfg.mountain_height*.65,base[first]+step*route.size()*.73))
	target=base[first]+floorf((target-base[first])/step)*step
	var reach:=r+12
	for z in range(-reach,reach+1):
		for x in range(-reach,reach+1):
			var i:=c+x+N*z
			if dist[i]<2 or x_of(i)*x_of(i)+z_of(i)*z_of(i)<15*15:continue
			var radius:=Vector2(x,z).length()
			var edge:=lerpf(maxi(absi(x),absi(z)),radius,.66)
			var ledge:=detail.get_noise_2d(x,z)*3.+hills.get_noise_2d(x*2.,z*2.)*5.
			var f:=clampf(1.-(edge-3.+ledge)/(r+6.),0.,1.)
			if f<.02:continue
			f*=smoothstep(1.,5.,dist[i])
			h[i]=maxf(h[i],snappedf(lerpf(base[i],target,f),step))
			cliff[i]=1
			rock[i]=134
	for j in route.size():
		var pt:Vector2i=route[j]
		var y:=base[first]+snappedf((target-base[first])*j/maxi(1,route.size()-1),step)
		for dz in range(-1,2):
			for dx in range(-1,2):
				var i:=idx(pt.x+dx,pt.y+dz)
				h[i]=y
				path[i]=210 if dx==0 or dz==0 else 124
				rock[i]=45
				cliff[i]=1
	# Centreline kept exact even on inside corners.
	for j in route.size():
		var pt:Vector2i=route[j]
		var i:=idx(pt.x,pt.y)
		h[i]=base[first]+snappedf((target-base[first])*j/maxi(1,route.size()-1),step)
		path[i]=255
	lookout=idx(route[-1].x,route[-1].y)
	layer.trailhead=pos(first)
	layer.lookout=pos(lookout)
	gates.append(first)

func _ranges():
	var sites:=[]
	layer.peaks=[]
	if cfg.mountain_density>0. and cfg.mountain_height>0.:
		var climbing:=_site([],9,false)
		if climbing>=0:sites.append(climbing)
		# One main summit per map. Scale the smaller ranges with land area.
		var area_scale:float=cfg.map_width*cfg.map_depth/(Settings.BASE_SPAN*Settings.BASE_SPAN)
		var secondary_count:=roundi(maxf(0.,4*cfg.mountain_density-1.)*area_scale)
		for n in 1+secondary_count:
			var other:=_site(sites,7,n==0)
			if other<0:break
			sites.append(other)
			_massif(other,n)
			layer.peaks.append(pos(other))
		if climbing>=0:_switchbacks(climbing)

func _flood() -> int:
	prev.resize(N*N)
	prev.fill(-1)
	prev[start]=start
	var queue:=PackedInt32Array([start])
	var k:=0
	var limit:float=cfg.auto_step_height+.001
	while k<queue.size():
		var i:=queue[k]
		k+=1
		for delta:int in DIR:
			var j:=i+delta
			if land[j] and not blocked[j] and prev[j]<0 and absf(h[i]-h[j])<=limit:
				queue.append(j)
				prev[j]=i
	return queue.size()

# Reconnect an isolated objective to the accessible valley via the shortest
# safe contour in the pre-uplift heightfield. Leave every other cliff intact.
func _repair(goal:int) -> bool:
	var seen:=PackedInt32Array()
	seen.resize(N*N)
	seen.fill(-1)
	seen[goal]=goal
	var queue:=PackedInt32Array([goal])
	var k:=0
	while k<queue.size():
		var i:=queue[k]
		k+=1
		if prev[i]>=0 and absf(h[i]-base[i])<.005:
			while i!=goal:
				i=seen[i]
				for offset in [0,1,-1,N,-N,N+1,-N+1,N-1,-N-1]:
					var j:int=i+offset
					if not cliff[j] or path[j]==255:continue
					h[j]=base[j]
					rock[j]=0
					cliff[j]=0
			repairs+=1
			return true
		for delta:int in DIR:
			var j:=i+delta
			if land[j] and not blocked[j] and seen[j]<0 and (path[j]==0 or (path[j]<255 and absf(h[j]-base[goal])<=step+.01)) and absf(base[j]-base[i])<=cfg.auto_step_height+.001:
				seen[j]=i
				queue.append(j)
	return false

func _routes(objects:Dictionary) -> bool:
	var count:=_flood()
	for key in ["shop","forge","altar","oath_1","tablet"]:
		if objects.has(key):gates.append(at(objects[key].pos))
	var approach:=at(layer.boss)+9
	for d:int in DIR:
		if prev[at(layer.boss)+9*d]>=0:
			approach=at(layer.boss)+9*d
			break
	gates.append(approach)
	for goal in gates:
		if prev[goal]>=0:continue
		if not _repair(goal):return false
		count=_flood()
		if prev[goal]<0:return false
	if lookout>=0:
		if prev[lookout]<0:return false
		gates.append(lookout)
	layer.objectives=PackedVector3Array()
	for goal in gates:
		layer.objectives.append(pos(goal))
		var i:=goal
		while i!=start:
			if editable[i] and not wet[i] and not deck[i] and not plain[i]:
				path[i]=maxi(path[i],88)
			i=prev[i]
	layer.validation={"ok":true,"cells":cells.size(),"accessible":count,"repairs":repairs,"targets":gates.size()}
	return true

func _free(i:int,wide:bool) -> bool:
	if not editable[i] or apron[i] or prev[i]<0 or wet[i] or deck[i] or blocked[i]:return false
	for d:int in AROUND:
		if not land[i+d] or blocked[i+d] or absf(h[i]-h[i+d])>(.65 if wide else 1.4):return false
	return true

func _seat(entry:Dictionary) -> bool:
	var origin:=at(entry.pos)
	if not editable[origin]:return true
	for r in range(0,65):
		for z in range(-r,r+1):
			for x in range(-r,r+1):
				if abs(x)!=r and abs(z)!=r:continue
				var i:=origin+z*N+x
				if i<=N or i>=N*N-N or not _free(i,true) or path[i] or pos(i).length()<16.:continue
				entry.pos=pos(i)
				blocked[i]=1
				return true
	return false

func _tree(i:int) -> bool:
	if wet[i] or apron[i] or deck[i] or blocked[i] or path[i] or not editable[i] or rock[i]>146:return false
	for d:int in AROUND:
		if path[i+d] or blocked[i+d] or not land[i+d] or absf(h[i+d]-h[i])>1.2:return false
	blocked[i]=1
	return true

# Limit stands alongside a trail. Allow larger stands on open slopes away from water.
func _stand_size(t:Dictionary) -> int:
	var center:=at(t.pos)
	var bank:=false
	for z in range(-4,4):
		for x in range(-4,4):
			var i:=center+z*N+x
			if path[i]:return rng.randi_range(2,3)
			if wet[i]:bank=true
	if bank:return rng.randi_range(3,5)
	if t.pos.y>1.45 or t.biome in ["moss","heath"]:return rng.randi_range(5,10)
	return rng.randi_range(2,3)

# Run after the base pass so extra planting cannot move the original trees.
func _thicken_groves():
	var stands:Array[Dictionary]=[]
	var weight:=0.
	for t in layer.tiles:
		if not t.has("forest") or t.forest.is_empty() or t.kind!="field":continue
		if Vector2(t.pos.x,t.pos.z).length()<19.:continue
		var delta:Vector3=t.pos-layer.boss
		if maxf(absf(delta.x),absf(delta.z))<14.:continue
		stands.append(t)
		# Dense parcels contribute less per tree so the new growth leaves gaps.
		weight+=sqrt(t.forest.size())
	var left:=roundi(weight*(cfg.tree_density-1.))
	while left>0 and not stands.is_empty():
		var slot:=rng.randi_range(0,stands.size()-1)
		var t:Dictionary=stands[slot]
		stands[slot]=stands.back()
		stands.pop_back()
		var target:=_stand_size(t)
		var center:=at(t.pos)
		for attempt in 24:
			if left<=0 or t.forest.size()>=target:break
			var i:=center+rng.randi_range(-3,3)+N*rng.randi_range(-3,3)
			if _tree(i):
				t.forest.append(pos(i)-t.pos)
				left-=1

func _dress(objects:Dictionary) -> bool:
	var clustered:bool=cfg.cluster_trees and cfg.tree_density>1.
	var base_density:float=1. if clustered else cfg.tree_density
	for o in objects.values():
		if o.kind in ["pot","crate","barrel","spike"] and not _seat(o):return false
	for t in layer.tiles:
		if not t.has("heights"):continue
		var old:Vector3=t.pos
		t.pos.y=h[at(old)]
		if t.has("block"):
			var p:Vector3=old+t.block
			var i:=at(p)
			if _tree(i):
				t.block.y=h[i]-t.pos.y
			else:t.erase("block")
		for j in t.get("remnants",[]).size():
			t.remnants[j].y=h[at(old+t.remnants[j])]-t.pos.y
		t.forest=PackedVector3Array()
		var density:float=base_density*clampf(.8+hills.get_noise_2d(old.x+51.,old.z)*3.,0.,3.)
		if t.kind=="entry" or old.length()<13.:continue
		for j in floori(density+rng.randf()):
			var i:=at(old)+rng.randi_range(-3,3)+N*rng.randi_range(-3,3)
			if _tree(i): t.forest.append(pos(i)-t.pos)
	if clustered:_thicken_groves()
	# Props are now solid. Verify once more, including the entire summit hike.
	layer.validation.accessible=_flood()
	for goal in gates:
		if prev[goal]<0:return false
	return true

# Reverse reachability also covers one-way drops. Fill only sinks that have
# no downhill or small-step exit. Priority buckets follow increasing elevation,
# keeping the lowest spill saddle without touching critical routes or rivers.
func _drain_sinks():
	var drains:=PackedByteArray()
	drains.resize(N*N)
	var queue:=PackedInt32Array()
	for i in cells:
		if prev[i]>=0:
			drains[i]=1
			queue.append(i)
	var k:=0
	while k<queue.size():
		var i:=queue[k]
		k+=1
		for delta:int in DIR:
			var j:=i+delta
			if drains[j] or not editable[j] or blocked[j]:continue
			if h[j]>=h[i]-step-.001:
				drains[j]=1
				queue.append(j)
	var levels:=[]
	for n in ceili((cfg.max_height+5.)*100.)+1:levels.append([])
	var filled:=0
	for i in cells:
		if drains[i] or not editable[i] or blocked[i] or wet[i]:continue
		for d:int in DIR:
			if drains[i+d]:levels[roundi((h[i+d]+5.)*100.)].append(i+d)
	for list in levels:
		for i:int in list:
			for delta:int in DIR:
				var j:=i+delta
				if drains[j] or not editable[j] or blocked[j] or wet[j]:continue
				drains[j]=1
				if h[j]<h[i]-step-.001:
					h[j]=h[i]
					filled+=1
				levels[roundi((maxf(h[i],h[j])+5.)*100.)].append(j)
	layer.validation.filled=filled
	for j in layer.peaks.size():layer.peaks[j]=pos(at(layer.peaks[j]))

# Called only while generating new ground. Sites have a dry 3x3 centre
# clear of props and routes. Repack shared parcel borders and height shadows
# together so rendering, collision and the saved map use the same heights.
func level_clearings(pads:Dictionary):
	for cell:int in pads:
		h[cell]=pads[cell]
		for delta:int in AROUND:h[cell+delta]=pads[cell]
	_pack()

func _pack():
	# Project the ridge line across the lattice and add local contact shadows.
	var heights:=PackedFloat32Array()
	heights.resize(N*N)
	heights.fill(EMPTY)
	var top:=-INF
	var bottom:=INF
	for z in range(1,N-1):
		var i:=z*N+1
		for x in range(1,N-1):
			heights[i]=maxf(h[i],heights[i-N-1]-1.35)
			if land[i]:
				top=maxf(top,h[i])
				bottom=minf(bottom,h[i])
				var side:=maxf(maxf(h[i-1],h[i+1]),maxf(h[i-N],h[i+N]))-h[i]
				shade[i]=clampi(roundi(maxf(heights[i]-h[i],0.)*28.+clampf(side,0.,1.2)*54.),0,185)
			i+=1
	layer.validation.high=top
	layer.validation.low=bottom
	for t in layer.tiles:
		if not t.has("heights"):continue
		var first:=at(t.pos)-5*N-5
		t.grass_density=cfg.grass_density
		t.water=cfg.water_level
		t.erase("walk")
		var ground:=PackedFloat32Array()
		var surface:=PackedFloat32Array()
		var levels:=PackedFloat32Array()
		var depth:=PackedFloat32Array()
		var rocks:=PackedByteArray()
		var occlusion:=PackedByteArray()
		var trail:=PackedByteArray()
		var mini_map:=PackedFloat32Array()
		for z in 10:
			for x in 10:
				var i:int=first+z*N+x
				var bed:=water[i]-.65 if deck[i] and wet[i] else h[i]
				ground.append(h[i])
				surface.append(bed)
				levels.append(water[i])
				depth.append(water[i]-bed if wet[i] else minf(-.025,water[i]-bed) if land[i] else -1.)
				rocks.append(rock[i])
				occlusion.append(shade[i])
				trail.append(path[i])
				if x>0 and z>0:mini_map.append(h[i] if land[i] else 0.)
		t.heights=mini_map
		t.ground=ground
		t.surface=surface
		t.levels=levels
		t.depth=depth
		t.rock=rocks
		t.shade=occlusion
		t.trail=trail

func build(layout:Dictionary,objects:Dictionary,options:Dictionary) -> bool:
	prepare(layout,options)
	_valleys()
	_ranges()
	if not _routes(objects):return false
	_drain_sinks()
	if not _dress(objects):return false
	_pack()
	if basin>=0:layer.basin=pos(basin)
	layer.terrain=cfg
	layer.version=7
	return true
