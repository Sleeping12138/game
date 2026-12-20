extends SceneTree
## Run with -s tests/terrain_gallery.gd -- /absolute/capture/directory
## In headless mode this tests the controls and geometry without taking images.
const Lab := preload("res://scenes/tests/terrain_lab.tscn")
const MAP_SEED := 354
var app
var output:String
var checks:=0
var failures:=0
var graphical:=false
var captures:=0

func _initialize():
	run.call_deferred()

func _process(dt):
	if graphical and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok:bool, label:String):
	checks+=1
	if ok: return
	failures+=1
	push_error("Terrain lab: "+label)

func key(code:Key):
	var event:=InputEventKey.new()
	event.keycode=code
	event.pressed=true
	app._input(event)

func capture(id:String):
	for i in 5: await process_frame
	captures+=1
	if not graphical: return
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	if not frame or frame.is_empty():
		check(false,"empty render "+id)
		return
	check(frame.save_png(output.path_join(id+".png"))==OK,"save "+id)
	print("%s  seed %d  preset %d  %s  eye %s  focus %s  calls %d  static %.1f MiB"%[
		id,app.map_seed,app.preset_id,frame.get_size(),app.camera.position,app.focus,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.])

func camera_controls():
	var initial:float=app.heading
	var drag:=InputEventMouseMotion.new()
	drag.relative=Vector2(13,-2)
	drag.button_mask=MOUSE_BUTTON_MASK_RIGHT
	app._unhandled_input(drag)
	check(app.heading!=initial,"orbit drag")
	var zoom:float=app.camera.size
	var wheel:=InputEventMouseButton.new()
	wheel.button_index=MOUSE_BUTTON_WHEEL_UP
	wheel.pressed=true
	app._unhandled_input(wheel)
	check(app.camera.size<zoom,"orthographic zoom")
	key(KEY_V)
	var eye:Vector3=app.camera.position
	initial=app.heading
	app._unhandled_input(drag)
	check(app.camera.position==eye and initial!=app.heading,"perspective drag")
	var lens:float=app.camera.fov
	app._unhandled_input(wheel)
	check(app.camera.fov<lens,"perspective zoom")
	for code in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E]:
		var old:Vector3=app.camera.position
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.pressed=true
		Input.parse_input_event(event)
		await process_frame
		await process_frame
		check(app.camera.position.distance_to(old)>.001,"free flight "+OS.get_keycode_string(code))
		event.pressed=false
		Input.parse_input_event(event)
		await process_frame
	key(KEY_V)

func panel_tests():
	var previous=app.field
	app.hud.number.text="abc"
	key(KEY_R)
	check(app.field==previous and not app.hud.message.text.is_empty(),"invalid seed rejected")
	app.hud.number.text=str(MAP_SEED)
	key(KEY_R)
	check(app.map_seed==MAP_SEED and app.hud.message.text.is_empty(),"regenerate with entered seed")
	key(KEY_F)
	check(app.focus.distance_to(app.field.d.layout.spawn)<1.,"spawn")
	key(KEY_V)
	check(app.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"free flight")
	key(KEY_V)
	check(app.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"orbit")
	key(KEY_L)
	check(app.focus==app.field.low_point,"lowest point")
	key(KEY_M)
	check(app.focus==app.field.high_point,"highest point")
	key(KEY_B)
	check(app.camera.size>100.,"aerial view")

func overlays():
	key(KEY_F)
	if graphical:
		# Avoid reporting the FPS of the preceding regenerations on the
		# inspector screenshot. Wait for two full engine monitor intervals.
		for i in 4: await process_frame
		var start:=Time.get_ticks_msec()
		while Time.get_ticks_msec()-start<2300: await process_frame
		app.hud.refresh()
		print("Inspector after settling: ",app.hud.readings.text)
	await capture("terrain-lab")
	for i in 3:
		var toggle:Key=[KEY_C,KEY_P,KEY_N][i]
		key(toggle)
		var view:MeshInstance3D=app.overlay.layers.get(i)
		var n:int=view.mesh.surface_get_array_len(0) if view else 0
		print("Overlay ",i," segments ",n/2)
		check(n>0 and view.visible,"display debug layer "+str(i))
		if graphical:
			# The monitor is one rendered frame behind the viewport.
			for j in 3: await process_frame
			app.hud.refresh()
		await capture(["terrain-chunks","terrain-collision","terrain-navigation"][i])
		key(toggle)
		check(view!=null and not view.visible,"disable debug layer "+str(i))

func preset(id:int):
	app.hud.preset.selected=id-1
	app.hud.preset.item_selected.emit(id-1)
	var field=app.field
	check(app.preset_id==id and field.d.layout.terrain.preset_id==id,"apply preset "+str(id))
	check(field.high_point.y>field.low_point.y and field.triangles>0,"height range and soil geometry")
	check(field._tiles.size()==field.d.layout.tiles.size(),"full map resident")
	print("Preset %d  seed %d  %d tiles  plan %.2f ms  build %.2f ms  high %s  low %s  delta %.2f m  triangles %d"%[
		id,app.map_seed,field._tiles.size(),app.generation_ms,app.build_ms,field.high_point,field.low_point,
		field.high_point.y-field.low_point.y,field.triangles])
	# Fixed views for this regression seed. No terrain, foliage or gameplay
	# elements are repositioned for the captures.
	match id:
		1: app.fly(Vector3(27.5,19,-13.6),Vector3(3,3,7),48.)
		2: app.fly(Vector3(-27,19,-4),Vector3(3,3,7),48.)
		3:
			var summit:Vector3=field.high_point
			app.fly(Vector3(summit.x+72,38,summit.z-26),Vector3(summit.x+3,38,summit.z-3),82.)
		4: app.fly(Vector3(34,32,-19),Vector3(1,7,8),55.)
	await capture("preset-%02d"%id)
	if id==2:
		app.fly(Vector3(-65,12.2,22.5),Vector3(-50,4.5,24.5),45.)
		await capture("07-grove")
	if id==3:
		var summit:Vector3=field.high_point
		app.fly(Vector3(summit.x+15,37,summit.z-20),Vector3(summit.x+14,8,summit.z-34),58.)
		await capture("06-canyon")

func angles():
	app.overview()
	await capture("01-birds-eye")
	app.fly(Vector3(1,30,-86),Vector3(-8,17,-64),49.)
	await capture("03-terraces")
	var lookout:Vector3=app.field.d.layout.lookout
	app.fly(lookout+Vector3(-.5,3.6,-.9),Vector3(12,11,6),45.)
	await capture("04-overlook")
	app.fly(Vector3(18,6,-3),Vector3(-32,22,-8),70.)
	await capture("05-foothills")
	app.fly(Vector3(35,22,22),Vector3(2,2,6),47.)
	await capture("08-lake")

func run():
	graphical=DisplayServer.get_name()!="headless"
	var args:=OS.get_cmdline_user_args()
	output=args[0] if args.size() else OS.get_user_data_dir().path_join("TerrainLab")
	if graphical and DirAccess.make_dir_recursive_absolute(output)!=OK:
		push_error("Cannot create "+output)
		quit(1)
		return
	app=Lab.instantiate()
	app.preset_id=4
	app.map_seed=MAP_SEED+1
	root.add_child(app)
	panel_tests()
	await process_frame
	await camera_controls()
	var summit:Vector3=app.field.high_point
	key(KEY_H)
	check(not app.hud.visible,"hide lab controls")
	for i in range(1,5): await preset(i)
	check(summit==app.field.high_point,"repeated seed reproduces summit")
	await angles()
	key(KEY_H)
	await overlays()
	check(captures==15,"complete capture sequence")
	print("Terrain lab: %d checks, %d errors. Screenshots enabled: %s"%[checks,failures,graphical])
	app.free()
	quit(1 if failures else 0)
