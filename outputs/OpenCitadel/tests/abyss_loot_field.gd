extends "res://tests/abyss_melee.gd"
## Enter through the campaign portal. Skip travel between opponents and force
## one lethal hit and a known percent draw for repeatable pickup/gear checks.
const Loot = preload("res://data/abyss_loot.gd")
const Models = preload("res://scripts/gear_models.gd")
const RunState = preload("res://scripts/run/run.gd")
var graphics := DisplayServer.get_name()!="headless"
var collected:={}

func frames():
	for i in 4:await process_frame

func shot(label:String):
	var dir:=OS.get_environment("AZURE_SHOTS")
	if not graphics or dir.is_empty():return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join("loot-"+label+".png"))==OK,"capture "+label)

func touch(command:String):
	var target:=Rect2()
	for pair in app.ui.actions:
		if pair[1]==command:target=pair[0]
	check(target.size.x>=48. and target.size.y>=48. and Rect2(Vector2.ZERO,app.ui.size).encloses(target),"hit area "+command)
	if not target.has_area():return
	for pressed in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.pressed=pressed
		event.position=target.get_center()
		root.push_input(event,true)
	await frames()

func aim_roll(e:Dictionary):
	var oracle:=RandomNumberGenerator.new()
	var bounds:Array=run.Def.COINS[e.rank]
	for k in 1000:
		oracle.seed=k+1000*collected.size()
		var state:=oracle.state
		oracle.randi_range(bounds[0],bounds[1])
		var roll:=oracle.randi_range(0,99)
		if (e.rank==1 and roll>=60 and roll<70) or (e.rank==0 and roll<15):
			run._loot.state=state
			return
	check(false,"fixture random state")

func equip_and_check(item:Dictionary):
	var slot:String=item.slot
	app.action("bag")
	app.action("select/%d"%d.bag.find(item))
	check(app.item()==item,"bag selection "+item.id)
	app.action("equip")
	check(d.gear.get(slot,{}).get("uid")==item.uid,"worn "+item.id)
	app.action("worn/"+slot)
	app.toast=""
	run.message=""
	await frames()
	if slot in ["weapon","chest"]:
		var sample:=Models.MODELS[item.id].instantiate() as Node
		var mesh=sample.find_children("*","MeshInstance3D",true,false)[0].mesh
		for knight in [hero,app.ui.pack.preview._knight]:
			var mount=knight.weapon if slot=="weapon" else knight.equipment.Chest
			check(mount.visible and mount.get_node("Paint").mesh==mesh,"field / portrait "+item.id)
		sample.free()
	await shot(item.id+"-desktop")
	if slot!="weapon":
		app.action("unequip")
		check(not d.gear.has(slot) and d.bag.has(item),"unequip to free cell "+item.id)
		app.action("select/%d"%d.bag.find(item))
		app.action("equip")
		check(d.gear.get(slot,{}).get("uid")==item.uid,"wear again "+item.id)
	app.back()
	check(app.page()=="","back to field")
	await frames()

func show_drop(at:Vector3):
	var floor_grid=c.abyss.world
	var offset:Vector3=c.flat(app.camera.global_basis.x).normalized()*-1.78
	var stand:=at
	for i in 12:
		var point:Vector3=floor_grid.snap(at+offset.rotated(Vector3.UP,TAU*i/12.))
		if floor_grid.travel(at,point,.34).is_equal_approx(point):
			stand=point
			break
	hero.position=stand+Vector3.UP*.03
	hero.face=c.flat(at-stand).normalized() if at!=stand else Vector3.BACK
	hero.velocity=Vector3.ZERO
	app.world.tick(.4,hero)
	app.follow(0.,true)
	# Wait for the actual death pose and floating damage to finish.
	for f in 85:
		if f%10==0:await physics_frame
		app._physics_process(dt)
		if app.page()=="level":app.action("level/atk")
	app.find_nearby()
	app.toast=""
	run.message=""
	app.ui.queue_redraw()
	await frames()

func full_inventory():
	# Add the other seven mutually exclusive results as inventory fixtures
	# only after verifying the original pickup and the equipment swaps.
	var samples:=["radiant_ore"]
	for pair in Loot.ELITES.values():samples.append(pair[0])
	for id in samples:
		var it=run.trophy(id,1 if id=="radiant_ore" else 2)
		check(run.pickup(run.drop(it,hero.position)),"bonus trophy inventory "+id)
	var distinct:={}
	for it in d.bag+d.gear.values():
		if app.ui.pack.Icons.CAVE.has(it.id):distinct[it.id]=true
	check(distinct.size()==17,"all icons in current inventory")
	app.follow(0.,true)
	app.action("bag")
	app.action("sort")
	app.action("worn/weapon")
	app.toast=""
	run.message=""
	await frames()
	await shot("all-desktop")
	app.back()
	await frames()

func ready_to_play():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	app.set_physics_process(false)
	var roster:={}
	for spawn in d.layout.spawns:
		if not roster.has(spawn.kind):roster[spawn.kind]=spawn.id
	for kind in ["abyss_01","abyss_02","abyss_03","abyss_14"]+Loot.ELITES.keys():
		var e:Dictionary=d.enemies[roster[kind]]
		var expected:String=Loot.ELITES[kind][1] if e.rank==1 else Loot.NORMAL[kind][0]
		d.hp=run.stats().hp
		await approach(e)
		aim_roll(e)
		c._damage_enemy(e,50000.)
		check(e.dead and d.defeated.has(e.id),"kill "+kind)
		while d.pending>0:run.choose("atk")
		var key:=""
		for id in d.objects:
			var obj:Dictionary=d.objects[id]
			if obj.kind=="loot" and not obj.used and obj.item.id==expected:key=id
		check(key!="","drop "+expected)
		if key=="":continue
		var obj:Dictionary=d.objects[key]
		var item:Dictionary=obj.item
		await show_drop(obj.pos)
		check(app.current==key and app.can_pick_up_current(),"reachable "+expected)
		check(app.world._props.has(key) and app.world._props[key].visible,"field prop "+expected)
		await shot(expected+"-ground")
		app.action("use")
		check(d.bag.has(item) and not run.can_pickup(key),"single collect "+expected)
		if not d.bag.has(item):continue
		collected[e.id]=item.uid
		if item.kind=="gear":await equip_and_check(item)
		hero.position=d.layout.spawn
		hero.velocity=Vector3.ZERO
		app.world.tick(.4,hero)
		for frame in 12:app._physics_process(dt)
	check(collected.size()==10,"four common trophies and six legendaries")
	if failures==0:
		await full_inventory()
		app.pad.mobile=true
		if graphics:root.size=Vector2i(1728,800)
		app.ui.refresh_insets()
		app.action("bag")
		app.action("worn/neck")
		app.toast=""
		run.message=""
		await frames()
		await touch("details")
		check(app.ui.pack.expanded_uid==d.gear.neck.uid,"read trait")
		await shot("details-touch")
		await touch("unequip")
		check(not d.gear.has("neck"),"touch remove")
		app.action("select/%d"%d.bag.find_custom(func(it):return it.id=="prism_neck"))
		await frames()
		await touch("equip")
		check(d.gear.has("neck"),"touch wear")
		app.back()
		check(app.save(),"save trip")
		var after:=RunState.new(app.save_folder)
		check(after.restore(),"restore trip")
		var uids:=[]
		for it in after.d.bag+after.d.gear.values():uids.append(it.uid)
		for id in collected:
			check(after.d.defeated.has(id) and uids.count(collected[id])==1 and not after.can_pickup("loot_"+collected[id]),"persistence "+id)
	await finish_checks()
