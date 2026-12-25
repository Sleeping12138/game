extends "res://tests/azure_map_test.gd"
const Book=preload("res://scripts/combat/ember/roster.gd")
const Run=preload("res://scripts/run/run.gd")
var c
var d:Dictionary
var kiln
func boot():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir()
	app.ember_combat_preview=true
	root.add_child(app)
	await frames()
	app.start_ember(354)
	await frames(6)
	app.set_physics_process(false)
	app.lasting=0.
	d=app.run.d
	c=app.combat
	kiln=c.ember
func tick(n:int=1):
	for j in n:
		d.elapsed+=1./60.
		c.tick(1./60.,false)
func visit(p:Vector3):
	app.player.position=p
	app.player.velocity=Vector3.ZERO
	d.pos=p
	app.world.tick(.54,app.player)
	app.follow(0.,true)
	tick()
func verify():
	await boot()
	print("BOOTED ",d.enemies.size())
	check(d.enemies.size()==49 and not d.locked and not d.boss_dead,"49 bodies")
	for pos in [d.layout.spawn,d.objects.forge.pos,d.objects.master.pos,d.objects.shop.pos]:
		visit(pos)
		check(c._hero_safe,"safe "+str(pos))
	visit(d.layout.spawn)
	var count:=0
	for i in Book.ROWS:
		if i==24:continue
		var e=d.enemies["kiln_%02d"%i]
		visit(e.home+Vector3(.0,0,1.27))
		if not c.actors.has(e.id):
			check(false,"unmounted "+str(i))
			continue
		var actor=c.actors[e.id].model
		check(actor.anim!=null,"animation "+str(i))
		for j in Book.stats(e.kind).moves.size():
			kiln.clear_field()
			e.pos=e.home
			e.aggro=true
			e.wait=0.
			e.stun=0.
			kiln.cast(e,j+1,Vector3.BACK)
			var a:Dictionary=e.move_data
			for time in [.1,a.wind*.71,a.wind+.001,a.wind+.13,a.wind+.5,a.wind+.8,a.wind+1.,a.end+.005]:
				d.hp=1000.
				a.age=time-1./60.
				c.fx.begin()
				kiln.resolve(e)
				kiln.obstacles()
				kiln.missiles()
				kiln.chains()
				if not e.dead:actor.present(e,app.player.position)
				c.fx.end(1./60.)
				if e.dead or not e.has("move_data"):break
			count+=1
		if not e.dead:
			if i==8:
				c._damage_enemy(e,5000.)
				check(not e.dead and e.core>0.,"clay core")
			c._damage_enemy(e,5000.)
			if not e.dead:c._damage_enemy(e,5000.)
			check(e.dead,"lethal "+str(i))
		tick(2)
		print("BODY ",i,"  kills ",d.kills)
	check(d.kills==23,"twin reward once")
	var boss=d.enemies.ember_boss
	visit(d.layout.boss+Vector3(0,0,-2.2))
	check(d.locked and boss.aggro,"lock")
	for j in 11:
		if j==4:c._damage_enemy(boss,boss.max_hp*.32)
		if j==8:c._damage_enemy(boss,boss.max_hp*.40)
		check(boss.phase==1+floori(j/4.),"phase "+str(j))
		boss.wait=0.
		kiln.clear_field()
		kiln.cast(boss,j+1,Vector3.FORWARD)
		var a=boss.move_data
		for n in range(0,ceili(a.end*60.)+6,4):
			d.hp=1000.
			a.age=n/60.
			c.fx.begin()
			kiln.resolve(boss)
			kiln.obstacles()
			kiln.missiles()
			c.actors.ember_boss.model.present(boss,app.player.position)
			c.fx.end(1./60.)
			if not boss.has("move_data"):break
		count+=1
	print("CHECKED MOVE CLIPS ",count)
	c._damage_enemy(boss,9999.)
	check(not d.boss_dead and d.locked and boss.egg and d.kills==23,"egg")
	tick(92)
	check(d.enemies.has("tail_2") and d.enemies.tail_2.hp==2.,"tails")
	c._damage_enemy(d.enemies.tail_0,50.)
	check(d.enemies.tail_0.hp==1.,"first feather hit")
	c._damage_enemy(d.enemies.tail_0,50.)
	check(d.enemies.tail_0.hp==1.,"no repeated same tick")
	tick(12)
	c._damage_enemy(d.enemies.tail_0,50.)
	check(d.enemies.tail_0.dead,"feather breaks")
	check(app.save(),"save egg")
	var reload=Run.new(app.save_folder)
	check(reload.restore() and reload.d.enemies.tail_0.dead and reload.d.enemies.ember_boss.hatch==boss.hatch and reload.d.locked,"restore broken feather")
	if "--rebirth" in OS.get_cmdline_user_args():
		boss.hatch=.001
		tick(2)
		check(boss.revived and not boss.egg and is_equal_approx(boss.hp,boss.max_hp*.3),"revive health")
		c._damage_enemy(boss,9999.)
	else:
		for k in [1,2]:
			var pin=d.enemies["tail_"+str(k)]
			c._damage_enemy(pin,99.)
			tick(12)
			c._damage_enemy(pin,99.)
		boss.hatch=.001
		tick(2)
	check(boss.dead and d.boss_dead and not d.locked and d.objects.has("portal") and d.kills==24,"clear once")
	check(not app.run.kill("ember_boss",boss.kind,2,boss.pos) and d.kills==24,"replay rejected")
	print("EMBER TEST ",checks," failed=",failed," kills=",d.kills)
	app.free()
	await frames()
	quit(int(failed>0))
