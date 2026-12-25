extends RefCounted
## Static rock, ecology, lagoons and animated outlets. The same material instances
## serve a whole floor. No per-patch timers, scripts or frame callbacks.
const Terraces=preload("res://scripts/world/terraces.gd")
const Castle=preload("res://scripts/world/castle.gd")
# The original gameplay surface retains its CPU buoyancy, swim, shore and
# wake sampling. The terraced lands have no logs, grass banks or reflection camera.
class Lagoon extends "res://scripts/world/water_mesh.gd":
	func build(root:Node3D,t:Dictionary,_batch):
		_level=t.water
		_basins[t.cell]=t
		_build_classic(root,t,t.depth,t.levels)

var water:Lagoon
var stone:=ShaderMaterial.new()
var veils:Array[ShaderMaterial]=[]
func _configure(quality:int,slate:Shader,curtain:Shader,stream:Shader):
	stone.shader=slate
	for k in 4:
		var mat:=ShaderMaterial.new()
		mat.shader=curtain
		mat.set_shader_parameter("style",k)
		veils.append(mat)
	water=Lagoon.new(0.,quality)
	water._surface.shader=stream
	water._surface.set_shader_parameter("height_scale",.065)
	water._surface.set_shader_parameter("v_noise_tile",9.)
	water._surface.set_shader_parameter("wave_speed",.042)
	water._surface.set_shader_parameter("wake",Vector3(0,0,-4))
	water._surface.set_shader_parameter("trail",Vector3(0,0,-4))
	set_quality(quality)

func set_quality(tier:int):
	stone.set_shader_parameter("quality",tier)
	water.set_quality(tier)

func tick(seconds:float,player:Vector3):
	stone.set_shader_parameter("elapsed",seconds)
	stone.set_shader_parameter("player",Vector3(player.x,maxf(-.6,player.y),player.z))
	water.tick(seconds,player)
	for m in veils:m.set_shader_parameter("elapsed",seconds)

func _sheet(node:Node3D,base:Vector3,width:Vector3,height:Vector3,style:int):
	var mesh:=ArrayMesh.new()
	var buf:=[]
	buf.resize(Mesh.ARRAY_MAX)
	var start:=base-width*.5
	buf[Mesh.ARRAY_VERTEX]=PackedVector3Array([start+height,start+width+height,start+width,start])
	buf[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN])
	buf[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buf)
	mesh.surface_set_material(0,veils[style])
	var instance:=MeshInstance3D.new()
	instance.mesh=mesh
	instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(instance)
