extends "res://tests/forest_duels.gd"
## End-to-end main scene, stock gear and input. Skip the trek to the arena only.
## FOREST_SHOTS may point to a directory for captures with a graphical driver.
var app
var snaps:={}
var folder:=OS.get_environment("FOREST_SHOTS")
var paused_once:=false

func snap(label:String):
	if folder=="" or snaps.has(label) or DisplayServer.get_name()=="headless": return
	snaps[label]=true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"截图 "+label)

func connect_game():
	hero=app.player
	r=app.run
	d=r.d
	c=app.combat
	map={"boss_at":d.layout.boss}

func drive(e:Dictionary):
	var pad=app.pad
	pad.clear()
	stick.presses.clear()
	var v:=_walk(e)
	if not v.is_zero_approx():
		pad.touch(0,"move",Vector2.ZERO)
		pad.drag(0,Vector2(v.dot(pad.RIGHT),-v.dot(pad.FORWARD))*70.)
	if stick.presses.has("jump"): pad.touch(2,"jump",Vector2.ZERO)
	pad.touch(1,"attack",Vector2.ZERO)

func test():
	app=load("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder=temp
	root.add_child(app)
	await process_frame
	app.action("choose")
	app.start(354)
	connect_game()
	for i in 8: await physics_frame
	check(d.enemies.size()==49 and d.level==1 and d.gear.weapon.id=="rust","主场景原野开局")
	await snap("start")
	var slime:Dictionary=d.enemies.forest_00
	print("Starter ",slime.kind," relative to spawn ",slime.pos-hero.position)
	for i in 560:
		await physics_frame
		if slime.dead or d.hp<=0.: break
		drive(slime)
		if slime.mode=="wind" and slime.age>.27: await snap("slime")
	check(slime.dead and d.kills==1 and d.xp==10,"从出生点步行接战并获得经验")
	app.pad.clear()
	hero.position=d.layout.boss-Z*7.2
	hero.velocity=Vector3.ZERO
	app.world.tick(DT,hero)
	app.follow(0.,true)
	ranged=true
	for i in 5100:
		await physics_frame
		if d.boss_dead or d.hp<=0.: break
		var boss:Dictionary=d.enemies.morgas
		phases[boss.phase]=true
		var a:Dictionary=c.rules.active(boss)
		if a and a.t>.43:
			if not paused_once:
				app.back()
				var saved:Dictionary=d.combat.duplicate(true)
				for j in 5: await physics_frame
				check(app.page()=="pause" and saved==d.combat,"战斗暂停时冻结施法")
				app.start(0,true)
				connect_game()
				check(app.page()=="pause" and saved==d.combat and d.locked and d.kills==1,"主场景续玩恢复首领前摇及战利品")
				app.back()
				paused_once=true
				continue
			if a.t>a.wind*.82 and a.t<a.wind: await snap("wind%d"%a.id)
			if a.id==38 and a.t>a.wind+a.flight+1.55: await snap("return")
			if a.id==35 and a.t>a.wind+.53: await snap("wave")
		drive(boss)
	app.pad.clear()
	check(d.boss_dead and d.hp>0 and d.kills==2 and phases.size()==3 and paused_once,"实景三阶段铁剑击杀")
	print("Real arena skills=",observed.keys()," hero_hp=",d.hp," boss_hp=",d.enemies.morgas.hp," time=",d.elapsed)
	if d.boss_dead:
		while app.page()=="level": app.action("level/atk")
		for i in 270:
			await physics_frame
			var delta:=Combat.flat(d.objects.portal.pos-hero.position)
			app.pad.clear()
			if delta.length()<1.3: break
			var v:=delta.normalized()
			app.pad.touch(0,"move",Vector2.ZERO)
			app.pad.drag(0,Vector2(v.dot(app.pad.RIGHT),-v.dot(app.pad.FORWARD))*70.)
		app.find_nearby()
		check(app.world.active(d.objects.portal) and r.can_exit_floor() and "portal" in app.nearby,"走到已解锁的传送门")
		await snap("victory")
		for i in 6:
			if not app.can_pick_up_current(): break
			app.action("use")
		app.action("use")
		if app.page()=="nearby": app.action("object/portal")
		if app.page()=="portal": app.action("portal")
		check(app.page()=="result" and app.outcome=="portal" and not r.can_continue(),"确认传送结算")
	app.sound.stop_all()
	if DisplayServer.get_name()!="headless":
		var deadline:=Time.get_ticks_msec()+330
		while Time.get_ticks_msec()<deadline: await process_frame
	app.free()
	for i in 4: await process_frame
	print("Forest main scene checks=",checks," failures=",failures)
	quit(1 if failures else 0)
