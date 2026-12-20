extends SceneTree
const Show=preload("res://scripts/showcase.gd")
const Stage=preload("res://scripts/stage.gd")
const Cam=preload("res://scripts/rig.gd")
var clock:=0.
func _initialize(): run.call_deferred()
func _process(delta:float)->bool:
	if not DisplayServer.window_can_draw() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false,delta)
	return false
func run():
	var args:=OS.get_cmdline_user_args()
	var base:=args[0]
	var test:=args[1]!="all"
	var mode:=int(args[2])
	var q:=int(args[3])
	var camera:=Cam.new()
	root.add_child(camera)
	camera.reset()
	var stage:=Stage.new()
	root.add_child(stage)
	stage.setup(mode)
	for j in 6: await process_frame
	print("DEVICE ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_current_rendering_driver_name()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	for code in args.slice(4):
		var id:=int(code.left(2))
		var variant:="ABC".find(code[2]) if code[2]!="D" else 1
		camera.reset()
		if code[2]=="D":
			camera.angle=77. if id!=1 else 110.
			camera.pitch=22. if id!=1 else 51.
			camera.size=3.9 if id!=1 else 3.73
			camera.update_view()
		if id in [1,3,4,5,6,10] and code[2]!="D": camera.size=3.9 if id!=1 else 3.735 if id!=10 else 4.4
		if id==9: camera.size=6.5
		if args[1]=="uniform": camera.reset()
		if args[1]=="game": camera.reset(true)
		var subject:=Show.new()
		root.add_child(subject)
		subject.setup(id,q,variant)
		for j in 4: await process_frame
		var folder:=base.path_join(code)
		DirAccess.make_dir_recursive_absolute(folder)
		var count:=ceili(Show.LENGTH[id]*30.)
		var picks:Array=([roundi(Show.PEAK[id]*30.)] if test else [])
		if test and id==8: picks.append(14)
		for n in count:
			var t:=n/30.
			if test and n>picks.max(): break
			# Take a pre-pass at 60 Hz for a smooth three-dimensional axe ribbon.
			if id==1 and n>0: subject.sample(t-1./60.,1./60.)
			stage.sample(t)
			subject.sample(t,1./30.,true)
			if test and not n in picks and id!=2: continue
			await process_frame
			await RenderingServer.frame_post_draw
			if test and not n in picks: continue
			var im:=root.get_texture().get_image()
			if n==0 or test: print(code," ",n," ",im.get_size())
			var err:=im.save_jpg(folder.path_join("%04d.jpg"%n),.98)
			if err!=OK:
				push_error(err)
				quit(2)
				return
		subject.queue_free()
		await process_frame
	print("CAPTURE_DONE")
	quit()
