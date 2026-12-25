extends SceneTree
## godot --headless --fixed-fps 60 -s tests/azure_transition.gd
## Uses the production portal command and two isolated directories. The
## actual boss fight and approach are covered separately by forest_play.
const Main := preload("res://scenes/main.tscn")
const Run := preload("res://scripts/run/run.gd")
var checks := 0
var failures := 0
var app
var campaign := DirAccess.create_temp("dusk_descent")
var preview := DirAccess.create_temp("dusk_azure")
var graphics := DisplayServer.get_name()!="headless"

class FullDisk:
	extends "res://scripts/run/store.gd"
	func write(slot: String, record: Dictionary) -> bool:
		if slot=="run" and record.floor==2: return false
		return super.write(slot,record)

func _initialize():
	test.call_deferred()

func _process(dt: float) -> bool:
	if graphics and not DisplayServer.window_can_draw():
		RenderingServer.force_draw(false,dt)
	return false

func check(ok: bool, label: String):
	checks+=1
	if not ok:
		failures+=1
		printerr("FAIL ",label)

func boot(folder: DirAccess):
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=folder.get_current_dir()
	root.add_child(app)
	await process_frame

func close_game():
	app.set_physics_process(false)
	app.sound.stop_all()
	if graphics:
		var until:=Time.get_ticks_msec()+350
		while Time.get_ticks_msec()<until: await process_frame
	app.free()
	await process_frame

func test():
	await boot(campaign)
	app.start(354)
	for i in 6: await physics_frame
	app.set_physics_process(false)
	var run=app.run
	var d: Dictionary=run.d
	check(d.floor==1 and d.enemies.has("morgas") and d.objects.has("portal"),"forest start")
	app.action("portal")
	check(run.d.floor==1 and not run.can_exit_floor(),"closed gate")
	run.earn(311)
	check(run.study("spin") and run.grant_passive("echo"),"ability setup")
	d.bag.append(run.potion("hp"))
	run.give_xp(170)
	d.flawless=true
	d.enemies.morgas.dead=true
	var gate: Vector3=d.objects.portal.pos
	check(run.kill("morgas","morgas",2,gate,1.) and d.angel,"forest clear")
	check(not run.can_exit_floor() and d.pending>0,"pending level")
	while d.pending>0: run.choose("atk")
	if d.objects.has("letter"): run.read_letter("letter")
	run.refresh()
	d.hp-=5.
	d.combat.poison=2
	d.combat.web=.25
	d.roll_cd=.3
	var before: Dictionary={}
	for key in ["run_id","seed","level","kills","hp","mp","xp","gold","base","elapsed","energy","gear","skills","skill_points","passives","bag","growth_ranks"]:
		before[key]=d[key]
	app.player.position=gate
	app.world.tick(.02,app.player)
	app.find_nearby()
	app.interact("portal")
	check(app.page()=="portal","confirmation appears")
	app.back()
	check(run.d.floor==1 and app.page()=="" and run.can_exit_floor(),"cancel leaves portal intact")
	app.interact("portal")
	app.player.position+=Vector3.RIGHT*7.
	app.action("portal")
	check(app.page()=="portal" and run.d.floor==1,"out of reach confirmation rejected")
	app.player.position=gate
	check(app.save(),"first-floor checkpoint")
	var live_store=run._store
	var loot:int=run._loot.state
	check(not run.descend_to_azure(func(_s): return false) and is_same(run.d,d) and run._loot.state==loot,"generation failure preserves forest")
	run._store=FullDisk.new(campaign.get_current_dir())
	app.action("portal")
	check(is_same(d,run.d) and app.page()=="portal" and run.can_exit_floor(),"write failure keeps live forest")
	check(run._loot.state==loot and run.profile.active.floor==1,"write failure preserves loot and floor")
	var reload:=Run.new(campaign.get_current_dir())
	check(reload.restore() and reload.d.floor==1 and reload.can_exit_floor(),"write failure keeps previous save usable")
	run._store=live_store
	app.action("portal")
	check(app.page()=="" and app.live and run.d.floor==2 and run.d.layout.get("biome")=="azure","arrived")
	if run.d.floor==2:
		for key in before:
			check(run.d[key]==before[key],"carried "+key)
		var v: Dictionary=run.d
		check(v.combat.poison==0 and v.combat.web==0. and v.roll_cd==0. and v.motion==Vector3.ZERO,"combat reset")
		check(v.pos==v.layout.spawn and v.safe_pos==v.pos and app.player.position==v.pos,"new anchor")
		check(not v.locked and not v.boss_dead and not v.angel and not v.flawless and v.forest_clear.flawless,"floor state reset")
		check(v.refreshes==0 and v.choices.is_empty() and v.defeated.is_empty() and not v.objects.has("portal"),"stock and objects reset")
		check(run.profile.history.is_empty() and not run.can_exit_floor() and not run.advance_floor(),"no settlement or third floor")
		var seats:int=v.layout.spawns.size()
		check(v.layout.get("abyss",false) and v.enemies.size()==seats and seats>=22,"campaign roster")
		check(v.enemies.has("abyss_boss") and not v.enemies.has("morgas"),"heart replaces the stag")
		check(app.combat.spawn_enemy("stray","morgas",v.pos).is_empty() and v.enemies.size()==seats,"no manual forest spawn")
		app.action("portal")
		check(run.d.floor==2 and run.d.run_id==d.run_id,"stale confirmation ignored")
		check(run.saving.get_connections().size()==2 and run.saving.is_connected(app.combat.arts.snapshot)
			and run.saving.is_connected(app.combat.abyss.snapshot),"only current skill and mine snapshots attached")
		check(run._store.latest("run").floor==2 and run.profile.active.floor==2,"both slots committed to cavern")
		var backup: Dictionary=run._store._decode(run._store._payload(campaign.get_current_dir().path_join("run.sav.bak")))
		check(backup.get("floor")==2 and backup.layout==v.layout,"first backup cannot return to forest")
		app.set_physics_process(true)
		for i in 14: await physics_frame
		check(v.hp==before.hp and v.enemies.size()==seats and app.combat.aggro_count==0,"no poison or attacks on arrival")
		var seen: Dictionary=v.seen.duplicate()
		var location: Vector3=app.player.position
		var stats: Dictionary=run.profile.duplicate(true)
		check("无伤守望" in stats.achievements and stats.active.floor==2,"permanent rewards and floor saved")
		check(app.save(),"save in cavern")
		await close_game()
		await boot(campaign)
		app.action("continue")
		run=app.run
		check(app.page()=="pause" and run.d.pos==location and run.d.seen==seen,"restored paused")
		check(run.d.floor==2 and run.d.layout==v.layout and run.d.enemies.keys()==v.enemies.keys(),"exact map and population on disk")
		check(run.profile.unlocks==stats.unlocks and run.profile.achievements==stats.achievements,"permanent inventory")
		app.back()
		run.hurt(9999.,true)
		for i in 3: await physics_frame
		check(not run.can_continue() and app.page()=="result" and run.profile.history.size()==1,"death ends once")
		check(not run.profile.history.is_empty() and run.profile.history.front().floor==2 and run.profile.history.front().forest_clear.flawless,"first clear retained in final history")
		app.action("next")
		app.start(354)
		check(run.d.floor==1 and run.d.run_id!=d.run_id and run.d.level==1 and run.d.enemies.has("morgas"),"fresh forest")
	await close_game()
	await boot(preview)
	app.start_azure(145)
	var fresh:Dictionary=app.run.d
	check(fresh.floor==2 and fresh.seed==145 and fresh.level==1 and not fresh.has("forest_clear"),"isolated preview")
	check(app.run.profile.achievements.is_empty() and fresh.enemies.is_empty(),"preview no rewards")
	await close_game()
	await boot(preview)
	app.start_azure(145)
	check(app.page()=="pause" and app.run.d.run_id==fresh.run_id,"repeat preview resumes")
	check(Run.new(campaign.get_current_dir()).profile.active.floor==1,"independent profiles")
	await close_game()
	print("Azure transition checks=",checks," failures=",failures)
	quit(1 if failures else 0)
