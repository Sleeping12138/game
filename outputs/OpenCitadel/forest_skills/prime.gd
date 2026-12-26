extends RefCounted
## Only the first forest draw. Compile with the live fog, MSAA, lights and
## subviewport. No simulated casts, damage, enemies or changes to combat RNG.
static func prepare(root:Node3D, combat) -> void:
	var anchor := Node3D.new()
	root.add_child(anchor)
	anchor.global_position = combat.player.global_position + Vector3.UP
	anchor.scale = Vector3.ONE * .00001
	# A camera kick can expose a garden on the far edge of the frustum.
	# Compile its imported material outside the hero lamp as well as the
	# unlit pickup ring. Neither sample creates a world object or a drop.
	var relic:Node3D = preload("res://scripts/world/statue_garden.gd").Relic.toad.instantiate()
	root.add_child(relic)
	relic.global_position = anchor.global_position + Vector3.RIGHT * 8.
	relic.scale = Vector3.ONE * .0001
	anchor.add_child(preload("res://scripts/combat/dropped_weapon.gd").marker())
	var quad := QuadMesh.new()
	var spirit := ShaderMaterial.new()
	spirit.shader = preload("res://forest_skills/spirit.gdshader")
	spirit.set_shader_parameter(&"strength", 0.)
	var eyes := ShaderMaterial.new()
	eyes.shader = preload("res://forest_skills/frenzy.gdshader")
	var actor := ShaderMaterial.new()
	actor.shader = preload("res://forest_skills/large_actor.gdshader")
	var contact := ShaderMaterial.new()
	contact.shader = preload("res://forest_skills/contact.gdshader")
	var materials := [spirit, eyes, actor, contact]
	if combat.warrior and combat.arts:
		var forge = combat.arts.fx.forge
		materials.append_array(forge.passes)
		materials.append(combat.arts.fx.mat)
		if combat.player.avatar: materials.append(combat.player.avatar.melee.glow)
		for item in combat.warrior.vfx.get_children():
			if item is MeshInstance3D and item.material_override: materials.append(item.material_override)
		# A charge is the first use of the mipmapped screen copy. Draw just a
		# subpixel of its zero-power pass, before the HUD is composited.
		if forge.grade.shader and not OS.has_feature("mobile") and combat.run.settings.get("environment_quality",2)>0:
			var layer := CanvasLayer.new()
			layer.layer = -1
			root.add_child(layer)
			var sample := ColorRect.new()
			sample.size = Vector2(.5, .5)
			sample.mouse_filter = Control.MOUSE_FILTER_IGNORE
			sample.material = forge.grade
			layer.add_child(sample)
	for mat in materials:
		var piece := MeshInstance3D.new()
		piece.mesh = quad
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(piece)
	var impact := preload("res://scripts/combat/effects.gd").new()
	anchor.add_child(impact)
	impact.begin()
	impact.burst(Vector3.ZERO, Color.WHITE, 1)
	impact.end(.016)

# Warm both sides of the hero lamp on a forest resume. Use real materials
# and instancing formats but no map, actors, UI, combat RNG or simulation.
static func woodland(root:Node3D) -> void:
	const Pine=preload("res://scripts/environment/tree_instance.gd")
	const Grass=preload("res://scripts/environment/grass.gd")
	var lamp:=OmniLight3D.new()
	lamp.omni_range=6.4
	root.add_child(lamp)
	var sample:=QuadMesh.new()
	var group:=MultiMesh.new()
	group.transform_format=MultiMesh.TRANSFORM_3D
	group.use_custom_data=true
	group.mesh=sample
	group.instance_count=1
	group.set_instance_transform(0,Transform3D.IDENTITY)
	var actor:=ShaderMaterial.new()
	actor.shader=preload("res://forest_skills/large_actor.gdshader")
	var soil:=ShaderMaterial.new()
	soil.shader=preload("res://scripts/world/soil.gdshader")
	for x:float in [0.,7.]:
		for surface in [Pine.PALETTE,actor,soil]:
			var piece:=MeshInstance3D.new()
			piece.position.x=x
			piece.mesh=sample
			piece.material_override=surface
			if surface!=Pine.PALETTE:piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(piece)
		for surface in [Pine.PALETTE,Pine.SPRIGS,Grass.TEMPLATE]:
			var batch:=MultiMeshInstance3D.new()
			batch.position.x=x
			batch.multimesh=group
			batch.material_override=surface
			batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(batch)
