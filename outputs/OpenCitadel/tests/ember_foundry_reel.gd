extends "res://tests/ember_reel.gd"
## A fixed-seed, fixed-input gameplay capture. All scenes share one throwaway run.
const Kit=preload("res://scripts/world/ember/kit.gd")
func locate(point:Vector3,zoom:float):
	pad.clear()
	app.set_zoom(zoom)
	app.player.face=-Kit.NEAR
	app.player.velocity=Vector3.ZERO
	visit(c.rules.ground(point))
	app.player.pose(.02,false,-1.,false)
	app.find_nearby()
	app.follow(0.,true)
	app.lasting=0.
	app.toast=""
	app.run.message=""
	app.ui.refresh_play()
	app.viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await frames(5)

func attack(e:Dictionary,n:int,duration:int):
	kiln.clear_field()
	e.wait=0.
	e.aggro=true
	e.stun=0.
	e.pos=d.layout.boss
	kiln.cast(e,n,Kit.NEAR)
	await play_for(duration)
	print("Move ",n," frames=",recorded," hero=",d.hp)

func verify():
	if not graphics or out.is_empty() or not DirAccess.dir_exists_absolute(out) or not DirAccess.get_files_at(out).is_empty():
		quit(1)
		return
	DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	pad=app.pad
	var city=app.world._landscape.city
	await locate(d.layout.spawn,.87)
	await play_for(38)
	steer(Vector3.FORWARD)
	await play_for(37)
	steer(Vector3.ZERO)
	await play_for(21)
	await locate(city.pos("forge")+Kit.NEAR*3.58,.80)
	await play_for(195)
	await locate(city.pos("master")+Kit.NEAR*3.9,.86)
	await play_for(124)
	var whale:Dictionary=d.enemies.kiln_18
	await locate(whale.home+Kit.NEAR*3.14,.88)
	kiln.cast(whale,1,Kit.NEAR)
	whale.aggro=true
	await play_for(58)
	steer(Kit.R)
	await play_for(34)
	steer(Vector3.ZERO)
	await play_for(22)
	await locate(d.layout.boss+Kit.NEAR*3.36,1.)
	var bird:Dictionary=d.enemies.ember_boss
	await attack(bird,1,88)
	await attack(bird,2,109)
	bird.phase=3
	bird.hp=bird.max_hp*.26
	await attack(bird,9,132)
	check(d.hp>0. and d.locked,"real boss arena")
	print("Foundry frames=",recorded," failures=",failed)
	city=null
	pad.clear()
	pad=null
	app.sound.stop_all()
	await frames(8)
	app.free()
	await frames(6)
	quit(int(failed>0))
