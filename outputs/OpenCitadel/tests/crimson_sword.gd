extends "res://tests/crimson_rites.gd"
## Aim the starter weapon at the outer edge of each secondary body, leaving
## the owner out of reach. Do not call contact or the damage API in this test.
func approach(p:Vector3,away:Vector3):
	c.warrior.cancel()
	for a in [0.,.45,-.45,.8,-.8]:
		var step:Vector3=r.ground(p+away.rotated(Y,a)*1.35)
		if not r.path_clear(p,step,.26):continue
		hero.position=step+Y*.038
		hero.velocity=Vector3.ZERO
		hero.face=c.flat(p-step).normalized()
		d.face=hero.face
		d.pos=hero.position
		c.state.erase("reaction")
		hero.move_and_collide(-Y*.093)
		# Release the previous input before tapping again.
		tick()
		return
	check(false,"no footing for blade test")

func verify():
	await boot()
	app.start_crimson(354)
	await frames(7)
	bind_game()
	r=c.rules
	var tailor:=await enter(17)
	r._cast(tailor,2)
	tick(64)
	var delta:Vector3=c.flat(tailor.decoy-tailor.pos).normalized()
	approach(tailor.decoy,delta)
	var hp:float=tailor.hp
	tick(25,true)
	check(c.state.hit.has(tailor.id) and tailor.hp==hp and tailor.false_time>1.,"swept empty fabric")
	approach(tailor.pos,-delta)
	tick(25,true)
	check(tailor.hp<hp and tailor.false_time==0.,"starter sword breaks disguise")
	var pair:=await enter(18)
	pair.wait=10.
	for key in ["black","white"]:
		approach(pair[key],c.flat(pair[key]-pair.pos).normalized())
		hp=pair.hp
		tick(25,true)
		check(pair.hp<hp and pair.history[key].size()==1,"swept intended envoy "+key)
	var flower:=await enter(20)
	r._cast(flower,2)
	for k in 3:
		var bud:Vector3=flower.buds[k].p
		approach(bud,c.flat(bud-flower.pos).normalized())
		hp=flower.hp
		tick(25,true)
		check(not flower.buds[k].alive and flower.hp==hp,"light cut clears one bud "+str(k))
	var boss:=await enter(22,3.45)
	c.state.opening=0.
	boss.hp=802.
	tick(110)
	r._cast(boss,7)
	hero.position=boss.volumes[0].p+Y*.037
	tick(109)
	check(boss.porcelain>2.,"porcelain available")
	approach(boss.mirror,c.flat(boss.mirror-boss.pos).normalized())
	check(c.flat(hero.position-boss.pos).length()>c._sheet.reach+.92,"out of reach of body")
	hp=boss.hp
	tick(25,true)
	check(boss.hp<hp and r.part_position.is_equal_approx(boss.mirror),"sword can damage porcelain alone")
	print("Crimson blade checks=",checks," failures=",failed)
	await close_game()
	quit(int(failed>0))
