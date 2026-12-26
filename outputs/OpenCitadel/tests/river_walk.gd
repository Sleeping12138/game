extends SceneTree
## --headless --fixed-fps 60 -s tests/river_walk.gd
## Drive real stick input through both crossings and up the hill. No teleports.
const Watershed = preload("res://scripts/world/watershed.gd")
var app
var wet := 0
var deck := 0
var low := 0.
var high := 0.
var failed := false
var recording := false
var output := OS.get_environment("RIVER_FRAMES")
var count := 0

func _initialize():
	run_test.call_deferred()

func _process(dt:float) -> bool:
	if recording and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func capture():
	if recording and Engine.get_physics_frames()%2==0:
		var file := output.path_join("walk-%04d.png" % count)
		if root.get_texture().get_image().save_png(file)!=OK: failed=true
		count+=1

func walk(to:Vector2):
	var stalled:=0
	var jumped:=false
	for frame in 250:
		var p:Vector3=app.player.position
		var v:=Vector3(to.x-p.x,0,to.y-p.z)
		if v.length()<.09: return
		v=v.normalized()
		app.pad.drag(0,Vector2(v.dot(app.pad.RIGHT),-v.dot(app.pad.FORWARD))*70.)
		await physics_frame
		var last:=p
		p=app.player.position
		if jumped:app.pad.release(1)
		stalled=stalled+1 if last.distance_to(p)<.01 else 0
		if stalled==6 and not jumped and app.player.is_on_floor() and not app.player.in_water():
			var rise:float=app.world.ground(p+v*.5)-p.y
			if rise<1.6:
				jumped=true
				app.pad.touch(1,"jump",Vector2.ZERO)
		low=minf(low,p.y)
		high=maxf(high,p.y)
		if p.y<Watershed.WATER-.18: wet+=1
		if p.x>.2 and p.x<2.8 and p.z>5 and p.z<13:
			deck+=1
			if absf(p.y)>.05: failed=true
		# A capsule can remain supported for .32 m after its centre leaves
		# a tread. In the air only the non-penetration test applies.
		var y:float=app.world.ground(p)
		if p.y<y-.04 or (app.player.is_on_floor() and p.y>y+.10):
			var support:float=y
			for n in 12:
				var offset:=Vector3.RIGHT.rotated(Vector3.UP,n*TAU/12.)*.33
				support=maxf(support,app.world.ground(p+offset))
			if p.y<y-.04 or p.y>maxf(y,support)+.11:
				printerr("FAIL unsupported trajectory ",p," y=",y," trailing=",support)
				failed=true
				return
	printerr("FAIL route blocked ",app.player.position," -> ",to)
	failed=true

func run_test():
	app=preload("res://scripts/main.gd").new()
	app.save_folder="user://river_walk_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await physics_frame
	app.start(354)
	for i in 16: await physics_frame
	if output!="" and DisplayServer.get_name()!="headless":
		recording=true
		RenderingServer.frame_post_draw.connect(capture)
	for i in 50: await physics_frame
	app.pad.touch(0,"move",Vector2.ZERO)
	for point in [Vector2(1.5,3.8),Vector2(1.5,14.5),Vector2(-4.8,13),Vector2(-5,9),Vector2(-9,9),Vector2(-4.2,4),
		Vector2(-4,-4),Vector2(-12,-5.4),Vector2(-11,0),Vector2.ZERO]:
		await walk(point)
		if failed: break
	app.pad.release(0)
	for i in 36: await physics_frame
	if not failed: app.action("map")
	for i in 105: await physics_frame
	if recording: RenderingServer.frame_post_draw.disconnect(capture)
	recording=false
	if deck<85 or wet<60 or high<1.4 or app.page()!="map": failed=true
	print("River walk: bridge=",deck," wading=",wet," low=",low," high=",high," map=",app.page()," frames captured=",count," failures=",int(failed))
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.42,true,false,true).timeout
	# Audio playback drains in wall time even under fixed-step capture.
	if DisplayServer.get_name()!="headless":
		var drain:=Time.get_ticks_msec()+350
		while Time.get_ticks_msec()<drain: await process_frame
	app.free()
	quit(int(failed))
