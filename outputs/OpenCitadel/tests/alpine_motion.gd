extends SceneTree
## Fixed seed probes, using real player movement in the main game. The fixture
## positions the hero at the start of each case, never during a movement.
const Main=preload("res://scripts/main.gd")
const DT=1./60.
var app
var dest:=""
var faults:=0
var checks:=0
var pending:=""
var graphic:=false
func _initialize():
	run_test.call_deferred()

func _process(dt:float)->bool:
	if graphic and not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,dt)
	return false

func check(ok:bool,what:String):
	checks+=1
	if ok:return
	printerr("FAIL ",what," at ",app.player.position)
	faults+=1

func frame():
	if pending!="":
		var id:=pending
		pending=""
		var image=root.get_texture().get_image()
		check(image.save_png(dest.path_join(id+".png"))==OK,"save "+id)
		print("shot ",id," ",app.player.position)

func place(x:float,z:float):
	app.pad.clear()
	var point:=Vector3(x,0,z)
	point.y=app.world.ground(point)+.014
	app.player.position=point
	app.player.velocity=Vector3.ZERO
	app.world._refresh(point)
	app.follow(0,true)
	for i in 16:await physics_frame
	check(app.player.is_on_floor() and absf(app.player.position.y-point.y)<.06,"spawn")
	return app.player.position

func move(dir:Vector3):
	app.pad.touch(0,"move",Vector2.ZERO)
	app.pad.drag(0,app.pad.view_xy(dir)*70.)

func leave_river(p:Vector3):
	var landing:float=app.world.ground(p+Vector3.BACK)
	check(app.player.in_water() and landing>p.y+app.player.auto_step_height,"start in river below a raised bank")
	move(Vector3.BACK)
	var max_speed:=0.
	for i in 16:
		await physics_frame
		max_speed=maxf(max_speed,app.player.velocity.y)
	app.pad.release(0)
	check(max_speed==0. and app.player.jumps==0,"climb out without launching")
	check(not app.player.in_water() and app.player.is_on_floor() and absf(app.player.position.y-landing)<.08 and app.player.position.z>p.z+1.,"reach dry bank")
	if graphic:pending="09-river"

func jump(p:Vector3,dir:Vector3,id:String):
	var landing:float=app.world.ground(p+dir)
	move(dir)
	for i in 16:await physics_frame
	check(app.player.position.distance_to(p)<.25,"medium step cannot auto-climb")
	check(landing>p.y+app.player.auto_step_height and landing<p.y+1.5,"medium step range")
	var top:=p.y
	var cam:=float(app.aim.y)
	var peak_cam:=cam
	app.pad.touch(1,"jump",Vector2.ZERO)
	for i in 58:
		await physics_frame
		if i==1:app.pad.release(1)
		if i==18:
			app.pad.release(0)
			if graphic:pending=id
		top=maxf(top,app.player.position.y)
		peak_cam=maxf(peak_cam,app.aim.y)
	var end:Vector3=app.player.position
	print("jump ",p," -> ",end," gain=",landing-p.y," peak=",top-p.y," camera peak=",peak_cam-cam)
	check(top-p.y>1.40 and absf(top-p.y-5./3.)<.02 and peak_cam-cam<1.4,"jump arc and camera")
	check(app.player.is_on_floor() and absf(end.y-landing)<.08 and (end-p).dot(dir)>.6,"higher landing")

func clear_view_of_player()->bool:
	# Sample the actual line of sight, including the camera itself. Unrelated
	# peaks elsewhere on the map may be higher than the lowland camera.
	var start:Vector3=app.player.position+Vector3.UP*.9
	for i in range(1,121):
		var sample:Vector3=start.lerp(app.camera.position,i/120.)
		if app.world.ground(sample)>=sample.y:return false
	return true

func run_test():
	if DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().size():
		dest=OS.get_cmdline_user_args()[0]
		graphic=true
		RenderingServer.frame_post_draw.connect(frame)
	app=Main.new()
	app.save_folder="user://alpine_physics_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await physics_frame
	app.start(354)
	for i in 24:await physics_frame
	var layout:Dictionary=app.run.d.layout
	var source:=hash(layout)
	if graphic:pending="02-player"
	for i in 12:await physics_frame
	var p:Vector3=await place(-3.5,11.5)
	await leave_river(p)
	# Seed 354, 480 m preset: jump a 0.9 m ledge, then test both sides of a 5.7 m cliff.
	p=await place(14.5,117.5)
	await jump(p,Vector3.LEFT,"09-jump")
	p=await place(-130.5,-97.5)
	move(Vector3.LEFT)
	app.pad.touch(1,"jump",Vector2.ZERO)
	var max_y:=p.y
	for j in 100:
		await physics_frame
		if j==2:app.pad.release(1)
		max_y=maxf(max_y,app.player.position.y)
	app.pad.release(0)
	check(app.world.ground(p+Vector3.LEFT)>p.y+4. and max_y<p.y+1.69 and app.player.position.x>floorf(p.x),"cliff blocks")
	app.pad.touch(2,"attack",Vector2.ZERO)
	for j in 36:await physics_frame
	app.pad.release(2)
	# V3 releases a heavy strike on button-up. Let movement unlock before
	# relocating so the attack lunge cannot shift the next case's start point.
	for i in 96:
		await physics_frame
		if i>1 and app.combat.state.v3.get("clip","") in ["","Guard"]:break
	check(app.combat.state.v3.get("clip","") in ["","Guard"],"attack recovers before descent")
	check(hash(layout)==source,"attack keeps terrain unchanged")
	check(not InputMap.has_action("dig") and not InputMap.has_action("place_block"),"no terrain editing actions")
	p=await place(-131.5,-97.5)
	move(Vector3.RIGHT)
	var speed:=0.
	for i in 90:
		if i==9:app.pad.release(0)
		await physics_frame
		speed=minf(speed,app.player.velocity.y)
	var end:Vector3=app.player.position
	print("drop ",p," -> ",end," speed=",speed)
	check(p.y-end.y>4. and speed< -10. and app.player.is_on_floor() and absf(app.world.ground(end)-end.y)<.04,"controlled descent onto floor")
	var near:Vector3=await place(-9.5,-4.5)
	if graphic:pending="02-hillside"
	for i in 8:await physics_frame
	check(clear_view_of_player() and near.y>0.,"clear terrain sightline on hillside")
	for site in [layout.lookout,layout.peaks[0]]:
		await place(site.x,site.z)
		if graphic:pending="04-playable" if site==layout.lookout else "04-peak"
		for i in 12:await physics_frame
		check(clear_view_of_player(),"clear terrain sightline at summit")
	if graphic:RenderingServer.frame_post_draw.disconnect(frame)
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.43,true,false,true).timeout
	app.free()
	print("motion checks=",checks," failures=",faults)
	quit(int(faults>0))
