extends RefCounted
## Open land meshes share a world-space pigment field. No decorative rim or wall at a seam.
const Castle=preload("res://scripts/world/castle.gd")
const ARENA_HALF:=preload("res://scripts/world/forest_spawns.gd").ARENA_HALF
const Batch=preload("res://scripts/world/masonry.gd")
const Terraces=preload("res://scripts/world/terraces.gd")
const River=preload("res://scripts/world/water_mesh.gd")
const Grass=preload("res://scripts/environment/grass.gd")
const Trees=preload("res://scripts/environment/trees.gd")
var understory=preload("res://scripts/world/understory.gd").new()
var moon
var water
var grass
var trees
var shrine:=Vector3.INF
const Soil=preload("res://scripts/world/soil.gdshader")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const GRASS={"moss":["#2c6353","#578e60","#82b871","#d8db7c"],"heath":["#74583d","#a18845","#cca557","#f4d77b"],"ash":["#624052","#96505d","#c56b56","#ffa871"],"ruin":["#314c57","#406e6b","#649a84","#93bb98"]}
var plane=PlaneMesh.new()
func _init(phase,quality:int=1):
	moon=preload("res://moon/bank.gd").new(phase,quality)
	understory.moon=moon
	water=River.new(phase,quality)
	grass=Grass.new(phase,quality)
	trees=Trees.new(phase,quality)
	trees.moon=moon
	water.moon=moon
	plane.size=Vector2(8.,8.)
	var mat=ShaderMaterial.new()
	mat.shader=Soil
	mat.set_shader_parameter("reduced",moon.mobile)
	mat.set_shader_parameter("quality",quality)
	mat.set_shader_parameter("phase",phase)
	plane.material=mat
	grass.bind_soil(mat)

func tick(seconds:float, player:Vector3):
	plane.material.set_shader_parameter("player",player)
	moon.tick(seconds,player)
	grass.tick(seconds,player)
	trees.tick(seconds,player)
	water.tick(seconds,player)

func set_quality(tier:int):
	plane.material.set_shader_parameter("quality",tier)
	moon.set_quality(tier)
	grass.set_quality(tier)
	trees.set_quality(tier)
	water.set_quality(tier)

func build(root,t,mode,water_ready=false):
	var draw=mode!=Castle.Build.COLLISION
	var solid=mode!=Castle.Build.VISUAL
	var b=Batch.new(root,solid)
	if t.has("axis"):
		_crossing(b,t,draw)
		if draw and not moon.cluster.is_empty():moon.finish(root,t,false)
		b.finish()
		return
	if solid:
		if t.has("heights") or t.has("ground"): Terraces.collision(root,t)
		else: b.solid(-UP*1.4,Vector3(8,2.8,8))
		if t.has("forest") and not t.forest.is_empty(): _grove_collision(root,t)
		if t.has("remnants"):
			for j in t.remnants.size():
				var h=(4-j%3)*.466+.106
				b.solid(t.remnants[j]+UP*h*.5,Vector3(.8,h,.67),UP*(-PI*.25))
		if t.has("block") and t.get("prop","")=="pine":
			b.solid(t.block+UP*1.3,Vector3(1.1,2.6,1.1))
	if not draw:return
	if t.has("heights") or t.has("surface"):
		Terraces.new().paint(root,t,plane.material,true)
		grass.build(root,t,understory.meadows.get(t.get("id",-1),[]))
		if not water_ready:water.build(root,t,b)
		moon.span(root,t)
	else:
		var surface=MeshInstance3D.new()
		surface.mesh=plane
		surface.add_to_group("terrain_surface")
		surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(surface)
	var r=RandomNumberGenerator.new()
	r.seed=t.seed
	if t.kind=="high":
		b.box(-UP*.926,Vector3(8,1.84,8),Castle.WALL[1])
		for y in [.09,.44,1.22]:
			b.box(-UP*y,Vector3(8.05,.14,8.05),Castle.TRIM if y<.2 else Castle.MORTAR)
		Castle.seal(b,Vector3.ZERO,2.65,Castle.GOLD)
		moon.lamp(root,t.pos,Vector3(-2.4,0,-2.35))
	for delta in t.exits:
		if t.has("surface"): break # Vertical exposed rim already belongs to the parcel.
		var dir=Vector3(delta.x,0,delta.y)
		var perp=Vector3(-dir.z,0,dir.x)
		var rot=UP*atan2(-dir.z,dir.x)
		for i in 8:
			var at=dir*3.53+perp*(i-3.5)
			if t.has("heights"):
				var x=clampi(floori(at.x)+5,1,8)
				var z=clampi(floori(at.z)+5,1,8)
				at.y=Terraces.cap(t.depth[z*10+x])-t.pos.y
			var deep=r.randf_range(6.4,9.8)
			b.box(at-UP*(deep*.5+.012),Vector3(r.randf_range(.94,1.18),deep,.999),Castle.WALL[r.randi_range(0,4)],rot)
			b.box(at-UP*.172,Vector3(1.11,.34,.984),Castle.DARK,rot)
			for j in r.randi_range(1,3):
				var clump=at+dir*.56+perp*r.randf_range(-.31,.31)
				b.box(clump-UP*r.randf_range(.12,.49),Vector3(.105,r.randf_range(.27,1.16),.16),Castle.MOSS,rot)
	if t.has("surface"):
		understory.grow(root,t,b)
	elif maxf(absf(t.pos.x-shrine.x),absf(t.pos.z-shrine.z))>ARENA_HALF+4.:
		_cover(b,t,r)
	if t.has("forest") and not t.forest.is_empty():
		trees.build_grove(root,t)
		for p:Vector3 in t.forest: _shadow(b,t,p)
	if t.has("block") and t.get("prop","")=="pine": _pine(b,t,r)
	if t.kind=="entry":
		Castle.seal(b,Vector3.ZERO,2.31,"#d6a963")
		Castle.seal(b,Vector3.ZERO,1.97,"#787a91")
		for i in 8:
			var p=Z.rotated(UP,i*PI*.25)
			b.box(p*2.29+UP*.039,Vector3(.26,.044,.26),Castle.GOLD,UP*(i*PI*.25+.7854))
	if t.kind=="boss":
		_shrine(b)
	elif t.kind in ["reward","altar","hidden"]:
		Castle.seal(b,Vector3.ZERO,3.41,"#e5ab55")
	elif t.kind in ["shop","forge"]:
		moon.lamp(root,t.pos,Vector3(2.75,0,2.25),false)
	# Fragments of the gate mark the starting meadow. No surrounding wall.
	if t.has("remnants"):moon.ruins(root,t)
	if t.kind=="entry":moon.lamp(root,t.pos,Vector3(2.87,0,3.44),false)
	if not t.has("surface"):moon.courtyard(t,shrine)
	moon.finish(root,t)
	if not t.has("surface") and t.cell in [Vector2i(1,0),Vector2i(0,-1),Vector2i(-1,-1),Vector2i(1,1)]:
		var p=Vector3(1.76,0,2.82)
		_grove(b,p,r,1.25,t)
	b.finish()

# Low antler inlays at the corners keep the middle free for attack markings.
func _shrine(b):
	var marks:=roundi(ARENA_HALF/1.74)
	var spacing:=ARENA_HALF/marks
	for j in 4:
		var turn:=j*PI*.5
		var x:=X.rotated(UP,turn)
		var z:=Z.rotated(UP,turn)
		var corner:Vector3=(x+z)*ARENA_HALF
		for side in [-1.,1.]:
			var dir:Vector3=x if side<0. else z
			var yaw:float=turn if side<0. else turn+PI*.5
			for k in marks:
				var p:Vector3=corner-dir*((k+.5)*spacing)
				b.box(p+UP*.016,Vector3(spacing-.05,.032,.22),"#4c6052",UP*yaw)
				b.box(p+UP*.036,Vector3(spacing-.21,.012,.047),"#a8b279",UP*yaw)
		var center:=corner+(x+z)*.52
		moon.one(b.root,shrine,"votive",center,turn+PI*.25)

# These crossings have two deliberately missing parcels beside the bridge.
# A continuous dark gorge closes their sightlines from high peaks. All of
# it sits below the fall trigger; it never contributes a walkable collider.
func _ravine(b,side:Vector3,dir:Vector3,turn:float):
	var rot:=UP*turn
	b.box(-UP*9.91,Vector3(8.04,.24,24.04),"#151e30",rot)
	for k in [-1.,1.]:
		# The bridge replaces a ground column. Close the abutments below it.
		b.box(dir*(4.04*k)-UP*5.22,Vector3(.16,9.48,8.03),"#293142",rot)
		for j in 4:
			var p:Vector3=side*(k*(5.5+j*1.55))+dir*(2.96 if j%2==0 else -3.1)
			var y:=1.22-.14*j
			b.box(p-UP*(9.83-y*.5),Vector3(1.7,y,2.),"#27324a",rot)
			b.box(p-UP*(9.78-y),Vector3(1.32,.26,1.7),"#364054",rot)

func _crossing(b,t,draw):
	var dir=Vector3(t.axis.x,0,t.axis.y)
	var side=Vector3(-dir.z,0,dir.x)
	var turn=atan2(-dir.z,dir.x)
	if t.kind=="bridge":
		b.solid(-UP*.31,Vector3(8.,.62,8.))
		if not draw:return
		_ravine(b,side,dir,turn)
		moon.one(b.root,t.pos,"viaduct",Vector3.ZERO,atan2(dir.x,dir.z))
		return
	# Precisely matching slopes and solid side faces, with a smooth collision surface
	# even when dressed as steps. An elevated ruin can be approached from four sides.
	if b.with_collision:
		var shape=ConvexPolygonShape3D.new()
		var pts=PackedVector3Array()
		for i in [-1,1]:
			for j in [-1,1]:
				var q=dir*i*4.+side*j*4.
				pts.append(q+UP*(i*.9))
				pts.append(q-UP*1.24)
		shape.points=pts
		var node=CollisionShape3D.new()
		node.shape=shape
		var body=StaticBody3D.new()
		body.collision_mask=0
		body.add_child(node)
		b.root.add_child(body)
	if not draw:return
	var stairs=t.kind=="stairs"
	var rows=14 if stairs else 7
	for j in rows:
		var dx=8./rows
		var x=(j+.5)*dx-4.
		var center=dir*x+UP*(x*.225)
		var angle=Vector3(0,turn,0 if stairs else atan(.225))
		b.box(dir*x+UP*(x*.225-1.15)*.5,Vector3(dx,x*.225+1.04,7.99),Castle.MORTAR,UP*turn)
		for k in 6:
			var q=center+side*(k-2.5)*(8./6.)
			b.box(q-UP*.09,Vector3(dx*(.978 if stairs else 1.014),.18,1.31),Castle.SLATE[(j+2*k)%6],angle)
			if not moon.cluster.has("trailstone"):moon.cluster.trailstone=[]
			var shape:=Vector3(dx*.946,.72,1.325)
			var basis:=Basis.from_euler(angle).scaled_local(shape)
			moon.cluster.trailstone.append(Transform3D(basis,q+UP*.007))
			if k in [0,5] and j%3==0:
				moon.scatter("snowbell" if j%2 else "hartleaf",q+side*(k-2.5)*.155,.56,turn+j)

# The original 3.2 m landing and gaps belong to Castle.build.
func jump_carving(root,t):
	for j in 4:
		var turn:=j*PI*.5
		var side:=X.rotated(UP,turn)
		var dir:=Z.rotated(UP,turn)
		for i in [-1,0,1]:
			moon.scatter("outcrop",dir*1.39+side*i*1.011-UP*.094,1.,turn,Vector3(.976,1.05,.64))
			moon.scatter("trailstone",dir*1.244+side*i*1.034,1.,turn,Vector3(1.01,.79,.698))
		moon.scatter("dust",dir*1.34+UP*.73,.354)
		moon.scatter("snowbell",dir*1.34+side*1.35,.54,turn)
	moon.finish(root,t,false)

# Trunks use a single immutable cylinder shape and one body per grove.
static var trunk:CylinderShape3D
func _grove_collision(root:Node3D,t:Dictionary):
	if not trunk:
		trunk=CylinderShape3D.new()
		trunk.radius=.35
		trunk.height=2.6
	var body:=StaticBody3D.new()
	body.collision_mask=0
	root.add_child(body)
	for p:Vector3 in t.forest:
		var shape:=CollisionShape3D.new()
		shape.position=p+UP*1.3
		shape.shape=trunk
		body.add_child(shape)

func _shadow(b,t,p:Vector3):
	# Project small strips onto the actual nearby shelves, never across a drop.
	for j in 3:
		var q:=p+Vector3(-.42*j,0,.21*j)
		if absf(q.x)>=4. or absf(q.z)>=4.:continue
		var y:=Terraces.cover_at(t,q)
		if absf(p.y-y)>.46:continue
		q.y=y+.008
		q.x=clampf(q.x,floorf(q.x)+.36,floorf(q.x)+.64)
		q.z=clampf(q.z,floorf(q.z)+.36,floorf(q.z)+.64)
		b.add("oct",q,Vector3(.72,.012,.67),"#223e3b" if j==0 else "#294d43")

func _cover(b,t,r):
	var colors=GRASS[t.biome]
	for j in r.randi_range(21,37):
		var p=Vector3(r.randf_range(-3.92,3.92),0,r.randf_range(-3.92,3.92))
		p.y=Terraces.cover_at(t,p)
		if p.y < -20.:continue
		var q=p+t.pos
		if q.length_squared()<8. or (t.kind!="field" and p.length()<3.):continue
		var thick=r.randf_range(.5,1.3)
		var yaw=r.randf_range(0.,TAU)
		var off=Vector3(cos(yaw),0,sin(yaw))*.17
		if j%6==0:
			b.box(p+UP*.006,Vector3(.59,.012,.32)*thick,colors[0],UP*yaw)
			for i in 3:
				var dim=r.randf_range(.05,.18)
				b.box(p+off*(i-1)+UP*dim*.36,Vector3(dim,dim*.85,dim*1.24),Castle.SLATE[(i+j)%6],Vector3(i*.37,yaw,0))
		elif not t.has("heights") or j%4==1:
			# Keep the little flower clusters among the animated blades.
			b.box(p+UP*.006,Vector3(.32,.013,.23)*thick,colors[0],UP*yaw)
			for k in [-1,0,1]:
				var h=r.randf_range(.13,.4)*thick
				b.box(p+off*.58*k+UP*h*.46,Vector3(.073,h,.072),colors[(k+j+1)%3],Vector3(.36*k,-yaw,-.43*k))
			if j%4==1:
				for i in 3:
					b.box(p+off*(i-1)+UP*(.218+i*.046)*thick,Vector3(.085,.085,.085),colors[3],UP*yaw)
	if t.kind!="field":return
	var near=t.pos.length()<17.
	if r.randf()<.44 or near:
		var p=Vector3(r.randf_range(-2.,2.),0,r.randf_range(-2.,2.))
		for i in r.randi_range(3,8):
			var q=p+Vector3(r.randf_range(-1.67,1.67),0,r.randf_range(-1.6,1.6))
			q.y=Terraces.cover_at(t,q)
			if q.y < -20.:continue
			var dims=Vector3(r.randf_range(.33,.79),.053,r.randf_range(.27,.57))
			var turn=UP*r.randf_range(-.47,.47)
			b.box(q,dims,Castle.SLATE[i%5] if t.biome=="ruin" else ["#55605c","#636962","#666761"][i%3],turn)
			b.box(q+UP*.028,dims*Vector3(.89,.31,.88),Castle.SLATE[(i+1)%5] if t.biome=="ruin" else ["#63756e","#737971","#747570"][i%3],turn)
	if r.randf()<.63:_grove(b,Vector3(r.randf_range(-2.8,2.8),0,r.randf_range(-2.8,2.8)),r,.84,t)

func _grove(b,p,r,s,t):
	for i in 4:
		var off=p+Vector3(r.randf_range(-.65,.65),0,r.randf_range(-.64,.64))
		off.y=Terraces.cover_at(t,off)
		if off.y < -20: continue
		var k=r.randf_range(.24,.62)*s
		b.box(off+UP*k*.23,Vector3(k,k*.51,k*.9),"#265450",UP*r.randf_range(-.6,.6))
		b.box(off+UP*k*.47,Vector3(k*.82,k*.34,k*.69),"#4c8062",UP*r.randf_range(-.6,.6))
		for j in 2:b.box(off+X*(j-.45)*k*.54+UP*k*.675,Vector3(.084,.071,.105),"#ffc565" if i%2 else "#d96749",UP*.3*j)

func _sunken(b,p,k,r):
	for j in 3:
		var q=p+Vector3(k*j*.58,0,k*j*.58)
		var n=4-j
		for h in n:
			b.box(q+UP*(.23+h*.467),Vector3(.799,.447,.67),Castle.WALL[(h+j)%5],UP*(-PI*.25))
		b.box(q+UP*(n*.466+.047),Vector3(.819,.13,.76),Castle.MOSS if j%2 else Castle.TRIM,UP*(-PI*.25))
		for i in 3:
			b.box(q+UP*(n*.46+.136)+X*r.randf_range(-.17,.15),Vector3(.1,.20,.13),"#7dad68",Z*(i-.82)*.51)

func _pine(b,t,r):
	var p=t.block
	var height=r.randf_range(3.6,5.6)
	if t.has("surface"): _shadow(b,t,p)
	else: b.add("oct",p+UP*.009,Vector3(height*.66,.013,height*.57),"#253f3f")
	trees.build(b.root,t,height * Trees.PLANTING_SCALE)
