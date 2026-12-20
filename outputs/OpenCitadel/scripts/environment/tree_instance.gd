extends MeshInstance3D
## The scene can run independently. In the field the factory owns the clock/materials.
## Surface sampling and MultiMesh packing adapted from riverfjs/stylized-tree
## godot/plant.gd, MIT, Copyright (c) 2026 riverfjs.

const NEAR = preload("res://assets/environment/trees/pine.glb")
const FAR = preload("res://assets/environment/trees/pine_far.glb")
const PALETTE = preload("res://assets/environment/trees/tree.tres")
const SPRIGS = preload("res://assets/environment/trees/tree_sprigs.tres")
const COUNTS = [6, 12, 20]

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
	# Sample the outward-facing, sloped parts of the whorls by area.
	var faces := detailed.get_faces()
	var cumulative := PackedFloat64Array()
	var triangles := PackedInt32Array()
	var total := 0.0
	for i in range(0, faces.size(), 3):
		var area := (faces[i+2] - faces[i]).cross(faces[i+1] - faces[i])
		if area.y <= 0.0 or minf(faces[i].y, minf(faces[i+1].y, faces[i+2].y)) < 1.1:
			continue
		total += area.length() * 0.5
		cumulative.append(total)
		triangles.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 78329
	for i in count:
		var idx := triangles[mini(cumulative.bsearch(rng.randf() * total), triangles.size()-1)]
		var a := faces[idx]
		var b := faces[idx+1]
		var c := faces[idx+2]
		var n := (c-a).cross(b-a).normalized()
		var r := sqrt(rng.randf())
		var t := rng.randf()
		var p := a*(1.0-r) + b*r*(1.0-t) + c*r*t
		var axis := Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT
		var x := axis.cross(n).normalized()
		var y := n.cross(x)
		var size := rng.randf_range(0.26, 0.44)
		result.set_instance_transform(i, Transform3D(Basis(x*size, y*size, n*size), p + n*0.016))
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
