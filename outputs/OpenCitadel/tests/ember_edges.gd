extends "res://tests/ember_encounters.gd"
## Scripted setups followed by real fixed-step contact and player commands.
func sim(n:int):
	for f in n:
		await physics_frame
		app._physics_process(1./60.)

func verify():
	await boot()
	var dog=d.enemies.kiln_04
	visit(dog.home+Vector3.RIGHT*1.36)
	kiln.cast(dog,1,Vector3.RIGHT)
	var a:Dictionary=dog.move_data
	var start:float=d.hp
	var times:=[]
	for f in 100:
		tick()
		for k in 3:
			if times.size()==k and a.done.has(str(k)):times.append(a.age-a.wind)
	check(times.size()==3 and absf(times[1]-times[0]-.42)<.018 and absf(times[2]-times[1]-.42)<.018,"three bites spaced by 420ms")
	check(d.hp<start,"real bite damage")
	print("Three bites ",times," hp ",start," -> ",d.hp)
	visit(d.layout.spawn)
	tick(200)
	d.hp=app.run.stats().hp
	if app.run.disarmed():
		visit(c.state.dropped_weapon)
		check(c.recover_weapon(),"recover dropped weapon")
	var horse=d.enemies.kiln_05
	visit(c.rules.ground(horse.home+Vector3(-3.8,0,-1.1)))
	var dir:Vector3=c.flat(app.player.position-horse.pos).normalized()
	check(horse.previous==1 and kiln.passing_space(horse,dir,3.96),"valid charge")
	var original:Vector3=horse.pos
	var floor_hp:float=d.hp
	tick(55)
	check(horse.pos.distance_to(original)<.001 and kiln.field.zones.is_empty(),"hold until hoof tell")
	d.roll_cd=kiln.Motion.cooldown(d)-.16
	tick(42)
	d.roll_cd=0.
	var travel:float=kiln.dist(horse.pos,original)
	print("Charge ",travel," metres, ",kiln.field.zones.size()," flames")
	check(travel>1. and travel<=7.001 and not kiln.field.zones.is_empty(),"7 m charge bound")
	check(d.hp==floor_hp,"roll invulnerability across hoof and trail")
	visit(d.layout.spawn)
	tick(126)
	check(kiln.field.zones.is_empty(),"trail expires")
	var twin=d.enemies.kiln_23
	var blade=d.enemies.kiln_25
	visit(c.rules.ground(blade.pos+Vector3.FORWARD*1.54))
	if "--blade-first" in OS.get_cmdline_user_args():
		kiln.link(twin,twin.pos,blade.pos,0.,10.,true)
		kiln.link(dog,dog.pos,dog.pos+Vector3.RIGHT,0.,7.)
		c._damage_enemy(blade,9999.)
		check(kiln.field.links.size()==1 and kiln.field.links[0].owner==dog.id,"blade loss clears only the shared tether")
		tick(94)
		check(d.kills==0 and twin.inherit and c.actors.kiln_23.model.twin_gear.visible,"shield brother inherits blade")
	else:
		c._damage_enemy(twin,9999.)
		tick(94)
		check(d.kills==0 and blade.inherit and c.actors.kiln_25.model.twin_gear.visible,"blade brother inherits shield")
		blade.face=c.flat(app.player.position-blade.pos).normalized()
		var hp:float=blade.hp
		c._damage_enemy(blade,30.)
		check(blade.hp==hp,"front strike guarded")
		c._damage_enemy(blade,30.)
		check(blade.hp<hp,"second strike penetrates")
	visit(d.layout.boss+Vector3(0,0,-4.85))
	var boss=d.enemies.ember_boss
	boss.hp=1.
	boss.bleed_clock=.001
	boss.bleed_left=2
	boss.bleed_mastered=false
	boss.bleed_power=3.
	tick(90)
	check(boss.egg and not boss.has("bleed_left") and not d.boss_dead,"DoT lethal clears safely")
	var p=d.enemies.tail_1
	app.player.face=Vector3.BACK
	d.face=app.player.face
	await sim(5)
	app.pad.touch(4,"attack",Vector2.ZERO)
	await sim(100)
	check(c.warrior.s.charging and c.warrior.s.ratio>=.999,"full charge through warrior controller")
	app.pad.release(4)
	await sim(38)
	check(p.dead,"first contact of heavy cuts both points")
	var left=d.enemies.tail_0
	var other=d.enemies.tail_2
	var cast:={"serial":600}
	c.weapon_damage(left,2.,false,7,true,cast)
	check(left.hp==1.,"a skill can land while sword finishes")
	tick(23)
	c.weapon_damage(left,2.,false,7,true,cast)
	check(left.hp==1.,"same skill pulse cannot break twice")
	c._damage_enemy(left,4.,false,false,0,c.DamageKind.ECHO)
	check(left.hp==1.,"echo does not count")
	c.weapon_damage(left,1.,false,7,true,{"serial":601})
	check(left.dead,"independent next hit")
	c._damage_enemy(other,3.)
	tick(14)
	boss.hatch=.0001
	c._damage_enemy(other,3.)
	tick()
	check(d.boss_dead and boss.dead and not boss.get("revived",false),"same frame last hit wins")
	print("Ember edge checks=",checks," errors=",failed)
	app.sound.stop_all()
	app.free()
	await frames()
	quit(int(failed>0))
