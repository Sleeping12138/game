extends SceneTree
## Rebuild the three motion clips offline. Run with Godot 4.8 from OpenCitadel.
## godot --headless -s source_art/kaykit_character_animations/bake_warrior.gd
const SOURCE := "res://source_art/kaykit_character_animations/Rig_Medium/Rig_Medium_%s.glb"
const OUTPUT := "res://assets/warrior/KayKit.res"
const FPS := 30.0
const MAP := {
	"Hips": "hips", "Spine": "spine", "Chest": "chest", "Head": "head",
	"UpperArm.L": "upperarm.l", "Forearm.L": "lowerarm.l", "Hand.L": "hand.l",
	"UpperArm.R": "upperarm.r", "Forearm.R": "lowerarm.r", "Hand.R": "hand.r",
	"Thigh.L": "upperleg.l", "Shin.L": "lowerleg.l", "Foot.L": "foot.l",
	"Thigh.R": "upperleg.r", "Shin.R": "lowerleg.r", "Foot.R": "foot.r",
}
var target: Skeleton3D
var soles := {}
var contacts := {}
var library := AnimationLibrary.new()

func _initialize():
	bake.call_deferred()

func bake():
	var hero := preload("res://assets/warrior/Warrior_Axe_Idle.glb").instantiate()
	root.add_child(hero)
	target = hero.get_node("Vanguard/Skeleton3D")
	# The boots are rigid below the ankle. Use their actual sole profile so
	# changes in leg length and foot pitch do not drive the toes underground.
	var mesh: Mesh = target.get_node("Warrior").mesh
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side in ["L", "R"]:
		var foot := target.find_bone("Foot." + side)
		var inverse := target.get_bone_global_rest(foot).affine_inverse()
		var points := PackedVector3Array()
		for v in vertices:
			if v.y < .14 and (v.x > 0.) == (side == "L"):
				points.append(inverse * v)
		assert(not points.is_empty())
		soles[foot] = points
		contacts[target.get_bone_name(foot)] = PackedVector3Array()
	bake_clips("MovementBasic", ["Walking_B", "Running_A"])
	bake_clips("CombatMelee", ["Melee_1H_Attack_Slice_Horizontal"])
	library.set_meta("sole_contacts", contacts)
	var err := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Warrior clips ", library.get_animation_list(), " -> ", OUTPUT, " ", error_string(err))
	hero.free()
	quit(err)

func bake_clips(file: String, clips: Array):
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(SOURCE % file, state)
	assert(err == OK)
	var scene := doc.generate_scene(state, FPS)
	root.add_child(scene)
	var source: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for clip in clips:
		assert(player.has_animation(clip))
		player.play(clip)
		player.advance(0.)
		var loop := file == "MovementBasic"
		var anim := Animation.new()
		anim.resource_name = clip
		anim.length = player.current_animation_length
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		var path := "Vanguard/Skeleton3D:"
		anim.track_set_path(anim.add_track(Animation.TYPE_POSITION_3D), path + "Hips")
		for label in MAP:
			anim.track_set_path(anim.add_track(Animation.TYPE_ROTATION_3D), path + label)
		var count := roundi(anim.length * FPS)
		for frame in count + 1:
			var time := frame / FPS
			player.seek(0. if loop and frame == count else time, true)
			pose(source, clip, time / anim.length)
			anim.position_track_insert_key(0, time, target.get_bone_pose_position(target.find_bone("Hips")))
			var track := 1
			for label in MAP:
				anim.rotation_track_insert_key(track, time, target.get_bone_pose_rotation(target.find_bone(label)))
				track += 1
		library.add_animation(clip, anim)
	scene.free()

func pose(source: Skeleton3D, clip: String, phase: float):
	target.reset_bone_poses()
	# Transfer rotations in model space so different bone roll and extra
	# wrist, clavicle and neck joints don't leak into the local rotations.
	for label in MAP:
		var src := source.find_bone(MAP[label])
		var dst := target.find_bone(label)
		assert(src >= 0 and dst >= 0)
		var rest := source.get_bone_global_rest(src).basis.orthonormalized()
		var align := target.get_bone_global_rest(dst).basis.orthonormalized()
		# Mannequin rests in a T pose, warrior in an A pose.
		if label.begins_with("UpperArm") or label.begins_with("Forearm") or label.begins_with("Hand"):
			align = Basis(Quaternion(align.y, rest.y)) * align
		var model := source.get_bone_global_pose(src).basis.orthonormalized() * rest.transposed() * align
		# The warrior travels at 5 m/s even at a walk. Extend the forward
		# and rear swing about the hip while keeping the ground foot level.
		if clip == "Walking_B" and (label.begins_with("Thigh") or label.begins_with("Shin")):
			var arc := .23 * cos(TAU * (phase + .08))
			model = Basis(Vector3.RIGHT, -arc if label.ends_with(".L") else arc) * model
		var parent := target.get_bone_global_pose(target.get_bone_parent(dst)).basis
		target.set_bone_pose_rotation(dst, (parent.inverse() * model).get_rotation_quaternion())
	var floor_y := INF
	for foot in soles:
		var transform := target.get_bone_global_pose(foot)
		# Keep only the supporting vertices for correcting blended poses.
		var low := INF
		var contact := Vector3.ZERO
		for point in soles[foot]:
			var y: float = (transform * point).y
			if y < low:
				low = y
				contact = point
		floor_y = minf(floor_y, low)
		var name := target.get_bone_name(foot)
		if not contacts[name].has(contact):
			contacts[name].append(contact)
	var hips := target.find_bone("Hips")
	var pos := target.get_bone_rest(hips).origin
	pos.y -= floor_y
	if clip == "Running_A":
		# Preserve the flying phase of the run, with horizontal motion owned by the game.
		var low := minf(source.get_bone_global_pose(source.find_bone("foot.l")).origin.y,
			source.get_bone_global_pose(source.find_bone("foot.r")).origin.y)
		pos.y += clampf(low - .15, 0., .10)
	target.set_bone_pose_position(hips, pos)
