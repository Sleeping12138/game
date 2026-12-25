extends "res://tests/ember_transition.gd"
## Use the real controller and its sweep, without invoking damage directly.
func approach(e:Dictionary):
	var radius:float=Stats.stats(e.kind).r
	var spot:Vector3=e.home
	for i in 32:
		var at:Vector3=c.rules.ground(e.home+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32.)*(radius+.68))
		if c.ember.dry(at) and c.ember.sight(e.home,at) and c.rules.continuous(e.home,at):
			spot=at
			break
	check(spot!=e.home,"walkable contact "+e.kind)
	app.pad.clear()
	hero.position=spot+Vector3.UP*.015
	hero.velocity=Vector3.ZERO
	hero.face=c.flat(e.home-spot).normalized()
	app.world.tick(.4,hero)
	app.follow(0.,true)
	app.find_nearby()
	for frame in 6:
		await physics_frame
		app._physics_process(dt)

func test_third():
	for s in d.layout.spawns:
		var e:Dictionary=d.enemies[s.id]
		d.hp=run.stats().hp
		await approach(e)
		var before:float=e.hp
		for t in 250:
			if d.hp<=0. or e.hp<before:break
			drive(e)
			await physics_frame
			app._physics_process(dt)
		if before>e.hp:reached+=1
		check(before>e.hp and d.hp>0.,"contact "+e.kind)
		print("Contact ",e.kind," delta=",before-e.hp," gap=",hero.position.distance_to(e.pos)," pose=",e.mode," lock=",d.locked)
		app.pad.clear()
		while d.pending>0:app.action("level/atk")
		if e.rank==2:break
		hero.position=d.layout.spawn
		hero.velocity=Vector3.ZERO
		hero.face=Vector3.BACK
		app.world.tick(.4,hero)
		for j in 45:
			if j%10==0:await physics_frame
			app._physics_process(dt)
	check(reached==49,"all bodies")
	print("Ember default sword hits=",reached," / 49")
	await finish_checks()
