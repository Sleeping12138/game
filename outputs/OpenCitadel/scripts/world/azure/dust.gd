extends RefCounted
## A single atlas-free batch, with a fixed footprint and no simulation on CPU.
## The same elapsed time as the river keeps spores still in pause and menus.
const EXTENT:=preload("plan.gd").HALF+4
var material:=ShaderMaterial.new()
var field:=MultiMeshInstance3D.new()
var rng:=RandomNumberGenerator.new()
var anchors:=PackedVector3Array()
var parameters:=PackedColorArray()

func _emit(center:Vector3,count:int,kind:int,radius:float,width:float):
	for k in count:
		var ray:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf()*TAU)
		anchors.append(center+ray*sqrt(rng.randf())*radius)
		parameters.append(Color(rng.randf(),kind,width*rng.randf_range(.77,1.16),0.))

func mount(host:Node3D,layout:Dictionary):
	rng.seed=layout.terrain.world_seed^0x25337
	for t in layout.tiles:
		for f in t.falls:
			var p:Vector3=f.at
			p.y=f.get("surface",p.y)+.12
			_emit(p+f.facing*.94,11,2,1.08,1.65)
		for a in t.decor:
			var p:Vector3=a.pos
			match a.kind:
				"canopy":
					_emit(p,12,1,3.3,.21)
					_emit(p+Vector3.UP*2.4*a.scale,1,3,0.,4.4*a.scale)
				"amethyst":
					_emit(p,5,5,2.8,.19)
					_emit(p+Vector3.UP*1.7*a.scale,1,4,0.,4.7*a.scale)
				"spire": _emit(p,5,0,2.55,.2)
				"heart": _emit(p,32,5,6.5,.19)
				"crystal":
					if a.scale>.76:_emit(p,6,0,2.45,.19)
	_emit(Vector3(0,.2,0),24,0,7.2,.18)
	var mm:=MultiMesh.new()
	material.shader=preload("dust.gdshader")
	material.render_priority=3
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=QuadMesh.new()
	mm.mesh.material=material
	mm.instance_count=anchors.size()
	for i in anchors.size():
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,anchors[i]))
		mm.set_instance_custom_data(i,parameters[i])
	field.multimesh=mm
	field.name="CavernMist"
	field.custom_aabb=AABB(Vector3(-EXTENT,-1,-EXTENT),Vector3(2*EXTENT,15,2*EXTENT))
	field.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(field)
	anchors.clear()
	parameters.clear()

func set_quality(tier:int):
	material.set_shader_parameter("quality",tier)
	field.visible=tier>0

func tick(seconds:float,player:Vector3):
	material.set_shader_parameter("elapsed",seconds)
	material.set_shader_parameter("player",player)
