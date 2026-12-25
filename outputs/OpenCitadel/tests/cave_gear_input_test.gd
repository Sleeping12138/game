extends "res://tests/warrior_arts_test.gd"
## Exercise actual input, animation and combat ticks in the existing warrior test arena.

func wear(id: String):
	var gear = app.run.make_gear(id,0)
	d.gear[gear.slot] = gear
	return gear

func play():
	app.start(354)
	connect_app()
	await frames(6)
	var glove=wear("quake_gloves")
	wear("sting_lance")
	await reset([10])
	foe.pos=Vector3.BACK*2.76
	var expected:float=app.run.stats().atk*100./106.*1.25
	tap(KEY_J)
	await frames(38)
	print("Lance: ",2000.-foe.hp," / ",expected)
	check(is_equal_approx(2000.-foe.hp,expected),"physical sweep with lance at long range")
	check(glove.get("quake_count",0)==1,"actual single swing counted once")
	wear("tide_axe")
	await reset([10])
	foe.face=Vector3.RIGHT
	expected=app.run.stats().atk*100./106.*1.35
	tap(KEY_J)
	await frames(38)
	print("Axe: ",2000.-foe.hp," / ",expected)
	check(is_equal_approx(2000.-foe.hp,expected),"flanking pincer on real sweep")
	check(glove.get("quake_count",0)==2,"combo survives weapon swap")
	await reset([10])
	foe.face=-Vector3.BACK
	expected=app.run.stats().atk*100./106.*1.3
	tap(KEY_J)
	await frames(38)
	check(glove.get("quake_count",0)==0 and is_equal_approx(2000.-foe.hp,expected),"third strike shockwave")
	wear("ember_maul")
	await reset([10])
	key(KEY_J,true)
	await frames(110)
	key(KEY_J,false)
	await frames(50)
	check(c.state.get("cave_pools",[]).size()==1 and c.state.cave_pools[0].left==2,"one zone from charged heavy with three pulses")
	await frames(130)
	check(not c.state.has("cave_pools"),"zone completes in live simulation")
	var necklace=wear("prism_neck")
	await reset([10])
	var secondary=c.spawn_enemy("prism_target","goblin_guard",Vector3(2.75,.0,1.59))
	secondary.wait=70.
	var before=secondary.hp
	tap(KEY_U)
	await frames(46)
	print("Refract: ",before-secondary.hp," from ",2000.-foe.hp)
	check(necklace.has("prism_ready") and absf((before-secondary.hp)-(2000.-foe.hp)*.4)<.001,"actual first projectile reflects once")
	var plate=wear("roll_plate")
	await reset([10],false)
	tap(KEY_L)
	await frames(39)
	check(plate.get("guard_end",0.)>d.elapsed,"guard opens after real roll")
	var hp:float=d.hp
	var defense:float=app.run.stats().def
	c.hurt(12.,Vector3.ZERO,"goblin_guard")
	check(plate.get("guard_ready",0.)>d.elapsed and not plate.has("guard_end"),"guard consumed by combat contact")
	check(absf((hp-d.hp)-9.*100./(100.+defense))<.001,"live guard reduces incoming damage by 25%")
	completed=true
