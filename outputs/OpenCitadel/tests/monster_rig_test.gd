extends SceneTree
## Verify the imported models through the same visual API as the combat loop.
const Model = preload("res://scripts/combat/monster_model.gd")
const Stats = preload("res://data/enemies.gd")
var checks := 0
var failed := 0

func _initialize():
	verify.call_deferred()

func check(ok: bool, what: String):
	checks += 1
	if not ok:
		printerr("FAIL ", what)
		failed += 1

func verify():
	# A pooled boss can become visible during either contact window.
	var combo := {"mode":"act", "stun":0., "action":"combo", "time":0.}
	var times := []
	for progress in [.1, .43, .67]:
		combo.time = Stats.ATTACKS.combo.duration * (1. - progress)
		times.append(Model.KayKit.attack_time(combo, 0., 0.))
	check(times[0] > .65 and times[1] < .41 and times[2] > .65, "combo contact windows")
	combo.mode = "rest"
	combo.time = Stats.ATTACKS.combo.rest - .3
	check(Model.KayKit.attack_time(combo, 0., 0.) < 0., "return to idle after recovery")
	for id in Stats.TYPES:
		var stats: Dictionary = Stats.TYPES[id]
		var model := Model.new()
		root.add_child(model)
		model.setup(id, stats.h, stats.r, stats.rank == 1)
		var rig = model.rig
		check(rig != null, id + " uses imported model")
		if not rig:
			model.free()
			continue
		check(model.has_node("Body/Head") and model.has_node("Body/RightHand"), id + " anchors")
		check(rig.find_children("*", "CollisionObject3D", true, false).is_empty(), id + " visual only")
		check(rig.find_children("*", "MeshInstance3D", true, false).size() == 1 + rig.LOADOUT[id].size(), id + " equipment")
		var lift := 1.94 if id == "bat" else 0.
		var move: Dictionary = Stats.ATTACKS[stats.move]
		var state := {"mode":"wind", "time":move.wind*.15, "stun":0., "action":stats.move}
		var initial := state.duplicate()
		model.pose(Vector3.RIGHT, .3, lift, 0., .85, 0., 0., 1, state)
		check(state == initial, id + " does not write to combat")
		check(rig.player.current_animation == "attack", id + " wind")
		check(rig.basis.z.is_equal_approx(Vector3.RIGHT) and is_equal_approx(rig.position.y, lift), id + " face and lift")
		var time: float = rig.player.current_animation_position
		await process_frame
		await process_frame
		check(is_equal_approx(time, rig.player.current_animation_position), id + " no automatic playback")
		var hand: Vector3 = model.weapon.position
		state.mode = "act"
		state.time = move.duration * .2
		model.pose(Vector3.RIGHT, .3, lift, 1., 0., .6, 0., 1, state)
		await process_frame
		await process_frame
		check(rig.player.current_animation_position > time, id + " action overrides stride")
		if not rig.LOADOUT[id].is_empty():
			check(model.weapon.position.distance_to(hand) > .01, id + " moving grip")
		for socket in rig.find_children("*", "BoneAttachment3D", true, false):
			var pose: Transform3D = rig.skeleton.get_bone_global_pose(socket.bone_idx)
			var expected: Transform3D = rig.skeleton.global_transform * pose
			check(socket.bone_idx >= 0 and socket.global_transform.is_equal_approx(expected), id + " " + socket.name)
		model.obscure(true, Vector3.UP, 1.)
		if id == "boss":
			model.pose(Vector3.RIGHT, .3, lift, 0., 0., 0., 0., 2)
			var veil := model.crown.material_override as ShaderMaterial
			check(veil != null and veil.get_shader_parameter("tint") == Color(Model.EMBER), "phase during occlusion")
		model.obscure(false, Vector3.UP, 1.)
		model.pose(Vector3.RIGHT, .3, lift, 1., 0., 0., 0., 3)
		check(rig.player.current_animation == "walk", id + " walk")
		if id == "boss":
			check(model.crown.material_override.albedo_color == Color(Model.VIOLET), "phase after occlusion")
		model.pose(Vector3.RIGHT, .3, lift, 0., 0., 0., 0., 1)
		check(rig.player.current_animation == "idle", id + " idle")
		if id == "boss":
			check(model.crown.material_override == rig.paint, "restore vertex gold on reuse")
		model.free()
	print("Monster rig checks=", checks, " failures=", failed)
	quit(int(failed > 0))
