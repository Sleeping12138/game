extends SceneTree
## Exercise the visible skeleton directly. gold_warrior_test.gd covers controls and equipment.
const Warrior = preload("res://scripts/gold_warrior.gd")
const Hit = preload("res://data/enemies.gd")
var failed := false
var hero: Warrior

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		printerr("FAIL ", label)
		failed = true

func bone(label: String) -> Transform3D:
	return hero.bones.get_bone_global_pose(hero.index[label])

func step_pose(phase: float, sprint: bool):
	hero.stride = TAU * phase
	hero.animate(0., true, false, 0., -1., 0., sprint)

func cycle(clip: Animation, sprint: bool):
	for i in 12:
		hero.animate(1./60., true, false, 0., -1., 0., sprint)
	var first := []
	var largest := 0.
	var error := 0.
	for frame in 25:
		var phase := frame / 24.
		step_pose(phase, sprint)
		for track in clip.get_track_count():
			var label := clip.track_get_path(track).get_subname(0)
			var idx: int = hero.index[label]
			var pose := hero.bones.get_bone_pose(idx)
			if frame == 0: first.append(pose)
			if frame == 24: check(first[track].is_equal_approx(pose), "loop " + label)
			if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
				var expected := clip.rotation_track_interpolate(track, phase * clip.length)
				error = maxf(error, expected.normalized().angle_to(pose.basis.get_rotation_quaternion()))
			else:
				var baked := clip.position_track_interpolate(track, phase * clip.length)
				var offset := pose.origin - baked
				check(absf(offset.x) + absf(offset.z) < .001 and offset.y >= -.0001 and offset.y < .01, "vertical boot clearance")
		largest = maxf(largest, absf(bone("Foot.R").origin.z - bone("Foot.L").origin.z))
		check(bone("Root").is_equal_approx(Transform3D.IDENTITY), "in-place root")
	check(largest > .3 and error < .005, "playing " + clip.resource_name)
	print("sprint=", sprint, " stride spread=", largest, " max rotation error=", error)

func check_blended_feet():
	# Independently inspect both boot meshes through the full idle-to-sprint blend.
	var soles := {}
	var vertices = hero.bones.get_node("Warrior").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side in ["L", "R"]:
		var idx: int = hero.index["Foot." + side]
		var inv := hero.bones.get_bone_global_rest(idx).affine_inverse()
		var points := PackedVector3Array()
		for v in vertices:
			if v.y < .14 and (v.x > 0.) == (side == "L"):
				points.append(inv * v)
		check(not points.is_empty(), "boot geometry")
		soles[idx] = points
	var lowest := INF
	for blend in 6:
		hero.gait = blend / 5.
		for frame in 24:
			step_pose(frame / 24., true)
			for foot in soles:
				var pose := hero.bones.get_bone_global_pose(foot)
				for point in soles[foot]:
					lowest = minf(lowest, (pose * point).y)
	print("Minimum boot height during acceleration (m)=", lowest)
	check(lowest > -.001, "boots clear the ground")

func slash(moving: bool, airborne := false):
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	var feet_motion := 0.
	var last := -INF
	var max_error := 0.
	for frame in 25:
		var f := frame / 24.
		var swing := lerpf(Hit.SWING_BEGIN, Hit.SWING_END, f)
		hero.animate(1./120., moving, airborne, 0., swing, 0., moving)
		if frame == 0:
			left = bone("Foot.L").origin
			right = bone("Foot.R").origin
		feet_motion = maxf(feet_motion, left.distance_to(bone("Foot.L").origin) + right.distance_to(bone("Foot.R").origin))
		# Distance from the rust sword grip to the blade end, after the weapon mount scale.
		var grip := bone("Weapon.R")
		var tip := grip.origin + grip.basis.y * 1.11
		var angle := atan2(tip.x, tip.z)
		max_error = maxf(max_error, absf(lerpf(-.88,.88,f) - angle))
		check(angle > last and tip.z > .45, "forward sweep %d" % frame)
		last = angle
	check(feet_motion > .3 if moving else feet_motion < .001, "keep stride or planted feet during swing")
	print("moving=", moving, " airborne=", airborne, " max sword / arc angle error (deg)=", rad_to_deg(max_error))
	check(max_error < deg_to_rad(5.), "blade follows the combat arc")

func run():
	hero = Warrior.new()
	root.add_child(hero)
	var library := load("res://assets/warrior/KayKit.res") as AnimationLibrary
	cycle(library.get_animation(&"Walking_B"), false)
	var sprint_library := preload("res://assets/warrior/Sprint.res")
	cycle(sprint_library.get_animation(&"SwordSprint"), true)
	check_blended_feet()
	slash(true)
	for i in 14: hero.animate(1./60., false, false, 0., -1., 0.)
	slash(false)
	hero.animate(0., false, false, 0., -1., 0.)
	for label in ["Thigh.L", "Foot.R", "Hips"]:
		check(bone(label).is_equal_approx(hero.bones.get_bone_global_rest(hero.index[label])), "return to rest " + label)
	for i in 12: hero.animate(1./60., false, true, 0., -1., 0.)
	slash(false, true)
	check(bone("Foot.R").origin.y > .2, "attack keeps the jump tuck")
	for i in 12: hero.animate(1./60., true, false, 0., -1., 0., true)
	hero.animate(0., true, false, 0., .23, 0., true)
	hero.animate(0., true, false, 0., -1., 0., true, .5)
	var rolled := bone("Weapon.R")
	var reference := Warrior.new()
	root.add_child(reference)
	reference.idle.seek(hero.idle.current_animation_position, true)
	reference.animate(0., false, false, 0., -1., 0., false, .5)
	var clean_roll := reference.bones.get_bone_global_pose(reference.index["Weapon.R"])
	check(rolled.is_equal_approx(clean_roll), "roll cancels swing and stride")
	reference.free()
	hero.free()
	quit(int(failed))
