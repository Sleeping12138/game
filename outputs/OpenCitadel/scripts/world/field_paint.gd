extends RefCounted
## Open land meshes share a world-space pigment field. No decorative rim or wall at a seam.
const Castle=preload("res://scripts/world/castle.gd")
const Batch=preload("res://scripts/world/masonry.gd")
const Soil=preload("res://scripts/world/soil.gdshader")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const GRASS={"moss":["#2c6353","#578e60","#82b871","#d8db7c"],"heath":["#74583d","#a18845","#cca557","#f4d77b"],"ash":["#624052","#96505d","#c56b56","#ffa871"],"ruin":["#314c57","#406e6b","#649a84","#93bb98"]}
var plane=PlaneMesh.new()
func _init(phase):
	plane.size=Vector2(8.,8.)
	var mat=ShaderMaterial.new()
	mat.shader=Soil
	mat.set_shader_parameter("phase",phase)
	plane.material=mat

func build(root,t,mode):
	var draw=mode!=Castle.Build.COLLISION
	var solid=mode!=Castle.Build.VISUAL
	var b=Batch.new(root,solid)
	if t.has("axis"):
		_crossing(b,t,draw)
		b.finish()
		return
	if solid:
		b.solid(-UP*1.4,Vector3(8,2.8,8))
		if t.has("remnants"):
			for j in t.remnants.size():
				var h=(4-j%3)*.466+.106
				b.solid(t.remnants[j]+UP*h*.5,Vector3(.8,h,.67),UP*(-PI*.25))
		if t.has("block"):
			b.solid(t.block+UP*1.3,Vector3(1.1,2.6,1.1))
	if not draw:return
	var surface=MeshInstance3D.new()
	surface.mesh=plane
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surface)
	var r=RandomNumberGenerator.new()
	r.seed=t.seed
	if t.kind=="high":
		b.box(-UP*.926,Vector3(8,1.84,8),Castle.WALL[1])
		for y in [.09,.44,1.22]:
			b.box(-UP*y,Vector3(8.05,.14,8.05),Castle.TRIM if y<.2 else Castle.MORTAR)
		Castle.seal(b,Vector3.ZERO,2.65,Castle.GOLD)
		Castle.brazier(root,b,Vector3(-2.4,0,-2.35),false)
	for delta in t.exits:
		var dir=Vector3(delta.x,0,delta.y)
		var perp=Vector3(-dir.z,0,dir.x)
		var rot=UP*atan2(-dir.z,dir.x)
		for i in 8:
			var at=dir*3.53+perp*(i-3.5)
			var deep=r.randf_range(4.4,6.8)
			b.box(at-UP*(deep*.5+.012),Vector3(r.randf_range(.94,1.18),deep,.999),Castle.WALL[r.randi_range(0,4)],rot)
			b.box(at-UP*.172,Vector3(1.11,.34,.984),Castle.DARK,rot)
			for j in r.randi_range(1,3):
				var clump=at+dir*.56+perp*r.randf_range(-.31,.31)
				b.box(clump-UP*r.randf_range(.12,.49),Vector3(.105,r.randf_range(.27,1.16),.16),Castle.MOSS,rot)
	_cover(b,t,r)
	if t.has("block"): _landmark(root,b,t,r)
	if t.kind=="entry":
		Castle.seal(b,Vector3.ZERO,2.31,"#d6a963")
		Castle.seal(b,Vector3.ZERO,1.97,"#787a91")
		for i in 8:
			var p=Z.rotated(UP,i*PI*.25)
			b.box(p*2.29+UP*.039,Vector3(.26,.044,.26),Castle.GOLD,UP*(i*PI*.25+.7854))
	if t.kind=="boss":
		Castle.seal(b,Vector3.ZERO,5.1,"#c85e52")
		Castle.seal(b,Vector3.ZERO,4.74,Castle.BRASS)
		for side in [-1,1]:
			Castle.brazier(root,b,Vector3(side*6.25,0,side*6.25),true)
	elif t.kind in ["reward","altar","hidden"]:
		Castle.seal(b,Vector3.ZERO,3.41,"#e5ab55")
	elif t.kind in ["shop","forge"]:
		Castle.brazier(root,b,Vector3(2.75,0,2.25),false)
	# Fragments of the gate mark the starting meadow. No surrounding wall.
	if t.has("remnants"):
		for side in [-1,1]:
			var p=t.remnants[0 if side<0 else 3]
			_sunken(b,p,side,r)
			Castle.brazier(root,b,p+Vector3(.75,0,-.68),false)
	if t.cell in [Vector2i(1,0),Vector2i(0,-1),Vector2i(-1,-1),Vector2i(1,1)]:
		var p=Vector3(1.76,0,2.82)
		_grove(b,p,r,1.25)
	b.finish()

func _crossing(b,t,draw):
	var dir=Vector3(t.axis.x,0,t.axis.y)
	var side=Vector3(-dir.z,0,dir.x)
	var turn=atan2(-dir.z,dir.x)
	if t.kind=="bridge":
		b.solid(-UP*.31,Vector3(8.,.62,8.))
		if not draw:return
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

func _cover(b,t,r):
	var colors=GRASS[t.biome]
	for j in r.randi_range(11,24):
		var p=Vector3(r.randf_range(-3.92,3.92),0,r.randf_range(-3.92,3.92))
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
		else:
			b.box(p+UP*.006,Vector3(.32,.013,.23)*thick,colors[0],UP*yaw)
			for k in [-1,0,1]:
				var h=r.randf_range(.115,.31)*thick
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
			var dims=Vector3(r.randf_range(.43,1.07),.053,r.randf_range(.37,.78))
			var turn=UP*r.randf_range(-.47,.47)
			b.box(q,dims,Castle.SLATE[i%5] if t.biome=="ruin" else ["#55605c","#636962","#666761"][i%3],turn)
			b.box(q+UP*.028,dims*Vector3(.89,.31,.88),Castle.SLATE[(i+1)%5] if t.biome=="ruin" else ["#63756e","#737971","#747570"][i%3],turn)
	if r.randf()<.63:_grove(b,Vector3(r.randf_range(-2.8,2.8),0,r.randf_range(-2.8,2.8)),r,.84)

func _grove(b,p,r,s):
	for i in 4:
		var off=p+Vector3(r.randf_range(-.65,.65),0,r.randf_range(-.64,.64))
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

func _landmark(root,b,t,r):
	var p=t.block
	var nodes=[]
	var pivot=Node3D.new()
	var height=r.randf_range(2.65,4.55)
	pivot.position=p+UP*height*.5
	pivot.set_meta("radius2",4.96)
	root.add_child(pivot)
	nodes.append(pivot)
	root.set_meta("occluders",nodes)
	var crown=Batch.new(pivot,false)
	if t.prop=="pine":
		b.add("oct",p+UP*.54,Vector3(.68,1.13,.68),"#523936")
		b.add("oct",p+UP*.009,Vector3(height*.66,.013,height*.57),"#253f3f")
		var canopy=[["#183938","#21554b","#34745a","#50976b"],["#192e3a","#224d50","#326966","#579776"],["#233d36","#385749","#538057","#8ca45e"]][r.randi_range(0,2)]
		var lean=Vector3(r.randf_range(-.09,.09),0,r.randf_range(-.09,.09))
		for i in 3:
			var size=(1.04-i*.22)*height*.62
			var q=UP*height*(-.094+i*.194)+lean*i
			crown.add("cone",q,Vector3(size,height*.436,size),canopy[i],UP*.31*i)
			crown.add("cone",q+UP*height*.089,Vector3(size*.89,height*.51,size*.89),canopy[i+1],UP*(i+.64))
			for j in 6:
				var yaw=TAU*j/6.+i*.63
				var sprig=Vector3(cos(yaw),0,sin(yaw))
				var point=q+sprig*size*.33-UP*height*r.randf_range(.085,.13)
				crown.add("cone",point,Vector3(size*.396,height*.26,size*.421),canopy[i+1] if j%3!=1 else canopy[i],Vector3(.18,-yaw,.27))
		for j in 6:
			var a=TAU*j/6.
			b.box(p+Vector3(cos(a),.16,sin(a))*.43,Vector3(.57,.22,.2),"#493938",Vector3(0,-a,-.31))
	else:
		b.box(p+UP*.24,Vector3(1.25,.48,1.25),Castle.DARK)
		b.box(p+UP*.53,Vector3(1.12,.14,1.12),Castle.TRIM)
		crown.box(UP*.17,Vector3(.89,height-.72,.89),Castle.WALL[2])
		crown.box(UP*(height*.5-.15),Vector3(1.12,.26,1.12),Castle.TRIM)
		crown.box(UP*(height*.5-.019),Vector3(1.21,.064,1.02),Castle.MOSS)
		crown.box(Vector3(.0,.07,-.46),Vector3(.6,height*.48,.07),Castle.RED)
		crown.box(Vector3(.0,.15,-.5),Vector3(.21,.21,.05),Castle.GOLD,Z*.785)
	crown.finish()
