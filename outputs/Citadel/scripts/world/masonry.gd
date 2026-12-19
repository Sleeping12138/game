extends RefCounted
## A batch of collidable castle architecture or a movable prop.
## All dimensions in metres, relative to the parent node's origin.
var root: Node3D
var collider: StaticBody3D
var _draw: Dictionary = {}
static var _shapes: Dictionary = {}
static var _palette: Dictionary = {}

var with_collision: bool
static var _boxes: Dictionary = {}
static var _templates: Dictionary = {}
var _template_key

func _init(parent: Node3D, collision := true):
	with_collision = collision
	root = parent

static func _material(emissive: bool) -> StandardMaterial3D:
	var material = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = .91
	if emissive:
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material

static func _shape(kind: String) -> Mesh:
	if _shapes.has(kind):
		return _shapes[kind]
	var mesh: PrimitiveMesh
	match kind.trim_prefix("*"):
		"box":
			mesh = BoxMesh.new()
		"oct", "cone":
			var tube = CylinderMesh.new()
			tube.radial_segments = 8
			tube.rings = 1
			tube.height = 1
			tube.bottom_radius = .5
			tube.top_radius = 0.0 if kind.ends_with("cone") else .5
			mesh = tube
	mesh.material = _material(kind.begins_with("*"))
	_shapes[kind] = mesh
	return mesh

func add(kind: String, pos: Vector3, dimensions: Vector3, tint, rot: Vector3 = Vector3.ZERO):
	if not _draw.has(kind):
		_draw[kind] = []
	if not _palette.has(tint):
		_palette[tint] = Color(tint)
	var batch: Array = _draw[kind]
	var basis := Basis.from_scale(dimensions) if rot == Vector3.ZERO else Basis.from_euler(rot).scaled_local(dimensions)
	batch.append(Transform3D(basis, pos))
	batch.append(_palette[tint])

func box(pos: Vector3, dimensions: Vector3, tint, rot: Vector3 = Vector3.ZERO):
	add("box", pos, dimensions, tint, rot)

func solid(pos: Vector3, dimensions: Vector3, rot: Vector3 = Vector3.ZERO, layer: int = 1):
	if not with_collision: return
	if not collider:
		collider = StaticBody3D.new()
		collider.collision_layer = layer
		collider.collision_mask = 0
		root.add_child(collider)
	var node = CollisionShape3D.new()
	var shape: BoxShape3D = _boxes.get(dimensions)
	if not shape:
		shape = BoxShape3D.new()
		shape.size = dimensions
		# Random pillar heights are unique. Keep the shared shape cache bounded.
		if _boxes.size() < 64:
			_boxes[dimensions] = shape
	node.shape = shape
	node.position = pos
	node.rotation = rot
	collider.add_child(node)

# Only immutable, identical local-space geometry is shared. Each prop keeps its
# own transform, collision body, children and animation state.
func reuse(key) -> bool:
	if not _templates.has(key):
		if _templates.size() < 128: _template_key = key
		return false
	for mm in _templates[key]: _attach(mm)
	return true

func _attach(mm: MultiMesh):
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)

func finish():
	if _template_key != null: _templates[_template_key] = []
	for kind in _draw:
		var batch: Array = _draw[kind]
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _shape(kind)
		mm.instance_count = batch.size() >> 1
		for i in mm.instance_count:
			mm.set_instance_transform(i, batch[2*i])
			mm.set_instance_color(i, batch[2*i+1])
		_attach(mm)
		if _template_key != null: _templates[_template_key].append(mm)
	_draw.clear()
