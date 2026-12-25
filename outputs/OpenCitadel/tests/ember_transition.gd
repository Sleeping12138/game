extends "res://tests/abyss_melee.gd"
## Exercise the three campaign gates and test disk rollback.
class FailedSave:
	extends "res://scripts/run/store.gd"
	var reject_floor:=3
	func write(slot:String,record:Dictionary)->bool:
		if slot=="run" and record.floor==reject_floor:return false
		return super.write(slot,record)

func visit_portal():
	hero.position=d.objects.portal.pos
	hero.velocity=Vector3.ZERO
	app.world.tick(.03,hero)
	app.find_nearby()
	app.interact("portal")
	check(app.page()=="portal","confirmation appears on floor "+str(d.floor))

func ready_to_play():
	app.set_physics_process(false)
	d.locked=true
	d.enemies.abyss_boss.dead=true
	check(run.kill("abyss_boss","abyss_23",2,d.layout.boss,1.),"mine cleared")
	while d.pending:run.choose("atk")
	var snapshot:=d.duplicate(true)
	check(not run.descend_to_ember(func(_s):return false) and run.d==snapshot,"reject empty destination")
	visit_portal()
	var store=run._store
	run._store=FailedSave.new(folder.get_current_dir())
	app.action("portal")
	check(run.d.floor==2 and run.can_exit_floor() and app.page()=="portal","rolled back write")
	run._store=store
	app.action("portal")
	bind_floor()
	if not d.layout.get("ember_encounters",false) or not c.ember:
		check(false,"transition error "+run.message)
		await finish_checks()
		return
	check(d.floor==3 and d.enemies.size()==49 and c.ember!=null and not d.locked,"foundry populated")
	check(not d.boss_dead and not d.objects.has("portal") and d.defeated.is_empty() and not run.can_exit_floor(),"closed gate")
	for k in ["level","run_id","hp","mp","gold","gear","skills","base","passives","bag","seed","kills","energy"]:
		check(d[k]==snapshot[k],"preserve "+k)
	check(d.pos==d.layout.spawn and d.pos==hero.position and run.profile.active.floor==3 and d.mine_clear.kills==d.kills,"anchor")
	app.action("portal")
	check(app.live and run.profile.history.is_empty(),"stale entry confirmation rejected")
	await test_third()

func reload_floor(expected:=3):
	var from_foundry:bool=app._preview_floor==3
	check(app.save(),"saving combat")
	app.sound.stop_all()
	app.free()
	await process_frame
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=folder.get_current_dir()
	root.add_child(app)
	await process_frame
	if from_foundry:
		app.ember_combat_preview=true
		app.start_ember(seed_value)
	else:
		app.action("continue")
	bind_floor()
	app.set_physics_process(false)
	check(app.page()=="pause" and d.floor==expected and app.live,"restore floor "+str(expected))
	app.back()

func test_third():
	hero.position=d.layout.boss+Vector3(0,0,-2.3)
	app.world.tick(.54,hero)
	c.tick(dt,false)
	c._damage_enemy(d.enemies.ember_boss,9999.)
	for j in 96:c.tick(dt,false)
	c._damage_enemy(d.enemies.tail_1,100.)
	var hatch:float=d.enemies.ember_boss.hatch
	await reload_floor()
	check(d.locked and d.enemies.tail_1.hp==1 and d.enemies.ember_boss.egg and d.enemies.ember_boss.hatch==hatch,"same egg and health")
	for j in 45:c.tick(dt,false)
	check(d.enemies.ember_boss.hatch<hatch and c.actors.has("tail_2") and c.actors.ember_boss.model.other.visible,"restored countdown")
	for j in 3:
		var feather=d.enemies["tail_"+str(j)]
		c._damage_enemy(feather,100.)
		for k in 10:c.tick(dt,false)
		if not feather.dead:c._damage_enemy(feather,100.)
	c.tick(dt,false)
	check(d.boss_dead and not d.locked and d.objects.has("portal"),"cleared")
	while d.pending>0:run.choose("atk")
	await reload_floor()
	check(run.can_exit_floor() and not c.actors.has("ember_boss"),"saved open gate")
	await enter_fourth()

func enter_fourth():
	var snapshot:=d.duplicate(true)
	d.defeated.erase("ember_boss")
	check(not run.can_exit_floor(),"gate requires recorded foundry boss defeat")
	d.defeated.ember_boss=snapshot.defeated.ember_boss
	d.pending=1
	check(not run.can_exit_floor(),"finish pending growth before leaving")
	d.pending=0
	var loot_state:int=run._loot.state
	check(not run.end_run("portal") and not run.advance_floor(),"no early settlement or generic exit")
	check(not run.descend_to_crimson(func(s):return World.prepare_crimson(s,false)),"map-only destination rejected")
	check(is_same(run.d,d) and d==snapshot and run._loot.state==loot_state,"failed generation restores scene and loot")
	run.message=""
	visit_portal()
	await check_prompt()
	app.back()
	check(app.live and app.page()=="" and d.floor==3 and run.can_exit_floor(),"cancel leaves gate usable")
	visit_portal()
	hero.position=d.layout.spawn
	app.action("portal")
	check(app.page()=="portal" and d.floor==3,"moved out of reach")
	hero.position=d.objects.portal.pos
	var store=run._store
	var failure:=FailedSave.new(folder.get_current_dir())
	failure.reject_floor=4
	run._store=failure
	app.action("portal")
	check(is_same(run.d,d) and app.page()=="portal" and run.can_exit_floor(),"failed write keeps live third floor")
	check(run._loot.state==loot_state and run.profile.active.floor==3 and store.latest("run").floor==3,"third checkpoint untouched")
	run._store=store
	await confirm_gate()
	bind_floor()
	if d.floor!=4 or not app.live:
		check(false,"transition to fourth failed "+run.message)
		await finish_checks()
		return
	check(d.layout.get("procession")==1 and c.procession and d.enemies.size()==42 and d.enemies.has("crimson_boss") and not d.enemies.has("crimson_06"),"42 court encounters")
	check(not d.locked and not d.boss_dead and not d.objects.has("portal") and d.defeated.is_empty() and not run.can_exit_floor(),"fresh court")
	for k in ["run_id","seed","level","xp","hp","mp","elapsed","earned","spent","blood","gear","skills","skill_points","gold","kills","base","passives","bag","energy","growth_ranks"]:
		check(d[k]==snapshot[k],"court preserves "+k)
	for k in ["forest_clear","mine_clear"]:
		check(d.get(k)==snapshot.get(k),"court keeps prior clear records "+k)
	check(not d.has("ember_drawbridge") and d.ember_clear.kills==d.kills and d.ember_clear.flawless==snapshot.flawless,"floor boundary")
	check(d.pos==d.layout.spawn and d.pos==hero.position and d.safe_pos==d.pos and run.profile.active.floor==4,"court arrival")
	app.action("portal")
	check(app.live and run.profile.history.is_empty() and not run.end_run("portal"),"nothing settled after crossing")
	await check_fourth()

func check_prompt():
	pass

func confirm_gate():
	app.action("portal")

func check_fourth():
	print("Ember transition checks=",checks," errors=",failures)
	await finish_checks()
