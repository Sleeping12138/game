extends SceneTree
## Capture a continuous walk, using the real keyboard handler, simulation and camera.
var app
func _initialize(): record.call_deferred()
func key(code,down):
	var event=InputEventKey.new()
	event.keycode=code
	event.pressed=down
	app._input(event)
func go(n,keys):
	for code in keys:key(code,true)
	for i in n:
		await physics_frame
	for code in keys:key(code,false)
	print("frame=",Engine.get_physics_frames()," ",app.player.position," hp=",app.run.d.hp," page=",app.page()," kills=",app.run.d.kills," seen=",app.run.d.seen.size())
func record():
	app=preload("res://scripts/main.gd").new()
	app.save_folder="user://trip_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await physics_frame
	app.start(354)
	await go(53,[])
	await go(276,[KEY_W])
	await go(106,[KEY_W,KEY_A])
	await go(34,[KEY_W,KEY_A,KEY_J])
	await go(70,[KEY_J])
	await go(7,[KEY_W,KEY_A,KEY_J])
	await go(1,[KEY_S,KEY_D,KEY_J])
	await go(50,[KEY_J])
	await go(58,[KEY_W,KEY_A,KEY_J])
	await go(150,[KEY_W])
	await go(85,[KEY_W,KEY_D])
	await go(38,[])
	await go(99,[KEY_M])
	var ok=app.player.position.y>1.6 and app.page()=="map" and app.run.d.kills>0
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.4,true,false,true).timeout
	var drain=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<drain: await process_frame
	app.free()
	quit(0 if ok else 1)
