extends "res://tests/warrior_arts_test.gd"
## Where basic strikes, fields and upgraded moves share the actual damage routine.

func play():
	app.start(354)
	connect_app()
	s.fx.paths.enabled=true
	await frames(6)
	await reset([1,12,13,14])
	c.state.hunt_crit=true
	var start: float=foe.hp
	c.weapon_damage(foe,1.,false,1,false,{"branch":0,"rank":3})
	var normal: float=start-foe.hp
	check(normal>0. and c.state.get("hunt_crit",false),"residual field preserves guaranteed critical")
	start=foe.hp
	c.weapon_damage(foe,1.,true,1)
	check(not c.state.get("hunt_crit",false) and is_equal_approx(start-foe.hp,normal*c._sheet.mult),"consume critical on next basic hit")
	c.weapon_damage(foe,1.,false,13,true,{"branch":2,"rank":3})
	check(s.fx.paths.stamps.any(func(e):return e.get("kind")=="crit"),"consumed guaranteed crit draws a star")
	check(foe.bleed_left==4,"four bleeds armed")
	c._bleed_tick(foe,1.01)
	var remaining: float=foe.bleed_power*foe.bleed_left
	check(foe.bleed_left==3,"one regular bleed")
	c.weapon_damage(foe,1.,true,1)
	check(foe.bleed_left==3,"basic hit cannot detonate")
	start=foe.hp
	c.weapon_damage(foe,1.,false,1)
	check(s.fx.paths.stamps.any(func(e):return e.get("kind")=="rend"),"detonation draws a torn mark")
	check(not foe.has("bleed_left") and is_equal_approx(start-foe.hp,normal+remaining),"other skill detonates remaining damage once")
	c.weapon_damage(foe,1.,false,13,true,{"branch":2,"rank":2})
	c.weapon_damage(foe,1.,false,1)
	check(foe.has("bleed_left"),"rank two cannot detonate")
	c._bleed_tick(foe,4.1)
	check(not foe.has("bleed_left"),"fourth tick clears bleeding")
	c.weapon_damage(foe,1.,false,4,true,{"branch":2,"rank":2})
	start=foe.hp
	c.weapon_damage(foe,1.,false,14,true,{"branch":2,"rank":3})
	check(is_equal_approx(start-foe.hp,8.*1.5*100./104.5),"plunge gains bonus against launcher armor break")
	check(s.fx.paths.stamps.any(func(e):return e.id==14 and e.get("kind")=="break"),"armor shatter matches the piercing skill")
	check(foe.break_ratio==.30 and is_equal_approx(foe.break_until,d.elapsed+5.),"stronger armor break replaces weaker")
	d.elapsed+=5.1
	start=foe.hp
	c.weapon_damage(foe,1.,false,14,true,{"branch":2,"rank":3})
	check(is_equal_approx(start-foe.hp,normal),"expired break does not amplify first strike")
	await reset([5,2])
	d.skills[0].merge({"branch":1,"level":3},true)
	app.run.roar_buff()
	c.hurt(22.,Vector3.RIGHT,"spike",true)
	check(not c.HitReaction.locked(c.state) and not app.run.disarmed() and c.state.get("shield_burst",false),"shield-breaking hit keeps armor")
	# The hit-stop clock must release the combat step before the wave is drawn.
	await frames(9)
	check(s.fx.paths.stamps.filter(func(e):return e.id==5 and e.n==2).size()==1,"shield shatters exactly once")
	check(not c.state.has("shield_burst") and foe.v.length()>0.,"shield pulses once and repels")
	d.skills[1].merge({"branch":0,"level":3},true)
	d.hp=30.
	app.run.finish_cast("blood",true)
	start=foe.hp
	c.weapon_damage(foe,1.,false,3)
	check(is_equal_approx(d.hp,30.+(start-foe.hp)*.05),"skill leech uses damage actually inflicted")
	check(s.fx.paths.stamps.any(func(e):return e.get("kind")=="drain"),"successful leech travels to player")
	d.hp=c._sheet.hp
	var total=s.fx.paths.stamps.size()
	c.weapon_damage(foe,1.,false,3)
	check(total==s.fx.paths.stamps.size(),"no false healing feedback at full life")
	await frames(25)
	check(s.fx.paths.stamps.is_empty(),"contact effects retire after simulation time")
	completed=true
