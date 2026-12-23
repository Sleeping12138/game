extends "res://tests/combat_test.gd"
## Exercise weapon effects with real armour, shields and save serialization.
func arm(id:String):
	d.gear.weapon=r.make_gear(id,0)
	c._sheet=r.stats()

func test():
	await fixture()
	var target:Dictionary=c.spawn_enemy("victim","old_treant",Z*1.6)
	target.wait=30.
	sim(1)
	arm("blood_greatsword")
	d.hp=35.
	target.shield=999.
	c.weapon_damage(target,1.,true,1)
	check(d.hp==35.,"shield blocks life steal")
	target.shield=0.
	var initial:float=target.hp
	c.weapon_damage(target,1.,true,1)
	check(is_equal_approx(d.hp-35.,(initial-target.hp)*.05),"actual HP loss heals")
	arm("spider_sword")
	for i in 60:
		c.weapon_damage(target,.001,true,1)
		if target.has("fang_ticks"):break
	check(target.get("fang_ticks",0)==3,"venom proc")
	initial=target.hp
	sim(80)
	check(is_equal_approx(initial-target.hp,2.) and target.get("fang_ticks",0)==2 and r.save(),"first venom tick and save")
	await fixture(false,true)
	sim(110)
	target=d.enemies.victim
	check(is_equal_approx(initial-target.hp,6.) and not target.has("fang_ticks"),"venom ends after three ticks across restore")
	arm("bear_axe")
	d.hp=14.
	var sheet:Dictionary=r.stats()
	check(is_equal_approx(sheet.atk,(d.base.atk+12.)*(1.+.5*(1.-14./sheet.hp))*1.35),"bear axe low health bonus")
	arm("tusk_lance")
	check(is_equal_approx(c._sheet.reach,3.2),"lance reach")
	arm("bell_scythe")
	check(is_equal_approx(c._sheet.reach,3.0),"scythe reach")
	var baby=c.spawn_enemy("summoned","spiderling",Z*2.,"victim")
	c._damage_enemy(baby,100.)
	check(d.kills==0 and d.gold==0 and d.xp==0 and d.objects.size()==1,"summon has no loot")
	print("Weapon effects checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0))
