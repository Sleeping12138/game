extends Node3D
## Local-space surfaces. Only the short, moving blade needs a dynamic mesh.
var _fire:ShaderMaterial
var _trail:ImmediateMesh
var _paint:StandardMaterial3D
var _strokes:Array=[]
var _roots:Array[MeshInstance3D]=[]
var _decals:MeshInstance3D
var _id:int
var _variant:int
var _quality:int
var _rng:=RandomNumberGenerator.new()
const UP=Vector3.UP

func ink(lit:=false)->StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	if not lit:
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.render_priority=2
	return mat

func part(mesh:Mesh,mat:Material)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func setup(id:int,q:int,v:int):
	_id=id
	_quality=q
	_variant=v
	_rng.seed=377
	_paint=ink()
	match id:
		1:
			_trail=ImmediateMesh.new()
			part(_trail,_paint)
		2: _decals=part(_seal(false),_paint)
		5:
			_fire=ShaderMaterial.new()
			_fire.shader=preload("res://shaders/licks.gdshader")
			part(_flames(),_fire)
		8:
			_decals=part(_seal(true),_paint)
			var bark:=ink(true)
			bark.emission_enabled=true
			bark.emission=Color("20091c")
			for k in [5,7,9][q]:
				var node:=part(_hook(k),bark)
				var a:float=k*TAU/float([5,7,9][q])+.23
				node.rotation.y=a
				node.position=Vector3(cos(a),0,-sin(a))*_rng.randf_range(.82,1.41)
				_roots.append(node)

func restart():
	_strokes.clear()
	if _trail: _trail.clear_surfaces()

func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,col:Color):
	st.set_color(col)
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _seal(thorns:bool)->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:int=12 if thorns else [5,8,13][_variant]
	for i in n:
		var d:=Vector3.RIGHT.rotated(UP,i*TAU/n)
		var side:=d.cross(UP)
		var o:=UP*.038
		if thorns:
			var h:=o+d*1.98
			var end:=h-d*(.56 if i%3==0 else .31)
			for sign_dir in [-1,1]:
				_tri(st,h+side*sign_dir*.133,end,h-d*.105,Color("bc77ea"))
				_tri(st,h+side*sign_dir*.17,h+side*sign_dir*.111-d*.199,end,Color("592763"))
			_tri(st,o+d*.27,o+d*.59+side*.063,o+d*.87,Color("793692"))
			continue
		var p:=o+d*.08
		var m:=_rng.randf_range(1.38,1.88)
		var w:=side*.072
		for j in 6:
			var tip:=o+d*(m*(j+1)/6.)+side*_rng.randf_range(-.145,.145)
			var z:=side*(.064-.0126*j)*_rng.randf_range(.55,1.2)
			for layer in 2:
				var c:=Color("331c24") if layer==0 else Color(["fff6be","ffda86","ffb254","ff8334","fb762e","cb4620"][j])
				var a:=p+UP*.004*layer
				var b:=tip+UP*.004*layer
				var f:=1. if layer==0 else .55
				_tri(st,a-w*f,a+w*f,b-z*f,c)
				_tri(st,a+w*f,b+z*f,b-z*f,c)
			if (_variant==2 and j in [2,4]) or (_variant==1 and j==3):
				_tri(st,p-w,p+w,p+d*.31+side*.33,Color("f58932"))
			p=tip
			w=z
	st.generate_normals()
	return st.commit()

func _hook(k:int)->Mesh:
	# A crooked spindle of polygonal bark with irregular hooked side spurs.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h:=_rng.randf_range(1.36,2.27)
	var rings:Array=[]
	var facets:int=[5,7,8][_quality]
	var axes:Array=[]
	for j in 11:
		var f:=j*.1
		var center:=Vector3(sin(f*(4.41+.25*cos(k)))*(.34+.1*sin(k))-.21*f,h*f-.14,sin(f*5.3+k)*.285)
		var pts:PackedVector3Array=[]
		axes.append(center)
		for l in facets:
			var a:=l*TAU/facets+f*1.8
			pts.append(center+Vector3(cos(a),0,sin(a))*(.275*pow(1.-f,.72)+.002))
		rings.append(pts)
		if j==0: continue
		for l in facets:
			var u:Vector3=rings[j-1][l]
			var w:Vector3=rings[j-1][l-1]
			var tint:=Color(["412638","68384b","804254","4b2840","9b5557","643045","442038","713141"][l])
			if j>=9: tint=tint.lerp(Color("cfdf63"),(j-8)*.45)
			_tri(st,u,w,pts[l],tint)
			_tri(st,pts[l],w,pts[l-1],tint.lightened(.038))
			if j in [3,5,7,8] and l==(k+j*3)%facets:
				var peak:Vector3=u+(u-axes[j-1]).normalized()*.27+UP*.26
				_tri(st,u,w,peak,Color("cc874e"))
				_tri(st,w,pts[l],peak,Color("663648"))
				_tri(st,pts[l],u,peak,Color("e4b568"))
	st.generate_normals()
	return st.commit()

func _slash(t:float,grip:Vector3,head:Vector3,amount:float):
	var span:float=[.14,.203,.236][_variant]
	if t>=.192 and t<=.471:
		_strokes.append([t,grip,head-grip])
	while _strokes.size() and t-_strokes.front()[0]>span:
		_strokes.pop_front()
	_trail.clear_surfaces()
	if _strokes.size()<2 or t>.56: return
	var bands:Array=[[.66,2.79,"e87629","fff7d1",.96]] if _variant==0 else [[.4,3.65,"df410a","ffca60",.96]]
	if _variant>0: bands.append([3.54,3.88,"ff8e26","fffbe1",1.])
	if _variant==2:
		bands.append([4.11,4.29,"ff7926","fff195",.84])
		bands.append([.14,.28,"fe6722","ffc54b",.83])
	for band in bands:
		_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for entry in _strokes:
			var f:=clampf(1.-(t-entry[0])/span,0,1)
			for j in 2:
				var u:=float(band[1]) if j==1 else lerpf(band[1],band[0],pow(f,1.32))
				var c:=Color(band[2+j])
				c.a=band[4]*pow(f,.6)*(.46 if j==0 else 1.)*(1.-smoothstep(.47,.557,t))
				_trail.surface_set_color(c)
				# Constrain the outer highlight to the radius of the cut.
				# The near edge continues to track the actual blade movement.
				var point:Vector3=entry[1]+entry[2]
				var pivot:=Vector3(-.57,point.y,-.27)
				var tangent:Vector3=(point-pivot).normalized()
				var reach:float=(point-pivot).length()+.245*(u-1.)
				var drift:float=[.48,1.23,1.64][_variant]
				var edge:Vector3=pivot+tangent.rotated(UP,-drift*(1.-f))*reach
				edge.y+=entry[2].y*.44*(u-1.)+.12*(1.-f)
				var along:Vector3=entry[1]+entry[2]*u
				_trail.surface_add_vertex(point.lerp(along.lerp(edge,maxf(1.-f,smoothstep(.3,1.12,u))),amount))
		_trail.surface_end()

func sample(t:float,actor:Node3D,amount:float):
	match _id:
		1: _slash(t,actor.grip,actor.tip,amount)
		2:
			position=actor.focus
			var f:=t-.54
			visible=f>=0. and f<.77
			scale=Vector3.ONE*maxf(.01,amount*(.22+.78*smoothstep(0.,.163,f)))
			_paint.albedo_color=Color(1,1,1,1.-smoothstep(.21,.76,f))
		5:
			position=actor.focus
			scale=Vector3.ONE*amount
			_fire.set_shader_parameter("clock",t)
		8:
			scale=Vector3.ONE*amount
			_decals.visible=t<1.
			_paint.albedo_color=Color(1,1,1,(.6+.4*smoothstep(0.,.78,t))*(1.-smoothstep(.8,1.,t)))
			for k in _roots.size():
				var f:=t-.8-(k%3)*.047
				var a:=smoothstep(0.,.256,f)*(1.-smoothstep(.79,1.437,f))
				var root:=_roots[k]
				root.visible=a>.002
				root.scale=Vector3(.74+.26*a,.01+a,.74+.26*a)
				root.position.y=-(1.-a)*.26
				root.rotation.z=-.5*(1.-a)+.055*sin(f*8.+k)

func set_envelope(gain:float):
	if _fire: _fire.set_shader_parameter("gain",gain)

func _flames()->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:int=[7,11,16][_quality]
	for k in count:
		var a:=TAU*float(k)/count
		var d:=Vector3(cos(a),0,sin(a))
		var h:=_rng.randf_range(.88,1.57)
		var w:=_rng.randf_range(.052,.122)
		for j in 6:
			for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
				var f:float=(j+uv.y)/6.
				st.set_uv(Vector2(uv.x,f))
				st.set_uv2(Vector2(a,0))
				st.add_vertex(d*(.54+.13*f)+d.cross(UP)*(uv.x*2.-1.)*w*(1.-f)+UP*(.045+h*f))
	st.generate_normals()
	return st.commit()
