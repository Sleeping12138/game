extends RefCounted
## Keep the animation tree and native Skin resources. On Compatibility the
## visible pieces of one actor can share one pose in the material vertex pass.
const MAX_JOINTS:=40
var rig:Skeleton3D
var coat:ShaderMaterial
var bones:=PackedInt32Array()
var inverse:Array[Transform3D]=[]
var rows:=PackedVector4Array()

func bind(skeleton:Skeleton3D,parts:Array,mat:ShaderMaterial,id:int)->bool:
	if RenderingServer.get_current_rendering_method()!="gl_compatibility" or parts.is_empty():return false
	var skin:Skin=parts[0].skin
	if not skin or skin.get_bind_count()>MAX_JOINTS or skin.get_bind_count()==0:return false
	for part:MeshInstance3D in parts:
		if part.skin!=skin or part.get_parent()!=skeleton or not part.transform.is_equal_approx(Transform3D.IDENTITY):return false
		if part.mesh.get_blend_shape_count() or part.mesh.get_surface_count()!=1:return false
		var fmt:int=part.mesh.surface_get_format(0)
		if not (fmt & Mesh.ARRAY_FORMAT_BONES) or not (fmt & Mesh.ARRAY_FORMAT_WEIGHTS) or fmt & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:return false
	for j in skin.get_bind_count():
		var name:=skin.get_bind_name(j)
		var idx:=skeleton.find_bone(name) if name else skin.get_bind_bone(j)
		if idx<0 or idx>=skeleton.get_bone_count():return false
		bones.append(idx)
		inverse.append(skin.get_bind_pose(j))
	rig=skeleton
	coat=mat
	rows.resize(MAX_JOINTS*3)
	for part:MeshInstance3D in parts:
		part.skeleton=NodePath()
		# The twins separate in world space while sharing the same rig.
		part.extra_cull_margin=8. if id==18 else 3.
	coat.set_shader_parameter(&"court_pose",true)
	rig.skeleton_updated.connect(_sync)
	_sync()
	return true

func _sync():
	for j in bones.size():
		var t:=rig.get_bone_global_pose(bones[j])*inverse[j]
		rows[3*j]=Vector4(t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x)
		rows[3*j+1]=Vector4(t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y)
		rows[3*j+2]=Vector4(t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z)
	coat.set_shader_parameter(&"joint_rows",rows)
