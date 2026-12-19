extends RefCounted
## 仅合并同一挂点的固定、不透明、带索引的基础几何体。调用方保留所有独立运动和换材质的部件。
## 颜色存储于顶点，alpha 在怪物着色器中标记受光/自发光，几何体仍走不透明通道。
static func merge_rigid(joint:Node3D, exclude:Array, paint:Material) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part_node in joint.get_children():
		if not part_node is MeshInstance3D or part_node in exclude or not part_node.mesh is PrimitiveMesh:
			continue
		var local:Transform3D = part_node.transform
		var normal_matrix = local.basis.inverse().transposed()
		var surface:Array = part_node.mesh.get_mesh_arrays()
		var src:PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		var src_normals:PackedVector3Array = surface[Mesh.ARRAY_NORMAL]
		var mat := part_node.get_active_material(0) as StandardMaterial3D
		if not mat or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or surface[Mesh.ARRAY_INDEX] == null:
			continue
		var color = mat.albedo_color
		color.a = 0. if mat.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED else 1.
		var offset = vertices.size()
		for index in surface[Mesh.ARRAY_INDEX]:
			indices.append(offset+index)
		vertices.append_array(local*src)
		for i in src.size():
			normals.append((normal_matrix*src_normals[i]).normalized())
			colors.append(color)
		part_node.free()
	if vertices.is_empty():
		return null
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var combined = ArrayMesh.new()
	combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var batch = MeshInstance3D.new()
	batch.name = "Paint"
	batch.mesh = combined
	batch.material_override = paint
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	joint.add_child(batch)
	return batch
