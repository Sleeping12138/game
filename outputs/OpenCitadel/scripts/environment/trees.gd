extends RefCounted
## Per-field pine factory. Imported scenes and each tier's MultiMesh are shared.
const TREE = preload("res://scenes/environment/tree.tscn")
const Pine = preload("res://scripts/environment/tree_instance.gd")
const NEAR_RADIUS = [5., 7., 11.]
# Placement data measures the original 4.5 m spruce, before the crown lift.
const BASE_HEIGHT := 4.5
# The slimmer spruce fits the existing footprints at a taller planting height.
const PLANTING_SCALE := 1.55
var material: ShaderMaterial = Pine.PALETTE.duplicate()
var sprig_material: ShaderMaterial = Pine.SPRIGS.duplicate()
var _trees: Array[Pine] = []
var _quality := 1
var handheld=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var _focus := Vector2.ZERO
var moon
var landmarks := PackedVector3Array()
var _dirty := false
# A grove shares one model and one draw call per parcel. Individual landmark
# pines keep the near-needle animation. The same wind drives both.
var _groves:Dictionary[int,Vector2]={}

# Keep the default forest sightline open even on saved maps. Tall pines
# 20–35 m in front of a clearing can still put their crowns over its centre.
# Plant a shorter spruce there once, without moving or removing its trunk.
func _height_scale(foot:Vector3,scale:float) -> float:
	for center in landmarks:
		var v:=foot-center
		var along:=.899*v.x-.438*v.z
		if along<9. or along>43.:continue
		var across:=absf(.438*v.x+.899*v.z)
		if across>3.5:continue
		var low:=along*.488-v.y-1.1
		var limit:=maxf(.72,low/8.95)
		scale=lerpf(minf(scale,limit),scale,smoothstep(2.7,3.5,across))
	return scale

# Lean from a fixed glade sightline, never from a moving viewer. Feet, collision
# origins, height limits and the whole branch mesh (including sprigs) move together.
func lean(foot:Vector3)->Basis:
	var along:=.899*foot.x-.438*foot.z
	var side:=-.438*foot.x-.899*foot.z
	if absf(side)>1.5 or along<8. or along>32.:return Basis.IDENTITY
	var angle:=.086*(1.-smoothstep(.48,1.5,absf(side)))
	return Basis(Vector3(-.899,0,.438).normalized(),angle*(1. if side>=0 else -1.))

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
		scale=_height_scale(t.pos+places[j],scale)
		# Keep the full stem and crown. In dense parcels pull in the
		# spread of the needles, leaving room between neighbouring trees.
		var spread:=.902 if places.size()>4 else 1.
		var shape:=Basis(Vector3.UP,rng.randf_range(0.,TAU)).scaled(Vector3(spread,1.,spread)*scale)
		var planted:=Transform3D(lean(t.pos+places[j])*shape,places[j])
		trees.set_instance_transform(j,planted)
		if moon:moon.boughs(planted)
	var node:=MultiMeshInstance3D.new()
	node.name="Pines"
	node.multimesh=trees
	node.material_override=material
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.extra_cull_margin=.21
	if handheld:node.layers=2
	root.add_child(node)
	_groves[trees.get_instance_id()]=Vector2(t.pos.x,t.pos.z)
	_dirty=true

func _update_groves():
	for id in _groves.keys():
		var group:=instance_from_id(id) as MultiMesh
		if not group:
			_groves.erase(id)
			continue
		var dst:=_focus.distance_to(_groves[id])
		var inner:float=[3.8,5.7,8.9][_quality]+(1.4 if group.mesh==Pine.detailed else 0.)
		var outer:float=[10.,13.2,18.8][_quality]+(1.8 if group.mesh!=Pine.distant else 0.)
		# At the phone buffer's 270–360 lines, use the 55 primary fans for
		# each whole grove. Individually planted hero trees keep their tips.
		var m:Mesh=Pine.detailed if not handheld and dst<inner else (Pine.middle if dst<outer else Pine.distant)
		if group.mesh!=m:group.mesh=m

func _init(phase: float, quality: int = 1) -> void:
	for mat in [material, sprig_material]:
		mat.set_shader_parameter("phase", phase)
	set_quality(quality)


func build(root: Node3D, t: Dictionary, height: float) -> Node3D:
	var tree: Pine = TREE.instantiate()
	# The trunk and canopy cast one silhouette. Needle sprigs stay unshadowed.
	tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if handheld:tree.layers=2
	tree.position = t.block
	tree.rotation.y = deg_to_rad(float(int(t.get("seed", 0)) % 359))
	tree.scale = Vector3.ONE * _height_scale(t.get("pos",Vector3.ZERO)+t.block,height/BASE_HEIGHT)
	tree.basis=lean(t.get("pos",Vector3.ZERO)+t.block)*tree.basis
	if moon:moon.boughs(tree.transform)
	tree.configure(material, sprig_material, _quality)
	root.add_child(tree)
	_trees.append(tree)
	_dirty = true
	return tree


func set_quality(tier: int) -> void:
	_quality = clampi(tier, 0, 1 if handheld else 2)
	material.set_shader_parameter("reduced",handheld or _quality==0)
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
		if not close:
			var outer:float=[11.,15.,21.5][_quality]+(1.6 if tree.mesh==Pine.middle else 0.)
			var m:Mesh=Pine.middle if _focus.distance_to(Vector2(origin.x,origin.z))<outer else Pine.distant
			if tree.mesh!=m:tree.mesh=m
	_update_groves()
	_dirty = false
