extends "res://tests/crimson_combat.gd"
## Fixed-step visual fixtures in the real court. Damageable units are kept still for close-ups.
const Sites=preload("res://scripts/world/crimson/districts.gd")
const Loot=preload("res://data/crimson_loot.gd")
var target:Dictionary
var last:Vector3
var aim:Vector3
var capture_dir:=OS.get_environment("CRIMSON_SHOTS")

func wear_piece(id:String):
	var item:Dictionary=app.run.make_gear(id,3)
	d.gear[item.slot]=item
	hero.outfit(d.gear)
	return item

func photo(label:String,screen:=false):
	app.lasting=0.
	app.follow(0.,true)
	app.ui.refresh_play()
	app.ui.queue_redraw()
	await frames(4)
	if not graphics or capture_dir.is_empty():return
	await RenderingServer.frame_post_draw
	var buffer=root if screen else app.viewport
	var img:Image=buffer.get_texture().get_image()
	check(img.save_png(capture_dir.path_join(label+".png"))==OK,"save "+label)

func focus():
	hero.position=last
	hero.face=aim
	hero.velocity=Vector3.ZERO
	d.face=aim
	d.pos=last
	c.state.knock=Vector3.ZERO
	target.wait=20.
	target.aggro=false
	target.mode="phase"
	target.recoil=Vector3.ZERO
	c.warrior.cancel()
	tick(2)
	c._sheet.crit=0.

func press_j(heavy:bool):
	c.warrior.pressed=true
	for i in (106 if heavy else 1):
		d.elapsed+=DT
		c.tick(DT,true)
	for i in 70:
		tick()
		if c.state.has("court_waves"):return

func direct(serial:int,basic:=true,heavy:=false):
	var arm=c.warrior.s
	arm.serial=serial
	arm.action=5 if heavy else 1
	arm.slam_step=1 if heavy else 0
	c.weapon_damage(target,1.,basic,1,true,{} if basic else {"hits":0})
	arm.action=0

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	app.start_crimson(354)
	await frames(6)
	bind_game()
	var pc=app.player
	var r=app.run
	check(c.procession and d.enemies.size()==42,"real court")
	for id in ["phoenix_crown","bridal_robe","shade_boots","river_trident"]:
		wear_piece(id)
	for id in Loot.TROPHIES:
		var grade=0 if d.bag.size()<7 else 1 if d.bag.size()<13 else 2
		r._store_item(r.trophy(id,grade))
	pc.outfit(d.gear)
	app.action("bag")
	app.action("select/19")
	await photo("trophies",true)
	check(app.ui.shows("绛离的血泪") and d.bag.size()==20,"trophy inventory")
	app.back()
	d.bag.clear()
	for id in ["shade_boots","bridal_robe","envoy_ring","river_trident","lotus_heart","fate_brush","phoenix_crown","vow_knot","moon_blade"]:
		r._store_item(r.make_gear(id,3))
	app.action("bag")
	app.action("worn/weapon")
	app.ui.pack.expanded_uid=d.gear.weapon.uid
	await photo("weapons",true)
	check(app.ui.shows("水刃"),"trident details")
	app.pad.mobile=true
	if graphics:root.size=Vector2i(1600,760)
	app.ui.refresh_insets()
	await frames(5)
	await touch("select/8")
	await touch("details")
	await photo("touch",true)
	check(app.ui.shows("月牙"),"moon detail")
	app.back()
	app.pad.mobile=false
	if graphics:root.size=Vector2i(1600,900)
	app.ui.refresh_insets()
	app.push("pause")
	app.action("bestiary")
	app.action("field_note/19")
	await photo("guide",true)
	check(app.ui.shows("镇河三叉戟") and app.ui.shows("夜叉獠牙"),"guide")
	app.back()
	app.back()
	app.set_zoom(.56)
	target=d.enemies.crimson_16
	for e in d.enemies.values():
		e.mode="phase"
		e.wait=95.
	await visit(target,4.65)
	var axis:=Sites.RIGHT.rotated(Vector3.UP,.16)
	var at:Vector3=target.home+axis*4.88
	if c.rules.dry(c.rules.ground(at)):
		pc.position=c.rules.ground(at)+Vector3.UP*.012
		pc.face=-axis
		app.world.tick(.4,pc)
		app.follow(0.,true)
	target.face=-pc.face
	target.max_hp=10000.
	target.hp=10000.
	last=pc.position
	aim=pc.face
	focus()
	await photo("outfit")
	press_j(true)
	check(c.state.has("court_waves"),"charge on court")
	tick(13)
	await photo("trident")
	tick(55)
	wear_piece("fate_brush")
	focus()
	for i in 4:direct(40+i)
	tick(30)
	await photo("seal")
	direct(45,true,true)
	tick(7)
	await photo("detonate")
	tick(45)
	var blade=wear_piece("moon_blade")
	focus()
	for i in 5:direct(50+i)
	c.warrior.s.serial=54
	press_j(false)
	check(c.state.has("court_waves"),"moon on court")
	tick(13)
	await photo("moon")
	tick(55)
	wear_piece("river_trident")
	wear_piece("envoy_ring")
	wear_piece("lotus_heart")
	focus()
	for i in 5:direct(70+i)
	tick(30)
	await photo("lotus")
	direct(76,false)
	tick(10)
	await photo("ring")
	tick(40)
	wear_piece("vow_knot")
	focus()
	direct(77)
	tick(16)
	await photo("tether")
	var close:Vector3=target.pos-aim*.5
	close.y=app.world.ground(close)
	pc.position=close
	tick()
	d.roll_cd=1.10
	pc.position=target.pos+aim*.22
	tick()
	d.roll_cd=.5
	pc.position=target.pos+aim*1.85
	tick(15)
	await photo("shade")
	tick(23)
	await photo("rush")
	tick(22)
	focus()
	d.hp=4.
	r.hurt(400.,true)
	tick(16)
	await photo("robe")
	tick(46)
	await photo("crown")
	check(d.choices.has("court_robe") and r.blood_moon(),"robe on court")
	d.hp=r.stats().hp
	pc.position=d.objects.forge.pos+Sites.NEAR*1.49+Sites.RIGHT*1.53
	pc.position.y=app.world.ground(pc.position)
	pc.velocity=Vector3.ZERO
	d.pos=pc.position
	app.world.tick(.4,pc)
	app.follow(0.,true)
	app.find_nearby()
	app.interact("forge")
	check(app.page()=="forge","open smith")
	await photo("smith_wait",true)
	check(not app.ui.actions.any(func(v):return v[1]=="court_reforge"),"disabled locked")
	for k in Loot.ELITES:d.defeated[k]=true
	while d.bag.size()<20:r._store_item(r.potion("hp"))
	await photo("smith_full",true)
	check(not app.ui.actions.any(func(v):return v[1]=="court_reforge") and app.ui.shows("腾出"),"full")
	d.bag.pop_back()
	app.pad.mobile=true
	app.ui.refresh_insets()
	await photo("smith",true)
	var money:int=d.gold
	await touch("court_reforge")
	check(d.bag.size()==20 and d.gold==money and d.bag.back().quality==3 and app.item()==d.bag.back(),"claim item")
	app.action("court_reforge")
	await photo("smith_done",true)
	check(d.bag.size()==20 and not app.ui.actions.any(func(v):return v[1]=="court_reforge"),"disabled claimed")
	await touch("back")
	check(app.page()=="","smith returns to combat")
	await close_game()
	print("Crimson wardrobe checks=",checks," failures=",failed)
	quit(int(failed>0))
