extends Node3D
## Local metre-scale particle layers. The preview drives the playhead, not TIME.
## 02 starts at the strike point, 07 and 09 continue until their external fade.
const FLOW = preload("res://shaders/native_motion.gdshader")
const DRAW = preload("res://shaders/native_mote.gdshader")
const BORDER = preload("res://shaders/native_boundary.gdshader")
const SPORE_RADIUS := 2.05
const EXTENTS := AABB(Vector3(-6.8,-.55,-6.8),Vector3(13.6,5.4,13.6))
var _id:int
var _quality:int
var _variant:int
var _clock_materials:Array[ShaderMaterial]=[]
var _draw_materials:Array[ShaderMaterial]=[]
var _cloud:GPUParticles3D
var _stones:CPUParticles3D
var _started:=false
var _last:=-1.

func setup(id:int, quality:int, variant:int, _tint:Color):
	_id=id
	_quality=clampi(quality,0,2)
	_variant=clampi(variant,0,2)
	match id:
		2:
			_ballistics()
		7:
			_boundary()
			_flow(1,[6,11,16],"446e22","c4f945")
			_flow(0,[45,82,128],"99eb30","faff45","fffec2")
		9:
			_flow(5,[3,5,7],"436567","9bbeac")
			_flow(3,[40,65,96],"a5dca9","f6d876","fdfacc")
			_flow(4,[4,8,12],"a4bc3c","d18b30","fae799")
			_flow(2,[14,25,37],"23d0a6","59ffe1","e5fff2")
	restart()

func _mesh_node(node:GeometryInstance3D,label:String):
	node.name=label
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func _card(layer:int, a:String, b:String, c:String="ffffff")->Mesh:
	var mat:=ShaderMaterial.new()
	mat.shader=DRAW
	mat.set_shader_parameter("layer",layer)
	mat.set_shader_parameter("cool",Color(a))
	mat.set_shader_parameter("warm",Color(b))
	mat.set_shader_parameter("tip",Color(c))
	mat.render_priority=[3,1,3,2,1,0,1][layer]
	_draw_materials.append(mat)
	if layer==4: return _leaf(mat)
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	quad.material=mat
	return quad

func _leaf(mat:Material)->Mesh:
	# Three ridges along the leaf, with separate side and tip triangles.
	var pts:=[Vector3(0.,0.,-.59),Vector3(-.26,.09,-.04),Vector3(.01,-.055,.01),
		Vector3(.30,.1,-.08),Vector3(0.,.14,.5),Vector3(-.07,.19,.75)]
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0,1,2,0,2,3,1,4,2,2,4,3,4,5,3]:
		var p:Vector3=pts[i]
		st.set_uv(Vector2(.5+p.x*1.55,p.z+.5))
		st.add_vertex(p)
	st.generate_normals()
	var mesh:=st.commit()
	mesh.surface_set_material(0,mat)
	return mesh

func _flow(layer:int, counts:Array, a:String, b:String, c:String="ffffff"):
	var pm:=ShaderMaterial.new()
	pm.shader=FLOW
	pm.set_shader_parameter("layer",layer)
	_clock_materials.append(pm)
	var node:=GPUParticles3D.new()
	node.emitting=false
	node.amount=counts[_quality]
	node.process_material=pm
	node.local_coords=true
	node.draw_pass_1=_card(layer,a,b,c)
	node.visibility_aabb=EXTENTS if _id==9 else AABB(Vector3(-2.7,-.5,-2.7),Vector3(5.4,3.5,5.4))
	node.lifetime=12.
	node.explosiveness=1.
	node.fixed_fps=0
	_mesh_node(node,["Spores","Miasma","Fireflies","Dust","Leaves","Mist"][layer])
	node.emitting=true

func _boundary():
	var node:=MeshInstance3D.new()
	var mat:=ShaderMaterial.new()
	mat.shader=BORDER
	var plane:=PlaneMesh.new()
	plane.size=Vector2.ONE*SPORE_RADIUS*2.08
	plane.material=mat
	_draw_materials.append(mat)
	node.mesh=plane
	node.position.y=.035
	_mesh_node(node,"PoisonRadius")

func _ballistics():
	# A small CPU stream for opaque, tumbling gravel on all backends.
	_stones=CPUParticles3D.new()
	_stones.emitting=false
	_stones.one_shot=true
	_stones.local_coords=true
	_stones.amount=[7,12,17][_quality]*[1,2,3][_variant]
	_stones.lifetime=.77
	_stones.explosiveness=.96
	_stones.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	_stones.emission_sphere_radius=.27
	_stones.position.y=.18
	_stones.direction=Vector3.UP
	_stones.spread=55.
	_stones.initial_velocity_min=3.7
	_stones.initial_velocity_max=[4.8,5.9,6.95][_variant]
	_stones.gravity=Vector3.DOWN*19.6
	_stones.particle_flag_rotate_y=true
	_stones.angular_velocity_min=-690.
	_stones.angular_velocity_max=690.
	_stones.scale_amount_min=.32
	_stones.scale_amount_max=1.14
	var scale_curve:=Curve.new()
	scale_curve.add_point(Vector2(0.,1.))
	scale_curve.add_point(Vector2(.54,1.))
	scale_curve.add_point(Vector2(.98,0.))
	_stones.scale_amount_curve=scale_curve
	var rock:=PrismMesh.new()
	rock.size=Vector3(.15,.135,.119)
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color("a17858")
	stone.roughness=.96
	rock.material=stone
	_stones.mesh=rock
	_mesh_node(_stones,"Gravel")
	# Short-lived, outward moving puffs, no depth reads or light sources.
	_cloud=GPUParticles3D.new()
	_cloud.emitting=false
	_cloud.one_shot=true
	_cloud.amount=[6,10,16][_quality]+4*_variant
	_cloud.explosiveness=.88
	_cloud.visibility_aabb=EXTENTS
	_cloud.local_coords=true
	_cloud.draw_pass_1=_card(6,"805448","e9b973")
	_cloud.fixed_fps=0
	_cloud.lifetime=.71
	var pm:=ParticleProcessMaterial.new()
	pm.direction=Vector3.UP
	pm.spread=90.
	pm.flatness=.75
	pm.initial_velocity_min=1.6
	pm.initial_velocity_max=3.65
	pm.gravity=Vector3.UP*.45
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis=Vector3.UP
	pm.emission_ring_radius=.65
	pm.emission_ring_inner_radius=.32
	pm.emission_ring_height=.10
	pm.scale_min=.72
	pm.scale_max=1.4
	var grad:=Gradient.new()
	grad.offsets=PackedFloat32Array([0.,.09,.41,1.])
	grad.colors=PackedColorArray([Color(1,1,1,.06),Color.WHITE,Color(1,1,1,.86),Color(1,1,1,0.)])
	pm.color_ramp=GradientTexture1D.new()
	pm.color_ramp.gradient=grad
	_cloud.process_material=pm
	_cloud.position.y=.15
	_mesh_node(_cloud,"EarthMist")

func restart():
	_started=false
	_last=-1.
	visible=false
	if _cloud:
		_cloud.emitting=false
		_stones.emitting=false

func sample(t:float,_dt:float,envelope:float):
	if t+0.001<_last and _id==2: restart()
	_last=t
	visible=envelope>.001 and t>=0. and (_id!=2 or t<.88)
	if not visible: return
	if _id==2 and not _started:
		_started=true
		_cloud.restart(true)
		_stones.restart(true)
	for mat in _clock_materials: mat.set_shader_parameter("clock",t)
	for mat in _draw_materials:
		mat.set_shader_parameter("clock",t)
		mat.set_shader_parameter("gain",envelope)
