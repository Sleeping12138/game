extends "res://tests/azure_walk.gd"
## Same continuous stick bearing that parked a capsule against two 26 cm risers.
## A positive result requires the actual controller to walk, not a graph path.
func _start():
	var preview:=preload("res://scripts/main.gd").preview_from_args(
		PackedStringArray(["--azure-preview","--seed=354","--river-v2"]))
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=dir.get_current_dir()
	root.add_child(app)
	for j in 3: await process_frame
	app.start_azure(354)
	check(preview.floor==2 and preview.seed==354 and preview.folder=="user://azure_preview/seed_354/river_v2","isolated river preview")
	for j in 8: await physics_frame
	var start:=xy(app.player.position)
	var goal:=xy(app.run.d.layout.boss)
	var stall:=0
	var longest:=0
	# Preserve the original minimum pace as the corridor grows.
	var frame_budget:=ceili(start.distance_to(goal)*15.)
	for frame in frame_budget:
		var before:=xy(app.player.position)
		if before.distance_to(goal)<=3.: break
		var aim:=goal-before
		app.pad.stick=app.pad.view_xy(Vector3(aim.x,0.,aim.y).normalized())
		await physics_frame
		var after:=xy(app.player.position)
		stall=stall+1 if after.distance_to(before)<.003 else 0
		longest=maxi(longest,stall)
		if frame==200:check(start.distance_to(after)>15.,"clear first corner without intervention")
		if app.player.in_water(): flooded+=1
		steps+=1
	check(longest<9,"no multi-frame stall")
	check(flooded==0,"dry approach")
	check(xy(app.player.position).distance_to(goal)<=3.,"arrive without jumping")
	print("Compass walk: ticks=",steps," longest stall=",longest," wet=",flooded," errors=",errors)
	app.set_physics_process(false)
	app.sound.stop_all()
	for j in 5: await process_frame
	app.free()
	quit(int(errors>0))
