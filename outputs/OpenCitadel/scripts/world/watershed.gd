extends RefCounted
## World-space lattice used by physics, the map and the landscape.
## The 8 m parcels share their border samples and a one-cell apron for shorelines.
const GRID_SIZE := preload("res://scripts/world/terrain_settings.gd").GRID_SIZE
const SIZE := GRID_SIZE + 1
const MID := GRID_SIZE >> 1
const WATER := -0.52
const RISE := 0.42
const DECK := Rect2(0,4,3,10)
const VERSION := 6
# The v5 lattice uses 21 cm steps. Preserve the riverbed, water level, deck and
# flat areas. Limit steep banks so even a diagonal stays under 36 degrees.
const MAX_RISE := 0.50
const UPLAND_STEP := 0.30
const UPLAND_SCALE := UPLAND_STEP / 0.21
var _h := PackedFloat32Array()
var _land := {}
var _open := {}
var _noise := FastNoiseLite.new()
var river_width:=6.7
var lake_density:=1.
var area_factor:=1.
var _phase: float
var _rng := RandomNumberGenerator.new()
var _used := PackedVector2Array()
var _arrivals := PackedVector2Array()

static func _index(x:int,z:int) -> int:
	return (z+MID)*SIZE+x+MID

static func _cell(p:Vector3) -> Vector2i:
	return Vector2i(floori((p.x+4)/8),floori((p.z+4)/8))

# Keep the diagonal identical to the actual collision mesh, including bank crests.
static func floor_at(t:Dictionary,p:Vector3) -> float:
	var a:PackedFloat32Array=t.get("walk",t.heights)
	var x:=clampf(p.x-t.pos.x+4.,0.,8.)
	var z:=clampf(p.z-t.pos.z+4.,0.,8.)
	var ix:=mini(int(x),7)
	var iz:=mini(int(z),7)
	var i:=iz*9+ix
	x-=ix
	z-=iz
	if x+z<=1.:
		return a[i]+(a[i+1]-a[i])*x+(a[i+9]-a[i])*z
	return a[i+10]+(a[i+9]-a[i+10])*(1.-x)+(a[i+1]-a[i+10])*(1.-z)

func _paint_hills():
	_h.resize(SIZE*SIZE)
	_h.fill(0.)
	for c:Vector2i in _open:
		for z in range(c.y*8-4,c.y*8+5):
			var i:=_index(c.x*8-4,z)
			for x in range(c.x*8-4,c.x*8+5):
				var raw:=_noise.get_noise_2d(x,z)
				var ridge:=1.-absf(_noise.get_noise_2d(x*.65+88,z*.71-65))
				var alt:=clampf(.26+raw*3.15+ridge*ridge*1.65,.02,4.7)
				# A low saddle at the trailhead, with a grassy bluff to its west.
				if abs(x)<23 and abs(z)<24:
					var v:=Vector2(x,z)
					alt=maxf(alt,3.2-.29*v.distance_to(Vector2(-11,-2)))
					alt=minf(alt,maxf(0.,(v.length()-3.65)*.36))
				_h[i]=snappedf(alt,.21)
				i+=1

# Route through the open parcels so rivers cannot cut through the portal clearing,
# merchants, jump course or raised ruins. No change to the gameplay RNG.
func _river() -> PackedVector2Array:
	var path:=AStar2D.new()
	var edge:=[Vector2i(-1,1),Vector2i(1,1)]
	var best:=[0.,0.]
	for c:Vector2i in _open:
		if c==Vector2i.ZERO: continue
		var goal:=1.+2.35*sin(.41*c.x+_phase)+1.35*sin(.81*c.x-_phase)
		var off:=absf(c.y-goal)
		path.add_point(_open[c].id,Vector2(c)*8.,1.+.32*off*off+_rng.randf()*.45)
		var k:=int(c.x>0)
		var score:=absf(c.x)-off*.43
		if score>best[k]:
			edge[k]=c
			best[k]=score
	for c:Vector2i in _open:
		if c==Vector2i.ZERO: continue
		for step in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i(1,1),Vector2i(-1,1)]:
			var adj:Vector2i=c+step
			if not _open.has(adj) or adj==Vector2i.ZERO: continue
			if step.x and step.y and (not _open.has(c+Vector2i(step.x,0)) or not _open.has(c+Vector2i(0,1))): continue
			path.connect_points(_open[c].id,_open[adj].id)
	var points:=PackedVector2Array()
	for k in 2:
		var a:Vector2i=edge[k]
		var b:=Vector2i(-1 if k==0 else 1,1)
		var line:=path.get_point_path(_open[a].id,_open[b].id)
		if line.is_empty(): line.append(Vector2(b)*8.)
		if k==1: line.reverse()
		else: points.append_array(line)
		if k==0: points.append(Vector2(0,9))
		else: points.append_array(line)
	# Cut the corners, while keeping the ford in the starting glade.
	for level in 2:
		var smooth:=PackedVector2Array([points[0]])
		for i in range(1,points.size()):
			smooth.append(points[i-1].lerp(points[i],.25))
			smooth.append(points[i-1].lerp(points[i],.75))
		smooth.append(points[-1])
		points=smooth
	return points

func _bowl(p:Vector2,r:float):
	var reach:=ceili(r+2.)
	for z in range(maxi(-MID+3,roundi(p.y)-reach),mini(MID-3,roundi(p.y)+reach)+1):
		for x in range(maxi(-MID+3,roundi(p.x)-reach),mini(MID-3,roundi(p.x)+reach)+1):
			var i:=_index(x,z)
			var v:=Vector2(x,z)
			var distance:=v.distance_to(p)-r
			if distance>1.8: continue
			var edge:=_noise.get_noise_2d(3.*x+233,3.*z-105)
			var bed:=maxf(-.63+.12*edge,.42*(distance+1.09*edge))
			_h[i]=minf(_h[i],WATER+maxf(-.69,bed))

func _waterways():
	var knots:=_river()
	for i in range(1,knots.size()):
		var length:=maxi(1,ceili(knots[i-1].distance_to(knots[i])))
		for j in length:
			var p:=knots[i-1].lerp(knots[i],float(j)/length)
			var width:=river_width*.5+.65*sin(.16*p.x+_phase)+.54*cos(.27*p.x-.12*p.y)
			if absf(p.x)<6.: width=3.15
			_bowl(p,width)
	# Headwater pools, a broader reach and independent lakes away from the river.
	for p in [knots[0],knots[-1],knots[floori(knots.size()*.72)]]:
		_bowl(p,5.65)
	var inner_count:=roundi(4.*lake_density)
	var limit:=roundi(4.*lake_density*area_factor)
	if limit<=0:return
	var lakes:=PackedVector2Array()
	for c:Vector2i in _open:
		var p:=Vector2(c)*8.
		# Parcels arrive in breadth-first order. Reserve the extra basins
		# for the outer forest rather than crowding the first crossing.
		var radius_from_spawn:=p.length()
		if radius_from_spawn<30. or radius_from_spawn>71.+(area_factor-1.)*100.:continue
		if lakes.size()>=inner_count and radius_from_spawn<96.:continue
		if _h[_index(c.x*8,c.y*8)]<0.: continue
		var free:=true
		for dx in range(-1,2):
			for dz in range(-1,2):
				if not _open.has(c+Vector2i(dx,dz)) or _h[_index((c.x+dx)*8,(c.y+dz)*8)]<0.: free=false
		if not free: continue
		for other in lakes:
			if other.distance_squared_to(p)<37.*37.: free=false
		if not free: continue
		lakes.append(p)
		var dir:=Vector2.from_angle(_rng.randf_range(0.,TAU))
		var radius:=_rng.randf_range(8.8,10.2) if lakes.size()==1 else _rng.randf_range(4.4,8.6)
		_bowl(p,radius)
		_bowl(p+dir*radius*.81,radius*_rng.randf_range(.59,.89))
		_bowl(p-dir.rotated(_rng.randf_range(-.72,.72))*radius*.93,radius*.62)
		if lakes.size()==limit: break

func _flatten(x:int,z:int,rx:int,rz:int):
	for j in range(z-rz,z+rz+1):
		for i in range(x-rx,x+rx+1): _h[_index(i,j)]=0.

func _settle():
	# Two directional passes enforce a walkable slope even at carved banks.
	# Fixed flat footprints are clamped from BOTH sides, preserving their seams.
	for sign_dir in [1,-1]:
		var k:int=sign_dir
		var first:=1 if k==1 else SIZE-2
		var last:=SIZE-1 if k==1 else 0
		for z in range(first,last,k):
			var i:=z*SIZE+first
			for x in range(first,last,k):
				var u:=_h[i-k]
				var v:=_h[i-k*SIZE]
				_h[i]=clampf(_h[i],minf(0.,maxf(u,v)-RISE),maxf(0.,minf(u,v)+RISE))
				i+=k

func _raise_land():
	# A save contains only the vertices of playable parcels. Use those same
	# bounds on new runs so exterior lake cuts cannot bias the rim or its foam.
	var raw:=_h
	_h=PackedFloat32Array()
	_h.resize(SIZE*SIZE)
	for t in _open.values():
		for z in 9:
			var start:=_index(roundi(t.pos.x)-4,roundi(t.pos.z)+z-4)
			if raw.is_empty():
				for x in 9: _h[start+x]=t.heights[z*9+x]
			else:
				for x in 9: _h[start+x]=raw[start+x]

	# Raise the uplands, tapering toward paths and shorelines from both sides.
	# Only lower positive peaks. Never fill water or shift the zero plane.
	for z in range(1,SIZE-1):
		var i:=z*SIZE+1
		for x in range(1,SIZE-1):
			if _h[i]>0.:
				_h[i]=minf(_h[i]*UPLAND_SCALE,minf(_h[i-1],_h[i-SIZE])+MAX_RISE)
			i+=1
	for z in range(SIZE-2,0,-1):
		var i:=z*SIZE+SIZE-2
		for x in range(SIZE-2,0,-1):
			if _h[i]>0.:
				_h[i]=minf(_h[i],minf(_h[i+1],_h[i+SIZE])+MAX_RISE)
			i-=1
	for t in _open.values(): _pack(t)

static func turf_height(depth:float) -> float:
	if depth>0.: return WATER-.10
	var y:=WATER-depth
	return snappedf(y,UPLAND_STEP) if y>0. else maxf(WATER+.11,snappedf(y,.21))

func _pack(t:Dictionary):
	var x0:=roundi(t.pos.x)-4
	var z0:=roundi(t.pos.z)-4
	var heights:=PackedFloat32Array()
	var depth:=PackedFloat32Array()
	heights.resize(81)
	depth.resize(100)
	for z in 9:
		var src:=_index(x0,z0+z)
		for x in 9: heights[z*9+x]=_h[src+x]
	for z in 10:
		var src:=_index(x0-1,z0+z-1)
		for x in 10:
			var i:=src+x
			depth[z*10+x]=WATER-(_h[i]+_h[i+1]+_h[i+SIZE]+_h[i+SIZE+1])*.25
	t.heights=heights
	t.depth=depth
	t.water=WATER
	# A ford with a low timber deck. The submerged approach rises over two metres.
	if DECK.grow(2.).intersects(Rect2(x0,z0,8,8)):
		t.deck=DECK
		var walk:=heights.duplicate()
		for z in 9:
			for x in 9:
				var q:=Vector2(x+x0,z+z0)
				var off:=(q-q.clamp(DECK.position,DECK.end)).abs()
				var i:=z*9+x
				# The underwater approach curves around each corner. The bank
				# follows the same per-axis slope limit as the rest of the land.
				walk[i]=clampf(walk[i],-RISE*off.length(),MAX_RISE*(off.x+off.y))
		t.walk=walk
	t.pos.y=floor_at(t,t.pos)

func _flooded(p:Vector3) -> bool:
	var t:Dictionary=_land.get(_cell(p),{})
	if not t.has("depth"): return false
	var x:=clampi(floori(p.x-t.pos.x+4),0,7)
	var z:=clampi(floori(p.z-t.pos.z+4),0,7)
	return t.depth[(z+1)*10+x+1]>-.16 or floor_at(t,p)<WATER+.14

func _set_down(p:Vector3,dry:bool) -> Vector3:
	var t:Dictionary=_land.get(_cell(p),{})
	if not t.has("heights"): return p
	if dry and _flooded(p):
		var original:=Vector2(p.x,p.z)
		var found:=false
		for radius in range(1,34):
			for j in 16:
				var point:=original+Vector2.from_angle(j*2.399963+_phase)*radius
				var q:=Vector3(point.x,0,point.y)
				var dst:Dictionary=_open.get(_cell(q),{})
				if dst.is_empty() or dst.kind!="field" or _flooded(q) or point.length()<18.: continue
				var off:Vector2=point-Vector2(dst.pos.x,dst.pos.z)
				if minf(absf(off.x),absf(off.y))<1.4 or maxf(absf(off.x),absf(off.y))>3.3: continue
				var clear:=true
				for used in _used:
					if used.distance_squared_to(point)<2.4*2.4:
						clear=false
						break
				if not clear: continue
				p=q
				t=dst
				found=true
				break
			if found: break
	p.y=floor_at(t,p)
	_used.append(Vector2(p.x,p.z))
	return p

func _occupied(p:Vector2) -> bool:
	for point in _arrivals:
		if point.distance_squared_to(p)<1.35*1.35:return true
	return false

func apply(layout:Dictionary,objects:Dictionary):
	_phase=layout.tiles[0].phase
	_rng.seed=int(layout.tiles[0].seed)^0x51ab43
	_noise.seed=_rng.randi()>>1
	_noise.frequency=.029
	_noise.fractal_octaves=3
	_noise.fractal_gain=.39
	for t in layout.tiles:
		if t.has("cell"): _land[t.cell]=t
	var boss:=_cell(layout.boss)
	for c:Vector2i in _land:
		var t:Dictionary=_land[c]
		if t.kind in ["field","entry"] and maxi(absi(c.x-boss.x),absi(c.y-boss.y))>1:
			_open[c]=t
	for link in layout.links:
		var a=layout.tiles[link[0]]
		var b=layout.tiles[link[1]]
		if b.kind=="platform" and a.has("cell"): _open.erase(a.cell)
	_paint_hills()
	_waterways()
	for c:Vector2i in _land:
		if not _open.has(c): _flatten(c.x*8,c.y*8,5,5)
	_flatten(0,0,4,4)
	for p in [Vector2i(-9,2),Vector2i(-2,15)]: _flatten(p.x,p.y,2,2)
	_flatten(1,4,3,0)
	_flatten(1,14,3,0)
	_settle()
	_raise_land()
	# Keep the eight directions from the glade clear and frame the near bank.
	for pair in [Vector2(6.2,2.45),Vector2(-5.9,-2.52),Vector2(5.6,13.65),Vector2(-2.75,-9.4),Vector2(-6.7,13.7),Vector2(10.,-6.2)]:
		var pos:=Vector3(pair.x,0,pair.y)
		var wood:Dictionary=_open.get(_cell(pos),{})
		if wood.is_empty() or _flooded(pos) or _occupied(pair): continue
		wood.block=pos-wood.pos
		wood.prop="pine"
	for t in _open.values():
		if t.has("block"):
			var at:Vector3=t.pos+t.block
			if _flooded(at) or DECK.grow(1.).has_point(Vector2(at.x,at.z)):
				t.erase("block")
				t.erase("prop")
			else:
				_ground_block(t)
				_used.append(Vector2(at.x,at.z))
		if t.has("remnants"):
			var shift:=6.
			for i in range(3,t.remnants.size()):
				var q:Vector3=t.pos+t.remnants[i]
				if _occupied(Vector2(q.x,q.z+6.)): shift=8.8
			for i in t.remnants.size():
				if i>=3: t.remnants[i].z+=shift
			_ground_remnants(t)
	for o in objects.values():
		_used.append(Vector2(o.pos.x,o.pos.z))
	for o in objects.values():
		if o.kind not in ["wall","portal","angel","letter","chest"]:
			o.pos=_set_down(o.pos,o.kind!="loot")
	layout.version=VERSION

func _ground_block(t:Dictionary):
	var i:=clampi(floori(t.block.z)+5,1,8)*10+clampi(floori(t.block.x)+5,1,8)
	t.block.y=turf_height(t.depth[i])-t.pos.y

func _ground_remnants(t:Dictionary):
	for i in t.remnants.size():
		var pos:Vector3=t.pos+t.remnants[i]
		t.remnants[i].y=_h[_index(roundi(pos.x),roundi(pos.z))]-t.pos.y

# Existing v5 parcels already contain terrain and final object coordinates.
# Reuse them instead of recarving lakes, moving props or rolling encounters.
func _raise_saved_field(d:Dictionary,previous:Dictionary):
	for t in d.layout.tiles:
		if not t.has("heights"): continue
		previous[t.cell]=t.duplicate()
		_land[t.cell]=t
		_open[t.cell]=t
	_raise_land()
	for t in _open.values():
		if t.has("block"): _ground_block(t)
		if t.has("remnants"): _ground_remnants(t)
	for obj in d.objects.values(): obj.pos=_lift(obj.pos,previous)
	d.layout.version=VERSION

func upgrade(d:Dictionary):
	var previous:={}
	if d.layout.version==5:
		_raise_saved_field(d,previous)
	else:
		# v4 stored only flat parcels. Keep restored positions clear of new props.
		for at in [d.pos,d.safe_pos]:
			_arrivals.append(Vector2(at.x,at.z))
		_used.append_array(_arrivals)
		apply(d.layout,d.objects)
	for bolt in d.combat.get("bolts",[]): bolt.pos=_lift(bolt.pos,previous)
	d.pos=_lift(d.pos,previous)
	d.safe_pos=_lift(d.safe_pos,previous)

func _lift(p:Vector3,previous:Dictionary) -> Vector3:
	var cell:=_cell(p)
	var t:Dictionary=_land.get(cell,{})
	if t.has("heights"):
		# Keep the same height above the floor, including a jump saved in midair.
		var old_y:=floor_at(previous[cell],p) if previous.has(cell) else 0.
		p.y+=floor_at(t,p)-old_y
	return p
