extends "res://tests/abyss_melee.gd"
## Resolve the three phases through the production blade, learned skills,
## consumption, status and health paths. Only travel to the arena is skipped.
func ready_to_play():
	app.set_physics_process(false)
	var boss:Dictionary=d.enemies.abyss_boss
	var before:int=d.kills
	await approach(boss)
	var feedback=app.world._landscape.feedback
	var stages:={}
	var pad=app.pad
	var stepped:=0
	for frame in 4200:
		if boss.dead or not app.live:break
		phases[boss.phase]=true
		if app.stop<=0.:
			for finger in [2,3,4]:pad.release(finger)
			if d.hp<=run.stats().hp-run.potion_amount("hp") and d.potion_cd<=0. and run.potion_count("hp")>0:app.action("hp")
			drive(boss)
			if d.energy==100:pad.touch(3,"ult",Vector2.ZERO)
			elif not run.disarmed() and d.skills[0].cd<=0. and d.mp>=run.SKILLS.spin.mp and hero.position.distance_to(boss.pos)<2.45:
				pad.touch(4,"s1",Vector2.ZERO)
		await physics_frame
		app._physics_process(dt)
		if feedback.shards.visible:stages[feedback.stage]=true
		stepped+=1
		if frame%300==0:print("Duel ",frame," | ",d.hp," / ",boss.hp," | phase ",boss.phase," | ",boss.mode," distance ",hero.position.distance_to(boss.pos))
	print("Duel result ",stepped," ticks  hp=",d.hp," boss=",boss.hp," phases=",phases.keys()," hp potions=",run.potion_count("hp"))
	check(d.hp>0. and boss.dead and d.boss_dead,"defeated Auris")
	check(phases.size()==3 and d.kills==before+1 and d.objects.has("portal") and not d.locked,"three phases, one kill, gate opened")
	check(stages.has(1) and stages.has(2) and stages.has(3),"crystal perimeter follows all three combat phases")
	if boss.dead:
		pad.clear()
		while d.pending>0:app.action("level/atk")
		for i in 220:
			var delta:Vector3=c.flat(d.objects.portal.pos-hero.position)
			pad.clear()
			if delta.length()<1.52 and i>130:break
			if delta.length()>1.15:
				pad.touch(0,"move",Vector2.ZERO)
				pad.drag(0,pad.view_xy(delta.normalized())*70.)
			await physics_frame
			app._physics_process(dt)
		check(feedback.stage==4 and not feedback.shards.visible,"gate clears the last effects")
		app.find_nearby()
		check(app.run.can_exit_floor() and "portal" in app.nearby and c.abyss.field.buds.is_empty() and c.abyss.world.blocks.is_empty(),"walk to exit and transient cleanup")
		app.interact("portal")
		app.action("portal")
		check(app.live and run.d.floor==3 and run.d.layout.get("ember_encounters",false) and run.d.run_id==d.run_id,"same campaign continues through the gate")
		check(run.d.get("mine_clear",{}).get("kills",-1)==d.kills and run.profile.history.is_empty(),"mine result carried forward once")
	await finish_checks()
