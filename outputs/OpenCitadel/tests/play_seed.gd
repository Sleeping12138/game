extends SceneTree
## Source-only manual lab. The export filters exclude this entry point.
func _initialize(): launch.call_deferred()
func launch():
	var args=OS.get_cmdline_user_args()
	var chosen=354
	for value in args:
		if value.is_valid_int(): chosen=int(value)
	var app=preload("res://scripts/main.gd").new()
	app.save_folder="user://lab_"+str(Time.get_ticks_usec())
	root.add_child(app)
	await process_frame
	await process_frame
	app.start(chosen)
	if "--charged" in args:
		app.run.d.energy=100
		app.save()
		app.notify("怒气已满  ·  狂刃风暴可用")
	print("Lab seed=",app.run.d.seed," energy=",app.run.d.energy," tiles=",app.run.d.layout.tiles.size())
