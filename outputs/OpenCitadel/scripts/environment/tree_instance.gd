extends MeshInstance3D
## The scene can run independently. In the field the factory owns the clock/materials.
## MultiMesh packing adapted from riverfjs/stylized-tree
## godot/plant.gd, MIT, Copyright (c) 2026 riverfjs.

const NEAR = preload("res://assets/environment/trees/spruce.glb")
const FAR = preload("res://assets/environment/trees/spruce_far.glb")
const PALETTE = preload("res://assets/environment/trees/tree.tres")
const SPRIGS = preload("res://assets/environment/trees/tree_sprigs.tres")
const COUNTS = [6, 12, 20]
const CROWN_LIFT := 4.12

static var detailed: Mesh
static var distant: Mesh
static var needles := {}
var near := true
var _standalone := true
var _time := 0.0


static func _mesh(source: PackedScene) -> Mesh:
	var scene := source.instantiate()
	var instance: MeshInstance3D = scene if scene is MeshInstance3D else scene.find_children("*", "MeshInstance3D", true, false)[0]
	var result := instance.mesh
	scene.free()
	var arrays := result.surface_get_arrays(0)
	var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var v=vertices[i]
		var s=smoothstep(.31,1.11,v.y)
		var tex:Vector2=arrays[Mesh.ARRAY_TEX_UV][i]
		var bark=tex.x>=.5 and tex.y>=.5
		var width=lerpf(1.1,1.38,smoothstep(.07,.6,Vector2(v.x,v.z).length()))
		if bark:width=lerpf(.97,.79,smoothstep(.28,1.80,v.y))
		var off=s*.09+maxf(v.y-1.1,0.)*.014
		v.x=v.x*width+off
		v.z=v.z*width+s*.043
		# Keep the root flare in contact with the original soil. The two LODs
		# and the separate needle clusters all use this same tall spruce.
		v.y+=s*(CROWN_LIFT+.095*(v.y-1.11))
		vertices[i]=v
	arrays[Mesh.ARRAY_VERTEX]=vertices
	var tall:=ArrayMesh.new()
	tall.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return tall


# Three small, opaque triangles. No atlas, alpha blend or empty quad corners.
static func _sprig() -> ArrayMesh:
	var tri := ArrayMesh.new()
	var geometry := []
	geometry.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	for tip in [Vector3(-0.58, 0.53, 0), Vector3(0.02, 1, 0), Vector3(0.62, 0.44, 0)]:
		points.append_array([Vector3(-0.2, -0.12, 0), tip, Vector3(0.2, -0.12, 0)])
		normals.append_array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	geometry[Mesh.ARRAY_VERTEX] = points
	geometry[Mesh.ARRAY_NORMAL] = normals
	tri.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, geometry)
	return tri


static func _scatter(count: int) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.use_custom_data = true
	result.use_colors = true
	result.mesh = _sprig()
	result.instance_count = count
	result.custom_aabb = detailed.get_aabb().grow(0.62)
	if count == 0:
		return result
	# Attach small shoots along each folded branch's solid midrib, never in its cut-outs.
	var arrays := detailed.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ribs: Array[Vector2i] = []
	for i in range(0, indices.size(), 3):
		for j in 3:
			var a := indices[i+j]
			var b := indices[i+(j+1)%3]
			# Each half-atlas cell has a vertical stem at U = 0.25 or 0.75.
			if absf(fposmod(uv[a].x, 0.5) - 0.25) > 0.002 or absf(uv[b].x - uv[a].x) > 0.002:
				continue
			if uv[b].y > uv[a].y and points[a].distance_squared_to(points[b]) > 0.10:
				ribs.append(Vector2i(a, b))
	if ribs.is_empty():
		push_error("Tree mesh has no branch midribs for the sprigs.")
		result.instance_count = 0
		return result
	var rng := RandomNumberGenerator.new()
	rng.seed = 78329
	for i in count:
		var rib := ribs[floori((i + 0.5) * ribs.size() / count)]
		var p := points[rib.x].lerp(points[rib.y], rng.randf_range(0.35, 0.78))
		var size := rng.randf_range(0.10, 0.17)
		result.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p))
		result.set_instance_color(i, Color.WHITE)
		result.set_instance_custom_data(i, Color(rng.randf(), float(i%8 == 3), smoothstep(0.2, 4.5, p.y), 0))
	return result


static func prepare() -> void:
	if not detailed:
		detailed = _mesh(NEAR)
		distant = _mesh(FAR)

func configure(bark: ShaderMaterial, tips: ShaderMaterial, tier: int) -> void:
	prepare()
	_standalone = false
	material_override = bark
	$Sprigs.material_override = tips
	set_lod(true, tier)


func set_lod(close: bool, tier: int) -> void:
	near = close
	mesh = detailed if close else distant
	# Exchange immutable resources. No visibility toggle, including behind the player.
	var count: int = COUNTS[tier] if close else 0
	if not needles.has(count):
		needles[count] = _scatter(count)
	$Sprigs.multimesh = needles[count]


func _ready() -> void:
	if _standalone:
		configure(PALETTE.duplicate(), SPRIGS.duplicate(), 1)
		_standalone = true
	set_process(_standalone)


func _process(delta: float) -> void:
	_time += delta
	material_override.set_shader_parameter("elapsed", _time)
	$Sprigs.material_override.set_shader_parameter("elapsed", _time)
