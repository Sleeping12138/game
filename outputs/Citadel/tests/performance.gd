extends SceneTree
## Count actual completed draws, even if the OS occludes a window. Rendered development-host stress run. Do not run with --fixed-fps or --headless.
var app
var frame_count=360
func _initialize(): benchmark.call_deferred()
func benchmark():
	app=load("res://scripts/main.gd").new()
	app.save_folder="user://perf_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	for j in 12: await RenderingServer.frame_post_draw
	print("GPU ",RenderingServer.get_video_adapter_name()," display ",root.get_texture().get_size()," internal ",app.viewport.size)
	for label in ["idle","group","boss"]:
		app.start(354)
		var d=app.run.d
		if label!="idle":
			d.skills=[{"id":"spin","level":3,"cd":0.0},{"id":"wave","level":3,"cd":0.0}]
			d.base.hp=5000.
			d.hp=5000.
			d.energy=100
			if label=="group":
				for i in 12:
					var pos=(Vector3.FORWARD*4.5).rotated(Vector3.UP,i*TAU/12)
					var e=app.combat.spawn_enemy("stress"+str(i),["guard","slime","archer","knight","bat","mage"][i%6],pos)
					e.max_hp=5000.
					e.hp=5000.
			else:
				app.player.position=d.layout.boss+Vector3(2,0,-2)
				app.combat.boss.max_hp=20000.
				app.combat.boss.hp=4500.
			app.follow(0,true)
		for j in 45: await RenderingServer.frame_post_draw
		if label!="idle":
			app.pad.held.attack=true
			app.pad.presses.ult=true
		var previous=Time.get_ticks_usec()
		var values=[]
		var stalls=0
		var max_draw=0
		for i in frame_count:
			if label!="idle":
				if i%120==12: app.pad.presses.s1=true
				if i%90==30: app.pad.presses.s2=true
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			var ms=(now-previous)/1000.
			values.append(ms)
			stalls+=int(ms>33.34)
			previous=now
			max_draw=maxi(max_draw,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		values.sort()
		var mean=values.reduce(func(a,b):return a+b,0.0)/frame_count
		print(label,"  n=",frame_count,"  fps=%.2f mean=%.2f p95=%.2f p99=%.2f max=%.2f stalls=%d calls=%d time=%.1f active=%d pauses=%s"%[1000/mean,mean,values[int(frame_count*.95)],values[int(frame_count*.99)],values.back(),stalls,max_draw,d.elapsed,app.combat.near.size(),app.page()])
	app.sound.stop_all()
	app.set_physics_process(false)
	await create_timer(.32,true,false,true).timeout
	app.free()
	quit()
