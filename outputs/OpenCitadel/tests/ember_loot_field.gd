extends "res://tests/ember_transition.gd"
## Live campaign, both portals and disposable saves. Force only the RNG draw,
## lethal hits and travel between sites. The inventory still uses actual UI commands.
const Items=preload("res://data/ember_loot.gd")
const Models=preload("res://scripts/gear_models.gd")
const Landing=preload("res://scripts/world/ember/loot_ground.gd")
const State=preload("res://scripts/run/run.gd")
var graphics:=DisplayServer.get_name()!="headless"
var collected:={}
func frames():
	for i in 4:await process_frame

func shot(label:String):
	var dir:=OS.get_environment("AZURE_SHOTS")
	if not graphics or dir.is_empty():return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join("ember-item-"+label+".png"))==OK,"capture "+label)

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

func settle(n:=5):
	app.toast=""
	app.lasting=0.
	run.message=""
	app.follow(0.,true)
	app.ui.queue_redraw()
	app.draw_once()
	for j in n:await process_frame

func stand(at:Vector3):
	hero.position=c.rules.ground(at)+Vector3.UP*.014
	hero.velocity=Vector3.ZERO
	hero.face=Vector3.BACK
	d.face=hero.face
	d.pos=hero.position
	d.hp=run.stats().hp
	app.world.tick(.45,hero)
	app.find_nearby()
	app.follow(0.,true)
	for j in 2:await physics_frame
	c.tick(dt,false)

func mount_item(it:Dictionary):
	app.action("bag")
	app.action("select/%d"%d.bag.find(it))
	check(app.item()==it,"bag selection "+it.id)
	app.action("equip")
	check(d.gear.get(it.slot,{}).get("uid")==it.uid,"worn "+it.id)
	app.action("worn/"+it.slot)
	await settle()
	if it.slot in ["head","chest","weapon"]:
		var sample:Node=Models.MODELS[it.id].instantiate()
		var mesh=sample.find_children("*","MeshInstance3D",true,false)[0].mesh
		var members=[hero]
		if graphics:members.append(app.ui.pack.preview._knight)
		for knight in members:
			var mount=knight.weapon if it.slot=="weapon" else knight.equipment["Chest" if it.slot=="chest" else "Head"]
			check(mount.visible and mount.get_child_count()==1 and mount.get_node("Paint").mesh==mesh,"outfit "+it.id)
		sample.free()
	if it.slot in ["head","chest","weapon"]:await shot(it.id+"-desktop")
	if it.slot!="weapon":
		app.action("unequip")
		check(not d.gear.has(it.slot) and d.bag.has(it),"unequip "+it.id)
		app.action("select/%d"%d.bag.find(it))
		app.action("equip")
		check(d.gear[it.slot].uid==it.uid,"re-equip "+it.id)
	app.back()
	check(app.page()=="","back")
	await frames()

func collect(id:String):
	while d.pending:run.choose("atk")
	var key:=""
	for k in d.objects:
		if d.objects[k].get("item",{}).get("id")==id:key=k
	check(key!="","drop "+id)
	if key=="":return
	var obj:Dictionary=d.objects[key]
	var it:Dictionary=obj.item
	check(Landing.supported(c,obj.pos),"dry "+id)
	await stand(obj.pos)
	app.world.tick(.55,hero)
	app.find_nearby()
	await settle()
	check(app.current==key and app.can_pick_up_current(),"field pickup "+id+" at "+str(obj.pos)+" actual "+app.current)
	check(app.world._props.has(key) and app.world._props[key].visible,"visible pickup "+id)
	if app.current!=key:return
	app.action("use")
	check(d.bag.has(it) and not run.can_pickup(key),"collect "+id)
	if d.bag.has(it):
		collected[id]=it.uid
		if it.kind=="gear":await mount_item(it)
	await stand(d.layout.spawn)

func test_third():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	# Clear only fixture supplies. Make space for every reward.
	d.bag.clear()
	for i in [1,2,7,11,4,5,17,18,19,20,21,22,23,25]:
		var e:Dictionary=d.enemies["kiln_%02d"%i]
		await stand(e.home+Vector3.RIGHT*.78)
		aim_roll(e)
		var before=d.kills
		c._damage_enemy(e,50000.)
		if i==23:
			check(d.kills==before and d.ember_groups.size()==6,"only one twin")
			continue
		var wanted:String=Items.NORMAL[i] if i<=16 else Items.ELITES[Items.group(i)][1]
		await collect(wanted)
		print("COLLECT ",i," ",wanted,"   ",collected.size())
	check(collected.size()==13 and d.ember_groups.size()==7,"six stacks + seven gear")
	await stand(d.layout.boss+Vector3.RIGHT*2.2)
	var boss=d.enemies.ember_boss
	c._damage_enemy(boss,9999.)
	for j in 96:c.tick(dt,false)
	check(boss.egg and not d.boss_dead and not Items.SWORD in run.profile.unlocks,"egg is not a win")
	var rebirth="--rebirth" in args
	if rebirth:
		boss.hatch=.001
		c.tick(dt,false)
		check(boss.revived,"revive")
		c._damage_enemy(boss,9999.)
	else:
		for j in 3:
			var pin=d.enemies["tail_"+str(j)]
			c._damage_enemy(pin,98.)
			for k in 10:c.tick(dt,false)
			c._damage_enemy(pin,98.)
		c.tick(dt,false)
	check(d.boss_dead and Items.SWORD in run.profile.unlocks and (Items.WHITE in run.profile.unlocks)!=rebirth,"victory rewards")
	await collect(Items.SWORD)
	check(d.gear.weapon.get("white",false)!=rebirth,"flame skin")
	await reload_floor()
	check(run.d.ember_groups.size()==7 and d.gear.weapon.id==Items.SWORD,"save includes ledger and weapon")
	for id in collected:
		var n:=0
		for it in d.bag+d.gear.values():
			if it.uid==collected[id]:n+=1
		check(n==1,"unique restored instance "+id)
	# Complete the display with alternative trophy rolls. No fixture touches a player profile.
	for i in range(d.bag.size()-1,-1,-1):
		if not collected.has(d.bag[i].id):d.bag.remove_at(i)
	for id in Items.TROPHIES:
		if not collected.has(id):
			check(run.pickup(run.drop(run.trophy(id,1 if id=="kiln_ingot" else 2),hero.position)),"alternative "+id)
	var kinds:={}
	for it in d.bag+d.gear.values():
		if app.ui.pack.Icons.EMBER.has(it.id):kinds[it.id]=true
	check(kinds.size()==22,"every icon")
	app.action("bag")
	app.action("sort")
	app.action("worn/weapon")
	await settle(11)
	await shot("inventory")
	if graphics:
		app.pad.mobile=true
		app.ui.refresh_insets()
		await settle()
		await touch("details")
		await settle()
		await shot("inventory-touch")
	app.back()
	app.push("pause")
	app.action("bestiary")
	await settle()
	if graphics:
		await touch("field_note/20")
		await settle()
		await shot("book-touch")
		app.pad.mobile=false
		app.ui.refresh_insets()
		app.action("field_note/24")
		await settle()
		await shot("book")
	app.back()
	app.back()
	check(app.page()=="","return to field")
	print("Ember gear field checks=",checks," failures=",failures," unique=",kinds.size()," rebirth=",rebirth)
	await finish_checks()
