extends SceneTree
## Drive the real HUD and input pipeline. No player save is touched.
const Main = preload("res://scripts/main.gd")
var app
var hud
var pack
var d
var failures := 0
var checks := 0
var folder := "user://tests/bag_ui_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()]

func _initialize():
	test.call_deferred()

func check(valid,desc):
	checks+=1
	if not valid:
		failures+=1
		print("FAIL ",desc," page=",app.page())

func settle(n=3):
	for i in n: await process_frame

func key(code):
	for pressed in [true,false]:
		var event=InputEventKey.new()
		event.keycode=code
		event.pressed=pressed
		root.push_input(event,true)
	await settle()

func target(cmd):
	for pair in hud.actions:
		if pair[1]==cmd: return pair[0].get_center()
	check(false,"no visible action "+cmd)
	return Vector2(-1,-1)

func press(pos,down,touch=false,right=false,cancel=false):
	var e
	if touch:
		e=InputEventScreenTouch.new()
		e.index=5
	else:
		e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=pos
	e.canceled=cancel
	root.push_input(e,true)

func click(pos,touch=false,right=false):
	press(pos,true,touch,right)
	press(pos,false,touch,right)
	await settle()

func drag(from,to,touch=false,cancel=false):
	press(from,true,touch)
	await settle()
	var e
	if touch:
		e=InputEventScreenDrag.new()
		e.index=5
	else:
		e=InputEventMouseMotion.new()
		e.button_mask=MOUSE_BUTTON_MASK_LEFT
	e.position=to
	root.push_input(e,true)
	await settle()
	check(pack.dragging,"drag starts")
	press(to,false,touch,false,cancel)
	await settle()
	check(not pack.holding(),"pointer released")

func at(i):
	return pack.cells[i].get_center()

func item_at(i):
	var index=app.run.bag_grid()[i]
	return {} if index<0 else d.bag[index]

func test():
	app=Main.new()
	app.test_mode=true
	app.save_folder=folder
	root.add_child(app)
	await settle(6)
	app.start(42127)
	await settle()
	hud=app.ui
	pack=hud.pack
	var r=app.run
	d=r.d
	d.hp=32.
	d.mp=10.
	for it in [r.make_gear("helm",1),r.make_gear("axe",3),r.book("wave"),r.potion("hp"),r.potion("hp"),r.potion("mp"),r.make_gear("plate",2)]:
		r.pickup(r.drop(it,d.pos))
	await key(KEY_TAB)
	check(app.page()=="bag" and app.selected==-1,"Tab opens stats")
	check(pack.cells.size()==20 and pack.slots.size()==8 and is_instance_valid(pack.preview),"grid and live preview")
	var snapshot=d.duplicate(true)
	await settle(10)
	check(snapshot==d,"preview does not advance gameplay")
	await click(at(1))
	check(app.source=="bag" and app.item().id=="axe","left click selects")
	await click(target("details"))
	check(pack.expanded_uid==app.item().uid,"read affixes and lore")
	await click(target("details"))
	check(pack.expanded_uid.is_empty(),"compare again")
	await drag(at(0),at(19))
	check(item_at(0).is_empty() and item_at(19).id=="helm","mouse to empty cell")
	await drag(at(1),at(2))
	check(item_at(1).id=="wave" and item_at(2).id=="axe","mouse occupied swap")
	await drag(at(2),pack.slots.head.get_center())
	check(d.gear.weapon.id=="rust" and not d.gear.has("head"),"wrong slot rejected")
	await drag(at(2),target("worn/weapon"))
	check(d.gear.weapon.id=="axe" and item_at(2).id=="rust","drag weapon")
	await click(at(19),false,true)
	check(d.gear.head.id=="helm" and item_at(19).is_empty(),"right click equips")
	await drag(at(6),pack.portrait.get_center())
	check(d.gear.chest.id=="plate","drag onto hero")
	var old=d.bag.duplicate(true)
	await drag(at(1),Vector2(10,10))
	await drag(at(1),at(14),false,true)
	check(d.bag==old and d.skills.is_empty(),"outside and canceled drops do nothing")
	app.pad.mobile=true
	await drag(target("worn/head"),at(17),true)
	check(not d.gear.has("head") and item_at(17).id=="helm","touch unequip")
	await drag(at(17),at(14),true)
	check(item_at(14).id=="helm" and item_at(17).is_empty(),"touch move")
	var restored=Main.Run.new(folder)
	check(restored.restore() and restored.bag_grid()==r.bag_grid() and restored.d.gear==d.gear,"persist after drag")
	await click(at(1),true)
	await click(target("learn"),true)
	check(d.skills.is_empty() and item_at(1).id=="wave","keep book until skill learned")
	d.gold+=r.SKILLS.wave.price
	check(r.study("wave"),"learn from master")
	await click(at(1),true)
	await click(target("learn"),true)
	check(app.page()=="skills" and d.skills[0].level==1 and item_at(1).id=="wave","preview from cell")
	await click(target("upgrade/book/wave/0/1"),true)
	await click(target("back"),true)
	check(d.skills.size()==1 and d.skills[0].level==2 and item_at(1).is_empty(),"upgrade from cell")
	await click(target("skill_info/0"),true)
	check(app.source=="skill" and d.skills[0].cd==0,"inspect shortcut without casting")
	await click(pack.portrait.get_center(),true)
	check(app.selected==-1 and app.source=="bag","back to stats")
	var hp=d.hp
	var keep=item_at(3).uid
	await click(at(4),true)
	await click(target("drink"),true)
	check(item_at(3).uid==keep and item_at(4).is_empty() and d.hp>hp,"drink selected instance")
	await click(target("hp"),true)
	check(r.potion_count("hp")==1 and item_at(3).uid==keep,"bottom shortcut respects cooldown")
	await key(KEY_TAB)
	for i in ceili(Main.Run.Nightmare.POTION_DELAY * Engine.physics_ticks_per_second) + 5: await physics_frame
	await key(KEY_TAB)
	await click(target("hp"),true)
	check(r.potion_count("hp")==0,"bottom potion shortcut")
	await key(KEY_2)
	check(r.potion_count("mp")==0,"keyboard potion shortcut")
	await click(at(2),true)
	var dropped=app.item().uid
	await click(target("discard"),true)
	check(app.page()=="discard" and pack.preview==null,"confirmation only for discard")
	await click(target("back"),true)
	check(app.page()=="bag" and item_at(2).uid==dropped,"cancel keeps item")
	await click(target("discard"),true)
	await click(target("drop"),true)
	check(app.page()=="bag" and item_at(2).is_empty() and not d.objects["loot_"+dropped].used,"confirmed drop")
	await click(target("sort"),true)
	check(item_at(0).id=="helm" and app.selected==-1,"sort compacts")
	press(at(0),true,true)
	await key(KEY_TAB)
	check(app.page()=="" and not pack.holding() and pack.preview==null,"close with held item")
	press(at(0),false,true)
	await key(KEY_E)
	check(item_at(1).uid==dropped and app.page()=="","recover dropped item with E")
	await key(KEY_TAB)
	await click(target("back"),true)
	check(app.page()=="" and pack.preview==null,"close with X")
	app.set_physics_process(false)
	app.sound.stop_all()
	await create_timer(.35,true,false,true).timeout
	app.free()
	var dir=DirAccess.open(folder)
	if dir:
		for f in dir.get_files(): dir.remove(f)
		DirAccess.remove_absolute(folder)
	print("Bag UI checks=",checks," failures=",failures)
	quit(1 if failures else 0)
