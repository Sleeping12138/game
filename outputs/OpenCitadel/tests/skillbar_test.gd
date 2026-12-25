extends SceneTree
## godot --headless --fixed-fps 60 -s tests/skillbar_test.gd
## Exercise the actual HUD hit boxes, inventory and combat inputs in a private save.
const Main = preload("res://scripts/main.gd")
const ACTIONS = ["s1","s2","s3","s4","ult","bag","hp","mp","stats","skills","map"]
var app
var checks := 0
var failures := 0

func _initialize():
	test.call_deferred()

func check(ok, label):
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", "touch " if app.pad.mobile else "mouse ", label, " page=", app.page())

func settle():
	for i in 3: await process_frame

func bounds(cmd) -> Rect2:
	for pair in app.ui.actions:
		if pair[1] == cmd: return pair[0]
	return Rect2()

func layout():
	var screen := Rect2(Vector2.ZERO, app.ui.size)
	for cmd in ACTIONS:
		var rect := bounds(cmd)
		check(rect.has_area() and screen.encloses(rect) and app.ui.pick(rect.get_center()) == cmd, "visible "+cmd)
		var overlaps := []
		for pair in app.ui.actions:
			if rect.intersects(pair[0]): overlaps.append(pair[1])
		check(overlaps == [cmd], "overlapping actions at %s: %s" % [cmd,overlaps])
	var last := 0.
	for cmd in ["s1","s2","s3","s4","ult","bag"]:
		var point := bounds(cmd).get_center()
		check(point.y > screen.size.y * .7 and point.x > last, "bottom row order "+cmd)
		last = point.x

func tap(cmd):
	var rect := bounds(cmd)
	if not rect.has_area():
		check(false, "missing "+cmd)
		return
	for down in [true,false]:
		var event
		if app.pad.mobile:
			event = InputEventScreenTouch.new()
			event.index = 2
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = rect.get_center()
		root.push_input(event,true)
	await settle()

func exercise(touch):
	app.pad.mobile = touch
	app.start(354)
	await settle()
	var run = app.run
	var d = run.d
	layout()
	check(bounds("stats").get_center().y > app.ui.size.y*.7,"attributes on vitality orb")
	check(bounds("skills").position.y >= bounds("map").end.y,"skill growth below minimap")
	await tap("stats")
	check(app.page()=="stats" and app.pad.fingers.is_empty(),"orb opens attributes")
	await tap("back")
	check(app.page()=="","attributes return to play")
	await tap("s1")
	await tap("ult")
	check(d.skills.is_empty() and d.mp == run.stats().mp and d.ult == 0., "empty slots cost nothing")
	await tap("bag")
	check(app.page() == "bag" and app.pad.fingers.is_empty(), "backpack opens and clears input")
	await tap("back")
	check(app.page() == "", "backpack closes")
	d.gold=500
	for id in ["wave","spin","roar","triple"]:
		check(run.study(id), "learn "+id)
	await settle()
	for i in d.skills.size():
		var before = d.mp
		var cmd := "s"+str(i+1)
		await tap(cmd)
		check(app.combat.arts.id==run.Def.Arts.IDS.find(d.skills[i].id) and d.mp < before, "cast "+cmd)
		before = d.mp
		await tap(cmd)
		check(d.mp >= before, "active skill blocks repeat "+cmd)
		for tick in 110:
			if app.combat.arts.id==0 and app.combat.arts.on_land(): break
			await physics_frame
		check(d.skills[i].cd > 0., "cooldown starts "+cmd)
		await tap(cmd)
		check(d.mp >= before and app.combat.arts.id==0, "cooldown blocks "+cmd)
	d.hp = 33.
	d.mp = 8.
	for id in ["hp","mp"]: d.bag.append(run.potion(id))
	d.energy = run.Def.MAX_ENERGY
	await settle()
	layout()
	for id in ["hp","mp"]:
		var before = d[id]
		await tap(id)
		check(d[id] >= before + run.potion_amount(id) and run.potion_count(id) == 0, "drink "+id)
	await tap("ult")
	check(d.ult > 0. and d.energy == 0, "charged ultimate")

func area(points: PackedVector2Array) -> float:
	var twice := 0.
	for i in points.size():
		twice += points[i].cross(points[(i+1)%points.size()])
	return absf(twice)*.5

func resources():
	var bar = app.ui.skill_bar
	for i in 2:
		var side := -1 if i==0 else 1
		var volume := area(bar.halves[i])
		for percent in [0,1,10,25,50,75,90,99,100]:
			var fraction:float = percent*.01
			bar._level(i,fraction)
			var polygon:PackedVector2Array = bar.surfaces[i]
			var contained := true
			for point in polygon:
				var local:Vector2 = point-bar.CENTER
				if side*(local.x+local.y)<-.001: contained = false
			check(contained, "liquid stays on its own side of the diagonal")
			check(absf(area(polygon)/volume-fraction)<.004, "resource area matches value")

func test():
	app = Main.new()
	app.test_mode = true
	app.save_folder = "user://tests/skillbar_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]
	root.add_child(app)
	await settle()
	await exercise(false)
	await exercise(true)
	resources()
	app.set_physics_process(false)
	app.sound.stop_all()
	if DisplayServer.get_name() != "headless":
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec() < until: await process_frame
	app.free()
	print("Skill bar checks=",checks," failures=",failures)
	quit(int(failures>0))
