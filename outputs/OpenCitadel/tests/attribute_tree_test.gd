extends SceneTree
## godot --headless --fixed-fps 60 -s tests/attribute_tree_test.gd
## Remove --headless and set TREE_SHOTS to an existing directory for screenshots.
## Uses an isolated temporary save, the main scene and viewport input dispatch.
const Main := preload("res://scenes/main.tscn")
const TreeUI := preload("res://scripts/ui/attribute_tree.gd")
const STEPS := {"hp":10., "mp":5., "atk":3., "def":2., "haste":.05, "crit":.03, "mult":.1, "luck":2.}
var app
var checks := 0
var failures := 0
var completed := false
var graphics := DisplayServer.get_name() != "headless"
var temp := DirAccess.create_temp("dusk_attribute_tree")

func _initialize():
	run_test.call_deferred()

func _process(dt: float) -> bool:
	if graphics and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",label," on ",app.page() if is_instance_valid(app) else "boot")

func frames(n := 3):
	for i in n: await process_frame

func boot():
	app = Main.instantiate()
	app.test_mode = true
	app.save_folder = temp.get_current_dir()
	root.add_child(app)
	await frames()

func close_game():
	app.set_physics_process(false)
	app.sound.stop_all()
	if graphics:
		var end := Time.get_ticks_msec()+360
		while Time.get_ticks_msec()<end: await process_frame
	app.free()
	await process_frame

func shot(tag: String):
	if not graphics or OS.get_environment("TREE_SHOTS").is_empty(): return
	await RenderingServer.frame_post_draw
	var dest := OS.get_environment("TREE_SHOTS").path_join(tag+".png")
	check(root.get_texture().get_image().save_png(dest)==OK,"capture "+tag)

func bounds(cmd: String) -> Rect2:
	for pair in app.ui.actions:
		if pair[1]==cmd: return pair[0]
	return Rect2()

func cells(key: String) -> PackedVector2Array:
	return TreeUI.cells(key,app.ui.size,app.ui.margin)

func point(at: Vector2, finger := 0):
	for down in [true,false]:
		var event
		if app.pad.mobile:
			event = InputEventScreenTouch.new()
			event.index = finger
		else:
			event = InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.pressed = down
		root.push_input(event,true)

func tap(cmd: String):
	var box := bounds(cmd)
	check(box.has_area() and app.ui.pick(box.get_center())==cmd,"click "+cmd)
	if box.has_area(): point(box.get_center())
	await frames()

func key(code: Key, echo := false):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.echo = echo and down
		event.pressed = down
		root.push_input(event,true)
	await frames()

func verify_board(tag: String):
	var viewport := Rect2(Vector2.ZERO,app.ui.size)
	check(app.page()=="level" and app.ui.actions.size()==8,tag+" exactly eight choices")
	check(not bounds("level/speed").has_area(),tag+" no speed action")
	var targets: Array[Rect2] = []
	var drawn := {}
	for stat in STEPS:
		var cmd := "level/"+str(stat)
		var target := bounds(cmd)
		check(target.has_area() and viewport.encloses(target),tag+" contained "+stat)
		if app.pad.mobile:
			check(target.size.x>=48 and target.size.y>=48,tag+" touch size "+stat)
		for other in targets:
			check(not target.intersects(other),tag+" no hit overlap "+stat)
		targets.append(target)
		var path := cells(stat)
		check(path.size()>1,tag+" path "+stat)
		var current := mini(app.run.growth_rank(stat),path.size()-1)
		for i in path.size():
			var p := path[i]
			check(viewport.has_point(p) and not drawn.has(p),tag+" distinct path cell "+stat)
			drawn[p]=true
			check(app.ui.pick(p)==(cmd if i==current else ""),tag+" only next node spends "+stat+" #"+str(i))
	print("Board ",tag," ",app.ui.size," nodes=",drawn.size()," actions=",app.ui.actions.size()," remaining=",app.run.d.pending)

func layout(tag: String, physical: Vector2i, mobile: bool):
	app.pad.mobile=mobile
	root.size=physical
	# The headless window cannot resize on some platforms. Reproduce the
	# logical canvas size produced by the project's expand stretch policy.
	var logical := Vector2(physical)*maxf(1280./physical.x,720./physical.y)
	if not graphics:
		root.content_scale_aspect=Window.CONTENT_SCALE_ASPECT_IGNORE
		root.content_scale_size=Vector2i(logical.round())
	app.ui.refresh_insets()
	await frames(5)
	check(app.ui.size.distance_to(logical)<3.,tag+" layout size")
	verify_board(tag)
	await shot(tag)

func inspect_stats():
	await key(KEY_C)
	check(app.page()=="stats" and app.run.STATS.has("speed"),"C keeps actual speed in stats")
	var link := bounds("growth_view")
	check(bounds("skills").has_area() and not link.intersects(bounds("skills")),"attribute and skill entries do not overlap")
	await shot("stats")
	var before: Dictionary=app.run.d.base.duplicate()
	await tap("growth_view")
	check(app.page()=="growth_view" and bounds("back").has_area(),"stats opens read-only tree")
	for action in app.ui.actions:
		check(not action[1].begins_with("level/"),"no read-only spend action")
	if not cells("atk").is_empty(): point(cells("atk")[0])
	await frames()
	check(app.page()=="growth_view" and app.run.d.base==before and app.run.d.pending==0,"read-only click cannot spend")
	await shot("stats-tree")
	await tap("back")
	check(app.page()=="stats","back returns to stats")
	await key(KEY_C)
	check(app.page()=="","C closes stats")

func spend(stat: String):
	var d: Dictionary=app.run.d
	var remaining: int=d.pending
	var rank: int=app.run.growth_rank(stat)
	var expected: Dictionary=d.base.duplicate()
	expected[stat]+=STEPS[stat]
	await tap("level/"+stat)
	check(d.base==expected and d.pending==remaining-1 and app.run.growth_rank(stat)==rank+1,"one point "+stat)
	check(app.page()==("level" if remaining>1 else ""),"page after "+stat)

func exercise():
	await boot()
	check(app.page()=="menu" and not app.resumable,"fresh menu")
	await tap("choose")
	seed(221)
	await tap("new")
	check(app.live and app.page()=="" and app.run.d.level==1,"real new adventure")
	if not app.live: return
	var d: Dictionary=app.run.d
	var session: String=d.run_id
	var attack_button:=bounds("attack").get_center()
	app.run.give_xp(540) # Sum of costs from level 1 through level 10.
	await frames(5)
	check(d.level==10 and d.pending==9 and app.page()=="level","multiple levels queued")
	if app.page()!="level":return
	var skill_points: int=d.skill_points
	# All eight targets are closest to the hub before any point is spent.
	await layout("touch-new",Vector2i(1280,720),true)
	var hold:=InputEventScreenTouch.new()
	hold.position=bounds("level/atk").get_center()
	hold.pressed=true
	root.push_input(hold,true)
	await frames()
	check(app.ui.growth_focus=="atk" and d.pending==9,"hold previews without spending")
	await shot("touch-preview")
	point(bounds("level/hp").get_center(),1)
	await key(KEY_ENTER)
	check(app.ui.growth_focus=="atk" and d.pending==9,"second finger and confirm cannot interrupt preview")
	var drag:=InputEventScreenDrag.new()
	drag.position=Vector2(2,2)
	root.push_input(drag,true)
	hold.pressed=false
	root.push_input(hold,true)
	await frames()
	check(app.ui.growth_focus=="" and d.pending==9,"drag away then release over original tile cancels")
	hold.pressed=true
	root.push_input(hold,true)
	hold.pressed=false
	hold.canceled=true
	root.push_input(hold,true)
	await frames()
	check(app.ui.growth_focus=="" and d.pending==9,"OS cancellation does not spend")
	await layout("desktop-new",Vector2i(1280,720),false)
	var frozen: Dictionary=d.duplicate(true)
	for code in [KEY_ENTER,KEY_ESCAPE,KEY_J,KEY_W,KEY_C]: await key(code)
	check(app.ui.growth_focus=="" and d.pending==9,"unfocused confirm does not spend")
	if app.ui.pick(attack_button)=="": point(attack_button)
	point(Vector2(2,2))
	if cells("atk").size()>1: point(cells("atk")[-1])
	app.action("level/speed")
	await frames(6)
	check(d==frozen and app.page()=="level","frozen combat, invisible HUD, dark cell, edge and speed rejection")
	check(not app.pad.active("attack") and app.pad.move()==Vector3.ZERO,"no combat input leak")
	var target:=bounds("level/hp").get_center()
	point(target)
	point(target,1) # A second press before redraw must not spend again.
	await frames()
	check(d.pending==8 and d.base.hp==frozen.base.hp+10. and d.hp==frozen.hp,"same frame spends only once and does not heal")
	point(target)
	await frames()
	check(d.pending==8 and app.ui.pick(target)=="","previous node inactive")
	await key(KEY_RIGHT)
	check(app.ui.growth_focus=="atk","right focuses first clockwise branch")
	await key(KEY_TAB)
	check(app.ui.growth_focus=="haste" and app.page()=="level","Tab advances without opening backpack")
	await key(KEY_LEFT)
	check(app.ui.growth_focus=="atk","left reverses focus")
	await key(KEY_TAB,true)
	await key(KEY_ENTER,true)
	check(app.ui.growth_focus=="atk" and d.pending==8,"key repeat neither moves nor spends")
	await key(KEY_ENTER)
	check(d.pending==7 and d.base.atk==frozen.base.atk+3. and app.run.growth_rank("atk")==1,"Enter spends focused point")
	for stat in ["mp","def","haste","crit","hp","atk"]: await spend(stat)
	check(d.pending==1 and d.base.atk==12. and d.skill_points==skill_points,"eight upgrades preserve separate skill points")
	verify_board("desktop")
	await shot("desktop")
	# Enter touch mode through a tap on the non-interactive header.
	app.pad.mobile=true
	point(Vector2(2,2))
	await layout("touch-4x3",Vector2i(1024,768),true)
	await layout("touch-wide",Vector2i(1728,800),true)
	var saved: Dictionary=d.base.duplicate()
	check(app.save(),"save with a pending point")
	await close_game()
	await boot()
	await tap("continue")
	check(app.run.d.run_id==session and app.page()=="pause" and app.run.d.base==saved and app.run.d.pending==1,"saved hero paused at resume")
	app.action("level/atk")
	check(app.run.d.pending==1 and app.page()=="pause","reject hidden command while paused")
	await tap("back")
	check(app.page()=="level" and app.run.growth_rank("hp")==2 and app.run.growth_rank("atk")==2,"resume restores branch positions")
	await layout("touch",Vector2i(1280,720),true)
	await spend("luck")
	check(app.pad.fingers.is_empty() and app.pad.move()==Vector3.ZERO and not app.pad.active("attack"),"touch does not move or attack")
	app.pad.mobile=false
	await frames()
	await inspect_stats()
	await key(KEY_ESCAPE)
	await tap("home")
	check(app.page()=="menu" and app.resumable,"pause saves and returns to menu")
	await tap("continue")
	await tap("back")
	check(app.page()=="" and app.run.growth_rank("luck")==1 and app.run.d.pending==0,"no repeated level after final save")
	# Fill a mix of branches with actual XP and UI selections. The centre
	# level must agree with the number of paid and pending point allocations.
	var spread: Array[String]=[]
	for stat in STEPS:
		var n:=floori(cells(stat).size()*.62)-int(app.run.growth_rank(stat))
		for i in n: spread.append(stat)
	for i in spread.size()+1: app.run.give_xp(app.run.need_xp())
	await frames()
	for stat in spread: await spend(stat)
	check(app.run.d.pending==1 and app.run.d.level==11+spread.size(),"balanced late-game progression")
	verify_board("balanced")
	await shot("balanced")
	await key(KEY_RIGHT)
	await shot("balanced-focus")
	await spend("hp")
	# Repeatedly select one attribute past the end of its visible path.
	var start_rank: int=app.run.growth_rank("mult")
	var count:=cells("mult").size()+2-start_rank
	for i in count: app.run.give_xp(app.run.need_xp())
	await frames()
	for i in count:
		if i==count-1:
			verify_board("extended")
			await shot("extended")
		await spend("mult")
	check(app.run.growth_rank("mult")==start_rank+count and app.run.d.base.speed==frozen.base.speed,"no new cap or incidental speed gain")
	completed=true

func run_test():
	if graphics: DisplayServer.window_set_input_event_callback(Callable())
	if temp:
		await exercise()
		if is_instance_valid(app): await close_game()
	check(completed,"all scenarios reached")
	print("Attribute tree checks=",checks," failures=",failures)
	quit(int(failures>0))
