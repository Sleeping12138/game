extends RefCounted
## Open-bottomed rock fins, calcite pendants and alluvium in one draw per
## visible parcel. The original solid wall remains continuous behind them.
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const STEP:=[-10,1,10,-1]
const AXES:=[-Z,X,Z,-X]
var points:=PackedVector3Array()
var colors:=PackedColorArray()
var uv:=PackedVector2Array()
var centers:=PackedVector2Array()
var anchor:=Vector2.ZERO
var rng:=RandomNumberGenerator.new()

func _face(a:Vector3,b:Vector3,c:Vector3,color:Color,key:Vector2):
	points.append(a)
	points.append(b)
	points.append(c)
	for j in 3:
		colors.append(color)
		uv.append(key)
		centers.append(anchor)

func _facet(p:Vector3,u:Vector3,v:Vector3,tip:Vector3,col:Color,key:Vector2):
	var a:=p+u+v
	var b:=p-u+v*.72
	var c:=p-u-v
	var d:=p+u-v*.82
	_face(a,b,tip,col,key)
	_face(b,c,tip,col*.69,key)
	_face(c,d,tip,col*.52,key)
	_face(d,a,tip,col*.85,key)
	_face(a,b,c,col*.72,key)
	_face(a,d,c,col*.72,key)

func _shelf(p:Vector3,normal:Vector3):
	var along:=normal.cross(U)
	var y:=maxf(0.,p.y)
	var center:=Vector3(p.x,y,p.z)+normal*.505
	anchor=Vector2(center.x,center.z)
	var coat:=Color("244569").lerp(Color("375883"),rng.randf())
	var key:=Vector2(y,1.+AXES.find(normal))
	# Slant across the cell boundary below the tips. Side vertices are
	# embedded in the solid neighbour, clear of the walking capsule.
	for k in 2:
		if rng.randf()>.56:continue
		var level:=.75+k*1.5+rng.randf()*.92
		var jut:=rng.randf_range(.11,.25) if not k else rng.randf_range(.24,.45)
		var at:=center+U*level+normal*.05
		_facet(at,along*rng.randf_range(.5,1.19)+U*rng.randf_range(-.24,.24),U*(.29+.56*rng.randf()),at-normal*jut-U*.21,coat,key)
	if rng.randf()>.219:return
	var cap:=center+U*rng.randf_range(4.38,4.94)
	key.y+=4.
	_facet(cap,along*.88-U*.17,normal*.95,cap+U*.89,Color("395575"),key)
	for j in rng.randi_range(2,5):
		var root:=cap+along*rng.randf_range(-.42,.42)-normal*rng.randf_range(.13,.89)
		var h:=rng.randf_range(.55,1.98)
		var r:=h*.166
		var tip:=root-U*h-normal*.09
		_facet(root,along*r,normal*r,tip,Color("4785a0") if j else Color("69aec3"),key)
		if j==0:
			_facet(tip+U*.24,along*.043,normal*.043,tip-U*.092,Color("7ddada"),key)
	# A thin hanging root and alternating paired leaves from moist seams.
	if rng.randf()>.52:return
	var root:=cap-normal*.515
	for i in rng.randi_range(4,10):
		var q:=root-U*.247+along*(.066*sin(i*1.49))
		_facet(root,along*.026,normal*.036,q-U*.062,Color("3e8782"),key)
		_facet(q,U*.119,normal*.087,q+along*(.211 if i%2 else -.189)-U*.164,Color("5ac3a4"),key)
		root=q

func build(node:Node3D,t:Dictionary,material:ShaderMaterial,banks):
	rng.seed=t.seed^0x47bd1
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			if t.rock[i]:continue
			var base:=Vector3(x-3.5,t.ground[i],z-3.5)
			var damp:=false
			var rim:=false
			for k in 4:
				var j:int=i+STEP[k]
				if t.rock[j]:
					rim=true
					if t.ground[j]-maxf(0.,base.y)>5.92 and not banks.at_fall(t.pos+base+AXES[k]*.5):_shelf(base,AXES[k])
				elif t.depth[j]>.0:damp=true
			if t.depth[i]>.0 or rng.randf()>(.54 if rim else .28 if damp else .037):continue
			var tint:=Color("31837d") if damp else Color("39597a")
			for j in rng.randi_range(2,5):
				var v:=rng.randf_range(.032,.145)
				var p:=base+Vector3(rng.randf_range(-.34,.34),.006,rng.randf_range(-.34,.34))
				_facet(p,X*v,Z*v*.73,p+U*v*.64,tint.lerp(Color("738e95"),rng.randf()*.58),Vector2.ZERO)
	if points.is_empty():return
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_TEX_UV2]=centers
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var shape:=MeshInstance3D.new()
	shape.mesh=mesh
	shape.name="Basalt"
	shape.material_override=material
	shape.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shape)
