extends SceneTree
const Wake = preload("res://scripts/environment/swim_wake.gd")
const Water = preload("res://scripts/world/water_mesh.gd")
var failures := 0
var checks := 0

func check(passed: bool, label: String) -> void:
	checks += 1
	if not passed:
		failures += 1
		printerr("FAIL ", label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = Vector2i(640,360)
	root.add_child(view)
	var actor := Node3D.new()
	view.add_child(actor)
	var wake := Wake.new()
	actor.add_child(wake)
	var dt := 1./60.
	var f := Vector3.FORWARD
	wake.update_wake(dt, -INF, f, 0., 0.)
	check(not wake.visible and wake.multimesh.visible_instance_count==0,"dry")
	var count := wake.multimesh.instance_count
	var id := wake.multimesh.get_instance_id()
	wake.update_wake(dt, 0., f, 1., 0.)
	check(wake.visible and wake._hit.origin.x > 0.,"right hand")
	var hit := wake._hit.origin
	var peak := 0
	for tick in range(1,27):
		actor.position += f*2.8*dt
		wake.update_wake(dt,.01*sin(tick*.2),f,1.,tick/54.)
		peak = maxi(peak,wake.multimesh.visible_instance_count)
	check(wake._hit.origin==hit and peak<=count and peak>=count-Wake.DROPS,"stationary impact and bounded spray")
	actor.position += f*2.8*dt
	wake.update_wake(dt, 0., f, 1., .5)
	check(wake._hit.origin.x < 0.,"left hand")
	var age := wake._hit.age
	var n := wake.multimesh.visible_instance_count
	wake.update_wake(0., .2, -f, 1., .0)
	check(wake._hit.age==age and wake.multimesh.visible_instance_count==n,"pause")
	for tick in 30:
		wake.update_wake(dt,0.,f,1.,fposmod(.6+tick/54.,1.))
	check(not wake.visible,"blocked movement cannot regenerate spray")
	actor.position += f*.3
	wake.update_wake(dt,0.,f,1.,0.)
	check(wake.visible and wake._hit.age==0.,"first stroke from rest")
	actor.position += f*10.
	wake.update_wake(dt,0.,f,0.,.2)
	check(not wake.visible,"teleport")
	for tick in 720:
		actor.position += f*2.8*dt
		wake.update_wake(dt,0.,f,1.,fposmod(tick/54.,1.))
	check(actor.get_child_count()==1 and wake.get_child_count()==0 and wake.multimesh.get_instance_id()==id,"fixed allocation")
	wake.update_wake(dt,-INF,f,1.,.5)
	check(not wake.visible and wake.multimesh.visible_instance_count==0,"leave water")
	if DisplayServer.get_name()!="headless": await render(view,actor,wake)
	print("SwimWake checks=",checks," failures=",failures," max instances=",peak)
	view.free()
	quit(int(failures>0))

func snapshot(view: SubViewport) -> Image:
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	return view.get_texture().get_image()

func render(view: SubViewport, actor: Node3D, wake: Wake) -> void:
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 16.8
	camera.look_at_from_position(Vector3(16.,17.68,-16.),Vector3.ZERO,Vector3.UP)
	camera.current = true
	var water := Water.new(.2)
	var depth := PackedFloat32Array()
	depth.resize(100)
	depth.fill(.8)
	for i in range(-2,3):
		for j in range(-2,3):
			var tile := Node3D.new()
			view.add_child(tile)
			tile.position = Vector3(i*8.,0.,j*8.)
			water.build(tile,{"pos":tile.position, "water":0., "depth":depth,"deck":Rect2(-30,-30,60,60)},null)
	var heading := Vector3(.707,0.,.707)
	actor.position = -heading*1.6
	for tick in 36:
		actor.position += heading*.046
		water.tick(tick/60.,actor.position-Vector3.UP*.9)
		wake.update_wake(1./60.,water.calc_water_height(actor.position),heading,1.,tick/54.)
	await process_frame
	var image := snapshot(view)
	wake.visible = false
	var plain := snapshot(view)
	var changed := 0
	var distant := 0
	for y in 360:
		for x in 640:
			if image.get_pixel(x,y).r-plain.get_pixel(x,y).r>.06:
				changed += 1
				if abs(x-320)>50 or abs(y-180)>42: distant += 1
	print("Wake pixels=",changed," far=", distant)
	check(changed>18 and distant==0,"visible and local splash")
	if OS.get_cmdline_user_args().size()>0:
		image.get_region(Rect2i(256,140,128,80)).save_png(OS.get_cmdline_user_args()[0])
