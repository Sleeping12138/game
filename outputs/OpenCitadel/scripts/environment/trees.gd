extends RefCounted
## Per-field pine factory. Imported scenes and each tier's MultiMesh are shared.
const TREE = preload("res://scenes/environment/tree.tscn")
const Pine = preload("res://scripts/environment/tree_instance.gd")
const NEAR_RADIUS = [6.5, 10.0, 15.0]
# Placement data measures the original 4.5 m spruce, before the crown lift.
const BASE_HEIGHT := 4.5
# The slimmer spruce fits the existing footprints at a taller planting height.
const PLANTING_SCALE := 1.55
var material: ShaderMaterial = Pine.PALETTE.duplicate()
var sprig_material: ShaderMaterial = Pine.SPRIGS.duplicate()
var _trees: Array[Pine] = []
var _quality := 1
var _focus := Vector2.ZERO
var _dirty := false
# A grove shares one model and one draw call per parcel. Individual landmark
# pines keep the near-needle animation. The same wind drives both.
var _groves:Dictionary[int,Vector2]={}

func build_grove(root:Node3D,t:Dictionary) -> void:
	var places:PackedVector3Array=t.forest
	if places.is_empty(): return
	Pine.prepare()
	var trees:=MultiMesh.new()
	trees.transform_format=MultiMesh.TRANSFORM_3D
	trees.mesh=Pine.distant
	trees.instance_count=places.size()
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(t.seed)^0x667272
	for j in places.size():
		var scale:=rng.randf_range(.71,1.33) * PLANTING_SCALE
		var shape:=Basis(Vector3.UP,rng.randf_range(0.,TAU)).scaled(Vector3.ONE*scale)
		trees.set_instance_transform(j,Transform3D(shape,places[j]))
	var node:=MultiMeshInstance3D.new()
	node.name="Pines"
	node.multimesh=trees
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.extra_cull_margin=.16
	root.add_child(node)
	_groves[trees.get_instance_id()]=Vector2(t.pos.x,t.pos.z)
	_dirty=true

func _update_groves():
	for id in _groves.keys():
		var group:=instance_from_id(id) as MultiMesh
		if not group:
			_groves.erase(id)
			continue
		var near:=group.mesh==Pine.detailed
		var r:float=NEAR_RADIUS[_quality]+2.+(1. if near and not _dirty else 0.)
		var close:=_focus.distance_squared_to(_groves[id])<r*r
		if close!=near: group.mesh=Pine.detailed if close else Pine.distant



func _init(phase: float, quality: int = 1) -> void:
	for mat in [material, sprig_material]:
		mat.set_shader_parameter("phase", phase)
	set_quality(quality)


func build(root: Node3D, t: Dictionary, height: float) -> Node3D:
	var tree: Pine = TREE.instantiate()
	# The trunk and canopy cast one silhouette. Needle sprigs stay unshadowed.
	tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tree.position = t.block
	tree.rotation.y = deg_to_rad(float(int(t.get("seed", 0)) % 359))
	tree.scale = Vector3.ONE * height / BASE_HEIGHT
	tree.configure(material, sprig_material, _quality)
	root.add_child(tree)
	_trees.append(tree)
	_dirty = true
	return tree


func set_quality(tier: int) -> void:
	_quality = clampi(tier, 0, 2)
	for mat in [material, sprig_material]:
		mat.set_shader_parameter("cloud_enabled", _quality != 0)
	_dirty = true


func tick(seconds: float, player: Vector3) -> void:
	for mat in [material, sprig_material]:
		mat.set_shader_parameter("elapsed", seconds)
	var pos := Vector2(player.x, player.z)
	if not _dirty and _focus.distance_squared_to(pos) < 0.16:
		return
	_focus = pos
	# Horizontal player distance matches an orthographic view. Add a 1 m exit band.
	for i in range(_trees.size()-1, -1, -1):
		var tree := _trees[i]
		if not is_instance_valid(tree):
			_trees.remove_at(i)
			continue
		if not tree.is_inside_tree():
			continue
		var origin := tree.global_position
		var radius: float = NEAR_RADIUS[_quality] + (1.0 if tree.near and not _dirty else 0.0)
		var close := _focus.distance_squared_to(Vector2(origin.x, origin.z)) < radius*radius
		if _dirty or close != tree.near:
			tree.set_lod(close, _quality)
	_update_groves()
	_dirty = false
