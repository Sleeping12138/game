extends SceneTree
## Real input across the eastern ford and back over the deck.
## Optional SWIM_SHOTS and SWIM_FRAMES directories, or -- --close for a detail pass.
const Game = preload("res://scripts/main.gd")
const Motion = preload("res://scripts/swim_motion.gd")
var app
var failures := 0
var checked := 0
var deck := 0
var strokes := 0
var shallow_strokes := 0
var transitions := 0
var previous := false
var held_sword := 0
var emerged := false
var frames := 0
var record := false
var close := "--close" in OS.get_cmdline_user_args()
var shots := OS.get_environment("SWIM_SHOTS")
var movie := OS.get_environment("SWIM_FRAMES")
var shot := ""
var strength := .63
var seen_front := false

func _initialize(): run_test.call_deferred()

func _process(dt: float) -> bool:
	if DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checked += 1
	if not ok:
		if failures < 10: printerr("FAIL ",label," at ",app.player.position)
		failures += 1

func capture():
	if not record: return
	if not shots.is_empty() and not shot.is_empty():
		var file := shots.path_join(("close-" if close else "")+shot+".png")
		check(root.get_texture().get_image().save_png(file)==OK,"capture")
		shot = ""
	if not movie.is_empty() and Engine.get_physics_frames()%2==0:
		check(root.get_texture().get_image().save_png(movie.path_join("%04d.png"%frames))==OK,"frame")
		frames += 1

func observe():
	var p: Vector3 = app.player.position
	var s: Motion = app.player.swim
	if s.in_water != previous:
		transitions += 1
		print("Water change at ",p," in_water=",s.in_water)
		previous = s.in_water
	var depth: float = s.water.level_at(p)-p.y
	check(s.in_water == (depth > 0.),"feet in water trigger swimming")
	if s.in_water and s.afloat >= .99 and s.travel >= .99:
		strokes += 1
		check(not app.player.weapon.visible,"empty swimming hand")
		var skel: Skeleton3D = app.player.avatar.bones
		var hip := skel.get_bone_global_pose(skel.find_bone("Hips")).origin
		var head := skel.get_bone_global_pose(skel.find_bone("Head")).origin
		check(head.z-hip.z > .36,"prone")
		var submersion := maxf(p.y,s.water.calc_water_height(p))-hip.y-p.y
		check(submersion > .020 and submersion < .084,"hips just below actual surface")
		if p.x > 7.94 and app.player.face.x > .96 and not seen_front:
			seen_front = true
			shot="front"
		if strokes==14: shot="swimming"
		if strokes==32: shot="stroke-recovery"
		if depth < .10:
			shallow_strokes += 1
			if shallow_strokes==4: shot="shallow"
	if not emerged and s.exit_time > .10 and s.exit_time < .16:
		emerged = true
		shot="leaving"
	if p.x>.25 and p.x<2.75 and p.z>5. and p.z<13.:
		deck += 1
		check(s.water.level_at(p)<p.y and not s.in_water and s.afloat==0. and app.player.weapon.visible,"deck")
		if deck==50: shot="deck"

func walk(target: Vector2):
	for i in 380:
		var p: Vector3 = app.player.position
		var dir := Vector3(target.x-p.x,0,target.y-p.z)
		if dir.length()<.08: return
		dir=dir.normalized()
		app.pad.drag(0,app.pad.view_xy(dir)*strength*70.)
		await physics_frame
		observe()
	check(false,"unreachable "+str(target))

func check_clips():
	for clip_name in [&"Wade",&"Swim",&"Tread",&"Emerge"]:
		var a: Animation = Motion.CLIPS.get_animation(clip_name)
		check(a.get_track_count()==20 and a.track_get_path(0).get_subname(0)==&"Hips","hips + 19 joints")
		if clip_name==&"Emerge":
			check(a.loop_mode==Animation.LOOP_NONE,"single exit")
			continue
		check(a.loop_mode==Animation.LOOP_LINEAR,"looping")
		for i in a.get_track_count():
			var start = a.track_get_key_value(i,0)
			var end = a.track_get_key_value(i,a.track_get_key_count(i)-1)
			if i==0: check(start.distance_to(end)<.001,"seamless position")
			else: check(absf(start.dot(end))>.9999,"seamless rotation")

func run_test():
	app = Game.new()
	app.save_folder = "user://swim_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	app.test_mode = true
	root.add_child(app)
	await physics_frame
	app.start(354)
	check_clips()
	if close:
		app.terrain_zoom=false
		app.camera.size=4.8
		app.ui.visible=false
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_post_draw.connect(capture)
	for i in 22: await physics_frame
	check(app.player.swim!=null and not app.player.swim.in_water,"dry start")
	var original: Node3D = app.player.weapon
	var collider = app.player.find_children("*","CollisionShape3D",true,false)[0]
	record=true
	app.pad.touch(0,"move",Vector2.ZERO)
	for target in [Vector2(4.5,1.5),Vector2(4.5,5.5),Vector2(6.5,5.5),Vector2(6.5,8.5)]:
		await walk(target)
	app.pad.drag(0,Vector2.ZERO)
	var s: Motion = app.player.swim
	check(s.in_water and s.wake.visible,"active stroke and wake")
	for i in 70:
		await physics_frame
		if i==34: shot="tread"
	check(s.afloat==1. and s.travel==0. and not s.wake.visible,"treading with dissipated wake")
	check(app.player.weapon==original and not original.visible,"socket retained")
	app.pad.touch(1,"attack",Vector2.ZERO)
	for i in 70:
		if i==3: app.pad.release(1)
		await physics_frame
		if app.combat.swing>=.12 and app.combat.swing<=.34:
			check(original.visible and s.afloat==0.,"combat owns the swing")
			held_sword += 1
			if held_sword==3: shot="water-attack"
	check(held_sword>0 and not original.visible,"recover tread after attack")
	for target in [Vector2(9.5,8.5),Vector2(6.5,8.5),Vector2(6.5,12.5),Vector2(4.5,12.5),Vector2(3.5,12.5),Vector2(3.5,14.5),
			Vector2(2.5,14.5),Vector2(1.5,13.5),Vector2(1.5,8.5),Vector2(1.5,3.5),Vector2.ZERO]:
		await walk(target)
	app.pad.release(0)
	for i in 24: await physics_frame
	record=false
	if RenderingServer.frame_post_draw.is_connected(capture): RenderingServer.frame_post_draw.disconnect(capture)
	check(original==app.player.weapon and original.visible and not s.wake.visible,"re-equipped on dry land")
	check(collider==app.player.find_children("*","CollisionShape3D",true,false)[0],"original collision")
	check(shallow_strokes>=4 and strokes>32 and deck>75 and transitions==2 and emerged and seen_front,"full return route")
	print("Shallow strokes (<10 cm)=",shallow_strokes," swim frames=",strokes," swing hit frames=",held_sword," deck frames=",deck," water transitions=",transitions," video frames=",frames)
	await resume_and_block_jump()
	await lake_attack()
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.48,true,false,true).timeout
	# Audio playback drains in wall time even with fixed simulation ticks.
	if DisplayServer.get_name()!="headless":
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until: await process_frame
	app.free()
	print("Swim checks=",checked," failures=",failures)
	quit(int(failures>0))

func resume_and_block_jump():
	var target:=Vector3(6.5,0.,8.5)
	target.y = app.world.ground(target)
	app.player.position=target
	app.player.velocity=Vector3.ZERO
	for i in 35: await physics_frame
	var s: Motion=app.player.swim
	check(s.in_water and s.afloat==1.,"in water")
	app.action("pause")
	var time := s.breathing
	for i in 15: await physics_frame
	check(s.breathing==time,"pause")
	app.start(0,true)
	s=app.player.swim
	check(s.in_water and s.afloat==1. and not app.player.weapon.visible and app.page()=="pause","resume in water without a land pose")
	app.back()
	for i in 8: await physics_frame
	var at:Vector3=app.player.position
	for attempt in 2:
		app.pad.presses.jump=true
		for i in 5: await physics_frame
		check(app.player.is_on_floor() and app.player.position.distance_to(at)<.02 and app.player.jumps==0,"jump blocked after resume")
		check(s.in_water and s.afloat==1. and not app.player.weapon.visible,"jump preserves swimming pose")
	# Enter an 8 cm shoal from dry ground and reload a pre-change save.
	app.player.position = Vector3.ZERO
	app.player.velocity = Vector3.ZERO
	for i in 24: await physics_frame
	check(not s.in_water and app.player.weapon.visible,"dry before shoal")
	app.player.position = Vector3(4.5,-.60,7.5)
	app.player.velocity = Vector3.ZERO
	for i in 18: await physics_frame
	var depth: float = s.water.level_at(app.player.position)-app.player.position.y
	check(depth > 0. and depth < .10 and s.in_water and s.afloat==1. and s.travel==0.,"tread on 8 cm shoal")
	app.run.d.swim_deep=false
	app.action("pause")
	app.start(0,true)
	s=app.player.swim
	check(s.in_water and s.afloat==1. and not app.player.weapon.visible,"old save on shallow water")
	app.back()
	# At this shoal the moving surface can briefly dip below the riverbed.
	var shoal := Vector3(20.5,-.60,5.5)
	app.world._refresh(shoal)
	app.world._animate(shoal)
	app.player.position=shoal
	app.player.velocity=Vector3.ZERO
	for i in 120:
		if i in [10,15,65,70]: app.pad.presses.jump=true
		await physics_frame
		var immersion: float = s.water.level_at(app.player.position)-app.player.position.y
		check(immersion>0. and immersion<.03 and s.in_water and s.afloat==1. and not app.player.weapon.visible,"2 cm shoal through waves")
	print("2 cm shoal verified for 120 physics frames")
	app.player.position = app.run.d.layout.basin
	app.player.velocity = Vector3.ZERO
	for i in 35: await physics_frame
	check(s.water.level_at(app.player.position)>0. and s.in_water and s.afloat==1.,"mountain lake")
	app.player.outfit({"weapon":{"id":"axe"}})
	check(app.player.weapon==app.player.avatar.socket and not app.player.weapon.visible,"swap gear under water")
	app.pad.presses.roll=true
	await physics_frame
	await physics_frame
	check(app.player.roll_cooldown==0. and s.afloat==1. and not app.player.weapon.visible,"roll blocked while swimming")

func lake_attack():
	# Preset 1 has a 1.1 m pool. Keep the head up without moving the capsule.
	ProjectSettings.set_setting("terrain/preset",1)
	app.start(35)
	var p := Vector3(-27.5,.30,-23.5)
	app.world._refresh(p)
	app.world._animate(p)
	app.player.position=p
	app.player.velocity=Vector3.ZERO
	for i in 30: await physics_frame
	var s: Motion = app.player.swim
	check(s.water.level_at(p)-p.y>1. and s.in_water,"deep lake")
	app.pad.touch(1,"attack",Vector2.ZERO)
	var hit_frames:=0
	for i in 66:
		if i==3: app.pad.release(1)
		await physics_frame
		if app.combat.swing>=.12 and app.combat.swing<=.34:
			var bones: Skeleton3D = app.player.avatar.bones
			var head := bones.to_global(bones.get_bone_global_pose(bones.find_bone("Head")).origin)
			check(head.y>s.water.calc_water_height(p) and absf(app.player.position.y-p.y)<.02,"lake strike")
			hit_frames+=1
	check(hit_frames>0 and s.afloat==1.,"swimming again after lake strike")
	app.run.d.gold=100
	check(app.run.study("arc"),"learn water test skill")
	app.pad.touch(3,"s1",Vector2.ZERO)
	app.pad.release(3)
	for i in 11: await physics_frame
	check(app.combat.arts.id==10 and app.player.weapon.visible and app.player.in_water(),"skill keeps the sword visible in lake")
	var rig:Skeleton3D=app.player.avatar.bones
	check(rig.to_global(rig.get_bone_global_pose(rig.find_bone("Head")).origin).y>s.water.calc_water_height(p),"skill keeps head above water")
	for i in 44: await physics_frame
	check(not app.player.weapon.visible and s.afloat==1.,"return to treading water")
