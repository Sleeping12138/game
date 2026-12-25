extends "res://tests/azure_walk.gd"
## Replay the ordinary movement stick from one of the falls to the far bank.
## Optional arguments after -- are the run seed and the other outlet (--west).
func _start():
	var args:=OS.get_cmdline_user_args()
	var seed_value:=354 if args.is_empty() else args[0].to_int()
	var branch:=1 if "--west" in args else 0
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for j in 3:await process_frame
	app.start_azure(seed_value)
	for j in 8:await physics_frame
	initial_hp=app.run.d.hp
	var layout:Dictionary=app.run.d.layout
	var points:=[Vector2(-10.4,9.98) if branch else Vector2(-2.5,12.5)]
	for index in [branch,2,3]:
		var line:PackedVector3Array=layout.rivers[index]
		for j in range(1,line.size()):points.append(Vector2(line[j].x,line[j].y))
	points.append(layout.regions.sink.view)
	for p in points:
		if not await _drive(p,.37):
			check(false,"follow current to "+str(p))
			break
	app.pad.stick=Vector2.ZERO
	for i in 15:await physics_frame
	check(app.player.is_on_floor() and not app.player.in_water(),"climb out on the far bank")
	check(flooded>120,"swim in the moving channel")
	print("River seed=",seed_value," branch=",branch," travel=",snappedf(travel,.01)," m; ",flooded," wet ticks; errors=",errors)
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit(int(errors>0))
