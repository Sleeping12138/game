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
	d.locked=true
	tap(KEY_E)
	check(app.nearby.is_empty() and not d.objects[near].used,"arena guard")
	d.locked=false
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
	check(app.page()=="" and d.objects[next_item].used and d.skills.size()==1 and d.skills[0].id=="spin" and d.bag.size()==Run.Def.BAG_SIZE,"full bag direct study")
	app.sound.stop_all()
	await create_timer(.32,true,false,true).timeout
	app.free()
	print("Pickup checks=",checks," failures=",fails)
	quit(1 if fails else 0)
