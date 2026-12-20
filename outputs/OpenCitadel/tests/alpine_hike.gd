extends SceneTree
const Path=preload("res://tests/alpine_path.gd")
const Main=preload("res://scripts/main.gd")
var app
var high:=0.
var down:=0.
var covered:=0.
var camera_delta:=0.
var faults:=0
var sample:=0
func _initialize():
	check.call_deferred()

func hike(dest:Vector3):
	var p:Vector3=app.player.position
	var path=Path.route(app.world,app.run.d,p,dest)
	if path.is_empty():
		printerr("no trail ",dest)
		faults+=1
		return
	var last:Vector3=app.aim
	print("turns=",path.size()," ",p," -> ",dest)
	app.pad.touch(0,"move",Vector2.ZERO)
	for pt in path:
		for frame in 620:
			p=app.player.position
			var v:Vector3=(pt-p)*Vector3(1,0,1)
			if v.length()<=.066:break
			v=v.normalized()
			if frame==619 or app.page()!="":
				printerr("stuck ",p," -> ",pt," floor ",app.world.ground(p)," next ",app.world.ground(p+v*.4)," on ",app.player.is_on_floor()," page ",app.page())
				faults+=1
				app.pad.release(0)
				return
			app.pad.drag(0,Vector2(v.dot(app.pad.RIGHT),-v.dot(app.pad.FORWARD))*70.)
			await physics_frame
			sample+=1
			covered+=p.distance_to(app.player.position)
			high=maxf(high,app.player.position.y)
			down=minf(down,app.player.position.y)
			camera_delta=maxf(camera_delta,absf(last.y-app.aim.y))
			last=app.aim
	app.pad.release(0)

func check():
	app=Main.new()
	app.save_folder="user://hike_"+str(Time.get_ticks_usec())
	app.test_mode=true
	root.add_child(app)
	await physics_frame
	app.start(354)
	for j in 15:await physics_frame
	var layer:Dictionary=app.run.d.layout
	await hike(layer.lookout)
	if app.player.position.distance_to(layer.lookout)>.24:faults+=1
	if not faults:await hike(Vector3.ZERO)
	if app.player.position.length()>1. or high<35. or camera_delta>.27:faults+=1
	print("hike ",sample," steps, ",covered," m, y=",down,"..",high," max camera dy=",camera_delta," faults=",faults)
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.42,true,false,true).timeout
	app.free()
	quit(int(faults>0))
