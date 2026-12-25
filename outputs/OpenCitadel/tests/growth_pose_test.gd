extends "res://tests/warrior_arts_test.gd"
## Sample the live warrior at identical instants, independently of render rate.
## The ordinary combat tests drive input, wall collisions and save/restore.
const Growth = preload("res://scripts/warrior_skills/growth.gd")
const LOCATORS = ["Chest", "Hand.L", "Hand.R", "Weapon.R", "Foot.L", "Foot.R"]
var bones: Skeleton3D
var bind_pose: Array[Transform3D] = []
var controls: PackedInt32Array = []

func sample(t: float, rank: int, branch: int, charge := .0) -> Array[Transform3D]:
	for i in bind_pose.size(): bones.set_bone_pose(i, bind_pose[i])
	p.rig.transform = Transform3D.IDENTITY
	s.t = t
	s.ctx.rank = rank
	s.ctx.branch = branch
	if s.id == 10: s.ctx.charge = charge
	if s.id == 7: s.back = .59 if t >= .59 else 0.
	if s.id in [8,14]:
		var contact := .82 if s.id == 8 else .78
		s.land = contact if t >= contact else -1.
	s.rig.sample(s, 0.)
	var result: Array[Transform3D] = []
	for joint in controls: result.append(bones.get_bone_global_pose(joint))
	return result

func different(a: Array, b: Array) -> bool:
	for i in a.size():
		if a[i].origin.distance_to(b[i].origin) > .008: return true
		if a[i].basis.get_rotation_quaternion().angle_to(b[i].basis.get_rotation_quaternion()) > .025: return true
	return false

func paths(sid: int, chain: int):
	s.chain = chain
	s.duration = B.TRIPLE[chain - 1] if sid == 15 else B.DURATION[sid]
	var poses := [[], [], [], [], [], [], []]
	var stable := true
	var matched := true
	var clear := true
	var grip_aligned := true
	var track = s.rig.growth
	var root_pos: Vector3 = p.position
	var velocity: Vector3 = p.velocity
	for tick in range(1, ceili(s.duration * 60)):
		var t := tick / 60.
		var base := sample(t, 1, -1)
		poses[0].append_array(base)
		matched = matched and not different(base, sample(t, 3, -1))
		for path in 3:
			for rank in [2,3]:
				var pose := sample(t, rank, path)
				poses[1 + path + (rank - 2) * 3].append_array(pose)
				for joint in pose:
					stable = stable and joint.is_finite() and absf(joint.basis.determinant() - 1.) < .001
				var edge: Transform3D = pose[3]
				var tip: Vector3 = edge * (Vector3.UP * p.avatar.blade_reach)
				if sid not in [8,14] or s.land >= 0.:
					clear = clear and tip.y >= .0 and pose[2].origin.y >= .0
				if B.two_handed(sid, chain) and t >= .16 and s.duration - t >= .11:
					var off := bones.get_bone_global_pose(p.avatar.index["Weapon.L"])
					grip_aligned = grip_aligned and (edge.origin - off.origin).is_equal_approx(edge.basis.y * .16)
				# These contacts consult live blade samples for hit geometry.
				var hit_at: float = B.TIME[sid][chain-1] if sid in [4,10,15] else 0.
				if sid == 3 or (sid in [4,10,15] and absf(hit_at - t) <= .034):
					# Keep route timing (e.g. the 14-hit flurry) identical on both sides.
					s.rig.growth = null
					var original := sample(t, rank, path)
					s.rig.growth = track
					matched = matched and edge.is_equal_approx(original[3])
	var label: String = B.NAMES[sid] + " " + str(chain)
	check(clear, label + " grounded tip and palm clearance")
	if B.two_handed(sid, chain): check(grip_aligned, label + " hands on same hilt")
	check(stable and p.position == root_pos and p.velocity == velocity, label + " finite in-place skeleton")
	check(matched, label + " legacy pose and measured strike geometry")
	for path in 3:
		var title: String = Growth.PATHS[B.IDS[sid]][path][0]
		var next := (path + 1) % 3
		check(different(poses[0], poses[path + 1]) and different(poses[path + 1], poses[path + 4]), title + " progression")
		check(different(poses[path + 1], poses[next + 1]) and different(poses[path + 4], poses[next + 4]), title + " distinct choreography")

func play():
	app.start(354)
	connect_app()
	await frames(6)
	bones = p.avatar.bones
	for name in LOCATORS: controls.append(bones.find_bone(name))
	for i in bones.get_bone_count(): bind_pose.append(bones.get_bone_pose(i))
	for sid in range(1,16):
		await reset([sid], false)
		check(s.request(sid), "start " + B.NAMES[sid])
		paths(sid, 1)
		if sid == 3:
			p.position.y = 2.0
			s.duration = 1.75
			var overhead := sample(1.61, 3, 2)
			var drop := sample(1.747, 3, 2)
			var tip := Vector3.UP * float(p.avatar.blade_reach)
			check((overhead[3] * tip).y - (drop[3] * tip).y > .65, "aerial cut descends through its hit frame")
			s.queue = 8
			check(different(drop, sample(1.747, 3, 2)), "queued gravity interrupts the airborne finisher")
			s.queue = 0
		if sid == 9:
			var draw := sample(.071, 3, 2)
			var finish := sample(.219, 3, 2)
			check(draw[3].origin.x - finish[3].origin.x > .6, "draw cut crosses the torso")
		if sid == 10:
			var early := sample(.075, 3, 2, .05)
			var late := sample(.075, 3, 2, .85)
			check(different(early, late), "held crescent draws while attack clock is parked")
			check(not different(late, sample(.075, 3, 2, .85)), "frozen charge does not drift")
		if sid == 15:
			paths(sid, 3)
			var third := sample(.33, 3, 0)
			s.chain = 5
			s.perfect = 4
			check(different(third, sample(.33, 3, 0)), "fifth sword has its own windup")
		s.clear()
		check(p.rig.transform.is_equal_approx(Transform3D.IDENTITY), "neutral rig after " + B.NAMES[sid])
	completed = true
