extends "res://tests/movement_test.gd"
## Godot --headless --fixed-fps 60 -s tests/sprint_pose_test.gd
## Inherit the real input path and unique temporary save from the movement suite.
const Hit = preload("res://data/enemies.gd")
const STICK = Vector2(124, 522)
var angle := 0.
var blade: MeshInstance3D
var tip: Vector3

func bone(label: String) -> Transform3D:
	var avatar = app.player.avatar
	return avatar.bones.global_transform * avatar.bones.get_bone_global_pose(avatar.index[label])

func trailing() -> bool:
	var arm := (bone("Hand.R").origin - bone("UpperArm.R").origin).normalized()
	var sword := bone("Weapon.R").basis.y.normalized()
	var rear: Vector3 = -app.player.face
	return arm.dot(rear) > .88 and absf(arm.y) < .18 and sword.dot(rear) > .77 and sword.y < -.16 and sword.y > -.63

# Circle close to spawn to sample changing headings without hitting nearby terrain.
func circle(count: int):
	for i in count:
		angle += TAU / 24.
		drag(1, STICK + Vector2.UP.rotated(angle) * 80.)
		await physics_frame

# The flat spawn pad is at y=0. Use the visible rust sword's actual tip.
func check_clearance(label: String, count: int, turning := false):
	var low := INF
	for frame in count:
		if turning: await circle(1)
		else: await physics_frame
		low = minf(low, blade.to_global(tip).y)
	check(low >= 0., "%s tip clearance %.3f m" % [label, low])

func check_stride():
	var p = app.player
	var last: float = p.avatar.stride
	var swept := 0.
	var aligned := true
	var mounted := true
	var bend := 0.
	var min_pitch := INF
	var max_pitch := -INF
	var spread := 0.
	var low := INF
	var high := -INF
	for frame in 24:
		await circle(1)
		swept += fposmod(p.avatar.stride - last, TAU)
		last = p.avatar.stride
		var grip := bone("Weapon.R")
		var pitch := rad_to_deg(asin(grip.basis.y.normalized().y))
		min_pitch = minf(min_pitch, pitch)
		max_pitch = maxf(max_pitch, pitch)
		mounted = mounted and grip.origin.distance_to(blade.global_position) < .001 \
			and grip.basis.y.normalized().dot(-blade.global_basis.z.normalized()) > .999
		var elbow := bone("Forearm.R").origin
		bend = maxf(bend, rad_to_deg((elbow - bone("UpperArm.R").origin).angle_to(bone("Hand.R").origin - elbow)))
		aligned = trailing() and p.sprinting and aligned
		var hand := (bone("Hand.L").origin - bone("UpperArm.L").origin).dot(p.face)
		low = minf(low, hand)
		high = maxf(high, hand)
		spread = maxf(spread, absf((bone("Foot.L").origin - bone("Foot.R").origin).dot(p.face)))
	print("stride=%.2f rad, elbow bend <= %.2f°, blade pitch %.2f° to %.2f°" % [swept, bend, min_pitch, max_pitch])
	check(mounted, "visible blade stays on Weapon.R throughout the stride")
	check(swept >= TAU and aligned and bend < 2., "straight trailing sword arm throughout a full turning stride")
	check(high-low > .16 and spread > .3, "free hand and legs continue running")

func check_attack():
	tap(KEY_J)
	var samples := 0
	var expected := 0
	var low := INF
	var raised:=Vector3.ZERO
	var lowered:=Vector3.ZERO
	var heading:=Vector3.ZERO
	var stable:=true
	for frame in 70:
		await circle(1)
		var state=app.run.d.combat.v3
		low = minf(low, blade.to_global(tip).y)
		if state.action!=1:continue
		var active:Vector2=app.combat.warrior.spec.active
		if state.phase<active.x or state.phase>active.y:continue
		var local: Vector3 = app.player.avatar.bones.to_local(blade.to_global(tip))
		if samples==0:
			# Count every physics sample in the inclusive active window.
			var ticks:float=app.run.d.combat.period*Engine.physics_ticks_per_second
			expected=floori(active.y*ticks)-ceili(active.x*ticks)+1
			raised=local
			heading=app.player.face
		stable=stable and heading.dot(app.player.face)>.999
		lowered=local
		samples+=1
	check(samples==expected and samples>0, "all active blade frames %d/%d"%[samples,expected])
	check(stable and raised.x<-.5 and raised.y>1.5 and lowered.x>.7 and lowered.y<.48, "sprint to locked V3 upper left cut %s -> %s"%[raised,lowered])
	check(low >= 0., "swing through recovery tip clearance %.3f m" % low)
	check(app.combat.swing < 0. and trailing(), "blade returns behind after swing")

func play():
	app.start(354)
	await frames(10)
	var p = app.player
	blade = p.weapon.get_node("Paint")
	tip = Vector3(0, 0, blade.mesh.get_aabb().position.z)
	tap(KEY_D)
	await frames(4)
	key(KEY_D, true)
	await check_clearance("start", 10)
	check(p.sprinting and trailing(), "keyboard double tap trails sword")
	key(KEY_W, true)
	await frames(2)
	check(p.face.dot((app.pad.view_axes.x - app.pad.view_axes.z).normalized()) > .99 and trailing(), "turn with the runner")
	key(KEY_D, false)
	await check_clearance("run to walk", 10)
	check(not p.sprinting and p.avatar.gait == 1. and not trailing(), "walk releases arm")
	key(KEY_W, false)
	await center()
	await frames(5)
	check(p.avatar.gait == 0. and not trailing(), "idle releases arm")

	app.pad.mobile = true
	app.ui.queue_redraw()
	await frames(4)
	finger(1, STICK, true)
	drag(1, STICK + Vector2.UP * 80.)
	drag(1, STICK)
	await frames(4)
	drag(1, STICK + Vector2.UP * 80.)
	await check_clearance("stick start", 10, true)
	check(p.sprinting and trailing(), "stick double push trails sword")
	await check_stride()
	await check_attack()
	tap(KEY_K)
	await circle(11)
	check(p.jumps == 1 and p.avatar.lift == 1. and not trailing(), "jump overrides sprint")
	tap(KEY_K)
	await circle(15)
	check(p.jumps == 2 and bone("Head").origin.y < bone("Hips").origin.y, "second jump flips")
	await check_clearance("flip landing", 56, true)
	check(p.is_on_floor() and p.flip_age < 0. and trailing(), "landing resumes sprint")
	tap(KEY_L)
	await frames(12)
	check(p.rig.basis.y.y < -.3 and not trailing(), "roll overrides sprint")
	await circle(36)
	check(p.rig.basis.y.y > .99 and p.sprinting and trailing(), "roll recovers into sprint")
	finger(1, STICK, false)
	await frames(10)
	check(not p.sprinting and not trailing(), "releasing stick restores idle")
	await center()
	tap(KEY_A)
	await frames(4)
	key(KEY_A, true)
	await frames(11)
	key(KEY_A, false)
	await check_clearance("stop", 10)
	completed = true
