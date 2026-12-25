extends "res://tests/ember_encounters.gd"
## Default keys, no warps, player movement starts at the actual seal.
func press(code:Key,held:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=held
	root.push_input(e,true)

func walk_to(name:String,keys:Array,jump_at:=-1):
	temp=DirAccess.create_temp("dk_ember_route")
	await boot()
	var monster=d.enemies[name]
	var t:=0
	var start:Vector3=app.player.position
	var initial:float=d.hp
	for k in keys:press(k,true)
	while t<340 and not monster.aggro and app.live and d.hp>=initial:
		if jump_at>=0:
			if t==jump_at:press(KEY_K,true)
			if t==jump_at+2:press(KEY_K,false)
		await physics_frame
		app._physics_process(1./60.)
		t+=1
	for k in keys:press(k,false)
	check(monster.aggro and c.actors.has(name),"target can engage "+name)
	check(d.hp==initial,"no damage walking to "+name)
	print("Reached ",name," first aggro=",monster.aggro," seconds=",t/60.," feet=",app.player.position," from ",start)
	for i in 185:
		if monster.get("previous",0)>0 and app.player.is_on_floor():break
		await physics_frame
		app._physics_process(1./60.)
	check(app.player.is_on_floor() and d.hp==initial,"safe landing "+name)
	check(monster.previous>0,"starts attack "+name)
	print("First attack ",monster.previous," at ",monster.pos)
	app.sound.stop_all()
	app.free()
	await frames(4)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await walk_to("kiln_04",[KEY_W,KEY_D])
	for start in [43,46,50]:await walk_to("kiln_05",[KEY_S],start)
	print("Ember route checks=",checks," errors=",failed)
	quit(int(failed>0))
