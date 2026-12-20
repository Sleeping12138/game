extends RefCounted
## Open land meshes share a world-space pigment field. No decorative rim or wall at a seam.
const Castle=preload("res://scripts/world/castle.gd")
const ARENA_HALF:=preload("res://scripts/world/forest_spawns.gd").ARENA_HALF
const Batch=preload("res://scripts/world/masonry.gd")
const Terraces=preload("res://scripts/world/terraces.gd")
const River=preload("res://scripts/world/water_mesh.gd")
const Grass=preload("res://scripts/environment/grass.gd")
const Trees=preload("res://scripts/environment/trees.gd")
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
	water=River.new(phase,quality)
	grass=Grass.new(phase,quality)
	trees=Trees.new(phase,quality)
	plane.size=Vector2(8.,8.)
	var mat=ShaderMaterial.new()
	mat.shader=Soil
	mat.set_shader_parameter("quality",quality)
	mat.set_shader_parameter("phase",phase)
	plane.material=mat
	grass.bind_soil(mat)

func tick(seconds:float, player:Vector3):
	plane.material.set_shader_parameter("player",player)
	grass.tick(seconds,player)
	trees.tick(seconds,player)
	water.tick(seconds,player)

func set_quality(tier:int):
	plane.material.set_shader_parameter("quality",tier)
	grass.set_quality(tier)
	trees.set_quality(tier)
	water.set_quality(tier)

func build(root,t,mode):
	var draw=mode!=Castle.Build.COLLISION
	var solid=mode!=Castle.Build.VISUAL
	var b=Batch.new(root,solid)
	if t.has("axis"):
		_crossing(b,t,draw)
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
		if t.has("block"):
			b.solid(t.block+UP*1.3,Vector3(1.1,2.6,1.1))
	if not draw:return
	if t.has("heights") or t.has("surface"):
		Terraces.new().paint(root,t,plane.material,true)
		grass.build(root,t)
		water.build(root,t,b)
		Terraces.footbridge(b,t)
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
		Castle.brazier(root,b,Vector3(-2.4,0,-2.35))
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
		_shelf_cover(b,t,r)
	elif maxf(absf(t.pos.x-shrine.x),absf(t.pos.z-shrine.z))>12.:
		_cover(b,t,r)
	if t.has("forest") and not t.forest.is_empty():
		trees.build_grove(root,t)
		for p:Vector3 in t.forest: _shadow(b,t,p)
	if t.has("block"): _landmark(b,t,r)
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
		Castle.brazier(root,b,Vector3(2.75,0,2.25))
	# Fragments of the gate mark the starting meadow. No surrounding wall.
	if t.has("remnants"):
		for side in [-1,1]:
			var p=t.remnants[0 if side<0 else 3]
			_sunken(b,p,side,r)
			Castle.brazier(root,b,p+Vector3(.75,0,-.68))
	if not t.has("surface") and t.cell in [Vector2i(1,0),Vector2i(0,-1),Vector2i(-1,-1),Vector2i(1,1)]:
		var p=Vector3(1.76,0,2.82)
		_grove(b,p,r,1.25,t)
	b.finish()

# The nine existing flat parcels already form a single 24 m clearing.
# Low antler inlays at the corners keep the middle free for attack markings.
func _shrine(b):
	for j in 4:
		var turn:=j*PI*.5
		var x:=X.rotated(UP,turn)
		var z:=Z.rotated(UP,turn)
		var corner:Vector3=(x+z)*ARENA_HALF
		for side in [-1.,1.]:
			var dir:Vector3=x if side<0. else z
			var yaw:float=turn if side<0. else turn+PI*.5
			for k in 5:
				var p:Vector3=corner-dir*(k*1.74+.87)
				b.box(p+UP*.016,Vector3(1.69,.032,.22),"#4c6052",UP*yaw)
				b.box(p+UP*.036,Vector3(1.53,.012,.047),"#a8b279",UP*yaw)
		var center:=corner+(x+z)*.86
		b.box(center+UP*.07,Vector3(1.44,.14,1.44),"#435051",UP*(turn+PI*.25))
		b.box(center+UP*.15,Vector3(1.04,.045,1.04),"#63746a",UP*(turn+PI*.25))
		var across:=(x-z).normalized()
		var axis:=(x+z).normalized()
		for side in [-1.,1.]:
			var stem:Vector3=center+across*side*.22+UP*.186
			b.box(stem,Vector3(.058,.022,.75),Castle.BRASS,UP*(turn+PI*.25+.33*side))
			for k in 2:
				var point:Vector3=stem+axis*(.22*k-.16)+across*side*(.12+.076*k)
				b.box(point,Vector3(.061,.023,.29),Castle.GOLD,UP*(turn+PI*.25+1.15*side))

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
		b.box(-UP*.46,Vector3(8,.77,7.98),Castle.DARK,UP*turn)
		for j in 11:
			var p=dir*((j-5)*8./11.)
			b.box(p-UP*.077,Vector3(.705,.154,8.),"#916040" if j%3 else "#a97550",UP*turn)
			for k in [-1,1]:
				b.box(p+side*3.61+UP*.008,Vector3(.107,.018,.107),"#453f4f",UP*turn)
		for k in [-1,1]:
			b.box(side*3.92,Vector3(8,.23,.135),Castle.BRASS,UP*turn)
			for j in [-1,1]:
				var p=dir*3.75*j+side*k*3.77
				b.box(p+UP*.2,Vector3(.32,.72,.32),Castle.DARK)
				b.box(p+UP*.55,Vector3(.36,.13,.36),Castle.BRASS)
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

# Keep roots on the selected top. A fallen branch needs two level cells,
# whereas small stone, flower and toadstool groups fit inside one cell.
func _shelf_cover(b,t,r):
	var colors=GRASS[t.biome]
	var height:PackedFloat32Array=t.surface
	for j in 18:
		var x:int=r.randi_range(0,7)
		var z:int=r.randi_range(0,7)
		var i:=(z+1)*10+x+1
		if t.depth[i]>0. or t.trail[i]>0:continue
		var p:=Vector3(x-3.5+r.randf_range(-.14,.14),height[i]-t.pos.y,z-3.5+r.randf_range(-.14,.14))
		var world:Vector3=t.pos+p
		var flat:=Vector2(world.x,world.z)
		if flat.length_squared()<9. or (t.has("deck") and t.deck.grow(.4).has_point(flat)):continue
		if t.has("block") and p.distance_squared_to(t.block)<.9:continue
		var turn:Vector3=Vector3.UP*r.randf_range(-.82,.82)
		if t.rock[i]>152 or j%5==0:
			var w:float=r.randf_range(.14,.41)
			var h:float=w*(.26+.75*t.rock[i]/255.)
			b.box(p+UP*h*.37,Vector3(w,h,.95*w),Castle.SLATE[j%5],turn)
			b.box(p+UP*h*.86,Vector3(w*.81,h*.18,.78*w),Castle.SLATE[(j+1)%5],turn)
		elif j==1 and x<7 and height[i+1]==height[i] and t.trail[i+1]==0 and t.depth[i+1]<=0.:
			b.box(p+X*.5+UP*.084,Vector3(1.48,.19,.19),"#604533",Vector3(0,.11,0))
			b.box(p+X*1.24+UP*.084-Z*.08,Vector3(.035,.15,.15),"#b88d5e")
			b.box(p+X*.29+UP*.21,Vector3(.084,.27,.089),"#634135",Vector3(0.,.14,.31))
		elif j%7==0:
			for side in [-1,1]:
				var stem:Vector3=p+X*side*.115
				var h:float=r.randf_range(.1,.23)
				b.box(stem+UP*h*.48,Vector3(.048,h,.048),"#d6c0a1")
				b.box(stem+UP*h,Vector3(.19,.094,.17),"#bd5140",turn)
				b.box(stem+UP*(h+.055),Vector3(.11,.048,.105),"#e3824f",turn)
		elif j%6==0:
			b.box(p+UP*.076,Vector3(.5,.19,.47),"#274d42",turn)
			b.box(p+UP*.162,Vector3(.38,.13,.36),"#467450",turn)
		elif j%3==0:
			for dx in [-1,0,1]:
				var h:float=r.randf_range(.21,.46)
				var a:Vector3=p+X*.103*dx
				b.box(a+UP*h*.48,Vector3(.051,h,.051),colors[1],Vector3(0.,0.,.06*dx))
				b.box(a+UP*h,Vector3(.09,.086,.09),colors[3],turn)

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

func _landmark(b,t,r):
	var p=t.block
	var height=r.randf_range(3.6,5.6) if t.prop=="pine" else r.randf_range(2.65,4.55)
	if t.prop=="pine" and (t.has("heights") or t.has("surface")):
		if t.has("surface"): _shadow(b,t,p)
		else: b.add("oct",p+UP*.009,Vector3(height*.66,.013,height*.57),"#253f3f")
		trees.build(b.root,t,height)
		return
	var middle=p+UP*height*.5
	if t.prop=="pine":
		b.add("oct",p+UP*.54,Vector3(.68,1.13,.68),"#523936")
		b.add("oct",p+UP*.009,Vector3(height*.66,.013,height*.57),"#253f3f")
		var canopy=[["#183938","#21554b","#34745a","#50976b"],["#192e3a","#224d50","#326966","#579776"],["#233d36","#385749","#538057","#8ca45e"]][r.randi_range(0,2)]
		var lean=Vector3(r.randf_range(-.09,.09),0,r.randf_range(-.09,.09))
		for i in 3:
			var size=(1.04-i*.22)*height*.59
			var q=middle+UP*height*(-.094+i*.194)+lean*i
			b.add("cone",q,Vector3(size,height*.436,size),canopy[i],UP*.31*i)
			b.add("cone",q+UP*height*.089,Vector3(size*.89,height*.51,size*.89),canopy[i+1],UP*(i+.64))
			for j in 6:
				var yaw=TAU*j/6.+i*.63
				var sprig=Vector3(cos(yaw),0,sin(yaw))
				var point=q+sprig*size*.33-UP*height*r.randf_range(.085,.13)
				b.add("cone",point,Vector3(size*.396,height*.26,size*.421),canopy[i+1] if j%3!=1 else canopy[i],Vector3(.18,-yaw,.27))
		for j in 6:
			var a=TAU*j/6.
			b.box(p+Vector3(cos(a),.16,sin(a))*.43,Vector3(.57,.22,.2),"#493938",Vector3(0,-a,-.31))
	else:
		b.box(p+UP*.24,Vector3(1.25,.48,1.25),Castle.DARK)
		b.box(p+UP*.53,Vector3(1.12,.14,1.12),Castle.TRIM)
		b.box(middle+UP*.17,Vector3(.89,height-.72,.89),Castle.WALL[2])
		b.box(middle+UP*(height*.5-.15),Vector3(1.12,.26,1.12),Castle.TRIM)
		b.box(middle+UP*(height*.5-.019),Vector3(1.21,.064,1.02),Castle.MOSS)
		b.box(middle+Vector3(.0,.07,-.46),Vector3(.6,height*.48,.07),Castle.RED)
		b.box(middle+Vector3(.0,.15,-.5),Vector3(.21,.21,.05),Castle.GOLD,Z*.785)
