extends SceneTree
## Exercises the official scene, HUD and master in a private user://tests save.
## Set WARRIOR_UI_SHOTS to an existing directory for optional rendered captures.
const Main=preload("res://scripts/main.gd")
const Arts=preload("res://scripts/warrior_skills/book.gd")
const Icons=preload("res://scripts/ui/bag_icons.gd")
var app
var checks:=0
var failures:=0

func _initialize(): test.call_deferred()

func check(ok,label):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label," page ",app.page())

func settle():
	for n in 3: await process_frame

func shot(name:String):
	if DisplayServer.get_name()=="headless" or not OS.has_environment("WARRIOR_UI_SHOTS"):return
	await RenderingServer.frame_post_draw
	var out:=OS.get_environment("WARRIOR_UI_SHOTS").path_join(name+".png")
	check(root.get_texture().get_image().save_png(out)==OK,name)

func bounds(cmd:String)->Rect2:
	for b in app.ui.actions:
		if b[1]==cmd:return b[0]
	return Rect2()

func tap(cmd:String):
	var r:=bounds(cmd)
	check(r.has_area() and app.ui.pick(r.get_center())==cmd and Rect2(Vector2.ZERO,app.ui.size).encloses(r),cmd)
	if not r.has_area():return
	for value in [true,false]:
		var event
		if app.pad.mobile:
			event=InputEventScreenTouch.new()
			event.index=1
		else:
			event=InputEventMouseButton.new()
			event.button_index=MOUSE_BUTTON_LEFT
		event.position=r.get_center()
		event.pressed=value
		root.push_input(event,true)
	await settle()

func key(code):
	for pressed in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=pressed
		root.push_input(event,true)
	await settle()

func bindings():
	var pad=app.pad
	var legacy=pad.DEFAULT.duplicate()
	legacy.erase("s4")
	legacy.stats=KEY_P
	legacy.roll=KEY_C
	pad.bind(legacy)
	check(pad.keys.s4==KEY_P and pad.keys.roll==KEY_C and pad.keys.stats not in [KEY_P,KEY_C],"migrate P without replacing C remap")
	legacy.stats=KEY_R
	legacy.map=KEY_P
	pad.bind(legacy)
	check(pad.keys.s4!=KEY_P and pad.keys.map==KEY_P,"preserve P remap")
	var assigned:={}
	for code in pad.keys.values(): assigned[code]=true
	check(assigned.size()==pad.keys.size(),"unique shortcuts")
	var mapped=pad.keys.duplicate()
	pad.bind(mapped)
	check(pad.keys==mapped,"four-slot rebind round trip")
	pad.bind({})
	check(pad.keys.s4==KEY_P and pad.keys.stats==KEY_C,"default fourth and stats shortcuts")

func exercise(mobile:bool):
	app.pad.mobile=mobile
	app.start(354)
	await settle()
	var d=app.run.d
	var p=app.player
	var spawn:Vector3=p.position
	check(d.objects.has("master"),"master spawned")
	p.position=d.objects.master.pos+Vector3(1.15,0,0)
	await settle()
	app.find_nearby()
	app.ui.queue_redraw()
	await settle()
	if mobile: await tap("use")
	else: await key(KEY_E)
	if app.page()=="nearby": await tap("object/master")
	check(app.page()=="master","master proximity interaction")
	if app.page()!="master":return
	d.gold=0
	for i in range(1,Arts.U):
		var id:String=Arts.IDS[i]
		await tap("master_select/"+id)
		check(app.ui.master_id==id and not bounds("master_learn/"+id).has_area(),"unaffordable "+id)
		check(Icons.icon(id)!=Icons.icon("?") and Icons.icon("skill_"+id)!=Icons.icon("?"),"unique icon "+id)
	d.gold=500
	var expected:=500
	for id in ["blink","arc","blood","triple"]:
		expected-=int(app.run.SKILLS[id].price)
		await tap("master_select/"+id)
		if id=="triple" and not mobile: await shot("master")
		await tap("master_learn/"+id)
		check(d.skills.back().id==id and d.gold==expected,"correct price and slot "+id)
		check(not bounds("master_learn/"+id).has_area(),"no duplicate "+id)
	await tap("master_select/spin")
	check(not bounds("master_learn/spin").has_area() and d.skills.size()==4,"fifth skill locked")
	await tap("back")
	d.energy=100
	p.position=spawn
	p.velocity=Vector3.ZERO
	d.bag.append(app.run.book("triple"))
	await settle()
	await shot("touch" if mobile else "desktop")
	await tap("bag")
	await tap("skill_info/3")
	check(app.source=="skill" and app.selected==3 and d.mp==app.run.stats().mp,"fourth shortcut inspection")
	if not mobile: await shot("bag")
	await tap("back")
	if mobile:await tap("s4")
	else:await key(KEY_P)
	var a=app.combat.arts
	check(a.id==15 and a.chain==1,"fourth input casts")
	for tick in 32:
		if a.duration-a.t<.19: break
		await physics_frame
	if not mobile: await shot("rhythm")
	if mobile:await tap("s4")
	else:await key(KEY_P)
	check(a.pending>0 or a.chain==2,"second strike queued")
	if not mobile:
		await key(KEY_C)
		check(app.page()=="stats","C opens stats")
		await shot("stats")
		await tap("back")

func labels():
	for i in range(1,Arts.U):
		for shape in [Vector2i(316,18),Vector2i(308,16)]:
			var copy:String=app.ui.Master.skill_text(app.ui_font,Arts.HINT[i],shape.x,shape.y)
			var lines:=copy.split("\n")
			var fits:bool=lines.size()<=3 and "".join(lines)==Arts.HINT[i]
			for line in lines:
				fits=fits and app.ui_font.get_string_size(line,0,-1,shape.y).x<=shape.x and line.right(1) in ["。","，"]
			check(fits,"complete skill clauses "+str(i))

func test():
	app=Main.new()
	app.save_folder="user://tests/warrior_ui_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	app.test_mode=true
	root.add_child(app)
	await settle()
	bindings()
	labels()
	await exercise(false)
	await exercise(true)
	app.set_physics_process(false)
	app.sound.stop_all()
	# Let the audio mixer release the last WAV playbacks, as in movement_test.
	await create_timer(.32,true,false,true).timeout
	app.free()
	print("Warrior UI checks=",checks," failures=",failures)
	quit(int(failures>0))
