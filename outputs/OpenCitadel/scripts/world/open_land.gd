extends RefCounted
## 8 m parcels are streaming units. Travelling across a shared edge needs no graph
## or doorway. Only local elevation and the outside of the land can cut a route.
const STEP=8.
const DIR=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const X=Vector3.RIGHT
const Z=Vector3.BACK
const U=Vector3.UP
const ORIGIN=Vector2i.ZERO
var plan
var rng
var land={}
var protected={}
var phase:float
var area_factor:=1.
var branch=[]
var fringe=[]
var ridge_cells=[]
var gate=null

func _world(c):
	return Vector3(c.x*STEP,0,c.y*STEP)
func _offset(heading):
	return Vector3(heading.x,0,heading.y)
func _pick(pool):
	return pool[rng.randi_range(0,pool.size()-1)]
func _mix(pool):
	for i in range(pool.size()-1,0,-1):
		var j=rng.randi_range(0,i)
		var v=pool[i]
		pool[i]=pool[j]
		pool[j]=v
func _reserve(cell,radius):
	for j in range(-radius,radius+1):
		for i in range(-radius,radius+1):
			protected[cell+Vector2i(i,j)]=true
func _free(cell,radius):
	for j in range(-radius,radius+1):
		for i in range(-radius,radius+1):
			var p=cell+Vector2i(i,j)
			if not land.has(p) or protected.has(p):return false
	return true
func _place(c,role):
	land[c].kind=role
	plan.rooms[c]=land[c]

func _biome(p):
	var v=sin(.058*p.x+phase)+cos(.071*p.z-phase)+.38*sin(.094*(p.x+p.z)+phase)
	var w=sin(.063*p.z+phase*.72)+cos(.048*p.x+.061*p.z-phase)
	if w>1.09:return "ruin"
	if v<-.72:return "ash"
	if v>.94:return "heath"
	return "moss"

func _stamp(c):
	var p=_world(c)
	var t=plan._tile(p,Vector2.ONE*STEP,"field")
	t.cell=c
	t.field=true
	t.biome=_biome(p)
	t.phase=phase
	land[c]=t
	return t

func _shape():
	# An irregular outer silhouette only. No internal room boundaries.
	var a=rng.randf_range(0,TAU)
	var b=rng.randf_range(0,TAU)
	var c=rng.randf_range(0,TAU)
	var candidates={ORIGIN:true}
	var sx:float=plan.config.map_width/plan.Settings.BASE_SPAN
	var sz:float=plan.config.map_depth/plan.Settings.BASE_SPAN
	var half_x:=ceili(plan.config.map_width/(2.*STEP))
	var half_z:=ceili(plan.config.map_depth/(2.*STEP))
	for x in range(-half_x,half_x+1):
		for y in range(-half_z,half_z+1):
			var r=Vector2(x/sx,y/sz)
			var d=r.angle()
			var edge=11.25+1.27*sin(3*d+a)+1.01*sin(5*d+b)+.67*sin(8*d+c)+.4*sin(13*d+b)
			if r.length()<=edge:candidates[Vector2i(x,y)]=true
	# Only keep the continent containing the starting glade.
	var cells=[ORIGIN]
	_stamp(ORIGIN)
	var cursor=0
	while cursor<cells.size():
		var at=cells[cursor]
		cursor+=1
		for step in DIR:
			var n=at+step
			if candidates.has(n) and not land.has(n):
				_stamp(n)
				cells.append(n)
	# Unobstructed axes and diagonals through the glade. A few offsets frame the clearing.
	for p in [Vector3(-9.7,0,-3.25),Vector3(3.38,0,9.1),Vector3(-5.4,0,-9.),Vector3(10.6,0,5.55)]:
		var t=land[Vector2i(roundi(p.x/STEP),roundi(p.z/STEP))]
		t.block=p-t.pos
		t.prop="pine"
	var remnants=[]
	for side in [-1,1]:
		for j in 3:
			remnants.append(Vector3(2.6,0,-2.6)+(X+Z)*side*(3.05+j*.58))
	land[Vector2i(-1,1)].remnants=remnants
	_place(ORIGIN,"entry")
	_reserve(ORIGIN,2)
	_mix(cells)
	return cells

func _features(cells):
	# Keep the seeded seat whenever the entire outer ring has land.
	var far=[]
	var minimum:=8.3*sqrt(area_factor)
	for c in cells:
		if Vector2(c).length()>=minimum and _free(c,1): far.append(c)
	if far.is_empty():return false
	var boss=_pick(far)
	if not _free(boss,2):
		for c in far:
			if _free(c,2):
				boss=c
				break
		if not _free(boss,2):return false
	_place(boss,"boss")
	_reserve(boss,2)
	# Low ruins, each climbed from four sides. Optional, never the only way through.
	var count=0
	for c in cells:
		if not _free(c,2):continue
		var top=land[c]
		top.kind="high"
		top.pos.y=1.8
		ridge_cells.append(c)
		for i in 4:
			var side=DIR[i]
			var slope=land[c+side]
			slope.kind="stairs" if i%2==0 else "ramp"
			slope.pos.y=.90
			slope.grade=Vector2(-side)*.225
			slope.axis=-side
			slope.src=land[c+side*2].id
			slope.dst=top.id
		_reserve(c,1)
		count+=1
		if count==roundi(3.*area_factor):break
	if not count:return false
	# Local clefts. The intact bridge is a shortcut, not a corridor.
	for c in cells:
		if not _free(c,2):continue
		var side=_pick(DIR)
		var across=Vector2i(side.y,-side.x)
		for sign_side in [-1,1]:
			var k=c+across*sign_side
			plan.tiles.erase(land[k])
			land.erase(k)
		var t=land[c]
		t.kind="bridge"
		t.axis=side
		t.src=land[c-side].id
		t.dst=land[c+side].id
		branch.append(c)
		_reserve(c,1)
		if branch.size()==roundi(2.*area_factor):break
	if branch.is_empty():return false
	for c in cells:
		if not land.has(c) or protected.has(c):continue
		for step in DIR:
			var ok=true
			for j in range(1,5):
				var n=c+step*j
				var perp=Vector2i(step.y,-step.x)
				if land.has(n) or land.has(n+perp) or land.has(n-perp):
					ok=false
					break
			if ok: fringe.append([c,step])
	if fringe.is_empty():return false
	_mix(fringe)
	var chosen=fringe.pop_back()
	gate=chosen
	_reserve(chosen[0],1)
	# Secret ledge backed against the exterior drop, requiring the cracked wall.
	if rng.randf()<.70:
		for pair in fringe:
			if protected.has(pair[0]):continue
			var c=pair[0]+pair[1]
			var t=_stamp(c)
			_place(c,"hidden")
			t.normal=_offset(pair[1])
			plan._object("wall",t.pos-t.normal*4.18,"wall",{"normal":t.normal,"wide":true})
			_reserve(c,1)
			break
	# Ensure the first shop is discoverable without crossing most of the map.
	var roles=["shop","forge"]
	if rng.randf()<.85:roles.append("reward")
	if rng.randf()<.77:roles.append("altar")
	for role in roles:
		var pool=[]
		for c in cells:
			if not land.has(c) or protected.has(c) or not _free(c,1):continue
			if role=="shop" and Vector2(c).length()>6.6:continue
			pool.append(c)
		if pool.is_empty():return false
		var site=_pick(pool)
		_place(site,role)
		_reserve(site,1)
	return true

func _connect_land():
	# Reindex after carving local fissures. The saved links also support validation.
	for i in plan.tiles.size():plan.tiles[i].id=i
	for c in land:
		var t=land[c]
		if t.has("axis"):
			t.src=land[c-t.axis].id
			t.dst=land[c+t.axis].id
		for step in DIR:
			if not land.has(c+step):
				t.exits.append(step)
				continue
			if step.x<0 or step.y<0:continue
			var n=land[c+step]
			if t.kind=="hidden" or n.kind=="hidden":
				plan.links.append([t.id,n.id])
				continue
			if (t.has("axis") and t.axis.abs()!=step.abs()) or (n.has("axis") and n.axis.abs()!=step.abs()):continue
			var mid=(t.pos+n.pos)*.5
			if absf(plan.height(t,mid)-plan.height(n,mid))<.01:
				plan.links.append([t.id,n.id])
	var start=land[gate[0]]
	var v=_offset(gate[1])
	var previous=start.id
	for i in 3:
		var p=start.pos+v*(7.5+i*5.1)+U*([.6,1.2,.75][i])
		var tile=plan._tile(p,Vector2.ONE*3.2,"platform")
		tile.biome="ruin"
		plan.links.append([previous,tile.id])
		previous=tile.id
		if i==2:plan._object("chest",p,"summit",{"group":"summit"})

func _populate(cells):
	var order=[]
	for c in cells:
		if not land.has(c) or protected.has(c):continue
		var t=land[c]
		if t.kind=="field":order.append(t)
	_mix(order)
	# Space the glades apart. Every third glade has a spike trap.
	var clearings=[]
	var wanted:=roundi(37.*area_factor)
	for t in order:
		var p=t.pos+Vector3(rng.randf_range(-2.5,2.5),0,rng.randf_range(-2.5,2.5))
		if p.length()<21:continue
		var available=true
		for q in clearings:
			if p.distance_squared_to(q)<14.0*14.0:
				available=false
				break
		if not available:continue
		clearings.append(p)
		protected[t.cell]=true
		if clearings.size()==wanted:break
	if clearings.size()<wanted:return false
	for i in range(0,clearings.size(),3):
		var p:Vector3=clearings[i]
		var center=Vector3(roundf(p.x/STEP)*STEP,0,roundf(p.z/STEP)*STEP)
		plan._object("spike",center+Vector3(-1.7,0,2.35))
	# v7 consumed 38 draws here. Preserve seeded breakables and terrain decorations.
	for _i in 38: rng.randi()
	# Single trees, clearings and breakables sit clear of the axes through each parcel.
	var debris=0
	for t in order:
		if protected.has(t.cell):continue
		var u=Vector3(_pick([-1,1])*rng.randf_range(1.55,2.93),0,_pick([-1,1])*rng.randf_range(1.55,2.93))
		if (t.pos+u).length()<17.:continue
		if debris<roundi(76.*area_factor) and rng.randf()<.38:
			plan._object(_pick(["barrel","pot","crate"]),t.pos+u)
			debris+=1
		elif rng.randf()<.69:
			# Reserve the same sites through terrain and encounter placement so
			# existing seeds retain their trees, chests and enemy positions.
			t.block=u
			if t.biome in ["heath","moss"] and rng.randf()>.18:
				t.prop="pine"
	return true

func build(owner,flat):
	plan=owner
	rng=plan.rng
	area_factor=plan.Settings.area_factor(plan.config)
	phase=rng.randf_range(0.,TAU)
	var cells=_shape()
	if not _features(cells):return false
	_connect_land()
	return _populate(cells)
