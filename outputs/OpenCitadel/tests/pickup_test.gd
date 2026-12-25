extends SceneTree
## Exercise the actual input and HUD using a separate save directory.
const Run=preload("res://scripts/run/run.gd")
var app
var checks=0
var fails=0

func _initialize(): test.call_deferred()

func check(ok,desc):
	checks+=1
	if not ok:
		fails+=1
		print("FAIL ",desc," page=",app.page()," near=",app.nearby)

func frames(n=3):
	for i in n: await process_frame

func key(code,press=true,echo=false):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=press
	e.echo=echo
	root.push_input(e,true)

func tap(code):
	key(code)
	key(code,false)

func touch(cmd):
	await frames()
	for pair in app.ui.actions:
		if pair[1]!=cmd: continue
		var p=pair[0].get_center()
		for press in [true,false]:
			var e=InputEventScreenTouch.new()
			e.index=3
			e.position=p
			e.pressed=press
			root.push_input(e,true)
		return
	check(false,"missing button "+cmd)

func markers():
	var count=0
	for icon in app.ui._charts[0].get("icons",[]):
		if icon[2]=="loot": count+=1
	return count

func chest_holds():
	var hold_ticks:=roundi(1.3*Engine.physics_ticks_per_second)
	var d=app.run.d
	app.player.position=Vector3.ZERO
	app.player.velocity=Vector3.ZERO
	var a={"kind":"chest","group":"first","pos":Vector3.LEFT,"used":false,"guards":["forest_00"]}
	var b={"kind":"chest","group":"second","pos":Vector3.LEFT*2.,"used":false}
	d.objects.first=a
	d.objects.second=b
	await frames(10)
	app.toast=""
	var gold=d.gold
	key(KEY_E)
	await frames(hold_ticks+6)
	key(KEY_E,false)
	check(not a.used and not b.used and app.page()=="" and app.toast.contains("1 名守军"),"guarded chest reports remaining defenders and does not open a neighbour")
	a.guards.clear()
	key(KEY_E)
	await frames(18)
	app.player.position=Vector3.RIGHT*2.
	await frames(2)
	app.player.position=Vector3.ZERO
	await frames(hold_ticks+6)
	key(KEY_E,false)
	check(not a.used and d.gold==gold,"leaving cancels the hold even after returning")
	key(KEY_E)
	await frames(18)
	tap(KEY_M)
	tap(KEY_M)
	await frames(hold_ticks+6)
	key(KEY_E,false)
	check(not a.used and app.page()=="","map cancels chest input")
	app.pad.bind({"use":KEY_F})
	tap(KEY_F)
	await frames(2)
	check(not a.used and app.toast.contains("F") and app.toast.contains("1.3"),"short press names the rebound key")
	key(KEY_F)
	await frames(hold_ticks-1)
	check(not a.used and d.gold==gold,"chest stays closed before 1.3 seconds")
	await frames(1)
	check(a.used,"chest opens at 1.3 seconds")
	await frames(hold_ticks+6)
	key(KEY_F,false)
	check(a.used and not b.used and d.gold>gold and app.toast=="","one rebound hold opens exactly one chest")
	var saved=Run.new(app.save_folder)
	check(saved.restore() and saved.d.objects.first.used and not saved.d.objects.second.used and saved.d.gold==d.gold,"chest saved immediately")
	app.pad.bind({})
	app.pad.mobile=true
	app.player.position=b.pos+Vector3.FORWARD*.4
	app.follow(0,true)
	await frames(10)
	var finger=InputEventScreenTouch.new()
	finger.index=3
	finger.position=app.camera.unproject_position(b.pos+Vector3.UP*.5)*app.ui.size/Vector2(app.viewport.size)
	finger.pressed=true
	root.push_input(finger,true)
	await frames(18)
	var drag=InputEventScreenDrag.new()
	drag.index=3
	drag.position=finger.position+Vector2.RIGHT*150.
	root.push_input(drag,true)
	await frames(hold_ticks)
	check(not b.used and app.toast.contains("按住宝箱"),"dragging away cancels with touch instructions")
	finger.pressed=false
	root.push_input(finger,true)
	finger.pressed=true
	root.push_input(finger,true)
	await frames(hold_ticks-1)
	check(not b.used,"touch hold also requires 1.3 seconds")
	await frames(1)
	finger.pressed=false
	root.push_input(finger,true)
	check(b.used and app.page()=="" and app.toast=="","direct touch hold opens without a prompt")
	app.pad.mobile=false
	var third={"kind":"chest","group":"third","pos":app.player.position+Vector3.RIGHT,"used":false}
	d.objects.third=third
	var drop=app.run.drop(app.run.potion("hp"),app.player.position)
	check(d.bag.size()==Run.Def.BAG_SIZE,"full bag fixture")
	key(KEY_E)
	await frames(hold_ticks+1)
	key(KEY_E,false)
	check(third.used and app.page()=="" and not d.objects[drop].used,"a closer drop cannot block a chest when the bag is full")

func test():
	app=preload("res://scripts/main.gd").new()
	app.test_mode=true
	app.save_folder="user://pickup_test_"+str(Time.get_ticks_usec())
	root.add_child(app)
	await frames()
	app.start(1160081582)
	var run=app.run
	var d=run.d
	app.player.position=d.objects.tablet.pos+Vector3.LEFT*.2
	await frames(12)
	var weapon=d.gear.weapon.uid
	var origin=d.pos
	var book=run.drop(run.book("wave"),origin+Vector3.LEFT*1.6)
	var spear=run.drop(run.make_gear("spear",2),origin+Vector3.LEFT*.6)
	var potion=run.drop(run.potion("hp"),origin+Vector3.LEFT*1.1)
	d.hp=60
	await frames(12)
	check(app.nearby.front()=="tablet" and app.current==spear and app.can_pick_up_current(),"nearest loot takes priority over closer facility")
	var before=markers()
	check(before>=3 and app.world._props.has(spear),"drops on minimap and ground")
	var elapsed=d.elapsed
	key(KEY_J)
	key(KEY_E)
	check(app.page()=="" and d.bag.size()==1 and d.bag[0].id=="spear" and d.gear.weapon.uid==weapon,"one key stores without equipping")
	check(app.pad.active("attack") and app.current==potion,"held attack and next target")
	key(KEY_E,true,true)
	key(KEY_E)
	key(KEY_E,false)
	check(d.bag.size()==1,"ignore repeat until release")
	var saved=Run.new(app.save_folder)
	check(saved.restore() and saved.d.bag==d.bag and saved.d.objects[spear].used and not saved.d.objects[spear].has("item") and not saved.d.objects[book].used,"immediate save without ground duplicates")
	await frames()
	key(KEY_J,false)
	check(d.elapsed>elapsed and app.combat.swing>0 and app.toast.contains(run.name_of(d.bag[0])),"combat continues with pickup notice")
	check(markers()==before-1 and not app.world._props.has(spear),"remove minimap marker and model")
	tap(KEY_E)
	check(app.page()=="" and d.bag.size()==2 and d.bag.back().id=="hp" and d.hp==60,"second press stores potion without drinking")
	tap(KEY_TAB)
	tap(KEY_E)
	app.action("use")
	check(app.page()=="bag" and not d.objects[book].used,"no pickup behind menus")
	tap(KEY_TAB)
	app.pad.mobile=true
	await touch("use")
	check(app.page()=="" and d.skills.is_empty() and d.bag.size()==3 and d.bag.back().id=="wave","touch stores book without studying")
	await frames()
	check(markers()==before-3 and app.current=="tablet","all drops removed and facility promoted")
	await touch("use")
	check(app.page()=="tablet","facility reachable after pickup")
	tap(KEY_ESCAPE)
	app.pad.mobile=false
	var high=run.drop(run.potion("hp"),origin+Vector3.UP*1.9)
	var far=run.drop(run.potion("hp"),origin+Vector3.FORWARD*2.6)
	var near=run.drop(run.potion("mp"),origin+Vector3.LEFT*.8)
	var seen=d.seen
	d.seen={}
	tap(KEY_E)
	check(app.nearby.is_empty() and not d.objects[near].used,"fog guard")
	d.seen=seen
	check(not d.locked,"free exploration")
	app.find_nearby()
	check(high not in app.nearby and far not in app.nearby and near in app.nearby,"height and distance guards")
	app.pad.bind({"use":KEY_F})
	tap(KEY_E)
	check(not d.objects[near].used,"original key disabled after rebind")
	tap(KEY_F)
	check(d.objects[near].used and d.bag.size()==4 and d.bag.back().id=="mp","rebound key collects")
	app.pad.bind({})
	while d.bag.size()<Run.Def.BAG_SIZE-1: d.bag.append(run.potion("hp"))
	var final_item=run.drop(run.potion("mp"),origin+Vector3.LEFT*.3)
	var next_item=run.drop(run.book("spin"),origin+Vector3.LEFT*1.1)
	tap(KEY_E)
	check(d.bag.size()==Run.Def.BAG_SIZE and d.objects[final_item].used and not d.objects[next_item].used and not app.can_pick_up_current(),"last slot then stop")
	tap(KEY_E)
	check(app.page()=="nearby" and not d.objects[next_item].used,"full bag preserves choice")
	await touch("object/tablet")
	check(app.page()=="tablet","facility accessible with full bag and loot")
	tap(KEY_ESCAPE)
	tap(KEY_E)
	await touch("object/"+next_item)
	check(app.page()=="loot" and app.current==next_item,"full bag opens selected item")
	await touch("back")
	check(app.page()=="" and not d.objects[next_item].used and d.skills.is_empty(),"decline leaves book")
	app.player.position=origin+Vector3.LEFT*2.3
	tap(KEY_E)
	check(app.page()=="loot" and app.current==next_item,"full bag single item")
	await touch("study")
	check(app.page()=="loot" and not d.objects[next_item].used and d.skills.is_empty(),"book cannot bypass the master")
	await touch("back")
	run.earn(55)
	check(run.study("spin"), "master can teach when bag is full")
	tap(KEY_E)
	await touch("study")
	check(app.page()=="skills" and not d.objects[next_item].used and app.manual_count("spin")==1,"full bag previews a ground manual without consuming it")
	await touch("branch/1")
	await touch("upgrade/book/spin/1/1")
	check(d.objects[next_item].used and d.skills.size()==1 and d.skills[0].id=="spin" and d.skills[0].level==2 and d.bag.size()==Run.Def.BAG_SIZE,"confirmed ground upgrade with a full bag")
	await touch("back")
	check(app.page()=="","return to field after using the ground manual")
	await chest_holds()
	app.sound.stop_all()
	await create_timer(.32,true,false,true).timeout
	app.free()
	print("Pickup checks=",checks," failures=",fails)
	quit(1 if fails else 0)
