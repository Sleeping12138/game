extends MeshInstance3D
## The scene can run independently. In the field the factory owns the clock/materials.
## MultiMesh packing adapted from riverfjs/stylized-tree
## godot/plant.gd, MIT, Copyright (c) 2026 riverfjs.

const NEAR = preload("res://moon/spruce_near.glb")
const FAR = preload("res://moon/spruce_far.glb")
const PALETTE = preload("res://moon/wood.tres")
const SPRIGS = preload("res://assets/environment/trees/tree_sprigs.tres")
const COUNTS = [6, 12, 20]
const MID = preload("res://moon/spruce_mid.glb")
static var middle:Mesh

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
	return result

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
			# The needle fan occupies the second column of the first row.
			if absf(fposmod(uv[a].x, 0.5) - 0.375) > 0.002 or absf(uv[b].x - uv[a].x) > 0.002:
				continue
			if uv[a].y>.75 and uv[b].y > uv[a].y and points[a].distance_squared_to(points[b]) > 0.10:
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
		middle = _mesh(MID)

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
	$Sprigs.multimesh = sprigs(count)


static func sprigs(count: int) -> MultiMesh:
	if not needles.has(count):
		prepare()
		needles[count] = _scatter(count)
	return needles[count]


func _ready() -> void:
	if _standalone:
		configure(PALETTE.duplicate(), SPRIGS.duplicate(), 1)
		_standalone = true
	set_process(_standalone)


func _process(delta: float) -> void:
	_time += delta
	material_override.set_shader_parameter("elapsed", _time)
	$Sprigs.material_override.set_shader_parameter("elapsed", _time)
