extends RefCounted
## The first court is a square (half side), the others are discs (radius).
## 1.5 times the previous double-area courts. These values are absolute,
## so new runs and saves from either generation converge on the same size.
const SCALE:=1.7320508075688772 # sqrt(3)
const FOREST:=8.8*SCALE
const FOREST_PAD:=ceili(FOREST)+1
const AZURE:=10.3*SCALE
const EMBER:=8.1*SCALE
const CRIMSON:=8.6*SCALE

# Keep the same dry lip, moat width and bridge axes in new and saved cities.
const EMBER_LIP:=EMBER+1.1
const EMBER_MOAT:=EMBER_LIP+1.35
const EMBER_HEIGHT:=1.82
const EMBER_STEP:=.26
const EMBER_APRON:=EMBER_LIP+ceilf(EMBER_HEIGHT/EMBER_STEP)*sqrt(2.)
const MAGMA:=-.76
const BED:=-1.65
const FORGE_RIGHT:=Vector2(-.70710678,-.70710678)
const FORGE_NEAR:=Vector2(.70710678,-.70710678)

static func ember_bridge(q:Vector2)->bool:
	var u:=q.dot(FORGE_RIGHT)
	var v:=q.dot(FORGE_NEAR)
	return v>0. and (absf(u+.52*v)<2.85 or absf(u-.64*v)<2.85)

# Grade outwards by at most one step even across diagonal neighbours.
# The general smoothing pass otherwise pulls the fighting surface downhill.
static func ember_min_height(distance:float)->float:
	return EMBER_HEIGHT-EMBER_STEP*maxi(0,ceili((distance-EMBER_LIP)/sqrt(2.)))

static func _reach(v:Vector3,square:bool)->float:
	return maxf(absf(v.x),absf(v.z)) if square else Vector2(v.x,v.z).length()

static func clear_forest(layout:Dictionary):
	layout.arena_half=FOREST
	_clear(layout,FOREST,true)

# A legacy forest only guaranteed a 3x3 clearing. An island edge may be
# missing part of the outer ring. Append flat parcels to keep every saved id.
static func _complete_coast(layout:Dictionary):
	var origin:=Vector2i(roundi(layout.boss.x/8.),roundi(layout.boss.z/8.))
	var cells:={}
	for t in layout.tiles:
		if t.has("cell"):cells[t.cell]=t.id
	if not cells.has(origin):return
	var anchor:Dictionary=layout.tiles[cells[origin]]
	var added:=[]
	for z in range(-2,3):
		for x in range(-2,3):
			var cell:=origin+Vector2i(x,z)
			if cells.has(cell):continue
			var tile:={"id":layout.tiles.size(),"cell":cell,"kind":"field","field":true,
				"pos":Vector3(cell.x*8,layout.boss.y,cell.y*8),"size":Vector2(8,8),
				"grade":Vector2.ZERO,"exits":[],"phase":anchor.phase,"biome":anchor.biome,
				"seed":anchor.seed^hash(cell)}
			layout.tiles.append(tile)
			cells[cell]=tile.id
			added.append(tile)
	if added.is_empty():return
	layout.links=layout.links.duplicate()
	for tile in added:
		for dir in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var other:int=cells.get(tile.cell+dir,-1)
			if other<0:
				tile.exits.append(dir)
				continue
			var neighbor:Dictionary=layout.tiles[other]
			if neighbor.exits.has(-dir):
				neighbor=neighbor.duplicate(true)
				neighbor.exits.erase(-dir)
				layout.tiles[other]=neighbor
			if other<tile.id:layout.links.append([other,tile.id])

# A saved approach (trail 88) can end several steps above the new flat rim.
# Turn the last few steps along the rim, inside the two reserved outer rows.
# This leaves the path and any patrols crossing it farther uphill untouched.
static func _forest_steps(layout:Dictionary)->Dictionary:
	var terrain:Dictionary=layout.get("terrain",{})
	var step:=minf(terrain.get("height_step",.3),terrain.get("auto_step_height",.38)-.005)
	var stairs:={}
	for t in layout.tiles:
		var delta:Vector3=t.pos-layout.boss
		if _reach(delta,true)>FOREST_PAD+4. or not t.has("trail"):continue
		for j in range(11,89):
			if j%10 in [0,9] or t.trail[j]!=88 or t.ground[j]<=step+.001:continue
			var p:=Vector2(delta.x+j%10-4.5,delta.z+floori(j*.1)-4.5)
			if maxf(absf(p.x),absf(p.y))!=FOREST_PAD+.5:continue
			var normal:=Vector2(signf(p.x),0) if absf(p.x)>absf(p.y) else Vector2(0,signf(p.y))
			var along:=normal.orthogonal()
			if along.dot(p)>0.:along=-along
			for k in range(1,ceili(t.ground[j]/step)+1):
				var level:=maxf(0.,t.ground[j]-step*k)
				stairs[p+along*k]=level
				stairs[p+along*k+normal]=level+step
	return stairs

# Include the one-cell skirt read by adjacent parcels for mesh and collision.
# Forest trunks are tile-local. Cave decorations and waterfalls are world-space.
static func _clear(layout:Dictionary,radius:float,square:bool,stairs:Dictionary={}):
	var center:Vector3=layout.boss
	var forge:bool=layout.get("ember_encounters",false)
	# A wide forest navigation capsule also samples the four adjacent cells.
	var margin:=float(FOREST_PAD) if square else (EMBER_MOAT if forge else radius+1.1)
	var extent:=EMBER_APRON if forge else margin+2.
	for i in layout.tiles.size():
		var src:Dictionary=layout.tiles[i]
		var delta:Vector3=src.pos-center
		if _reach(delta,true)>extent+4.5:continue
		if not src.has("ground") and not src.has("forest"):continue
		var tile:=src.duplicate(true)
		layout.tiles[i]=tile
		for k in range(tile.get("forest",[]).size()-1,-1,-1):
			var tree:Vector3=delta+tile.forest[k]
			if _reach(tree,true)<margin or stairs.has(Vector2(tree.x,tree.z)):tile.forest.remove_at(k)
		for key in ["decor","falls"]:
			if not tile.has(key):continue
			for k in range(tile[key].size()-1,-1,-1):
				var item:Dictionary=tile[key][k]
				if item.get("kind")=="bell_gate":continue
				var p:Vector3=item.pos if key=="decor" else item.at
				if _reach(p-center,square)<margin:tile[key].remove_at(k)
		if not tile.has("ground"):continue
		for z in 10:
			for x in 10:
				var offset:=delta+Vector3(x-4.5,0,z-4.5)
				var distance:=_reach(offset,square)
				var j:=10*z+x
				if distance>margin:
					if not stairs.is_empty() and stairs.has(Vector2(offset.x,offset.z)):
						var level:float=stairs[Vector2(offset.x,offset.z)]
						tile.ground[j]=level
						tile.surface[j]=level
						tile.trail[j]=88
						tile.rock[j]=0
						tile.depth[j]=minf(-.025,tile.levels[j]-level)
						if x>0 and z>0 and tile.has("heights"):tile.heights[(z-1)*9+x-1]=level
					if forge and not tile.rock[j] and tile.depth[j]<=0.:
						var level:=ember_min_height(distance)
						if tile.ground[j]<level:
							tile.ground[j]=level
							tile.surface[j]=level
					continue
				var channel:=forge and distance>EMBER_LIP
				var lava:=channel and not ember_bridge(Vector2(offset.x,offset.z))
				if forge:tile.trail[j]=255 if channel and not lava else 0
				var floor_y:=center.y-EMBER_STEP if channel else center.y
				tile.ground[j]=BED if lava else floor_y
				tile.surface[j]=MAGMA if lava else floor_y
				tile.rock[j]=0
				tile.shade[j]=0
				tile.depth[j]=1. if lava else (-.025 if square else 0.)
				tile.levels[j]=MAGMA if lava else 0.
				if x>0 and z>0 and tile.has("heights"):tile.heights[(z-1)*9+x-1]=center.y
				if x>0 and x<9 and z>0 and z<9 and tile.has("edge_only"):
					tile.edge_only=false
					tile.erase("background_only")

# Only an unstarted encounter can catch a returning player in the new annulus.
# Find a dry, unobstructed landing just outside it, including on the two
# causeways over the forge moat. Never displace someone in a saved duel.
static func _landing(layout:Dictionary,p:Vector3,radius:float,square:bool,prop:=false)->Vector3:
	var center:Vector3=layout.boss
	var best:=INF
	var landing:Vector3=layout.spawn
	for tile in layout.tiles:
		if not tile.has("ground") or _reach(tile.pos-center,true)>radius+12.:continue
		for z in range(1,9):
			for x in range(1,9):
				var q:Vector3=tile.pos+Vector3(x-4.5,0,z-4.5)
				var r:=_reach(q-center,square)
				if r<radius+1.25 or r>radius+6.:continue
				if prop and square and r<=FOREST_PAD:continue
				if layout.get("ember_encounters",false) and _over_moat(q-center):continue
				var j:=10*z+x
				q.y=tile.ground[j]
				if prop and tile.has("trail") and tile.trail[j]!=0:continue
				var cost:=q.distance_squared_to(p)
				if cost>=best:continue
				var clear:=true
				for k in [-11,-10,-9,-1,0,1,9,10,11]:
					if tile.rock[j+k] or tile.depth[j+k]>0. or absf(tile.ground[j+k]-q.y)>.33:
						clear=false
						break
				if not clear:continue
				for trunk in tile.get("forest",[]):
					if _reach(tile.pos+trunk-q,false)<1.2:clear=false
				for decor in tile.get("decor",[]):
					if _reach(decor.pos-q,false)<1.45*decor.get("scale",1.):clear=false
				if clear:
					best=cost
					landing=q
	return landing

static func _over_moat(delta:Vector3)->bool:
	# Check the player's footprint, not just the centre of a one-metre tile.
	for x in [-.35,0.,.35]:
		for z in [-.35,0.,.35]:
			var q:=Vector2(roundf(delta.x+x),roundf(delta.z+z))
			if q.length()>EMBER_LIP and q.length()<=EMBER_MOAT and not ember_bridge(q):return true
	return false

static func upgrade(state:Dictionary):
	var old:Dictionary=state.layout
	if not old.get("open_field",false) or not old.has("boss"):return
	var square:=not old.has("biome")
	var radius:float
	if square:radius=FOREST
	elif old.get("abyss",false):radius=AZURE
	elif old.get("ember_encounters",false):radius=EMBER
	elif old.get("procession",0)==1:radius=CRIMSON
	else:return
	var key:="arena_half" if square else "arena_radius"
	if old.get(key,0.)>=radius-.0001:return
	# Replace the layout identity for the save cache, without regenerating
	# the world or changing the ids of tiles, objects, spawns or live enemies.
	var layout:=old.duplicate()
	layout.tiles=old.tiles.duplicate()
	layout[key]=radius
	if square:_complete_coast(layout)
	_clear(layout,radius,square,_forest_steps(layout) if square else {})
	state.layout=layout
	# Preserve the identity and used state of props on the former edges.
	for item in state.get("objects",{}).values():
		if item.get("used",false) or item.get("kind","") not in ["crate","pot","barrel","spike","loot"]:continue
		var offset:Vector3=item.pos-layout.boss
		if square and item.kind!="loot" and _reach(offset,true)<=FOREST_PAD:
			item.pos=_landing(layout,item.pos,radius,square,true)
		elif layout.get("ember_encounters",false) and _over_moat(offset):
			item.pos=_landing(layout,item.pos,radius,square)
	if state.get("locked",false):return
	var previous:float=old.get(key,radius/SCALE)
	for field in ["pos","safe_pos"]:
		if not state.has(field):continue
		var delta:Vector3=state[field]-layout.boss
		var distance:=_reach(delta,square)
		var caught:bool=not state.get("boss_dead",false) and distance>=previous and distance<=radius+.35
		var unsafe:bool=layout.get("ember_encounters",false) and _over_moat(delta)
		if not caught and not unsafe:continue
		var p:=_landing(layout,state[field],radius,square)
		if field=="pos" and p!=state.pos:
			state.motion=Vector3.ZERO
			state.jumps=0
		state[field]=p
