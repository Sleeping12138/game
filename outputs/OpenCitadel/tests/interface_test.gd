extends SceneTree
## Executed against a real window because it locates rendered button rectangles.
var app
var fails=0
var checks=0
var dir="user://interface_"+str(Time.get_ticks_usec())
func _initialize(): test.call_deferred()
func check(valid,desc):
	checks+=1
	if not valid:
		fails+=1
		print("FAIL ",desc," page=",app.page()," near=",app.nearby)
func boot():
	app=load("res://scripts/main.gd").new()
	app.test_mode=true
	app.save_folder=dir
	root.add_child(app)
func wait_frames(n=3):
	for i in n: await process_frame
func location(cmd):
	for pair in app.ui.actions:
		if pair[1]==cmd: return pair[0].get_center()
	return Vector2(-100,-100)
func finger(i,p,press=true):
	var input=InputEventScreenTouch.new()
	input.index=i
	input.pressed=press
	input.position=p
	root.push_input(input,true)
func click(cmd):
	await wait_frames(2)
	var p=location(cmd)
	check(p.x>=0,"missing HUD button "+cmd)
	if p.x>=0:
		finger(4,p)
		finger(4,p,false)
func key(code,press=true):
	var input=InputEventKey.new()
	input.pressed=press
	input.keycode=code
	root.push_input(input,true)
func tap(code):
	key(code)
	key(code,false)
func approach(id):
	var o=app.run.d.objects[id]
	app.player.position=o.pos+Vector3(0,.06,-1.65)
	app.player.velocity=Vector3.ZERO
	await wait_frames(8)
func visit(id):
	await approach(id)
	tap(KEY_E)
	if app.page()=="nearby": await click("object/"+id)
	check(app.page()==app.run.d.objects[id].kind,"interact "+id)
func chest_marked(id):
	var point=app.ui.map_xy(app.run.d.objects[id].pos)
	for icon in app.ui._chart_icons(Vector2.ZERO,1.,true):
		if icon[2]=="chest" and icon[0].is_equal_approx(point): return true
	return false
func stop():
	app.set_physics_process(false)
	app.sound.stop_all()
	# The audio mixer drains in wall time, even in accelerated fixed-fps tests.
	if DisplayServer.get_name()!="headless":
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until: await process_frame
	app.free()
func test():
	boot()
	await click("settings")
	await click("key/attack")
	tap(KEY_K)
	check(app.conflict=="jump","key conflict")
	await click("swap")
	check(app.pad.keys.attack==KEY_K and app.pad.keys.jump==KEY_J,"swap")
	await click("key/left")
	tap(KEY_ESCAPE)
	check(app.waiting=="" and app.page()=="settings","cancel")
	await stop()
	boot()
	check(app.pad.keys.attack==KEY_K and app.pad.keys.jump==KEY_J,"settings reload")
	await click("settings")
	await click("defaults")
	check(app.pad.keys.jump==KEY_K and app.pad.keys.ult==KEY_SPACE,"reset K jump / Space ultimate")
	await click("back")
	await click("choose")
	await wait_frames()
	check(app.page()=="choose" and location("fixture").x<0 and location("new").x>=0,"only random adventure on selection page")
	# Reproduce a normal roll with both optional sites and a skill book in each variant.
	# The game still chooses the seed and handles the actual button press.
	seed(221)
	await click("new")
	await wait_frames()
	check(app.live and app.run.d.seed==983186714 and app.pad.keys.attack==KEY_J,"random adventure")
	print("Interface world seed=",app.run.d.seed," tiles=",app.run.d.layout.tiles.size())
	var d=app.run.d
	var run=app.run
	check(not chest_marked("oath_0") and not chest_marked("oath_1") and not chest_marked("oath_2"),"fog hides all field chests")
	tap(KEY_J)
	await wait_frames(4)
	check(app.combat.swing>0,"J single")
	await wait_frames(64)
	check(app.combat.swing<0 and d.energy==0,"no repeating tap")
	app.pad.mobile=true
	await wait_frames()
	finger(1,Vector2(118,582))
	var drag=InputEventScreenDrag.new()
	drag.index=1
	drag.position=Vector2(119,485)
	root.push_input(drag,true)
	finger(2,location("attack"))
	finger(3,location("jump"))
	await wait_frames(16)
	check(d.pos.y>.8 and d.pos.z>.5 and app.combat.swing>0,"three touch")
	tap(KEY_M)
	check(app.pad.fingers.is_empty() and app.page()=="map","fingers reset")
	var saved=d.duplicate(true)
	await wait_frames(25)
	check(saved==d,"map freeze")
	tap(KEY_M)
	app.pad.mobile=false
	await wait_frames(60)
	check(not app.pad.active("attack"),"released")
	run.earn(1200)
	await visit("shop")
	await click("refresh")
	check(d.refreshes==1 and d.gold==1200,"free")
	await wait_frames()
	var pos=location("refresh")
	finger(3,pos)
	finger(4,pos)
	finger(3,pos,false)
	finger(4,pos,false)
	check(d.refreshes==2 and d.gold==1175,"dual refresh one purchase")
	await click("buy")
	check(d.bag.size()==1 and d.stock.size()==5,"purchase")
	await click("back")
	await visit("forge")
	await click("forge")
	check(d.gear.weapon.level==1,"forge worn")
	await click("back")
	await visit("master")
	var before_study: int = d.gold
	await click("master_select/wave")
	check(d.skills.is_empty() and d.gold==before_study, "preview costs nothing")
	await click("master_learn/wave")
	check(d.skills.size()==1 and d.skills[0].id=="wave" and d.gold==before_study-80,"study at master")
	await click("back")
	await visit("altar")
	var hp=d.hp
	await click("back")
	check(hp==d.hp and d.passives.is_empty(),"refuse altar")
	await visit("altar")
	var deal=d.objects.altar.offer
	await click("altar")
	check(deal.cost=="hp" and deal.reward!="feather" and d.objects.altar.used and d.hp==hp-deal.amount,"altar")
	await approach("oath_0")
	check(location("use").x<0,"no chest hint")
	app.toast=""
	tap(KEY_E)
	await wait_frames(3)
	check(app.page()=="" and app.toast.contains("E") and app.toast.contains("1.3") and not d.objects.oath_0.used,"tap explains hold without opening")
	key(KEY_E)
	await wait_frames(20)
	key(KEY_E,false)
	await approach("oath_1")
	check(chest_marked("oath_0") and chest_marked("oath_1"),"separate markers after exploration")
	var before_open=d.gold
	var elapsed=d.elapsed
	key(KEY_E)
	await wait_frames(72)
	check(not d.objects.oath_1.used and d.gold==before_open and app.page()=="","hold must be continuous")
	await wait_frames(12)
	check(d.elapsed>elapsed and d.gold>before_open and app.toast=="" and app.page()=="" and location("use").x<0,"hold opens silently during play")
	check(d.objects.oath_1.used and not d.objects.oath_0.used and not d.objects.oath_2.used,"only the opened chest is consumed")
	check(chest_marked("oath_0") and not chest_marked("oath_1"),"only the opened marker disappears")
	key(KEY_E,false)
	await wait_frames()
	check(location("use").x>=0,"ordinary loot interaction returns after release")
	var bag_before=d.bag.size()
	tap(KEY_E)
	check(app.page()=="" and d.bag.size()==bag_before+1 and d.bag.back().kind=="book" and d.bag.back().id=="wave" and d.skills[0].level==1,"E stores a matching book without upgrading")
	tap(KEY_TAB)
	await click("select/"+str(bag_before))
	await click("learn")
	check(app.page()=="skills" and d.skills[0].level==1 and d.bag.size()==bag_before+1,"free manual preview")
	await click("upgrade/book/wave/0/1")
	await click("back")
	check(d.skills.size()==1 and d.skills[0].level==2 and d.bag.size()==bag_before,"upgrade from bag")
	tap(KEY_TAB)
	tap(KEY_U)
	await wait_frames(6)
	check(d.mp<40 and d.skills[0].cd>0,"cast")
	tap(KEY_TAB)
	var state=d.duplicate(true)
	await wait_frames(20)
	check(state==d and app.page()=="bag","bag freeze")
	tap(KEY_TAB)
	while d.bag.size()<run.Def.BAG_SIZE: d.bag.append(run.potion("hp"))
	var old=d.gear.weapon.uid
	var id=run.drop(run.make_gear("spear",2),d.pos)
	tap(KEY_E)
	if app.page()=="nearby": await click("object/"+id)
	await click("wear")
	await click("back")
	check(d.gear.weapon.uid==old and not d.objects[id].used,"cancel full swap")
	await click("wear")
	await click("replace")
	check(d.gear.weapon.id=="spear" and d.bag.size()==run.Def.BAG_SIZE and not d.objects["loot_"+old].used,"replace full swap")
	run.give_xp(53)
	await wait_frames()
	check(d.pending==2 and app.page()=="level","two level")
	state=d.duplicate(true)
	await wait_frames(18)
	check(state==d,"level freeze")
	app.save()
	await stop()
	boot()
	await click("continue")
	check(app.page()=="pause" and app.run.d.pending==2 and app.run.d.gear.weapon.id=="spear" and app.run.d.refreshes==2,"resume")
	for chest_id in ["oath_0","oath_1","oath_2"]:
		check(app.run.d.objects[chest_id]==d.objects[chest_id],"preserve field chest on resume "+chest_id)
	await click("back")
	var initial_atk:float=app.run.d.base.atk
	await click("level/atk")
	await click("level/atk")
	check(app.run.d.base.atk==initial_atk+6 and app.page()=="","repeat growth")
	await wait_frames(12)
	app.test_mode=false
	key(KEY_J)
	app._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	app.test_mode=true
	check(app.page()=="pause" and not app.pad.active("attack"),"background")
	await click("metrics")
	# Resuming near a hostile camp may put every collected sample in combat.
	check(app.readings.any(func(row): return not row.is_empty()),"meter")
	await click("back")
	await click("back")
	app.run.hurt(500,true)
	await wait_frames(10)
	check(app.page()=="result" and not app.run.can_continue(),"death")
	check(app.showing_defeat() and app.ui.actions.is_empty(),"fall before result panel")
	for i in 90:
		if not app.showing_defeat(): break
		await physics_frame
	check(not app.showing_defeat(),"death animation finished")
	await click("next")
	await click("new")
	check(app.run.d.level==1 and app.run.d.gold==0 and app.run.d.bag.is_empty() and app.run.d.run_id!=d.run_id and app.run.d.seed>=1000,"restart")
	await wait_frames(8)
	tap(KEY_SPACE)
	await wait_frames(6)
	check(app.player.is_on_floor() and app.run.d.ult==0,"Space cannot jump or activate without energy")
	app.run.d.energy=100
	tap(KEY_K)
	await wait_frames(10)
	check(app.player.position.y>.5 and app.run.d.energy==100 and app.run.d.ult==0,"K jumps without spending energy")
	await wait_frames(60)
	tap(KEY_SPACE)
	await wait_frames(6)
	check(app.player.is_on_floor() and app.run.d.ult>5.0 and app.run.d.ult<=5.2 and app.combat.arts.id==16 and app.run.d.energy==0,"Space activates storm without jumping")
	await stop()
	print("Interface checks=",checks," failures=",fails)
	quit(1 if fails>0 else 0)
