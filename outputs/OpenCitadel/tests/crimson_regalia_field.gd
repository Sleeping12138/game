extends "res://tests/crimson_combat.gd"
## Expedite damage, but use actual court occupants, kill ledger, physical pickup, saving and reload.
const L=preload("res://data/crimson_loot.gd")
func verify():
	await boot()
	app.start_crimson(354)
	await frames(6)
	bind_game()
	var boss:Dictionary=d.enemies.crimson_boss
	await visit(boss,4.65)
	check(d.locked,"boss seal")
	boss.hp=24.
	boss.phase=3
	c._damage_enemy(boss,10000.)
	tick(72)
	var kinds:={}
	var keys:=[]
	for k in d.objects:
		var o:Dictionary=d.objects[k]
		if o.kind=="loot":
			kinds[o.item.kind]=kinds.get(o.item.kind,0)+1
			keys.append(k)
	check(kinds=={"gear":1,"potion":1,"trophy":1,"book":1},"court boss drops "+str(kinds))
	while d.pending>0:
		if not app.run.choose("atk"):break
	hero.position=boss.pos+Vector3(-1.13,.04,1.13)
	hero.position.y=app.world.ground(hero.position)
	app.world.tick(.5,hero)
	app.set_zoom(.76)
	app.follow(0.,true)
	app.find_nearby()
	app.lasting=0.
	app.toast=""
	await picture("loot")
	for k in keys:check(app.nearby.has(k),"all four rewards within reach")
	for i in 4:app.action("use")
	check(d.bag.size()==4 and d.bag.any(func(it):return it.id=="bride_tear"),"all four picked up")
	check(app.save(),"save all rewards")
	await close_game()
	await boot()
	app.start_crimson(354)
	await frames(5)
	bind_game()
	check(d.bag.size()==4 and d.boss_dead and not app.run.kill("crimson_boss","crimson_22",2,boss.pos),"persist without duplicate")
	await close_game()
	print("Crimson field checks=",checks," failures=",failed)
	quit(int(failed>0))
