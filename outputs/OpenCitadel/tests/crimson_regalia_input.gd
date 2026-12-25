extends "res://tests/cave_gear_input_test.gd"
## Input and grip exercise on the standard flat test pad. No change to production spawns.
const G=preload("res://scripts/gear_models.gd")
var gap:=0.
var samples:=0
func probe(n:int):
	for i in n:
		await physics_frame
		samples+=1
		gap=maxf(gap,p.weapon.global_position.distance_to(p.blade_frame().origin))

func play():
	app.start(354)
	connect_app()
	await frames(6)
	var r=app.run
	for id in ["phoenix_crown","bridal_robe","shade_boots","lotus_heart","vow_knot","envoy_ring","moon_blade","river_trident","fate_brush"]:
		var item=r.make_gear(id,3)
		check(r.pickup(r.drop(item,p.position)),id+" pickup")
		app.action("bag")
		app.action("select/"+str(d.bag.find(item)))
		app.action("equip")
		await frames(5)
		check(d.gear[item.slot].id==id,"worn "+id)
		if G.MODELS.has(id):
			var portrait=app.ui.pack.preview._knight
			var joint={"head":"Head","chest":"Chest","feet":"Foot.R","weapon":"Weapon.R"}[item.slot]
			var mount=p.weapon if item.slot=="weapon" else p.equipment[joint]
			var other=portrait.weapon if item.slot=="weapon" else portrait.equipment[joint]
			var src=G.MODELS[id].instantiate()
			var mesh=src.find_children("*","MeshInstance3D",true,false)[0].mesh
			check(mount.visible and mount.get_child_count()==1 and mount.get_node("Paint").mesh==mesh and other.get_node("Paint").mesh==mesh,id+" field and portrait")
			src.free()
		app.back()
		if item.slot=="weapon":
			key(KEY_D,true)
			await probe(40)
			key(KEY_D,false)
			await probe(15)
			tap(KEY_J)
			await probe(65)
	check(gap<.002 and samples==360,"weapon sockets sampled "+str(samples)+" max gap "+str(gap))
	app.action("bag")
	for slot in ["head","chest","feet"]:
		app.action("worn/"+slot)
		app.action("unequip")
		await frames(3)
		var joint={"head":"Head","chest":"Chest","feet":"Foot.L"}[slot]
		check(not d.gear.has(slot) and not p.equipment[joint].visible and not app.ui.pack.preview._knight.equipment[joint].visible,"hidden "+slot)
	app.back()
	d.gear.erase("neck")
	d.gear.erase("ring")
	wear("river_trident")
	await reset([10],false)
	var far=c.spawn_enemy("far","goblin_guard",Vector3.BACK*5.97)
	far.wait=70.
	far.hp=2000.
	far.max_hp=2000.
	key(KEY_J,true)
	await frames(110)
	key(KEY_J,false)
	var rays:=0
	for j in 84:
		await physics_frame
		if c.state.has("court_waves"):rays=c.state.court_waves[0].rays.size()
	check(rays==3 and far.hp<2000.,"charged J fires three blades without a nearby enemy")
	c._retire("far")
	d.enemies.erase("far")
	wear("fate_brush")
	wear("envoy_ring")
	wear("lotus_heart")
	await reset([10])
	tap(KEY_J)
	await frames(40)
	check(foe.get("seals")==1 and d.gear.ring.get("yin",false) and d.gear.neck.get("count_hits")==1,"basic contact with brush, ring, lotus")
	tap(KEY_U)
	await frames(56)
	check(not d.gear.ring.get("yin",false) and d.gear.neck.get("count_hits",0)>1,"active art uses yin")
	foe.pos=Vector3.BACK*1.61
	foe.wait=70.
	key(KEY_J,true)
	await frames(105)
	key(KEY_J,false)
	await frames(72)
	check(not foe.has("seals"),"heavy clears mark")
	d.gear.erase("ring")
	var moon=wear("moon_blade")
	await reset([10])
	for j in 5:
		p.position=Vector3.UP*.018
		p.face=Vector3.BACK
		foe.pos=Vector3.BACK*1.59
		foe.recoil=Vector3.ZERO
		foe.lift=0.
		foe.wait=70.
		tap(KEY_J)
		await frames(68)
		check(moon.get("cuts",0)==j+1,"real moon basic "+str(j+1))
	foe.pos=Vector3.BACK*4.9
	tap(KEY_J)
	var found:=false
	for j in 60:
		await physics_frame
		found=found or c.state.has("court_waves")
	check(found,"sixth swing launches moon")
	wear("vow_knot")
	wear("shade_boots")
	for k in d.enemies.keys():
		if k!="arts_qa" and d.enemies[k].pos.length()<9.:
			c._retire(k)
			d.enemies.erase(k)
	await reset([10])
	tap(KEY_J)
	await frames(34)
	check(c.state.has("silk"),"live knot")
	foe.pos=p.position+Vector3.BACK*1.35
	foe.wait=70.
	foe.recoil=Vector3.ZERO
	p.face=Vector3.BACK
	var before:float=foe.hp
	tap(KEY_L)
	await frames(17)
	check(not c.state.has("silk") and foe.hp<before,"L snaps knot")
	before=foe.hp
	await frames(39)
	check(foe.hp<before,"delayed shade dash after roll through")
	wear("bridal_robe")
	wear("phoenix_crown")
	d.hp=5.
	c.hurt(500.,Vector3.ZERO,"goblin_guard")
	await frames(3)
	check(d.hp>0 and r.blood_moon() and d.choices.has("court_robe"),"ward and crown in live combat")
	completed=true
