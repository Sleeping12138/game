extends "res://tests/ember_melee.gd"
## Control real melee, skills and movement. No damage injection in the foundry.
func test_third():
	var boss=d.enemies.ember_boss
	var before:int=d.kills
	var pad=app.pad
	await approach(boss)
	var seen_egg:=false
	var feathers:={}
	for frame in 5100:
		if boss.dead or not app.live:break
		phases[boss.phase]=true
		if app.stop<=0.:
			pad.release(3)
			pad.release(4)
			if d.hp<=run.stats().hp-run.potion_amount("hp") and d.potion_cd<=0. and run.potion_count("hp")>0:app.action("hp")
			if boss.get("egg",false):
				seen_egg=true
				var closest:Dictionary={}
				var best:=100.
				for j in 3:
					var pin:Dictionary=d.enemies.get("tail_"+str(j),{})
					if not pin.is_empty() and not pin.dead and hero.position.distance_to(pin.pos)<best:
						closest=pin
						best=hero.position.distance_to(pin.pos)
				if not closest.is_empty():
					feathers[closest.id]=true
					drive(closest)
			else:
				drive(boss)
				if d.energy==100:pad.touch(3,"ult",Vector2.ZERO)
				elif not run.disarmed() and d.skills[0].cd<=0. and d.mp>=run.SKILLS.spin.mp and hero.position.distance_to(boss.pos)<2.45:
					pad.touch(4,"s1",Vector2.ZERO)
		await physics_frame
		app._physics_process(dt)
		if frame%150==0:print("Frame ",frame," player=",d.hp," boss=",boss.hp," phase=",boss.phase," attack=",boss.previous," feathers=",boss.get("remaining",0)," location=",hero.position," action=",c.warrior.s.action)
	print("Ember duel hp=",d.hp," boss hp=",boss.hp," phases=",phases.keys()," touched=",feathers.keys()," revive=",boss.get("revived",false)," end=",boss.get("hatch",0.))
	check(boss.dead and d.hp>0. and d.boss_dead and before+1==d.kills and not d.locked,"live boss victory")
	check(seen_egg and phases.size()==3 and boss.get("remaining",3)==0 and not boss.get("revived",false),"break feathers")
	check(run.EmberLoot.SWORD in run.profile.unlocks and run.EmberLoot.WHITE in run.profile.unlocks,"winning sword and skin")
	var rewards=d.objects.values().filter(func(o):return o.get("item",{}).get("id")=="phoenix_sword")
	check(rewards.size()==1 and rewards[0].item.white and rewards[0].item.affixes.size()==3,"first drop")
	await finish_checks()
