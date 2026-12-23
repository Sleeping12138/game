extends SceneTree
## Godot --disable-vsync --fixed-fps 60 -s tests/water_preview_test.gd
## Use a real GL context. Capture and benchmark modes are deliberately separate.
const Preview = preload("res://preview/water/water_preview.tscn")
var app = Preview.instantiate()
var failed := 0
var checks := 0

# Match the project's environment_performance.gd for occluded macOS windows.
var offscreen := 0
func _process(dt: float) -> bool:
	if DisplayServer.get_name() != "headless" and not DisplayServer.window_can_draw():
		offscreen += 1
		RenderingServer.force_draw(false,dt)
	return false

func _initialize(): _run.call_deferred()

func _check(ok: bool, label: String):
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ",label)
	else: print("PASS ",label)

func _frames(n: int):
	for i in n: await RenderingServer.frame_post_draw

func _press(code: Key):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	Input.parse_input_event(event)
	await _frames(2)
	var release := InputEventKey.new()
	release.keycode = code
	release.pressed = false
	Input.parse_input_event(release)
	await _frames(2)

func _verify():
	var water = app.manager
	var snapshot := hash(app.tiles)
	await _frames(10)
	_check(water.find_children("*","CollisionObject3D",true,false).is_empty(),"no water physics objects")
	_check(water.stats().visible_tiles>1 and water.simulation.ticks>0,"visible water shares a simulation")
	_check(water.level_at(Vector2(2.,6.1))>2.79 and water.level_at(Vector2(2.,5.9))==0. and
		is_equal_approx(water.level_at(Vector2(-9.5,4.5)),1.05),"independent levels on both sides of the drop and in the pond")
	_check(water.level_at(Vector2(6.5,-3.5))==-INF,"dry bank")
	_check(water.mirror.get_texture().get_image().get_used_rect().has_area(),"mirror has scene pixels")
	for key in [KEY_F3,KEY_F4,KEY_F5]: await _press(key)
	_check(not water.reflections and not water.foam and not water.interactions,"F3–5 off")
	_check(not water.surface.get_shader_parameter("reflection_on") and not water.surface.get_shader_parameter("foam_on"),"material switches")
	app.auto_drive(Vector3.LEFT,true)
	await _frames(19)
	_check(water.effects.events==0,"no events while disabled")
	for key in [KEY_F3,KEY_F4,KEY_F5]: await _press(key)
	_check(water.reflections and water.foam and water.interactions,"F3–5 on")
	app.place(Vector2(6.5,-3.5))
	await _frames(6)
	app.auto_drive(Vector3.LEFT,false)
	await _frames(29)
	_check(water.effects.active_count()>0 and app.player.position.x<5.,"enter water on foot")
	var count: int = water.effects.events
	await _frames(22)
	_check(water.effects.events>count,"continue wading")
	app.auto_drive(Vector3.LEFT,true)
	await _frames(24)
	_check(water.effects.splashes>0,"running spray")
	app.auto_drive(Vector3.ZERO,false,true)
	await _frames(20)
	_check(app.player.position.y>.7,"jump in visual test")
	var before: int = water.effects.landings
	await _frames(32)
	_check(water.effects.landings>before,"landing impulse")
	await _frames(94)
	_check(water.effects.active_count()==0,"rings fade while idle")
	var monster := Node3D.new()
	app.arena.add_child(monster)
	monster.position = Vector3(2.,1.,-3.5)
	water.track(monster)
	await _frames(3)
	monster.position.y = -.2
	await _frames(3)
	_check(water.effects.active_count()==1,"second actor")
	monster.free()
	await _frames(2)
	_check(water.effects.contacts.size()==1,"released actor")
	await _press(KEY_F1)
	_check(not water.visible and app.basin.old_water.visible,"only original surface visible")
	await _frames(10)
	_check(water.simulation.ticks==0,"no hidden simulation")
	await _press(KEY_F1)
	_check(water.visible and not app.basin.old_water.visible,"only new surface visible")
	for tier in [1,0,2]:
		await _press(KEY_F2)
		await _frames(7)
		var stats: Dictionary = water.stats()
		print("tier ",tier," ",stats)
		_check(water.quality==tier and stats.sim_size==[0,64,96][tier] and
			stats.reflection_width==[0,240,480][tier],"quality %d" % tier)
		if tier==0:
			_check(water.simulation==null and water.mirror.render_target_update_mode==SubViewport.UPDATE_DISABLED,"low has no active RTT")
			app.auto_drive(Vector3.RIGHT,false)
			await _frames(20)
			_check(water.effects.active_count()>0,"low retains simple rings")
			app.auto_drive(Vector3.ZERO,false)
	app.shot(1)
	app.camera.position += Vector3(300.,0.,0.)
	await _frames(16)
	var ticks: int = water.simulation.ticks
	await _frames(20)
	_check(water.stats().visible_tiles==0 and water.simulation.ticks==ticks,"off-camera simulation paused")
	app.shot(1)
	await _frames(22)
	_check(water.simulation.ticks>ticks,"simulation resumes")
	_check(hash(app.tiles)==snapshot,"terrain unchanged")
	print("WATER_PREVIEW checks=",checks," failures=",failed)
	quit(int(failed>0))

func _bench():
	# Default gameplay-resolution viewport, moving knight, all water types
	# visible. Wall time includes presentation. Do not use --fixed-fps here.
	app.shot(1)
	print("GPU ",RenderingServer.get_video_adapter_name()," viewport ",app.viewport.size," window ",root.size)
	for tier in [2,1,0]:
		app.manager.quality = tier
		app.place(Vector2(2.5,-3.5))
		await create_timer(1.6).timeout
		var measurements := PackedFloat64Array()
		var draws := 0
		var dip := 0
		await RenderingServer.frame_post_draw
		offscreen = 0
		var begin := Time.get_ticks_usec()
		var last := begin
		var direction := -1
		app.auto_drive(Vector3.LEFT,true)
		while last-begin < 7000000:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var ms := (now-last)*.001
			last = now
			measurements.append(ms)
			draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			if ms > 1000./60.: dip += 1
			if app.player.position.x*direction > 3.5:
				direction = -direction
				app.auto_drive(Vector3.RIGHT*direction,true)
		measurements.sort()
		var n := measurements.size()
		print("tier=%d n=%d fps=%.2f mean=%.2f p95=%.2f p99=%.2f max=%.2f slow_frames=%d >16.67ms=%.2f%% draws=%.1f "%[
			tier,n,1e6*n/(last-begin),.001*(last-begin)/n,measurements[floori(n*.95)],measurements[floori(n*.99)],
			measurements[-1],dip,100.*dip/n,float(draws)/n],app.manager.stats()," offscreen=",offscreen)
	quit()

func _touch(index: int, at: Vector2, down: bool):
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	Input.parse_input_event(event)
	await _frames(2)

func _drag(to: Vector2):
	var event := InputEventScreenDrag.new()
	event.index = 1
	event.position = to
	Input.parse_input_event(event)
	await _frames(2)

func _touch_test():
	await _frames(10)
	var water = app.manager
	_check(app.pad.mobile and app.hud.mobile and water.quality==1,"mobile defaults to medium")
	var row: Rect2 = app.hud._bar
	for index in [1,1,2,2,2,3,4,5]:
		var p := row.position+row.size*Vector2((index-.5)/5.,.5)
		var before := [water.visible,water.quality,water.reflections,water.foam,water.interactions]
		await _touch(0,p,true)
		await _touch(0,p,false)
		var after := [water.visible,water.quality,water.reflections,water.foam,water.interactions]
		_check(before[index-1]!=after[index-1] and app.pad.fingers.is_empty(),"touch button %d" % index)
	var start := Vector2(170.,320.)
	await _touch(1,start,true)
	await _drag(start+Vector2(55.,-55.))
	_check(app.pad.move().length()>.9,"touch movement")
	await _drag(start)
	await _drag(start+Vector2(55.,-55.))
	_check(app.player.sprinting,"double push to run")
	await _touch(2,Vector2(990.,310.),true)
	_check(app.player.velocity.y>0.,"jump while moving")
	await _touch(1,start,false)
	await _touch(2,Vector2(990.,310.),false)
	_check(app.pad.fingers.is_empty() and app.pad.move().is_zero_approx(),"release both fingers")
	print("WATER_TOUCH checks=",checks," failures=",failed)
	quit(int(failed>0))

func _run():
	if DisplayServer.get_name()=="headless":
		printerr("Run with a real GL display")
		quit(2)
		return
	root.add_child(app)
	if "bench" in OS.get_cmdline_user_args(): await _bench()
	elif "--touch" in OS.get_cmdline_user_args(): await _touch_test()
	else: await _verify()
