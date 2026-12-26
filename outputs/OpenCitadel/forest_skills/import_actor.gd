@tool
extends EditorScenePostImport
## v001 animates every detachable piece with the same named skin. Store its
## (at most two) influences on the vertex, so the compatibility renderer can
## skin in the main pass instead of a separate GPU pass per moving piece.
## Keep the Skin resources and all clips for pose lookup and LOD verification.
const MAX_JOINTS := 32

func _post_import(scene:Node) -> Object:
	var nodes := scene.find_children("*", "MeshInstance3D", true, false)
	var converted := []
	var common:Skin
	for part:MeshInstance3D in nodes:
		if common == null:
			common = part.skin
		var mesh := _convert(part, common)
		if mesh == null:
			push_warning("Unsupported bind layout, retaining native skin on " + get_source_file())
			return scene
		converted.append(mesh)
	# Never mix native and in-shader skinning on a single actor.
	for i in nodes.size():
		var part:MeshInstance3D = nodes[i]
		part.mesh = converted[i]
		part.skeleton = NodePath()
		# Vertex displacement no longer participates in Godot's automatic bounds.
		part.extra_cull_margin = 2.5
	scene.set_meta(&"moonwood_palette", true)
	return scene

func _convert(part:MeshInstance3D, skin:Skin) -> ArrayMesh:
	if not skin or part.skin != skin or skin.get_bind_count() > MAX_JOINTS:
		return null
	if not part.transform.is_equal_approx(Transform3D.IDENTITY) or not part.get_parent() is Skeleton3D:
		return null
	if part.mesh.get_surface_count() != 1 or part.mesh.get_blend_shape_count() != 0:
		return null
	var a := part.mesh.surface_get_arrays(0)
	if a[Mesh.ARRAY_CUSTOM0] != null or a[Mesh.ARRAY_BONES] == null:
		return null
	var joints:PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	if joints.size() != a[Mesh.ARRAY_VERTEX].size() * 4 or weights.size() != joints.size():
		return null
	var data := PackedFloat32Array()
	data.resize(joints.size())
	for i in range(0, joints.size(), 4):
		if weights[i+2] != 0. or weights[i+3] != 0. or weights[i]+weights[i+1] <= 0.:
			return null
		data[i] = 3 * joints[i]
		data[i+1] = 3 * joints[i+1] if weights[i+1] > 0. else data[i]
		data[i+2] = weights[i]
		data[i+3] = weights[i+1]
	a[Mesh.ARRAY_BONES] = null
	a[Mesh.ARRAY_WEIGHTS] = null
	a[Mesh.ARRAY_CUSTOM0] = data
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
			Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, part.mesh.surface_get_material(0))
	return mesh
