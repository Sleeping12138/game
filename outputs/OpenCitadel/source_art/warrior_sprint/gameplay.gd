extends "res://tests/movement_test.gd"
## Godot --fixed-fps 60 --resolution 1280x720 -s source_art/warrior_sprint/gameplay.gd -- /tmp/sprint-frames
## Uses the full game, normal controls and an isolated new save. Add --headless
## before -s for the same physics, input and pose checks without PNG output.

func _process(dt:float)->bool:
	if DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func joint(label:String)->Transform3D:
	var bones:Skeleton3D=app.player.avatar.bones
	return bones.global_transform*bones.get_bone_global_pose(bones.find_bone(label))

func test():
	var headless:=DisplayServer.get_name()=="headless"
	var args:=OS.get_cmdline_user_args()
	var directory:="" if args.is_empty() else args[0]
	if not headless and (directory.is_empty() or DirAccess.make_dir_recursive_absolute(directory)!=OK):
		printerr("Supply a writable output directory after --")
		quit(1)
		return
	app=preload("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder="user://tests/sprint_capture_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(app)
	await physics_frame
	app.start(354)
	await frames(162)
	app.set_zoom(.55)
	app.orbit_camera(Vector2(540.,34.))
	# Walk into the bridge lane, then face right before the take.
	key(KEY_W,true)
	await frames(18)
	key(KEY_W,false)
	key(KEY_D,true)
	await frames(3)
	key(KEY_D,false)
	await frames(24)
	var p=app.player
	var start:Vector3=p.position
	var seen:=0
	var grounded:=0
	var steady:=0
	var bend:=0.
	var arm_back:=1.
	var blade_back:=1.
	for f in 160:
		if f in [12,21]: key(KEY_D,true)
		if f in [16,129]: key(KEY_D,false)
		if headless: await physics_frame
		else: await RenderingServer.frame_post_draw
		if p.sprinting: seen+=1
		if not p.in_water() and p.is_on_floor(): grounded+=1
		if p.sprinting and p.avatar.sprint>=.999 and p.avatar.gait>=.999:
			steady+=1
			var shoulder:=joint("UpperArm.R").origin
			var elbow:=joint("Forearm.R").origin
			var hand:=joint("Hand.R").origin
			var blade:=joint("Weapon.R").basis.y.normalized()
			bend=maxf(bend,rad_to_deg((elbow-shoulder).angle_to(hand-elbow)))
			arm_back=minf(arm_back,(hand-shoulder).normalized().dot(-p.face))
			blade_back=minf(blade_back,blade.dot(-p.face))
		if f%10==0:
			print(f," pos=",p.position," run=",p.sprinting," sprint_weight=",p.avatar.sprint," phase=",p.avatar.stride/TAU)
		if not headless:
			var picture:=root.get_texture().get_image()
			if picture.save_png(directory.path_join("%03d.png"%f))!=OK:
				quit(1)
				return
	check(seen==108,"double tap D and hold for "+str(seen)+" sprint frames")
	check(grounded==160,"dry and grounded for "+str(grounded)+" frames")
	check(start.distance_to(p.position)>14.,"unobstructed distance "+str(start.distance_to(p.position)))
	check(steady>=100,"fully blended sprint frames "+str(steady))
	check(bend<12. and arm_back>.9,"extended rear arm, max bend %.2f degrees, min rear projection %.3f"%[bend,arm_back])
	check(blade_back>.65,"sword trails behind, min rear projection %.3f"%blade_back)
	check(not p.sprinting and p.avatar.sprint==0. and p.avatar.gait==0.,"release D returns to idle")
	app.set_physics_process(false)
	app.sound.stop_all()
	# Audio playback retires on a real-time thread, independently of --fixed-fps.
	if not headless:
		var until:=Time.get_ticks_msec()+450
		while Time.get_ticks_msec()<until: await process_frame
	app.free()
	print("Gameplay checks=",checks," failures=",failures)
	quit(int(failures>0))
