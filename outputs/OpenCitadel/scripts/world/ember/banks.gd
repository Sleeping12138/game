extends RefCounted
## Low kerbs and iron straps built from the same exposed bank edges as
## the terrain. Kept below the automatic step and batched once per parcel.
const SIDE:=[-10,1,10,-1]
const AXIS:=[Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]
const UP:=Vector3.UP
var verts:=PackedVector3Array()
var tones:=PackedColorArray()
var order:=PackedInt32Array()

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,tint:Color):
	var n:=verts.size()
	verts.append_array(PackedVector3Array([a,b,c,d]))
	for j in 4:tones.append(tint)
	for j in [0,1,2,0,2,3]:order.append(n+j)

func _cast(p:Vector3,v:Vector3,w:Vector3,h:float,metal:bool):
	var line:=[v+w,v-w,-v-w,-v+w]
	var top:=p+UP*h
	for i in 4:
		var a:Vector3=line[i]
		var b:Vector3=line[(i+1)%4]
		var shade:=Color("271920") if metal else Color("4e3431")
		if i==0:shade=Color("9a4e2f") if metal else Color("9b4527")
		_quad(p+a-UP*.17,p+b-UP*.17,top+b-UP*.036,top+a-UP*.036,shade)
		_quad(top+a-UP*.036,top+b-UP*.036,top+b*.9,top+a*.9,
			Color("e19352") if i==0 else Color("754b39"))
	_quad(top+line[0]*.9,top+line[1]*.9,top+line[2]*.9,top+line[3]*.9,
		Color("35242b") if metal else Color("5e4239"))

func build(node:Node3D,t:Dictionary,material:Material):
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			if t.depth[i]>0. or t.rock[i]:continue
			var center:=Vector3(x-3.5,t.ground[i],z-3.5)
			var world:Vector3=center+t.pos
			if world.length()<5.55:continue
			if world.length()>17.6 and t.trail[i]!=255:continue
			for k in 4:
				if t.depth[i+SIDE[k]]<=0.:continue
				var axis:Vector3=AXIS[k]
				var side:=axis.cross(UP)
				var p:=center+axis*.4
				var stamp:=absi(floori(world.x)*113+floori(world.z)*13)
				var plaza:bool=world.length()<14.6 and t.trail[i]!=255
				var ridge:=.172+.043*sin(float(stamp)) if plaza else .113
				_cast(p,axis*(.179 if plaza else .139),side*.493,ridge,false)
				if stamp%3==0:
					_cast(p,axis*(.226 if plaza else .165),side*(.137 if plaza else .108),ridge+.107,true)
				elif plaza and stamp%2==0:
					_cast(p+side*.32,axis*.199,side*.077,ridge+.052,true)
	if verts.is_empty():return
	var buffers:=[]
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX]=verts
	buffers[Mesh.ARRAY_COLOR]=tones
	buffers[Mesh.ARRAY_INDEX]=order
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	mesh.surface_set_material(0,material)
	var batch:=MeshInstance3D.new()
	batch.mesh=mesh
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(batch)
