extends "res://tests/warrior_arts_test.gd"
## Key events in the real main loop with the standard test arena and private save.
func equip(id:String):
	var it=app.run.make_gear(id,3)
	it.affixes.clear()
	app.run._store_item(it)
	check(app.run.equip(d.bag.size()-1),"wear "+id)
	p.outfit(d.gear)
	return it

func chain(phoenix:bool):
	await reset([10])
	var combo=c.warrior.s
	var seen:=[]
	var jump:=false
	var cuts:=0
	var locked:=false
	var projectiles:=0
	var severed:=false
	tap(KEY_J)
	for frame in 209:
		await physics_frame
		if combo.action in [1,2,3] and combo.phase>=.58 and cuts!=combo.serial:
			cuts=combo.serial
			seen.append(d.gear.weapon.get("plumes",0))
			tap(KEY_J)
		if combo.action==4:
			if d.gear.weapon.get("links",{}).has(foe.id):locked=true
			if c.state.has("ember_volley"):projectiles=maxi(projectiles,c.state.ember_volley[0].shots.size())
		if not phoenix and combo.chase>0. and combo.chase<.27 and not jump:
			jump=true
			tap(KEY_K)
		elif jump and not p.is_on_floor() and combo.action==0 and not combo.used:tap(KEY_J)
		if c.state.has("chain_cut"):severed=true
		if frame>112 and not combo.action and p.is_on_floor():break
	if phoenix:
		check(seen==[1,2,3],"three real combo contacts "+str(seen))
		check(projectiles==3 and d.gear.weapon.get("plumes",0)==0,"launch and clear 3")
	else:
		check(locked and jump and severed and d.gear.weapon.get("links",{}).is_empty(),"real launcher jump and wheel")

func play():
	app.start(354)
	connect_app()
	await frames(6)
	var gloves=equip("forge_gloves")
	await reset([10])
	key(KEY_J,true)
	await frames(71)
	check(c.warrior.s.charging and c.warrior.s.ratio<1.,"71 ticks not full")
	await frames(1)
	check(is_equal_approx(c.warrior.s.ratio,1.),"72 ticks full")
	key(KEY_J,false)
	await frames(54)
	var full=app.run.stats().atk*100./106.*2.2
	check(absf(foe.max_hp-foe.hp-full)<.01,"unchanged heavy damage "+str(foe.max_hp-foe.hp))
	check(app.run.unequip(gloves.slot) and c.warrior.charge_ratio(1.2)<1.,"normal speed restored")
	equip("chain_blade")
	await chain(false)
	equip("phoenix_sword")
	await chain(true)
	await reset([10])
	tap(KEY_J)
	await frames(31)
	check(d.gear.weapon.get("plumes",0)==1 and p.avatar.spine.get_shader_parameter("plumes")==1,"glowing inlay on mesh")
	await frames(58)
	check(d.gear.weapon.get("plumes",0)==0 and p.avatar.spine.get_shader_parameter("plumes")==0,"expired combo clears inlay")
	for interruption in ["fall","hurt","roll"]:
		await reset([10])
		tap(KEY_J)
		for step in 25:
			await physics_frame
			if d.gear.weapon.get("plumes",0)>0 and app.stop<=0.:break
		check(d.gear.weapon.get("plumes",0)==1,"charged before "+interruption)
		match interruption:
			"fall":
				p.position.y+=1.22
				p.velocity.y=-2.
			"hurt":c.hurt(1.,Vector3.BACK,"goblin_guard",true)
			"roll":tap(KEY_L)
		await frames(7)
		check(not d.gear.weapon.has("plumes") and not c.state.has("ember_volley"),"interrupt clears charge "+interruption)
		await frames(123)
		if app.run.disarmed():
			p.position=c.state.dropped_weapon
			check(c.recover_weapon(),"restore dropped sword")
	var sword=equip("return_sword")
	var amulet=equip("mirage_neck")
	var ring=equip("twins_ring")
	await reset([10])
	d.mp=20.
	tap(KEY_L)
	await frames(11)
	var prev=d.hp
	var mana:float=d.mp
	c.hurt(10.,Vector3.BACK,"goblin_guard")
	check(d.hp==prev and is_equal_approx(d.mp,mana+5.) and amulet.get("mirage_until",0.)>d.elapsed,"evaded attack grants mana")
	c.hurt(10.,Vector3.BACK,"goblin_guard")
	check(is_equal_approx(d.mp,mana+5.) and not ring.has("edge_end"),"dodge once, no early edge")
	await frames(29)
	check(ring.get("edge_end",0.)>d.elapsed,"roll completed")
	foe.pos=p.position+p.face*1.55
	tap(KEY_U)
	await frames(8)
	check(sword.get("return_until",0.)>d.elapsed and not amulet.has("mirage_until"),"accepted active art primes both perks")
	await frames(49)
	foe.pos=p.position+p.face*1.58
	tap(KEY_J)
	await frames(18)
	check(sword.get("return_ready",0.)>d.elapsed and c.state.has("ember_volley"),"actual flying sword")
	check(ring.get("ward_end",0.)>d.elapsed,"edge to guard after landing a cut")
	await frames(65)
	check(not c.state.has("ember_volley"),"returned")
	print("Ember input checks=",checks," failed=",failures)
	completed=true
