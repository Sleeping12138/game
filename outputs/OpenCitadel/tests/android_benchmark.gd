extends Node
## In a separate export only. Same workload in physics ticks on slow and fast renderers.
const Main=preload("res://scripts/main.gd")
var app
var step=-1
var begin=0
func mark(label,fields):
	fields.stage=label
	fields.since_ms=Time.get_ticks_msec()
	print("DUSK_BENCH ",JSON.stringify(fields))

func _physics_process(_dt):
	if step<0: return
	if step%120==12: app.pad.presses.s1=true
	if step%90==30: app.pad.presses.s2=true
	step+=1

func _ready():
	begin=Time.get_ticks_usec()
	app=Main.new()
	app.save_folder="user://bench_"+str(Time.get_ticks_usec())
	app.test_mode=true
	add_child(app)
	await RenderingServer.frame_post_draw
	mark("menu",{"ready_ms":(Time.get_ticks_usec()-begin)/1000.,"gpu":RenderingServer.get_video_adapter_name(),"size":str(get_viewport().get_texture().get_size())})
	await get_tree().create_timer(1.).timeout
	for label in ["idle","group","boss"]:
		await get_tree().process_frame
		var start=Time.get_ticks_usec()
		app.start(354)
		var built=Time.get_ticks_usec()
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
		await RenderingServer.frame_post_draw
		var ready=Time.get_ticks_usec()
		mark(label+"_load",{"build_ms":(built-start)/1000.,"to_draw_ms":(ready-start)/1000.})
		if label!="idle":
			app.pad.held.attack=true
			app.pad.presses.ult=true
			step=0
		var previous=ready
		var first_tick=Engine.get_physics_frames()
		var values=[]
		var stalls=0
		var max_draw=0
		var max_tri=0
		var active=0
		while Engine.get_physics_frames()-first_tick<480:
			await RenderingServer.frame_post_draw
			var now=Time.get_ticks_usec()
			var ms=(now-previous)/1000.
			values.append(ms)
			stalls+=int(ms>33.34)
			previous=now
			max_draw=maxi(max_draw,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			max_tri=maxi(max_tri,int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			active=maxi(active,app.combat.near.size())
		step=-1
		values.sort()
		var n=values.size()
		mark(label,{"n":n,"ticks":Engine.get_physics_frames()-first_tick,"fps":1000000.*n/(previous-ready),"p50":values[ceili(n*.5)-1],"p95":values[ceili(n*.95)-1],"p99":values[ceili(n*.99)-1],"max":values.back(),"stalls":stalls,"calls":max_draw,"prims":max_tri,"active":active,"elapsed":d.elapsed,"locked":d.locked,"page":app.page(),"internal":str(app.viewport.size)})
	app.sound.stop_all()
	app.set_physics_process(false)
	mark("done",{})
	finish_benchmark()

func finish_benchmark():
	await get_tree().create_timer(.4).timeout
	get_tree().quit()
