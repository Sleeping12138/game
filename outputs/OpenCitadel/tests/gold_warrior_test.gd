extends SceneTree
## godot --headless --fixed-fps 60 -s tests/gold_warrior_test.gd
## Real gameplay inputs. Only the inventory contents and energy charge are fixtures.
const Main = preload("res://scripts/main.gd")
const Hit = preload("res://data/enemies.gd")
const Required = ["Root", "Hips", "Spine", "Chest", "Head", "Neck", "UpperArm.L", "UpperArm.R",
	"Forearm.L", "Forearm.R", "Hand.L", "Hand.R", "Weapon.L", "Weapon.R", "Clavicle.L",
	"Clavicle.R", "Thigh.L", "Thigh.R", "Shin.L", "Shin.R", "Foot.L", "Foot.R"]
var app
var bones: Skeleton3D
var checks := 0
var failures := 0
var peak_error := 0.0
var samples := 0
var checked_grip := false
var completed := false

func _initialize():
	test.call_deferred()

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func key(code: Key, down: bool):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = down
	root.push_input(event, true)

func tap(code: Key):
	key(code, true)
	key(code, false)

func frames(n: int):
	for i in n: await physics_frame

func bind_rig(context: String) -> bool:
	var list = app.player.body.find_children("*", "Skeleton3D", true, false)
	check(list.size() == 1, context + " one character skeleton")
	if list.size() != 1: return false
	bones = list[0]
	var names := {}
	for i in bones.get_bone_count(): names[bones.get_bone_name(i)] = true
	check(bones.get_bone_count() == 22 and names.size() == 22 and names.has_all(Required), context + " 22 unique bones")
	var skins := 0
	for mesh in app.player.body.find_children("*", "MeshInstance3D", true, false):
		if mesh.is_visible_in_tree() and mesh.skin and mesh.mesh and mesh.mesh.get_aabb().size.y > 1.4:
			skins += 1
			check(mesh.get_active_material(0) != null, context + " warrior material")
	check(skins == 1, context + " one visible full-size skinned body")
	return failures == 0

func grip():
	var attachment = app.player.body.find_children("SwordSocket", "Node3D", true, false)
	if attachment.size() != 1:
		if not checked_grip: check(false, "exactly one SwordSocket")
		checked_grip = true
		return
	var expected = bones.global_transform * bones.get_bone_global_pose(bones.find_bone("Weapon.R"))
	peak_error = maxf(peak_error, expected.origin.distance_to(attachment[0].global_position))
	samples += 1

func pose(bone: String) -> Quaternion:
	return bones.get_bone_pose_rotation(bones.find_bone(bone))

func snapshot() -> Array:
	var result := []
	for i in bones.get_bone_count(): result.append(bones.get_bone_pose(i))
	return result

func collision():
	var shapes = app.player.find_children("*", "CollisionShape3D", true, false)
	check(shapes.size() == 1 and shapes[0].shape is CapsuleShape3D
		and is_equal_approx(shapes[0].shape.radius, .32) and is_equal_approx(shapes[0].shape.height, 1.68)
		and shapes[0].global_basis.get_scale().is_equal_approx(Vector3.ONE), "one unscaled M3 capsule")

func swing(label: String):
	var initial := pose("UpperArm.R")
	var initial_hand := pose("Hand.R")
	var angle := 0.0
	var active := 0
	tap(KEY_J)
	for i in 72:
		await physics_frame
		grip()
		if app.combat.swing >= Hit.SWING_BEGIN and app.combat.swing <= Hit.SWING_END:
			active += 1
			angle = maxf(angle, maxf(initial.angle_to(pose("UpperArm.R")), initial_hand.angle_to(pose("Hand.R"))))
	check(active > 0 and angle > .20 and app.combat.swing < 0, label + " right arm moves during actual hit window")
	print(label, " hit frames=", active, " peak local arm/hand angle=", rad_to_deg(angle))

func play():
	await frames(6)
	if not bind_rig("title"): return
	var first := snapshot()
	await frames(20)
	check(snapshot() != first, "animated title")
	app.start(354)
	await frames(7)
	if not bind_rig("adventure"): return
	var p = app.player
	collision()
	check(app.run.d.gear.weapon.id == "rust" and is_equal_approx(app.run.stats().reach, 2.3), "initial iron sword")
	var resting := pose("Thigh.L")
	var point: Vector3 = p.position
	key(KEY_D, true)
	var stride := 0.0
	for i in 24:
		await physics_frame
		grip()
		stride = maxf(stride, resting.angle_to(pose("Thigh.L")))
	key(KEY_D, false)
	check(absf(p.position.distance_to(point) - 2.) < .15 and stride > .15, "D, 5 m/s with leg motion")
	check(bones.global_basis.z.normalized().dot(p.face) > .98, "mesh faces travel direction")
	await frames(20)
	var knee := pose("Shin.R")
	var thigh := pose("Thigh.L")
	tap(KEY_K)
	await frames(20)
	grip()
	check(p.position.y > 1.2 and not p.is_on_floor() and maxf(knee.angle_to(pose("Shin.R")), thigh.angle_to(pose("Thigh.L"))) > .1, "K, airborne and tucked legs")
	await frames(42)
	check(p.is_on_floor() and absf(p.position.y) < .02, "grounded after K")
	await swing("rust")
	var meshes := {}
	app.action("bag")
	for id in ["helm", "plate", "legs", "boots", "sword", "greatsword", "spear", "hammer", "royal", "axe"]:
		var item = app.run.make_gear(id, 0)
		app.run.d.bag.append(item)
		app.action("select/" + str(app.run.d.bag.size() - 1))
		app.action("equip")
		check(app.run.d.gear.get(item.slot, {}).get("id") == id, "equipped " + id)
		await frames(2)
		if item.slot == "weapon":
			var hand = p.weapon.get_node_or_null("Paint")
			check(hand is MeshInstance3D and hand.mesh != null and hand.is_visible_in_tree(), "visible " + id)
			if hand: meshes[id] = hand.mesh
			grip()
	app.back()
	await frames(4)
	check(p.feet.size() == 2 and meshes.has("axe") and meshes.has("sword") and meshes.axe != meshes.sword, "two feet and distinct sword/axe")
	check(is_equal_approx(app.run.stats().reach, 2.25), "axe reach unchanged")
	await swing("axe")
	app.run.d.energy = 100
	tap(KEY_SPACE)
	await frames(9)
	check(app.run.d.ult > 4.9 and app.combat.arts.id==16 and app.run.d.energy == 0 and p.body.scale.is_equal_approx(Vector3.ONE), "Space, storm keeps original hero scale")
	collision()
	grip()
	tap(KEY_ESCAPE)
	await frames(2)
	var frozen := snapshot()
	var state = app.run.d.duplicate(true)
	await frames(25)
	check(app.page() == "pause" and frozen == snapshot() and state == app.run.d, "pause freezes rig and game")
	app.action("home")
	await frames(4)
	check(app.resumable and not app.live, "save and return to title")
	app.action("continue")
	await frames(3)
	if not bind_rig("restored"): return
	grip()
	check(app.page() == "pause" and app.run.d.run_id == state.run_id and app.run.d.gear == state.gear
		and app.run.d.pos == state.pos and app.run.d.ult == state.ult, "restored player, gear, position and timer")
	check(app.player.body.scale.is_equal_approx(Vector3.ONE) and app.player.weapon.get_node("Paint").mesh == meshes.get("axe"), "restored visual and axe")
	app.back()
	await frames(620)
	check(app.run.d.ult == 0 and app.player.body.scale.is_equal_approx(Vector3.ONE), "normal size after ultimate ends")
	collision()
	grip()
	check(samples >= 170 and peak_error < .002, "Weapon.R origin follows hand within 2 mm")
	print("Grip samples=", samples, " maximum error (mm)=", peak_error * 1000.)
	completed = true

func test():
	app = Main.new()
	app.test_mode = true
	app.save_folder = "user://gold_test_" + str(Time.get_ticks_usec())
	root.add_child(app)
	await play()
	check(completed, "test reached end of run")
	app.set_physics_process(false)
	app.sound.stop_all()
	if DisplayServer.get_name() != "headless":
		var until_ms := Time.get_ticks_msec() + 350
		while Time.get_ticks_msec() < until_ms: await process_frame
	app.free()
	print("Gold Warrior checks=", checks, " failures=", failures)
	quit(int(failures > 0))
