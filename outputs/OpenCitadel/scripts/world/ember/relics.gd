extends RefCounted
## One opaque mesh and at most one fire mesh per streamed parcel.
## Reuse the same small set of hand-profiled stones for the whole forge.
const Castle := preload("res://scripts/world/castle.gd")
const KINDS := ["brazier", "obelisk", "rubble", "basalt"]
const SHAFT := [
	Vector2(-1.,-.78), Vector2(-.78,-1.), Vector2(.78,-1.), Vector2(1.,-.78),
	Vector2(1.,.78), Vector2(.78,1.), Vector2(-.78,1.), Vector2(-1.,.78),
]
const UP := Vector3.UP
var _stone := ShaderMaterial.new()
var _flame := ShaderMaterial.new()
var _variants := {}
var _rng := RandomNumberGenerator.new()
var _points := PackedVector3Array()
var _inks := PackedColorArray()

func _init(tier:int):
	_stone.shader = preload("res://scripts/world/ember/relics.gdshader")
	_flame.shader = preload("res://scripts/world/ember/relics_flame.gdshader")
	set_quality(tier)

func set_quality(tier:int):
	_stone.set_shader_parameter("detailed",tier>0)
	_flame.set_shader_parameter("sparks",tier>0)

func tick(seconds:float) -> void:
	_flame.set_shader_parameter("elapsed",seconds)

func _ray(a:float) -> Vector3:
	return Vector3(cos(a),0,sin(a))

func _tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color):
	_points.append(a)
	_points.append(b)
	_points.append(c)
	_inks.append(ca)
	_inks.append(cb)
	_inks.append(cc)

func _wall(low:PackedVector3Array,high:PackedVector3Array,foot:Color,tip:Color):
	for i in low.size():
		var k := (i+1)%low.size()
		var shade := (.89+.22*cos((i+.5)*TAU/low.size()+.52))*_rng.randf_range(.89,1.09)
		var a := foot*shade
		var b := tip*shade
		_tri(low[i],low[k],high[k],a,a,b)
		_tri(low[i],high[k],high[i],a,b,b)

func _lid(ring:PackedVector3Array,pivot:Vector3,dye:Color):
	for i in ring.size():
		var c := dye*_rng.randf_range(.93,1.08)
		_tri(pivot,ring[i],ring[(i+1)%ring.size()],c*.89,c,c)

func _ring(y:float,r:float,square:bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 8:
		var p:Vector2 = SHAFT[i]
		var axis := Vector3(p.x,0,p.y) if square else _ray((i+.5)*PI*.25)
		out.append(axis*r+UP*y)
	return out

# Each course has a dark mortise, dressed vertical face and thin chipped bevel.
# The lip on the brazier reverses its profile to form a recessed fire well.
func _course(square:bool,bands:Array) -> PackedVector3Array:
	var prev := PackedVector3Array()
	for row in bands:
		var rim := _ring(row[0],row[1],square)
		if not prev.is_empty():
			_wall(prev,rim,Color(row[2]),Color(row[3]))
		prev = rim
	return prev

func _brazier():
	var coals := _course(false,[
		[-.47,.65],
		[.06,.65,"23171c","332025"],[.26,.64,"473238","634039"],
		[.32,.59,"c36837","955232"],[.32,.44,"875138","3a2526"],
		[.42,.48,"261920","412829"],[1.38,.47,"4a3030","73483a"],
		[1.47,.55,"3a2121","321d22"],[1.56,.55,"472b29","84482b"],
		[1.64,.73,"301d20","382122"],[1.86,.73,"603830","a45027"],
		[1.905,.695,"ff8b39","ffbb52"],[1.905,.51,"9d572b","ff9336"],
		[1.86,.47,"ffa53a","ba4417"],[1.82,.44,"a22309","ff4b09"]
	])
	_lid(coals,UP*1.88,Color("ffbf1d"))
	# Split the rim into eight fitted blocks and inlay narrow staves below.
	for i in 8:
		var axis := _ray((i+.5)*PI*.25)
		var tangent := UP.cross(axis)
		var lower := axis*.485+UP*.34
		var upper := axis*.478+UP*1.43
		var dark := Color("23151b")
		var light := Color("a05231")
		_tri(lower-tangent*.015,upper,lower+tangent*.02,dark,dark,dark)
		_tri(lower+tangent*.02,upper,upper+tangent*.022,light,dark,light)
		var inner := axis*.5+UP*1.908
		var outer := axis*.69+UP*1.908
		var end := axis*.734+UP*1.63
		_tri(inner,outer-tangent*.024,outer+tangent*.018,dark,dark,dark)
		_tri(outer-tangent*.024,outer+tangent*.018,end,dark,dark,dark)

func _obelisk():
	var bottom := _course(true,[
		[-.53,.51],[.13,.51,"1a151a","2b1e24"],
		[.19,.465,"6c4540","9e5b39"],[.44,.465,"432d30","62413b"],
		[.495,.427,"bf6739","986141"],[.495,.31,"895742","39262a"],
		[.58,.32,"291e24","39282d"]
	])
	var shoulder := _ring(3.,.311,true)
	var edge := _ring(3.,.272,true)
	var slope := _ray(_rng.randf_range(0.,TAU))
	for i in shoulder.size():
		var cut := .04+.71*slope.dot(shoulder[i])+_rng.randf_range(-.06,.06)
		shoulder[i] += UP*cut
		edge[i] += UP*(cut+.053)
	_wall(bottom,shoulder,Color("281d24"),Color("503338"))
	_wall(shoulder,edge,Color("b8633c"),Color("d5824e"))
	_lid(edge,Vector3(0,3.12,0),Color("805451"))
	# Thin broken catches of reflected orange on the exposed chamfers.
	for i in [0,2,4,6]:
		var a := shoulder[i]+(shoulder[i]*Vector3(1,0,1)).normalized()*.005
		var b := shoulder[i+1]+(shoulder[i+1]*Vector3(1,0,1)).normalized()*.005
		var hot := Color("ff9b43") if i==2 else Color("aa5939")
		_tri(a,a.lerp(b,.44),a.lerp(bottom[i],.67),hot,hot*.62,Color("4f3029"))
		_tri(b,b.lerp(a,.15),b.lerp(bottom[i+1],.32),hot,hot,Color("543639"))
	# Small irregular feet anchor the block to the floor.
	for k in 3:
		_shard(_ray(k*2.26)*.62,.14,.16,5)

func _shard(pos:Vector3,r:float,h:float,n:int):
	var foot := PackedVector3Array()
	var elbow := PackedVector3Array()
	var crown := PackedVector3Array()
	var lean := _ray(_rng.randf_range(0.,TAU))*r*.34
	var tone := Color("674943")*_rng.randf_range(.75,1.08)
	for i in n:
		var ray := _ray(TAU*(i+_rng.randf_range(-.11,.11))/n)*r*_rng.randf_range(.75,1.1)
		foot.append(pos+ray-UP*maxf(.09,h*.45))
		elbow.append(pos+ray*.92+lean*.55+UP*h*_rng.randf_range(.34,.75))
		crown.append(pos+ray*_rng.randf_range(.35,.61)+lean+UP*h*_rng.randf_range(.76,.98))
	_wall(foot,elbow,Color("241921"),tone*.75)
	_wall(elbow,crown,tone*.74,tone*1.24)
	_lid(crown,pos+lean+UP*h,tone*1.32)

func _form(id:int,variant:int) -> Array:
	var key := id*4+variant
	if _variants.has(key): return _variants[key]
	_rng.seed = 9817+key
	_points = PackedVector3Array()
	_inks = PackedColorArray()
	match id:
		0: _brazier()
		1: _obelisk()
		2:
			_shard(Vector3.ZERO,.22,_rng.randf_range(.12,.23),5)
			for k in 3:
				_shard(_ray(k*2.12)*.30,_rng.randf_range(.05,.105),.08,4)
		3:
			_shard(Vector3.ZERO,.56,1.5,6)
			for k in 4:
				_shard(_ray(k*1.65)*.57,_rng.randf_range(.26,.45),_rng.randf_range(.37,1.),5)
	_variants[key] = [_points,_inks]
	return _variants[key]

func _emit(root:Node3D,points:PackedVector3Array,colors:PackedColorArray,uv:PackedVector2Array,mat:ShaderMaterial):
	if points.is_empty(): return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR] = colors
	if not uv.is_empty(): arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	var batch := MeshInstance3D.new()
	batch.mesh = mesh
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mat==_flame: batch.extra_cull_margin = 1.6
	root.add_child(batch)

func crown(node:Node3D,center:Vector3):
	var points:=PackedVector3Array()
	var uv:=PackedVector2Array()
	for i in 6:
		var size:=2.76 if i==0 else 1.24+.22*sin(2.5*i)
		var p:=center+(_ray((i-1)*TAU/5.)*.81 if i>0 else Vector3.ZERO)
		_flare(points,uv,p+UP*(.56*size),size)
	_emit(node,points,PackedColorArray(),uv,_flame)

func _flare(fire:PackedVector3Array,uv:PackedVector2Array,p:Vector3,size:float):
	for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1),Vector2(1,1)]:
		fire.append(p)
		uv.append(Vector2(corner.x,corner.y)*size)

func dress(root:Node3D,t:Dictionary,mode:int=Castle.Build.FULL) -> void:
	var points := PackedVector3Array()
	var inks := PackedColorArray()
	var fire := PackedVector3Array()
	var uv := PackedVector2Array()
	var body:StaticBody3D
	for a in t.decor:
		var id := KINDS.find(a.kind)
		if id<0: continue
		var p:Vector3 = a.pos-t.pos
		var size:float = a.scale
		if id!=2 and mode!=Castle.Build.VISUAL:
			if not body:
				body = StaticBody3D.new()
				body.collision_mask = 0
				root.add_child(body)
			var column := CylinderShape3D.new()
			column.radius = [.57,.46,0.,.49][id]*size
			column.height = [1.9,3.16,0.,1.18][id]*size+.46
			var hit := CollisionShape3D.new()
			hit.position = p+UP*(column.height*.5-.46)
			hit.shape = column
			body.add_child(hit)
		if mode==Castle.Build.COLLISION: continue
		if id!=1:
			if id==0:_flare(fire,uv,p+UP*(2.47*size),size)
			continue
		var form := _form(id,a.seed&3)
		var pose := Transform3D(Basis(UP,a.yaw).scaled_local(Vector3.ONE*size),p)
		points.append_array(pose*(form[0] as PackedVector3Array))
		inks.append_array(form[1])
		if id==0:
			# Vertex shader expands a vertical line into a camera-facing plume.
			_flare(fire,uv,p+UP*(2.47*size),size)
	_emit(root,points,inks,PackedVector2Array(),_stone)
	_emit(root,fire,PackedColorArray(),uv,_flame)
