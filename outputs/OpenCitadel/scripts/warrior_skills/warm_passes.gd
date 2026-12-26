extends RefCounted
## Prepare the GL programs once on floor entry. The scratch world has no
## screen texture consumer, game actors, input, audio cues or combat clock.
const Quality = preload("res://scripts/environment/quality.gd")
const Impacts = preload("res://scripts/combat/effects.gd")
const Masonry = preload("res://scripts/world/masonry.gd")

static func prepare(fx) -> void:
	var view := SubViewport.new()
	view.name = "CombatPrewarm"
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.msaa_3d = fx.get_viewport().msaa_3d
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	fx.add_child(view)
	var camera := Camera3D.new()
	camera.environment = fx.cam.environment
	camera.position.z = 16.
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_enabled = fx.quality == Quality.HIGH
	view.add_child(sun)
	var lamp := OmniLight3D.new()
	lamp.omni_range = fx.p.lamp.omni_range
	view.add_child(lamp)
	if fx.terrain.water_renderer and fx.terrain.water_renderer.reflections:
		_mirror(view, camera)
	var pass_root := Node3D.new()
	view.add_child(pass_root)
	_surfaces(pass_root, fx)
	_batches(pass_root, fx)
	_impacts(pass_root)
	if fx.terrain.is_crimson():
		_court(pass_root, fx.terrain._landscape)
	_particles(view, fx)
	if fx.quality > Quality.LOW and not OS.has_feature("mobile"):
		var grade := ColorRect.new()
		grade.size = Vector2.ONE
		grade.material = fx.forge.grade
		view.add_child(grade)
	# Native particle simulation and its first visible batch span two draws.
	# The whole scratch tree also goes away on a restart between draws.
	await RenderingServer.frame_post_draw
	if not is_instance_valid(view): return
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if is_instance_valid(view): view.queue_free()

static func _mirror(view: SubViewport, camera: Camera3D) -> void:
	# Reflect the same samples with the no-fog pass used by water_reflection.
	var reflection := SubViewport.new()
	reflection.size = view.size
	reflection.transparent_bg = true
	reflection.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(reflection)
	var lens := Camera3D.new()
	lens.environment = camera.environment.duplicate()
	lens.environment.fog_enabled = false
	lens.position = camera.position
	reflection.add_child(lens)

static func _surfaces(parent: Node3D, fx) -> void:
	var combat = fx.s.c
	var storm = fx.storm
	var materials: Array = fx.forge.passes.duplicate()
	materials.append_array([fx.mat, fx.p.avatar.melee.glow])
	for source in [combat.warrior.vfx, combat.accents, storm.man]:
		for part in source.find_children("*", "MeshInstance3D", true, false):
			if part.material_override: materials.append(part.material_override)
	for part in storm.layers.values() + [storm.shade, storm.trail, storm.rupture]:
		materials.append(part.material_override)
	# Some passes have no geometry until an attack, blink or hit is underway.
	var shaders := [preload("phantom.gdshader"), preload("res://forest_skills/health.gdshader")]
	if combat.d.floor == 1:
		shaders.append(preload("res://forest_skills/rake.gdshader"))
	else:
		shaders.append(preload("res://scripts/combat/ember/foot.gdshader"))
	if combat.ember:
		shaders.append(preload("res://scripts/combat/ember/footprint.gdshader"))
	for shader in shaders:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		materials.append(mat)
	var seen := {}
	var quad := QuadMesh.new()
	for mat in materials:
		if not mat: continue
		var key = mat.shader if mat is ShaderMaterial else mat
		if seen.has(key): continue
		seen[key] = true
		var piece := MeshInstance3D.new()
		piece.mesh = quad
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(piece)
	fx.ember.prime(parent)

static func _batches(parent: Node3D, fx) -> void:
	# Regular mesh draws do not prepare instancing, vertex colour or custom
	# instance data. Use private one-instance buffers and share only assets.
	for source in [fx.storm, fx.s.c.warrior.vfx]:
		for part in source.find_children("*", "MultiMeshInstance3D", true, false):
			var src: MultiMesh = part.multimesh
			if not src or not src.mesh: continue
			var batch := MultiMesh.new()
			batch.transform_format = src.transform_format
			batch.use_colors = src.use_colors
			batch.use_custom_data = src.use_custom_data
			batch.mesh = src.mesh
			batch.instance_count = 1
			batch.set_instance_transform(0, Transform3D.IDENTITY)
			var node := MultiMeshInstance3D.new()
			node.multimesh = batch
			node.material_override = part.material_override
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(node)

static func _impacts(parent: Node3D) -> void:
	# World-space sparks and pickups can share the killing blow. The HUD
	# primes its own glyphs in damage_numbers.gd.
	var impact := Impacts.new()
	parent.add_child(impact)
	impact.begin()
	impact.burst(Vector3.ZERO, Color.WHITE, 1)
	impact.end(1. / 60.)
	var props := Masonry.new(parent, false)
	props.add("*oct", Vector3.UP, Vector3.ONE, Color.WHITE)
	props.box(Vector3.ZERO, Vector3.ONE, Color.WHITE)
	props.finish()
	var icon := Sprite3D.new()
	icon.texture = preload("res://assets/warrior_fx/textures/grit.png")
	icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(icon)

static func _particles(view: SubViewport, fx) -> void:
	var exhaust: GPUParticles3D = fx.storm.dust.exhaust.duplicate(0)
	exhaust.amount = 1
	exhaust.emitting = true
	exhaust.show()
	view.add_child(exhaust)
	if fx.quality <= Quality.LOW: return
	# Loading the resource alone leaves the native emitter's first draw cold.
	var emitter := EffekseerEmitter3D.new()
	emitter.autoplay = false
	emitter.autofree = false
	view.add_child(emitter)
	emitter.effect = fx.storm.eff.preheat("inflow")
	emitter.play()

static func _court(parent: Node3D, scenery) -> void:
	# A strike beside the yaksha can stream in the bellsmith, his props
	# and the lamp veil together, outside the hero light. Match that pass.
	const Visitors = preload("res://scripts/world/crimson/visitors.gd")
	var group := Node3D.new()
	group.position.x = 7.
	parent.add_child(group)
	var smith: Node3D = Visitors.Smith.instantiate()
	var cloth := ShaderMaterial.new()
	cloth.shader = Visitors.Fabric
	for part in smith.find_children("*", "MeshInstance3D", true, false):
		part.material_override = cloth
	group.add_child(smith)
	for mat in [scenery.enamel, scenery.veils[3]]:
		var piece := MeshInstance3D.new()
		piece.mesh = QuadMesh.new()
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(piece)
