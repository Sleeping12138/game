extends SceneTree
## Fixed-step behavior and actual rendered UI checks for low and high frame budgets.
var checks=0
var failures=0

func check(valid,label):
	checks+=1
	if not valid:
		failures+=1
		print("FAIL ",label)

func _initialize():
	verify.call_deferred()

# A covered macOS test window may skip all frames while the simulation continues.
# Keep the real post-draw signal for the pause and first-frame assertions.
func _process(dt:float) -> bool:
	if DisplayServer.get_name()!="headless" and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func frames(n):
	for i in n: await process_frame

func verify():
	var budget=preload("res://scripts/frame_budget.gd").new()
	for i in 100:
		budget.observe(125. if i==40 else 16.67)
	check(budget.height()==360,"one isolated slow frame")
	budget.observe(0.)
	for i in 60: budget.observe(25.)
	check(budget.height()==306,"first downshift")
	for i in 170: budget.observe(25.)
	check(budget.height()==270 and budget.changes==2,"bounded minimum")
	for i in 600: budget.observe(16.67)
	check(budget.height()==270,"no rapid rebound")
	budget.observe(0.)
	for i in 1700: budget.observe(16.67)
	check(budget.height()==360 and budget.changes==4,"stable recovery after reset")

	var meter=preload("res://scripts/metrics.gd").new()
	for i in 4:
		for j in 950: meter.track(i)
		meter.track(-1)
	var stats=meter.report()
	for row in stats: check(row[0]==900,"rolling sample cap")
	var app=preload("res://scripts/main.gd").new()
	app.test_mode=true
	app.save_folder="user://mobile_"+str(Time.get_ticks_usec())
	app.pad.mobile=true
	root.add_child(app)
	await frames(12)
	for track in ["battle","explore"]:
		app.sound.theme(track)
		check(app.sound.music.stream==app.sound.clips[track] and app.sound.music.playing,"music "+track)
	app.start(354)
	await frames(8)
	var d=app.run.d
	var hud=app.ui
	var base=hud.actions.duplicate(true)
	var cam=app.camera.size
	var pause_button=Vector2(hud.size.x-hud.margin-225,35)
	check(hud.pick(pause_button)=="pause","pause button")
	app.budget.observe(0.)
	for i in 101: app.adjust_resolution(26.,true)
	await frames(4)
	check(app.viewport.size.y==270 and app.camera.size==cam,"resolution independent of camera")
	check(hud.actions==base and hud.pick(pause_button)=="pause","same touch rectangles")
	check(app.budget.changes==2,"two changes")
	var original=hud._charts[0]
	check(original.mesh.get_surface_count()==1,"mapped geometry")
	var seen=d.seen.size()
	d.pos+=Vector3(.02,0,.01)
	hud.queue_redraw()
	await frames(3)
	check(hud._charts[0].mesh==original.mesh,"same map while moving")
	for t in d.layout.tiles:
		if not d.seen.has(t.id):
			d.seen[t.id]=true
			break
	await frames(3)
	check(d.seen.size()==seen+1 and hud._charts[0].mesh!=original.mesh,"new discovery")
	var count=hud._charts[0].icons.size()
	app.run.drop(app.run.potion("hp"),d.pos)
	await frames(3)
	check(hud._charts[0].icons.size()==count+1,"drop appears on minimap")
	app.push("pause")
	await frames(4)
	var frozen=d.duplicate(true)
	check(app.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"paused rendering")
	await frames(10)
	check(frozen==d,"paused simulation")
	app.back()
	await physics_frame
	await physics_frame
	await frames(4)
	check(app.viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS and d.elapsed>frozen.elapsed,"resume")
	check(app.metrics.entry_ms>0,"entry time recorded")
	const ARMOUR={"legs":"legs","head":"helm","chest":"plate","feet":"boots"}
	for weapon in ["spear","axe","hammer","greatsword","rust","royal"]:
		var outfit={"weapon":{"id":weapon}}
		for slot in ARMOUR:
			outfit[slot]={"id":ARMOUR[slot]}
		app.player.outfit(outfit)
		var mesh=app.player.weapon.get_node("Paint").mesh
		check(mesh.get_surface_count()==1 and app.player.feet.size()==2,"rig "+weapon)
		app.player.outfit({})
		app.player.outfit(outfit)
		check(app.player.weapon.get_node("Paint").mesh==mesh,"cached "+weapon)
	app.sound.stop_all()
	app.set_physics_process(false)
	await create_timer(.35,true,false,true).timeout
	# Allow the audio thread to release samples even with --fixed-fps.
	var drain=Time.get_ticks_msec()+240
	while Time.get_ticks_msec()<drain: await process_frame
	app.free()
	print("Mobile checks=",checks," failures=",failures)
	quit(int(failures>0))
