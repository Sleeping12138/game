extends "res://tests/abyss_play.gd"
## The real V3 controller must contact every species from legal footing.
## Skip traversal between the 22 sites, but never dispatch damage directly.
var tested:={}
var phases:={}
var reached:=0
var dt:=1./60.

func approach(e:Dictionary):
	var space=c.abyss.world
	var radius:float=Stats.stats(e.kind).r
	var spot:Vector3=e.home
	for i in 32:
		var at=space.snap(e.home+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32.)*(radius+.73))
		if space.open(at,.34) and not space.wet(at) and space.clear(e.home,at,.68) and not app.world.is_safe(at):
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

func drive(e:Dictionary):
	if app.stop>0.:return
	var pad=app.pad
	var towards:Vector3=c.flat(e.pos-hero.position)
	var range_to_body:=towards.length()
	var target:=towards.normalized()
	if pad.active("move"):pad.release(0)
	if run.disarmed():
		if c.can_recover_weapon():
			app.action("use")
			return
		target=c.flat(d.combat.dropped_weapon-hero.position).normalized()
	if run.disarmed() or range_to_body>Stats.stats(e.kind).r+.62 or target.dot(hero.face)<.72:
		pad.touch(0,"move",Vector2.ZERO)
		pad.drag(0,pad.view_xy(target)*70.)
	if not hero.is_on_floor() or run.disarmed():return
	var state:Dictionary=c.state.v3
	if state.action==0 or (state.action<=4 and state.phase>.58 and c.warrior.buffered<=0.):
		pad.touch(1,"attack",Vector2.ZERO)
		pad.release(1)

func ready_to_play():
	app.set_physics_process(false)
	var order:Dictionary={}
	for s in d.layout.spawns:
		if not order.has(s.kind):order[s.kind]=s.id
	check(order.size()==22,"field diversity")
	for kind in order:
		var e:Dictionary=d.enemies[order[kind]]
		if e.dead:
			check(false,"unintentional casualty "+kind)
			continue
		d.hp=run.stats().hp
		await approach(e)
		var before:float=e.hp
		for t in 350:
			if d.hp<=0 or e.hp<before:break
			drive(e)
			await physics_frame
			app._physics_process(dt)
		var loss:float=before-e.hp
		print("Sword ",kind," ",loss," dist=",hero.position.distance_to(e.pos)," clip=",e.mode," alive=",d.hp)
		if loss>0.:reached+=1
		check(loss>0. and d.hp>0.,"contact "+kind)
		app.pad.clear()
		while d.pending>0:app.action("level/atk")
		if kind=="abyss_23":break
		hero.position=d.layout.spawn
		hero.velocity=Vector3.ZERO
		hero.face=Vector3.BACK
		app.world.tick(.4,hero)
		for j in 45:
			if j%10==0:await physics_frame
			app._physics_process(dt)
		if run.disarmed():break
	print("Actual melee contacts=",reached," / ",order.size())
	check(reached==22,"all 22 combat poses")
	await finish_checks()
