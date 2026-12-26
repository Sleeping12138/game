extends RefCounted
const Focus=preload("res://scripts/combat/actor_focus.gd")
var focus:Focus
## Keep the animated LOD2 host, skeleton, attachments and playback clock alive.
## The additional GLBs supply mesh and bind resources only.
const DATA = "res://assets/monsters/ember/v002/"
const UNIFORMS = [&"hurt", &"blade_push", &"warrior_foot", &"aura", &"mood", &"tell", &"opacity", &"cutoff", &"lava_light"]
var parts: Array = []
var level := -1
var diameter := 0.0
var small := OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var thresholds := Vector3(144, 76, 32)
var main: ShaderMaterial

func register(piece: Node3D, key: String, mat: ShaderMaterial, serial: int) -> void:
	var lib := DATA + key.trim_suffix("_toolr") + "/"
	var prefix := lib + ("ToolR" if key.ends_with("_toolr") else "")
	var ink := mat if parts.is_empty() else ShaderMaterial.new()
	ink.shader = mat.shader
	ink.set_shader_parameter("finish_bias",preload("res://scripts/combat/actor_finish.gd").FOUNDRY.get(serial,Vector3.ZERO))
	if parts.is_empty():
		main = mat
		if serial == 24:
			thresholds = Vector3(469, 256, 111)
		elif serial >= 17 and serial != 26:
			thresholds = Vector3(225, 128, 53)
	ink.set_shader_parameter("pigment", load(lib + "base.png"))
	ink.set_shader_parameter("orm", load(lib + "orm.png"))
	ink.set_shader_parameter("crystal", load(lib + "glow.png"))
	ink.set_shader_parameter("nearby", false)
	var nodes := {}
	var cache := {}
	for m in piece.find_children("*", "MeshInstance3D", true, false):
		m.material_override = ink
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.extra_cull_margin = 2.0
		nodes[m.name] = m
		cache[m.name] = [m.mesh, m.skin]
		if parts.is_empty():
			var bounds: Vector3 = m.mesh.get_aabb().size
			diameter = maxf(diameter, maxf(bounds.y, maxf(bounds.x, bounds.z) * 0.79))
	parts.append({"skin": ink, "prefix": prefix, "lib": lib, "nodes": nodes,
		"loaded": {2: cache}, "holder": piece, "current": 2})

func choose(pixels: float, prior: int) -> int:
	for i in 3:
		var edge := thresholds[i]
		if prior >= 0:
			edge *= 0.91 if prior <= i else 1.09
		if pixels >= edge:
			return i
	return 3

func select(index: int) -> void:
	level = index
	for p in parts:
		if index == p.current or not p.holder.visible:
			continue
		if not p.loaded.has(index):
			var resource: PackedScene = load(p.prefix + str(index) + ".glb")
			if not resource:
				continue
			var copy := resource.instantiate()
			var cache := {}
			for m in copy.find_children("*", "MeshInstance3D", true, false):
				cache[m.name] = [m.mesh, m.skin]
			copy.free()
			p.loaded[index] = cache
		for node_name in p.nodes:
			var pair: Array = p.loaded[index][node_name]
			var node: MeshInstance3D = p.nodes[node_name]
			node.mesh = pair[0]
			if pair[1]:
				node.skin = pair[1]
		p.skin.set_shader_parameter("nearby", index < 2)
		p.skin.set_shader_parameter("detail", load(p.lib + "normal_%d.png" % index) if index < 2 else null)
		p.current = index

func refresh(owner: Node3D) -> void:
	if not owner.is_inside_tree():
		return
	var viewport := owner.get_viewport()
	var camera := viewport.get_camera_3d()
	var next := 2
	if camera:
		var pixels: float = diameter * parts[0].holder.scale.x * viewport.get_visible_rect().size.y / maxf(camera.size, 0.01)
		next = choose(pixels * (0.75 if small else 1.0), level)
		if small:
			next = maxi(1, next)
	# A newly revealed egg, heart or inherited weapon also needs the current LOD.
	if focus: next = focus.project(next)
	if next != level or parts.size() > 1:
		select(next)
	for i in range(1, parts.size()):
		if not parts[i].holder.visible:
			continue
		for key in UNIFORMS:
			var value = main.get_shader_parameter(key)
			if value != null:
				parts[i].skin.set_shader_parameter(key, value)
