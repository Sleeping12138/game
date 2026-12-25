extends "res://tests/movement_test.gd"
## Feed the normal desktop input path using the movement suite's private save.
const CENTER := Vector2(640,360)

func button(index:MouseButton,down:=true,pos:=CENTER):
	var event:=InputEventMouseButton.new()
	event.position=pos
	event.button_index=index
	event.pressed=down
	root.push_input(event,true)

func motion(delta:Vector2,held:=true):
	var event:=InputEventMouseMotion.new()
	event.position=CENTER
	event.relative=delta
	event.button_mask=MOUSE_BUTTON_MASK_RIGHT if held else 0
	root.push_input(event,true)

func orbit(delta:Vector2):
	button(MOUSE_BUTTON_RIGHT)
	motion(delta)
	button(MOUSE_BUTTON_RIGHT,false)

func play():
	var cam:Camera3D=app.camera
	var title:=cam.transform
	orbit(Vector2(200,80))
	await frames(2)
	check(cam.transform.is_equal_approx(title),"menu ignores camera input")
	app.start(354)
	await frames(10)
	var initial:=cam.basis
	var span:=cam.size
	var face:Vector3=app.player.face
	var pos:Vector3=app.player.position
	var map_point:=Vector2.ZERO
	for action in app.ui.actions:
		if action[1]=="map": map_point=action[0].get_center()
	check(app.ui.pick(map_point)=="map","found minimap")
	motion(Vector2(180,0),false)
	button(MOUSE_BUTTON_RIGHT,true,map_point)
	motion(Vector2(150,0))
	button(MOUSE_BUTTON_RIGHT,false)
	await frames(3)
	check(cam.basis.is_equal_approx(initial),"hover and dragging from minimap do not rotate")

	orbit(Vector2(360,-110))
	await frames(22)
	var ahead:Vector3=-cam.basis.z.slide(Vector3.UP).normalized()
	check(absf(cam.basis.x.dot(initial.x))<.4 and cam.basis.z.y>initial.z.y+.06,"orbit changes yaw and pitch")
	check(cam.basis.z.dot(app.aim.direction_to(cam.position))>.999,"camera still targets hero")
	check(app.player.face==face and app.player.position.distance_to(pos)<.02,"orbit leaves idle hero in place")
	check(app.pad.view_xy(ahead).is_equal_approx(Vector2.UP) and app.ui.map_xy(app.pad.FORWARD).is_equal_approx(Vector2.UP),"compass rotates and map stays fixed")
	motion(Vector2(200,0),false)
	await frames(2)
	check(absf(cam.basis.x.dot(ahead))<.001,"release holds angle")
	key(KEY_W,true)
	await frames(6)
	key(KEY_W,false)
	check(pos.direction_to(app.player.position).dot(ahead)>.99,"W travels toward screen top")
	key(KEY_D,true)
	check(app.pad.move().dot(cam.basis.x)>.999,"D travels toward screen right")
	tap(KEY_L)
	key(KEY_D,false)
	var right:=cam.basis.x
	orbit(Vector2(180,0))
	await frames(4)
	check(app.player.face.dot(right)>.999,"orbit does not steer a committed roll")
	await frames(36)

	button(MOUSE_BUTTON_WHEEL_UP)
	await frames(15)
	check(cam.size<span-.1,"wheel zooms toward hero")
	var zoom:=cam.size
	button(MOUSE_BUTTON_WHEEL_DOWN)
	await frames(15)
	check(cam.size>zoom,"wheel reverses zoom")
	var heading:=cam.basis.x
	button(MOUSE_BUTTON_RIGHT)
	if DisplayServer.get_name()!="headless":
		check(Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"right drag captures pointer")
	app.test_mode=false
	app.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	app.test_mode=true
	check(app.page()=="pause" and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"losing focus releases pointer")
	app.back()
	for panel in [KEY_TAB,KEY_M,KEY_ESCAPE]:
		button(MOUSE_BUTTON_RIGHT)
		tap(panel)
		await frames(2)
		check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"panel releases pointer")
		orbit(Vector2(120,0))
		button(MOUSE_BUTTON_MIDDLE)
		tap(panel)
		motion(Vector2(160,0))
		await frames(2)
		check(app.page()=="" and cam.basis.x.dot(heading)>.999,"panel blocks camera and cancels drag")
	app.pad.mobile=true
	orbit(Vector2(180,100))
	await frames(2)
	check(cam.basis.x.dot(heading)>.999,"touch mode ignores desktop orbit")
	app.pad.mobile=false
	for dy in [-5000.,5000.]:
		orbit(Vector2(0,dy))
		await frames(24)
		check(cam.basis.z.y>=sin(deg_to_rad(22.))-.001 and cam.basis.z.y<.98,"pitch stays above ground and below vertical")
	for i in 24: button(MOUSE_BUTTON_WHEEL_UP)
	check(cam.size>span*.5 and cam.size<span*.6,"zoom has a close limit")
	button(MOUSE_BUTTON_MIDDLE)
	await frames(30)
	check(cam.basis.x.is_equal_approx(initial.x) and is_zero_approx(app._tilt) and is_equal_approx(cam.size,span),"middle button resets yaw, tilt and zoom after movement")
	# The roll changes the mountain profile between the hero and the lens.
	# Compare the full pitch at the original position, with no extra reset.
	app.player.position=pos
	app.player.velocity=Vector3.ZERO
	app.follow(0,true)
	await frames(3)
	check(cam.basis.is_equal_approx(initial) and is_equal_approx(cam.size,span),"middle button restores default view")
	var peak:Vector3=app.run.d.layout.peaks[0]
	peak.y=app.world.ground(peak)+.01
	app.player.position=peak
	app.player.velocity=Vector3.ZERO
	app.world._refresh(peak)
	app.follow(0,true)
	await frames(5)
	var seen:int=app.run.d.seen.size()
	var valley:Vector3=app.world._horizon_center
	orbit(Vector2(720,0))
	await frames(2)
	var far_ground:Vector3=app.world._horizon_center-peak
	check(far_ground.slide(Vector3.UP).normalized().dot(-cam.basis.z.slide(Vector3.UP).normalized())>.99 and valley.distance_to(app.world._horizon_center)>10.,"turning on a peak refreshes distant terrain")
	check(app.run.d.seen.size()==seen,"turning reveals no map tiles")
	completed=true
