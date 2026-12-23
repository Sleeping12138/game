extends "res://tests/movement_test.gd"
## Run with --fixed-fps 60 and a writable capture folder as the first user arg.
## Main scene, animation, HUD, keyboard inputs and terrain use game code.
func test():
	var directory:=OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(directory)
	app=preload("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder="user://tests/flip_capture_"+str(Time.get_ticks_usec())
	root.add_child(app)
	await physics_frame
	app.start(354)
	await frames(162)
	for take in 2:
		if take==1:
			app.set_zoom(.55)
			await frames(36)
		var seen:=0
		for f in 100:
			if f==3: key(KEY_D,true)
			if f==11 or f==32: tap(KEY_K)
			if f==59: key(KEY_D,false)
			await RenderingServer.frame_post_draw
			var p=app.player
			if p.flip_age>=0.: seen+=1
			if f in [9,19,32,38,46,52,60,78,98]:
				print(take,"/",f," age=",p.flip_age," position=",p.position," jumps=",p.jumps," grounded=",p.is_on_floor())
			var picture:=root.get_texture().get_image()
			if picture.save_png(directory.path_join("%03d.png"%(take*100+f)))!=OK:
				quit(1)
				return
		check(seen in [42,43] and app.player.is_on_floor(),"full jump cycle "+str(take)+" frames="+str(seen))
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.35,true,false,true).timeout
	app.free()
	print("Gameplay checks=",checks," failures=",failures)
	quit(int(failures>0))
