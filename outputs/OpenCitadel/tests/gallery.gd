extends SceneTree
var app
var folder
func _initialize(): gallery.call_deferred()
func snap(label):
	for i in 5: await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	print(label," ",img.get_size()," ",img.save_png(folder.path_join(label+".png")))
func gallery():
	folder=OS.get_environment("CITADEL_GALLERY")
	if not folder: folder=OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app=load("res://scripts/main.gd").new()
	app.save_folder="user://gallery_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await snap("title")
	app.action("choose")
	await snap("choose")
	app.action("new")
	await snap("entry")
	app.lasting=0
	app.push("pause")
	app.action("metrics")
	await snap("metrics")
	app.back()
	app.back()
	app.pad.mobile=true
	await snap("touch")
	app.pad.mobile=false
	for cmd in ["map","stats","settings","help"]:
		app.push(cmd)
		await snap(cmd)
		app.back()
	app.run.d.bag=[app.run.make_gear("royal",3),app.run.book("spin"),app.run.potion("hp")]
	app.action("bag")
	await snap("bag")
	app.back()
	app.run.give_xp(22)
	await snap("level")
	app.action("level/atk")
	app.player.position=app.run.d.objects.get("oath_1",app.run.d.objects.shop).pos+Vector3.UP*.05
	app.follow(0,true)
	await snap("field")
	app.player.position=app.run.d.objects.portal.pos+Vector3(2,0,-2)
	app.follow(0,true)
	for i in 42: await physics_frame
	await snap("portal")
	app.finish("death")
	await snap("result")
	app.menu()
	app.start(354)
	await snap("random")
	app.sound.stop_all()
	app.set_physics_process(false)
	await create_timer(.32,true,false,true).timeout
	app.free()
	quit()
