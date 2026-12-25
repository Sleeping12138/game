extends "res://tests/ember_fight_view.gd"
## Engine footage, temporary seed, staged positions and phase changes.
## Record to an empty EMBER_REEL folder at 60 physics steps / 30 images per second.
var out:=OS.get_environment("EMBER_REEL")
var recorded:=0
var pad

func scene(e:Dictionary,offset:Vector3,zoom:float):
	pad.clear()
	app.set_zoom(zoom)
	approach(e,offset)
	app.follow(0.,true)
	app.lasting=0.
	app.ui.refresh_play()
	app.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await frames(5)

func play_for(steps:int):
	for j in steps:
		app._physics_process(1./60.)
		if j%2:continue
		app.ui.refresh_play()
		await RenderingServer.frame_post_draw
		var path:=out.path_join("%05d.jpg"%recorded)
		if root.get_texture().get_image().save_jpg(path,.968)!=OK:
			quit(1)
			return
		recorded+=1

func steer(axis:Vector3):
	if pad.active("move"):pad.release(0)
	if axis==Vector3.ZERO:return
	pad.touch(0,"move",Vector2.ZERO)
	pad.drag(0,pad.view_xy(axis.normalized())*76.)

func verify():
	if not graphics or out.is_empty() or not DirAccess.dir_exists_absolute(out) or not DirAccess.get_files_at(out).is_empty():
		printerr("Set EMBER_REEL to an empty directory and run with display enabled.")
		quit(1)
		return
	DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	pad=app.pad
	var dog=d.enemies.kiln_04
	await scene(dog,Vector3(2.94,0,.2),.55)
	await play_for(78)
	steer(Vector3.FORWARD)
	await play_for(17)
	steer(Vector3.ZERO)
	await play_for(42)
	steer(c.flat(dog.pos-app.player.position))
	await play_for(20)
	steer(Vector3.ZERO)
	pad.touch(1,"attack",Vector2.ZERO)
	pad.release(1)
	await play_for(33)
	var horse=d.enemies.kiln_05
	await scene(horse,Vector3(-3.8,0,-1.1),.60)
	await play_for(50)
	steer(Vector3.FORWARD)
	await play_for(25)
	steer(Vector3.ZERO)
	await play_for(88)
	var twin=d.enemies.kiln_23
	await scene(twin,Vector3(2.2,0,-2.35),.58)
	await play_for(50)
	c._damage_enemy(d.enemies.kiln_25,9999.)
	await play_for(101)
	var boss=d.enemies.ember_boss
	await scene(boss,Vector3(.14,0,-3.56),.70)
	await play_for(159)
	c._damage_enemy(boss,boss.max_hp*.37)
	await play_for(107)
	c._damage_enemy(boss,boss.max_hp*.38)
	await play_for(174)
	c._damage_enemy(boss,9999.)
	await play_for(169)
	print("Ember reel frames=",recorded," egg=",boss.get("egg",false)," remaining=",boss.get("remaining",0)," player=",d.hp)
	app.sound.stop_all()
	pad.clear()
	pad=null
	var until:=Time.get_ticks_msec()+400
	while Time.get_ticks_msec()<until:await process_frame
	app.free()
	await frames()
	quit(int(failed>0))
