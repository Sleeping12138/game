extends Node3D
## OpenCitadel lighting, source metres, and fixed seeded scenery. No simulation,
## collision, camera, actor, resource writes or global RNG.
const PINE=preload("res://assets/stage/pine.glb")
const FAR_PINE=preload("res://assets/stage/pine_far.glb")
const GROUND=preload("res://shaders/stage_stone.gdshader")
const FOLIAGE=preload("res://shaders/stage_tree.gdshader")
const TUFT=preload("res://shaders/stage_grass.gdshader")
const UP=Vector3.UP
const RIGHT=Vector3(-.70710678,0,-.70710678)
const AWAY=Vector3(-.70710678,0,.70710678)
const DUSK=1
const STONES=["434c64","575a72","49546b","546078","626785"]
const ROCKS=["3c4c60","47566b","5a6178","485770","48506a"]
var _rng:=RandomNumberGenerator.new()
var _batch:Dictionary={}
var _tree:ShaderMaterial
var _grass:ShaderMaterial
var _contact:Image
var _ground:ShaderMaterial

func setup(mode:int):
	_rng.seed=74191
	_light(mode)
	_ground=ShaderMaterial.new()
	_ground.shader=GROUND
	_ground.set_shader_parameter("stage_mode",mode)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(160,160)
	plane.material=_ground
	var base:=MeshInstance3D.new()
	base.mesh=plane
	base.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(base)
	if mode!=DUSK: return
	_contact=Image.create(512,512,false,Image.FORMAT_R8)
	_grove()
	_ruins()
	_cover()
	_flush()
	_ground.set_shader_parameter("contact_map",ImageTexture.create_from_image(_contact))
	_contact=null
	sample(0.)

func sample(t:float):
	if _tree: _tree.set_shader_parameter("elapsed",t)
	if _grass: _grass.set_shader_parameter("elapsed",t)

func _light(mode:int):
	var sky:=WorldEnvironment.new()
	var ambient:=Environment.new()
	ambient.background_mode=Environment.BG_COLOR
	ambient.background_color=Color(["25303d","102332","d2d9e4"][mode])
	ambient.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	ambient.ambient_light_color=Color(["ced8eb","9cb5e8","f4f6ff"][mode])
	ambient.ambient_light_energy=[.61,.50,.80][mode]
	sky.environment=ambient
	add_child(sky)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,138,0)
	sun.light_color=Color("fff0e4")
	sun.light_energy=[1.06,.96,1.28][mode]
	add_child(sun)

func _at(x:float,z:float)->Vector3:
	return RIGHT*x+AWAY*z

func _n(lo:float,hi:float)->float:
	return _rng.randf_range(lo,hi)

func _choose(colors:Array)->String:
	return colors[_rng.randi_range(0,colors.size()-1)]

# Stamped occlusion only once when setting up the grove. All receivers share
# one 256 KiB R8 map; no alpha decals, shadow maps or transparent layering.
func _shadow(p:Vector3,r:float,w:=.78):
	var x:=roundi(p.x*512./48.+256.)
	var z:=roundi(p.z*512./48.+256.)
	var s:=ceili(r*512./48.)
	for i in range(maxi(0,x-s),mini(512,x+s+1)):
		for j in range(maxi(0,z-s),mini(512,z+s+1)):
			var f:=w*maxf(0.,1.-float((x-i)*(x-i)+(z-j)*(z-j))/(s*s))
			if f>0.: _contact.set_pixel(i,j,Color(maxf(_contact.get_pixel(i,j).r,f*f),0.,0.))

func _pine_mesh(packed:PackedScene)->Mesh:
	var scene:=packed.instantiate()
	var part:MeshInstance3D=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
	var mesh:=part.mesh
	scene.free()
	return mesh

func _instances(mesh:Mesh,mat:Material,places:Array,custom:=false):
	if places.is_empty(): return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.use_colors=not custom
	mm.use_custom_data=custom
	mm.instance_count=places.size()>>1
	for i in mm.instance_count:
		mm.set_instance_transform(i,places[2*i])
		if custom: mm.set_instance_custom_data(i,places[2*i+1])
		else: mm.set_instance_color(i,places[2*i+1])
	var obj:=MultiMeshInstance3D.new()
	obj.multimesh=mm
	obj.material_override=mat
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.extra_cull_margin=.5
	add_child(obj)

func _grove():
	_tree=ShaderMaterial.new()
	_tree.shader=FOLIAGE
	_tree.set_shader_parameter("tint",Color("8bb9d2"))
	var near:Array=[]
	var far:Array=[]
	for row in 6:
		var radius:=5.54+row*2.94
		var count:=roundi(TAU*radius/(2.24+.25*row))
		for j in count:
			var angle:=TAU*(j+_n(-.27,.27))/count+row*.54
			var p:=_at(sin(angle),cos(angle))*(radius+_n(-.54,.67))
			var size:=_n(.68,1.04) if row==0 else _n(.78,1.47)
			var dest:=near if row<2 else far
			dest.append(Transform3D(Basis(UP,_n(0.,TAU)).scaled(Vector3.ONE*size),p))
			dest.append(Color.WHITE)
			_shadow(p,1.81*size,.89)
	_instances(_pine_mesh(PINE),_tree,near)
	_instances(_pine_mesh(FAR_PINE),_tree,far)

# Group geometric trim by primitive silhouette, in the spirit of the game's
# masonry.gd. Build only visual instances, never physics shapes.
func _part(kind:String,pos:Vector3,size:Vector3,tint:String,yaw:=0.,lean:=0.):
	if not _batch.has(kind): _batch[kind]=[]
	_batch[kind].append(Transform3D(Basis.from_euler(Vector3(0.,yaw,lean)).scaled_local(size),pos))
	_batch[kind].append(Color(tint))

func _flush():
	for kind:String in _batch:
		var std:=StandardMaterial3D.new()
		std.vertex_color_use_as_albedo=true
		std.vertex_color_is_srgb=true
		std.roughness=1.
		if kind.begins_with("*"): std.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var geo:Mesh
		match kind.trim_prefix("*"):
			"block": geo=BoxMesh.new()
			"stone","cap":
				geo=_facets(kind=="cap")
			_:
				var column:=CylinderMesh.new()
				column.height=1.
				column.radial_segments=8
				column.rings=1
				column.top_radius=.5 if kind.ends_with("oct") else .0
				geo=column
		_instances(geo,std,_batch[kind])
	_batch.clear()

# Low faceted granite and domed toadstool caps. Flat normals retain the
# angular highlights at mobile resolutions.
func _facets(cap:bool)->Mesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings:Array=[]
	for band in 4:
		var ring:=PackedVector3Array()
		for i in 7:
			var a:=TAU*i/7.+.12*band
			var r:float=([.24,.55,.37,.13] if cap else [.41,.53,.43,.26])[band]
			var y:float=([-.5,-.22,.25,.49] if cap else [-.5,-.08,.24,.41])[band]
			if not cap:
				r*=1.+.12*cos(i*5.+band)
				y+=.1*sin(i*4.67+band)
			ring.append(Vector3(cos(a)*r,y,sin(a)*r))
		rings.append(ring)
	for j in 3:
		for i in 7:
			var n:=(i+1)%7
			for v in [rings[j][i],rings[j][n],rings[j+1][n],rings[j+1][n],rings[j+1][i],rings[j][i]]:
				tool.add_vertex(v)
	for i in 7:
		tool.add_vertex(rings[3][i])
		tool.add_vertex(rings[3][(i+1)%7])
		tool.add_vertex(UP*.5)
	tool.generate_normals()
	return tool.commit()

func _ruins():
	for side in [-1.,1.]:
		var p:=_at(-3.53,1.55) if side<0 else _at(3.84,1.12)
		var angle:=_n(.1,.54)
		# A pair of old braziers. The floor's baked pools use these coordinates.
		_shadow(p,.96)
		_part("block",p+UP*.17,Vector3(.72,.34,.72),"343247",angle)
		_part("block",p+UP*.48,Vector3(.50,.53,.50),"5c5968",angle)
		_part("block",p+UP*.69,Vector3(.57,.07,.57),"9b6b44",angle)
		_part("oct",p+UP*.81,Vector3(.62,.2,.62),"453948",angle)
		_part("oct",p+UP*.93,Vector3(.77,.10,.77),"a36d47",angle)
		_part("*fire",p+UP*1.23,Vector3(.45,.68,.45),"ed803d",angle,.17)
		_part("*fire",p+UP*1.18-AWAY*.19,Vector3(.27,.45,.27),"ffd68a",angle,-.1)
		_part("*fire",p+UP*1.22+RIGHT*.16,Vector3(.17,.40,.17),"eb6740",angle,-.21)
		for ring in [0.24,0.62]:
			_part("block",p+UP*ring,Vector3(.557,.063,.557),"a47953",angle)
		_part("block",p+UP*.43+Vector3(.0,0.,-.276).rotated(UP,angle),Vector3(.16,.16,.05),"ca9652",angle,PI*.25)
		for j in 3:
			_part("*block",p+UP*(1.6+j*.11)+RIGHT*_n(-.14,.14),Vector3.ONE*_n(.025,.057),"ffb659",angle,.72)
		for j in 5:
			var foot:=_at(side*(2.93-j*.36),2.92+j*.54)
			var count:int=([5,3,2,1,1] if side<0. else [3,2,2,4,1])[j]
			_pillar(foot,count)
	for k in 14:
		var a:=_n(0.,TAU)
		_pillar(_at(cos(a),sin(a))*_n(6.,14.),_rng.randi_range(1,5))

func _pillar(p:Vector3,count:int):
	var angle:=_n(.12,.84)
	_shadow(p,1.1)
	for i in count:
		var y:=.18+i*.36
		var width:=.78 if i>0 else .95
		_part("block",p+UP*y,Vector3(width,.35,width),_choose(STONES),angle+_n(-.12,.12))
		if i==count-1:
			_part("block",p+UP*(y+.175),Vector3(width+.006,.051,width+.006),"3e6e63",angle)
			for j in 3:
				var ivy:=_n(.16,.41)
				_part("block",p+Vector3(_n(-.28,.28),y+.196-ivy*.5,-width*.5).rotated(UP,angle),
						Vector3(_n(.054,.125),ivy,.046),_choose(["3c7054","4d8265"]),angle)
			for j in 5:
				var sign_side:=1. if p.dot(RIGHT)<0. else -1.
				var long:=.16+.21*sin(j*2.4+1.)+.11
				var point:=p+Vector3(sign_side*(width*.5+.01),y+.201-long*.5,(j-2.)*.14).rotated(UP,angle)
				_part("block",point,Vector3(.075,long,.107),"36806a" if j<3 else "416c53",angle)
		if i==count-2 and count>3:
			_part("block",p+UP*(y+.16),Vector3(.85,.14,.85),"777285",angle)

func _cover():
	_grass=ShaderMaterial.new()
	_grass.shader=TUFT
	_grass.set_shader_parameter("height",.31)
	_grass.set_shader_parameter("tint",Color("a9c5d8"))
	_grass.set_shader_parameter("wind_strength",.38)
	var plants:Array=[]
	for i in 1020:
		var a:=_n(0.,TAU)
		var radius:=_n(3.55,8.) if i<460 else _n(7.8,19.)
		var p:=_at(cos(a),sin(a))*radius
		if sin(p.x*1.4+p.z*.65)+cos(p.z*1.92-p.x*.33)<-.89: continue
		plants.append(Transform3D(Basis(UP,_n(-1.36,1.36)),p))
		plants.append(Color(_rng.randf(),.52,float(i%3==0),_rng.randf()))
	_instances(_tuft(),_grass,plants,true)
	for i in 200:
		var a:=_n(0.,TAU)
		var p:=_at(cos(a),sin(a))*_n(3.61,13.)
		var r:=_n(.18,.69)
		_shadow(p,r*.88)
		_part("stone",p+UP*r*.15,Vector3(r*1.28,r*_n(.67,1.38),r),_choose(ROCKS),a,.06)
	for j in 125:
		var a:=_n(0.,TAU)
		var p:=_at(cos(a),sin(a))*_n(3.20,7.1)
		_part("block",p+UP*.009,Vector3(.04,.008,.105)*_n(.6,1.45),_choose(["95754e","cf9852","638761","a4663c"]),_n(0.,TAU))
	for q in [Vector2(-3.7,-.56),Vector2(3.63,-.26),Vector2(-2.,3.76),Vector2(2.06,3.6),Vector2(.36,-3.83)]:
		for k in 4:
			var p:=_at(q.x,q.y)+RIGHT*_n(-.39,.39)+AWAY*_n(-.23,.23)
			var h:=_n(.17,.40)
			_part("oct",p+UP*h*.3,Vector3(.29,.65,.29)*h,"c9af89")
			_part("cap",p+UP*h*.68,Vector3(1.,.64,1.)*h,_choose(["bb6548","cd773a","b54f42"]),_n(.0,TAU))
			_part("oct",p+UP*h,Vector3(.22,.025,.22)*h,"e0b271")
			_shadow(p,h)
	# Small fern clusters spill from cracks at the foot of the ruins.
	for j in 64:
		var angle:=_n(.0,TAU)
		var p:=_at(cos(angle),sin(angle))*_n(3.63,6.8)
		_shadow(p,.47,.55)
		for k in 7:
			var yaw:=k*TAU/7.
			var rad:=Vector3.RIGHT.rotated(UP,yaw)
			var long:=_n(.17,.39)
			_part("block",p+rad*long*.44+UP*long*.33,Vector3(.032,long*1.37,.102),
					_choose(["618754","4c7956","3d7c6b","568351"]),yaw,-_n(.65,1.22))

# Three triangles per curved blade. Width faces the game's isometric camera;
# staggered roots give each tuft depth without transparent billboard cards.
static func _tuft() -> ArrayMesh:
	var right := Vector3(1., 0., 1.).normalized()
	var front := Vector3(1., 0., -1.).normalized()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 7:
		var s := float(i-3)/3.
		var h: float = [0.58, 0.80, 0.63, 1.0, 0.80, 0.93, 0.60][i]
		var root := right * s * .22 + front * (.12 * sin(i*2.37))
		var lean := right * (s * .085 + .041 * cos(i * 1.66))
		var width := right * .045
		var middle := root + lean * .33 + Vector3.UP * h * .53
		var tip := root + lean + Vector3.UP * h
		var start := verts.size()
		verts.append_array([root - width, root + width, middle - width*.72, middle + width*.72, tip])
		for v in [0.,0.,.53,.53,1.]:
			normals.append(Vector3.UP)
			uv.append(Vector2(float(i%3)*.5, v))
		for n in [0,1,2,2,1,3,2,3,4]: indices.append(start+n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
