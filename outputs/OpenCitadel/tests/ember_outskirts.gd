extends "res://tests/ember_encounters.gd"
## Simulate a v1 run with an open bridge, an opened cache, one defeated elite
## and one surviving twin. Resume twice and clear both circuits, in mixed order.
const Items=preload("res://data/ember_loot.gd")
const Plan=preload("res://scripts/world/ember/plan.gd")

func remount():
	check(app.save(),"checkpoint")
	app.sound.stop_all()
	await frames()
	app.free()
	await frames()
	await boot()
	check(app.page()=="pause" and app.live,"continued")
	app.back()

func fell(key:String):
	var e:Dictionary=d.enemies[key]
	visit(e.home+Vector3.RIGHT*.5)
	c._damage_enemy(e,9999.)
	if not e.dead:c._damage_enemy(e,9999.)
	check(e.dead,"dead "+key)

func verify():
	await boot()
	check(Book.complete(d.layout),"all 49 bodies including a single boss")
	var bad:Dictionary=d.layout.duplicate()
	bad.spawns=d.layout.spawns.duplicate()
	bad.spawns[0]=bad.spawns[1]
	check(not Book.complete(bad),"reject repeated id")
	var original:Dictionary=d.layout.duplicate(true)
	original.ember_city=1
	for key in Plan.Outer.SITES:original.districts.erase(key)
	original.spawns=original.spawns.filter(func(s):return not s.id.begins_with("rim_"))
	for id in d.enemies.keys():
		if id.begins_with("rim_"):d.enemies.erase(id)
	d.layout=original
	d.ember_drawbridge=true
	d.objects.cache_a.used=true
	fell("kiln_17")
	fell("kiln_25")
	check(d.kills==1 and d.enemies.kiln_23.inherit,"prior twin inherited and did not pay")
	var ledger:Dictionary=d.ember_groups.duplicate()
	var drops:Dictionary=d.objects.duplicate(true)
	var coordinate:Vector3=app.player.position
	var seen:Dictionary=d.seen.duplicate()
	var old_id:String=d.run_id
	await remount()
	check(d.layout.ember_city==Plan.VERSION and Book.complete(d.layout),"upgrade on resume")
	check(d.enemies.size()==49 and d.run_id==old_id and d.kills==1,"same run plus 24 new bodies")
	check(d.ember_drawbridge and d.objects==drops and d.ember_groups==ledger,"bridge, caches, floor loot and ledger")
	check(d.pos==coordinate and d.seen.has_all(seen.keys()),"position and previous discoveries")
	check(d.enemies.kiln_17.dead and not d.enemies.rim_17.dead,"old kill not revived")
	check(d.enemies.kiln_23.inherit and not d.enemies.rim_23.get("inherit",false),"separate inherited weapons")
	check(kiln.other(d.enemies.rim_23).id=="rim_25" and kiln.other(d.enemies.kiln_23).is_empty(),"mate on correct circuit")
	fell("rim_23")
	check(d.kills==1 and d.enemies.rim_25.inherit and d.enemies.kiln_23.inherit,"opposite twin survives independently")
	fell("kiln_23")
	check(d.kills==2 and d.ember_groups.has(23) and not d.ember_groups.has(Items.encounter(23,true)),"first pair paid")
	fell("rim_25")
	check(d.kills==3 and d.ember_groups.has(Items.encounter(23,true)),"second pair paid")
	fell("rim_17")
	check(d.kills==4 and d.ember_groups.size()==4,"both minotaurs paid")
	var wallet:Dictionary={17:false,117:false,23:false,123:false}
	check(Items.reward(18,99,wallet,true)==["whale_plate",3] and Items.reward(18,99,wallet).is_empty() and wallet.size()==6,"one fifth-group guarantee across both circuits")
	for e in d.enemies.values():
		if e.dead or e.rank==2:continue
		fell(e.id)
	check(d.kills==46 and d.defeated.size()==48 and d.ember_groups.size()==14,"32 ordinary and 14 elite rewards")
	var rng=app.run._loot.state
	check(not app.run.kill("rim_25",d.enemies.rim_25.kind,1,d.pos) and rng==app.run._loot.state,"no second payout")
	await remount()
	check(d.kills==46 and d.ember_groups.size()==14 and d.enemies.values().filter(func(e):return not e.dead).size()==1,"no respawn after second restore")
	app.sound.stop_all()
	app.free()
	await frames()
	print("Ember outer districts checks=",checks," failures=",failed)
	quit(int(failed>0))
