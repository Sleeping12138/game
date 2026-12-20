extends SceneTree
## Count actual completed draws, even if the OS occludes a window. Rendered development-host stress run. Do not run with --fixed-fps or --headless.
var app
var frame_count=360
func _initialize(): benchmark.call_deferred()
func _process(dt:float) -> bool:
	# macOS suppresses normal draws when another window covers the game.
	if not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,dt)
	return false
func benchmark():
	app=load("res://scripts/main.gd").new()
	app.save_folder="user://perf_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	for arg in OS.get_cmdline_user_args():
		if arg in ["--quality=0","--quality=1","--quality=2"]:
			app.run.settings.environment_quality=int(arg.get_slice("=",1))
	print("Environment quality ",app.EnvironmentQuality.read(app.run.settings))
	for j in 12: await RenderingServer.frame_post_draw
	print("GPU ",RenderingServer.get_video_adapter_name()," display ",root.get_texture().get_size()," internal ",app.viewport.size)
	for label in ["idle","skills","portal","summit"]:
		var started:=Time.get_ticks_usec()
		var fighting:bool=label in ["skills","portal"]
		app.start(354)
		print("setup ",label," ms=",snappedf((Time.get_ticks_usec()-started)/1000.,.01))
		var d=app.run.d
		if label=="summit":
			app.player.position=d.layout.lookout
			app.world._refresh(app.player.position)
			app.follow(0,true)
		if fighting:
			d.skills=[{"id":"spin","level":3,"cd":0.0},{"id":"wave","level":3,"cd":0.0}]
			d.energy=100
			if label=="portal":
				app.player.position=d.objects.portal.pos+Vector3(2,0,-2)
				app.world._refresh(app.player.position)
			app.follow(0,true)
		for j in 45: await RenderingServer.frame_post_draw
		if fighting:
			app.pad.held.attack=true
			app.pad.presses.ult=true
		var previous=Time.get_ticks_usec()
		var values=[]
		var stalls=0
		var max_draw=0
		var max_used:=0
		var max_primitives:=0
		var max_waves:=0
		for i in frame_count:
			if fighting:
				if i%120==12: app.pad.presses.s1=true
				if i%90==30: app.pad.presses.s2=true
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			var ms=(now-previous)/1000.
			values.append(ms)
			stalls+=int(ms>33.34)
			previous=now
			max_waves=maxi(max_waves,app.combat.state.bolts.size())
			max_draw=maxi(max_draw,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			max_used=maxi(max_used,int(Performance.get_monitor(Performance.MEMORY_STATIC)))
			max_primitives=maxi(max_primitives,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		print("max static MiB=%.1f max primitives=%d"%[max_used/1048576.,max_primitives])
		values.sort()
		var mean=values.reduce(func(a,b):return a+b,0.0)/frame_count
		print(label,"  n=",frame_count,"  fps=%.2f mean=%.2f p95=%.2f p99=%.2f max=%.2f stalls=%d calls=%d time=%.1f waves=%d pauses=%s"%[1000/mean,mean,values[int(frame_count*.95)],values[int(frame_count*.99)],values.back(),stalls,max_draw,d.elapsed,max_waves,app.page()])
	app.sound.stop_all()
	app.set_physics_process(false)
	await create_timer(.32,true,false,true).timeout
	app.free()
	quit()
