extends RefCounted
## One live skeleton and clock per enemy. Share only immutable geometry,
## clips and textures. Keep flash, player cutout and pose data per actor.
const CUTS := [[214.,96.,44.], [282.,123.,54.], [330.,145.,68.]]
const HYSTERESIS := .095
const ROOT := "res://moonwood/"
const ROWS := 96 # 32 joints × 3 affine rows, see skin.gdshaderinc.
static var _scenes := {}
static var _shapes := {}
static var _textures := {}
static var swaps := 0

var key:String
var level := 2
var thresholds:Array
var parts:Array[Node]
var height:float
var coat:ShaderMaterial
var eyes:ShaderMaterial
var large := false
var _rig:Skeleton3D
var _bind_ids := PackedInt32Array()
var _inverse:Array[Transform3D] = []
var _rows := PackedVector4Array()
var _palette := false

static func resource(species:String, tier:int) -> PackedScene:
	var path := ROOT + species + "/m" + str(tier) + ".glb"
	if not _scenes.has(path): _scenes[path] = load(path)
	return _scenes[path]

static func atlas(species:String, label:String) -> Texture2D:
	var path := ROOT + species + "/" + label + ".png"
	if not _textures.has(path): _textures[path] = load(path)
	return _textures[path]

static func clear_cache() -> void:
	# A different floor does not need any resident forest skeleton templates.
	# Live nodes, if any, retain their own resource references.
	_scenes.clear()
	_shapes.clear()
	_textures.clear()

static func _remember(node:Node, meshes:Array[Node]) -> Dictionary:
	var group := {}
	for part:MeshInstance3D in meshes:
		group[part.name] = [part.mesh, part.skin]
	return {"meshes":group, "palette":node.get_meta(&"moonwood_palette", false)}

static func _geometry(species:String, tier:int) -> Dictionary:
	var id := species + str(tier)
	if not _shapes.has(id):
		var node := resource(species, tier).instantiate()
		_shapes[id] = _remember(node, node.find_children("*", "MeshInstance3D", true, false))
		node.free()
	return _shapes[id]

func init(species:String, h:float, rank:int) -> Node3D:
	key = species
	height = h
	thresholds = CUTS[rank]
	var node:Node3D = resource(key, level).instantiate()
	parts = node.find_children("*", "MeshInstance3D", true, false)
	var id := key + str(level)
	if not _shapes.has(id): _shapes[id] = _remember(node, parts)
	_palette = _shapes[id].palette
	large = rank > 0
	coat = ShaderMaterial.new()
	coat.shader = preload("res://forest_skills/large_actor.gdshader")
	coat.set_shader_parameter(&"pigment", atlas(key, "Albedo"))
	coat.set_shader_parameter(&"orm_map", atlas(key, "ORM"))
	coat.set_shader_parameter(&"light_map", atlas(key, "Radiance" if key=="morgas" else "Emission"))
	coat.set_shader_parameter(&"gain", 3.12 if key=="morgas" else 1.)
	coat.set_shader_parameter(&"large", large)
	coat.set_shader_parameter(&"flash_color", Color("ffe8c8"))
	_normal_map()
	return node

func _normal_map() -> void:
	var label := "Normal_L" + str(level) if key=="morgas" else "Normal"
	coat.set_shader_parameter(&"normal_map", atlas(key, label))

func choose(pixels:float) -> int:
	var tier := level
	while tier>0 and pixels>float(thresholds[tier-1])*(1.+HYSTERESIS): tier -= 1
	while tier<3 and pixels<float(thresholds[tier])*(1.-HYSTERESIS): tier += 1
	return tier

func switch_to(tier:int) -> void:
	if tier == level: return
	var group := _geometry(key, tier)
	for part:MeshInstance3D in parts:
		var pair:Array = group.meshes[part.name]
		part.mesh = pair[0]
		part.skin = pair[1]
		if _palette != group.palette:
			part.skeleton = NodePath() if group.palette else part.get_path_to(_rig)
			part.extra_cull_margin = 2.5 if group.palette else 0.
	level = tier
	swaps += 1
	if key == "morgas": _normal_map()
	_palette = group.palette
	bind_pose(_rig)

func update(actor:Node3D) -> void:
	if not actor.is_inside_tree(): return
	var viewport := actor.get_viewport()
	var cam := viewport.get_camera_3d()
	if not cam: return
	var p := actor.global_position
	if cam.is_position_behind(p): return
	var sz := viewport.get_visible_rect().size
	if sz.y<=0.: return
	var screen := cam.unproject_position(p)
	var px := absf(screen.y - cam.unproject_position(p+cam.global_basis.y*height).y)
	if screen.x+px<0. or screen.x-px>sz.x or screen.y+px<0. or screen.y-px>sz.y: return
	switch_to(choose(px))

# Bind names, not glTF indices, identify the bones on the live skeleton.
# Rebuild on a tier change before the next draw. Native V3 bypasses this.
func bind_pose(skeleton:Skeleton3D) -> void:
	_rig = skeleton
	coat.set_shader_parameter(&"palette_enabled", _palette)
	if eyes: eyes.set_shader_parameter(&"palette_enabled", _palette)
	if not _palette: return
	var skin:Skin = parts[0].skin
	_rows.resize(ROWS)
	_bind_ids.resize(skin.get_bind_count())
	_inverse.resize(skin.get_bind_count())
	for i in skin.get_bind_count():
		var bone := skin.get_bind_name(i)
		_bind_ids[i] = _rig.find_bone(bone) if bone else skin.get_bind_bone(i)
		_inverse[i] = skin.get_bind_pose(i)
	sync_pose()

func sync_pose() -> void:
	if not _palette: return
	for i in _bind_ids.size():
		var x := _rig.get_bone_global_pose(_bind_ids[i]) * _inverse[i]
		_rows[i*3] = Vector4(x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x)
		_rows[i*3+1] = Vector4(x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y)
		_rows[i*3+2] = Vector4(x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z)
	coat.set_shader_parameter(&"joint_rows", _rows)
	if eyes: eyes.set_shader_parameter(&"joint_rows", _rows)
