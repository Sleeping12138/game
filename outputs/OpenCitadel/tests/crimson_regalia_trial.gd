extends SceneTree
## Optional disposable loadout. Never append these items on the ordinary adventure path.
const Main=preload("res://scenes/main.tscn")
const Loot=preload("res://data/crimson_loot.gd")
const Arts=preload("res://scripts/warrior_skills/book.gd")
var sandbox:=DirAccess.create_temp("duskkeep_regalia")
var app
var check_only:=DisplayServer.get_name()=="headless" or "--check" in OS.get_cmdline_user_args()

func _initialize():
	boot.call_deferred()

func boot():
	if not sandbox:
		push_error("无法创建试玩存档")
		quit(1)
		return
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=sandbox.get_current_dir()
	root.add_child(app)
	await process_frame
	app.start_crimson(354)
	var r=app.run
	var d:Dictionary=r.d
	if not app.live or not Loot.active(d) or app.save_folder!=sandbox.get_current_dir():
		quit(1)
		return
	var old=r._loot.state
	for id in ["river_trident","phoenix_crown","bridal_robe","shade_boots","envoy_ring","vow_knot"]:
		var part:Dictionary=r.make_gear(id,3)
		d.gear[part.slot]=part
	for id in ["fate_brush","moon_blade","lotus_heart"]:r._store_item(r.make_gear(id,3))
	r._loot.state=old
	for id in [10,1]:
		d.gold=r.SKILLS[Arts.IDS[id]].price
		r.study(Arts.IDS[id])
	d.hp=r.stats().hp
	d.mp=r.stats().mp
	app.player.outfit(d.gear)
	app.set_zoom(.71)
	app.action("bag")
	app.action("worn/weapon")
	app.ui.pack.expanded_uid=d.gear.weapon.uid
	app.save()
	if not check_only:return
	for i in 10:await process_frame
	var ok:bool=app.page()=="bag" and d.enemies.size()==42 and d.gear.size()==6 and d.bag.size()==3 and d.skills.size()==2
	for i in 3:
		var item=d.bag[i]
		app.action("select/"+str(i))
		app.action("equip")
		ok=ok and d.gear[item.slot].id==item.id
	app.back()
	ok=ok and app.page()=="" and app.save()
	print("Regalia test launch OK=",ok," enemies=",d.enemies.size()," slots=",d.gear.size()," spare=",d.bag.size())
	app.set_physics_process(false)
	app.sound.stop_all()
	for i in 6:await process_frame
	app.free()
	quit(int(not ok))
