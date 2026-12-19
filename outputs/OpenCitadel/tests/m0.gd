extends SceneTree
func _initialize(): test.call_deferred()
func test():
	var app=load("res://tests/trial.gd").new()
	root.add_child(app)
	app.do_action("战士出发")
	for i in 4: await physics_frame
	assert(app.player.is_on_floor())
	app.pad.touch(1,"move",Vector2(300,500))
	app.pad.drag(1,Vector2(300,420))
	for i in 20: await physics_frame
	app.pad.touch(2,"attack",Vector2.ZERO)
	app.pad.touch(3,"jump",Vector2.ZERO)
	for i in 38: await physics_frame
	assert(app.player.position.y>1.0 and app.player.position.z>2.0)
	assert(app.strikes==1)
	app.pad.release(1)
	for i in 30: await physics_frame
	assert(app.strikes==2)
	var p=app.player.position
	print("Landing ",p," floor=",app.player.is_on_floor())
	assert(app.player.is_on_floor() and p.y>.75)
	app.do_action("暂停 / 继续")
	assert(app.pad.fingers.is_empty())
	for i in 10: await physics_frame
	assert(app.player.position==p)
	app.do_action("重新开始")
	assert(app.player.position==Vector3.ZERO)
	for angle in 8:
		var v=Vector2.UP.rotated(angle*PI/4)
		app.pad.touch(0,"move",Vector2.ZERO)
		app.pad.drag(0,v*100)
		assert(is_equal_approx(app.pad.move().length(),1))
		assert(is_equal_approx(app.pad.move().dot(app.camera.global_basis.x),v.x))
		app.pad.release(0)
	print("PASS M0: 8 directions, 3 pointers, jump, elevated landing, repeat, pause, restart")
	quit()
