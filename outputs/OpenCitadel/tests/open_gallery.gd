extends SceneTree
var app
var folder
func _initialize(): gallery.call_deferred()
func snap(label):
	app.ui.queue_redraw()
	for i in 7: await process_frame
	await RenderingServer.frame_post_draw
	var img=root.get_texture().get_image()
	print(label," ",img.get_size()," ",img.save_png(folder.path_join(label+".png")))
func look(where,label):
	app.player.position=where
	app.run.d.pos=where
	app.world.tick(.4,app.player)
	app.follow(0,true)
	await snap(label)
func gallery():
	folder=OS.get_environment("OPEN_SHOTS")
	if not folder: folder=OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	app=load("res://scripts/main.gd").new()
	app.save_folder="user://gallery_open_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await snap("title")
	app.action("choose")
	await snap("choose")
	app.start(354)
	await snap("spawn")
	app.lasting=0
	app.push("map")
	await snap("early")
	app.back()
	var d=app.run.d
	await look(Vector3(-3,0,7),"meadow")
	await look(d.objects.shop.pos-Vector3(3,0,-3),"shop")
	for what in ["high","bridge","platform"]:
		for t in d.layout.tiles:
			if t.kind==what:
				await look(t.pos,what)
				break
	for e in d.layout.spawns:
		if e.kind!="boss" and e.pos.length()<62.:
			await look(e.pos+Vector3(2,0,-2),"foe")
			break
	for t in d.layout.tiles:
		if t.kind!="hidden":d.seen[t.id]=true
	app.push("map")
	await snap("full")
	app.back()
	await look(d.layout.boss+Vector3(3,0,-3),"boss")
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.32,true,false,true).timeout
	var drain=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<drain: await process_frame
	app.free()
	quit()
