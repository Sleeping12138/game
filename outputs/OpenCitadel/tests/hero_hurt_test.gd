extends SceneTree
## Godot --fixed-fps 60 -s tests/hero_hurt_test.gd [-- --close]
## Optional HURT_SHOTS and HURT_FRAMES point to existing directories.
## Inject real combat hits at known positions, never pose the skeleton by hand.
const Game = preload("res://scripts/main.gd")
const Hit = preload("res://data/hit_reaction.gd")
var app
var checks := 0
var failures := 0
var shots := OS.get_environment("HURT_SHOTS")
var movie := OS.get_environment("HURT_FRAMES")
var close := "--close" in OS.get_cmdline_user_args()
var recording := false
var shot := ""
var frames := 0

func _initialize(): test.call_deferred()

func _process(dt: float) -> bool:
	if DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		if failures<=10: printerr("FAIL ", label, " pos=",app.player.position," age=",Hit.age(app.combat.state))

func capture():
	if not recording: return
	if not shots.is_empty() and not shot.is_empty():
		var file := shots.path_join(("close-" if close else "")+shot+".png")
		check(root.get_texture().get_image().save_png(file)==OK,"save "+shot)
		shot=""
	if not movie.is_empty() and Engine.get_physics_frames()%2==0:
		var file := movie.path_join("%04d.png"%frames)
		check(root.get_texture().get_image().save_png(file)==OK,"save frame")
		frames+=1

func tick(n: int):
	for i in n: await physics_frame

func joint(label: String) -> Vector3:
	var bones: Skeleton3D = app.player.avatar.bones
	return bones.to_global(bones.get_bone_global_pose(bones.find_bone(label)).origin)

# Measure recoil separately from the controller's knockback.
func head_offset() -> Vector3:
	return joint("Head")-app.player.position

func place(at: Vector3, facing: Vector3):
	recording=false
	app.pad.clear()
	at.y=app.world.ground(at)+.002
	app.player.position=at
	app.player.velocity=Vector3.ZERO
	app.player.face=facing.normalized()
	app.world._refresh(at)
	app.world._animate(at)
	app.follow(0.,true)
	await tick(28)
	check(not app.world.is_safe(at) and app.combat.aggro_count==0,"isolated combat site")
	recording=true

func strike(kind: String):
	# Keep the weapon for the counterattack pose. weapon_drop_test covers disarming.
	if kind=="down": app.run._combat.seed=4
	var hp: float=app.run.d.hp
	app.combat.hurt(6.,-app.player.face,"contact")
	check(app.run.d.hp<hp and Hit.kind(app.combat.state)==kind,"damaging "+kind)

# Use the combat clock, which pauses during hit stop and when a menu is open.
func at_age(t: float, label: String):
	for i in 150:
		if Hit.age(app.combat.state)>=t:
			shot=label
			return
		await physics_frame
	check(false,"unreached "+label)

func resume_test():
	for kind in ["light","heavy","down"]:
		strike(kind)
		await tick(12)
	await at_age(.65,"")
	var age := Hit.age(app.combat.state)
	var head := joint("Head")
	app.action("pause")
	await tick(10)
	check(Hit.age(app.combat.state)==age and head.is_equal_approx(joint("Head")),"pause freezes pose")
	app.start(0,true)
	check(app.page()=="pause" and is_equal_approx(Hit.age(app.combat.state),age),"restore knockdown timer")
	check(head.distance_to(joint("Head"))<.04,"restore pose before first frame")
	app.back()
	await tick(73)
	check(not Hit.locked(app.combat.state) and Hit.protected_time(app.combat.state)>.8,"resume into protection")
	await tick(65)
	check(Hit.protected_time(app.combat.state)==0.,"protection expires")

func sequence(water: bool):
	var prefix := "water-" if water else "land-"
	var state: Dictionary = app.combat.state
	var capsule: CollisionShape3D = app.player.find_children("*","CollisionShape3D",true,false)[0]
	var weapon: Node3D = app.player.weapon
	var rest := head_offset()
	check(app.player.swim.in_water==water,"starting surface")
	shot=prefix+"ready"
	await tick(25)
	strike("light")
	await at_age(.11,prefix+"light")
	check(head_offset().distance_to(rest)>.025,"light response")
	await tick(33)
	strike("heavy")
	await at_age(.14,prefix+"heavy")
	check(head_offset().distance_to(rest)>.05,"heavy response")
	check(app.player.reaction.lids.visible,"flinch")
	await tick(35)
	strike("down")
	await at_age(.13,prefix+"stumble")
	await at_age(.32,prefix+"fall")
	await at_age(.62,prefix+"down")
	var head := joint("Head")
	var hips := joint("Hips")
	var position: Vector3=app.player.position
	var height: float=head.y-(app.player.swim.water.calc_water_height(position) if water else position.y)
	print(prefix,"down head height=",height," hip distance=",head.distance_to(hips))
	check(app.player.reaction.lids.visible,"eyes closed")
	if water:
		check(app.player.reaction.splash.visible,"surface displaced")
		check(height<-.20 and not weapon.visible,"under water")
	else:
		check(height>0. and height<.60 and Vector2(head.x-hips.x,head.z-hips.z).length()>.25,"lying on ground")
	var hp: float=app.run.d.hp
	app.combat.hurt(5.,Vector3.RIGHT,"contact")
	app.pad.touch(0,"move",Vector2.ZERO)
	app.pad.drag(0,Vector2(-60,0))
	app.pad.touch(1,"attack",Vector2.ZERO)
	app.pad.presses.jump=true
	app.pad.presses.roll=true
	await tick(20)
	check(app.run.d.hp==hp and Hit.locked(state),"damage ignored during knockdown")
	check(app.player.position.distance_to(position)<.012,"movement locked")
	check(app.combat.swing<0. and app.player.roll_cooldown==0.,"no swing or roll")
	app.pad.clear()
	await at_age(1.46,prefix+"rise")
	await at_age(Hit.DOWN,prefix+"recovered")
	check(not app.player.reaction.lids.visible,"eyes reopened")
	check(not Hit.locked(state) and Hit.protected_time(state)>.96,"recovery protection")
	check(head_offset().distance_to(rest)<.16 and weapon.visible!=water,"pose and equipment restored")
	check(capsule==app.player.find_children("*","CollisionShape3D",true,false)[0] and weapon==app.player.weapon,"original collider and socket")
	app.combat.hurt(6.,Vector3.RIGHT,"contact")
	check(app.run.d.hp==hp and Hit.kind(state)=="","no damage just after recovery")
	await tick(10)
	app.pad.touch(0,"move",Vector2.ZERO)
	app.pad.drag(0,Vector2(-35,26))
	await tick(16)
	check(app.player.position.distance_to(position)>.35,"control restored")
	app.pad.clear()
	if not water:
		app.pad.presses.attack=true
		await tick(12)
		check(app.combat.swing>0. and app.player.weapon.visible,"counterattack")
		shot="land-counter"
	else:
		check(app.player.swim.travel>.95 and not weapon.visible,"resume swimming")
		shot="water-swim"
	await tick(40)
	check(Hit.protected_time(state)==0.,"damage enabled again")
	recording=false

func fatal():
	await tick(22)
	app.combat.hurt(200.,-app.player.face,"contact")
	await tick(24)
	shot="defeat-fall"
	check(not app.live and app.page()=="result" and app.outcome=="death","death settled")
	await tick(36)
	shot="defeat"
	var head:=joint("Head")
	check(head.y-app.player.position.y<.65,"death on ground")
	await tick(40)
	check(head.distance_to(joint("Head"))<.02 and not app.run.can_continue(),"no resurrection")
	recording=false

func fatal_edges():
	app.start(354)
	await place(Vector3.ZERO,Vector3.RIGHT)
	recording=false
	app.pad.presses.jump=true
	await tick(15)
	check(not app.player.is_on_floor() and app.player.velocity.y>0.,"jump before fatal hit")
	app.combat.hurt(200.,Vector3.LEFT,"contact")
	await tick(60)
	check(app.showing_defeat() and app.player.is_on_floor(),"fatal fall reaches floor")
	await tick(12)
	check(not app.showing_defeat() and not app.run.can_continue(),"no recovery after fatal fall")
	app.start(354)
	await place(Vector3(8.65,0,8.5),Vector3.RIGHT)
	recording=false
	strike("light")
	await tick(22)
	app.combat.hurt(200.,Vector3.LEFT,"contact")
	await tick(6)
	check(app.showing_defeat() and app.player.reaction.splash.visible,"second hit starts fatal splash")
	await tick(70)
	var top:float=app.player.swim.water.calc_water_height(app.player.position)
	check(not app.live and joint("Head").y<top-.2 and not app.player.weapon.visible,"water defeat stays submerged")

func test():
	app=Game.new()
	app.save_folder="user://hurt_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	app.test_mode=true
	root.add_child(app)
	await physics_frame
	app.start(354)
	await tick(20)
	await resume_test()
	if close:
		app.terrain_zoom=false
		app.camera.size=4.8
		app.ui.visible=false
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(capture)
	await place(Vector3.ZERO,Vector3(1,0,.16))
	await sequence(false)
	await place(Vector3(8.65,0,8.5),Vector3(1,0,-.14))
	await sequence(true)
	await place(Vector3(1.5,0,8.5),Vector3(-.12,0,-1))
	await fatal()
	if RenderingServer.frame_post_draw.is_connected(capture): RenderingServer.frame_post_draw.disconnect(capture)
	await fatal_edges()
	app.set_physics_process(false)
	app.sound.stop_all()
	if DisplayServer.get_name()!="headless":
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until: await process_frame
	app.free()
	print("Hero hurt checks=",checks," failures=",failures," movie frames=",frames)
	quit(int(failures>0))
