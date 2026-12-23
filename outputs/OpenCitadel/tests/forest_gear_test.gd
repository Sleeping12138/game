extends "res://tests/movement_test.gd"
## Godot --headless --fixed-fps 60 -s tests/forest_gear_test.gd
## Set GEAR_SHOTS to an existing folder in a graphical run for inventory/field captures.
const Loot=preload("res://data/forest_loot.gd")
const Icons=preload("res://scripts/ui/bag_icons.gd")
const Gear=preload("res://scripts/gear_models.gd")
const Run=preload("res://scripts/run/run.gd")
var shots:=OS.get_environment("GEAR_SHOTS")
var max_error:=0.
var sampled:=0

func capture(label:String):
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join(label+".png"))==OK,label)

func ledger():
	var folder:String=app.save_folder+"_ledger"
	var r=Run.new(folder)
	r.new_game(814)
	var actual:={}
	var i:=0
	for kind in Run.EnemyData.TYPES:
		if kind=="morgas":continue
		var counts:=[0,0,0,0,0]
		for percentile in 100:
			var prize:=Loot.reward(kind,percentile)
			counts[4 if prize.is_empty() else prize[1]]+=1
			if not prize.is_empty():
				actual[prize[0]]=true
				if Loot.Art.INDEX[prize[0]][1]!=kind:check(false,"source "+kind)
		var rate:int=20 if kind in ["moss_slime","giant_hornet","old_treant"] else 15 if kind in ["goblin_guard","goblin_berserker"] else 0
		var rank:int=Run.EnemyData.TYPES[kind].rank
		check(counts==([0,35,25,10,30] if rank else [rate,0,0,0,100-rate]),kind+" percentiles")
		var seen:={}
		for j in 120:
			i+=1
			var uid="fixture_"+str(i)
			var before=r.d.earned
			var ok=r.kill(uid,kind,rank,Vector3.ZERO)
			if not ok or r.d.objects.size()>1 or before>=r.d.earned or r.kill(uid,kind,rank,Vector3.ZERO):
				check(false,kind+" duplicate or lost reward")
			for obj in r.d.objects.values():
				seen[obj.item.id]=true
				if Loot.Art.INDEX[obj.item.id][1]!=kind:check(false,"mixed pool")
			r.d.objects.clear()
		check(seen.size()==(3 if rank else 1 if rate else 0),kind+" real kill pools")
	check(actual.size()==23 and actual.has_all(Loot.Art.INDEX.keys()),"all 23 icons reachable")
	var images:=[]
	for id in actual:
		var icon=Icons.icon(id).get_image()
		check(icon.get_size()==Vector2i(20,20) and icon.get_data() not in images and icon.detect_alpha()==Image.ALPHA_BIT and not Icons.icon(id)==Icons.icon("?"),id+" unique sprite")
		images.append(icon.get_data())
	for j in 21:
		r.pickup(r.drop(r.trophy("ancient_bark",0),Vector3.ZERO))
	check(r.d.bag.size()==2 and r.d.bag[0].count==20 and r.d.bag[1].count==1,"21 -> 20 + 1")
	for j in 18:r.d.bag.append(r.potion("hp"))
	var bundle=r.trophy("ancient_bark",0)
	bundle.count=20
	var id=r.drop(bundle,Vector3.ZERO)
	check(r.pickup(id) and r.d.bag[1].count==20 and r.d.objects[id].item.count==1 and not r.can_pickup(id),"full bag keeps exact remainder")
	check(not r.equip(0) and not r.learn(0) and not r.forge(r.d.bag[0]),"no consume, equip or forge")
	var gold=r.d.gold
	check(r.sell(0) and r.d.gold==gold+200 and r.pickup(id) and not r.pickup(id),"sale and reclaim")
	r.sort_bag()
	check(r.save(),"save stacks")
	var restored=Run.new(folder)
	check(restored.restore() and restored.d.bag==r.d.bag and restored.d.gold==r.d.gold,"stack persistence")
	check(restored.sale_price(r.trophy("ritual_coin",1))==30 and restored.sale_price(r.trophy("soul_crystal",2))==80,"tier prices")

func grips(p):
	var socket=p.weapon
	var distance=socket.global_position.distance_to(p.blade_frame().origin)
	max_error=maxf(max_error,distance)
	sampled+=1

func play():
	ledger()
	app.start(354)
	await frames(8)
	var r=app.run
	var p=app.player
	var d:Dictionary=r.d
	var gear_ids=["helm","plate","legs","boots","wings"]
	for kind in Loot.ELITES: gear_ids.append(Loot.ELITES[kind][2])
	for id in gear_ids:
		var item=r.make_gear(id,3 if id in Loot.Art.INDEX else 1)
		check(r.pickup(r.drop(item,p.position)),id+" pickup")
		app.action("bag")
		app.action("select/"+str(d.bag.find(item)))
		app.action("equip")
		await frames(4)
		var portrait=app.ui.pack.preview._knight
		var joint={"head":"Head","chest":"Chest","legs":"Thigh.R","feet":"Foot.R","weapon":"Weapon.R"}[item.slot]
		var mount=p.weapon if item.slot=="weapon" else p.equipment[joint]
		var other=portrait.weapon if item.slot=="weapon" else portrait.equipment[joint]
		var src=Gear.MODELS[id].instantiate()
		var mesh=src.find_children("*","MeshInstance3D",true,false)[0].mesh
		check(mount.visible and mount.get_child_count()==1 and mount.get_node("Paint").mesh==mesh and other.get_node("Paint").mesh==mesh,id+" field and portrait match")
		src.free()
		if not shots.is_empty() and item.slot=="weapon":
			app.action("worn/weapon")
			app.toast=""
			await frames(4)
			await capture("wear_"+id)
		app.back()
		if item.slot!="weapon":continue
		for j in 65:
			var direction=KEY_D if gear_ids.find(id)%2==0 else KEY_A
			if j==12:key(direction,true)
			if j==60:key(direction,false)
			await physics_frame
			grips(p)
		tap(KEY_J)
		var attack:=false
		for j in 74:
			await physics_frame
			grips(p)
			attack=attack or p.avatar.melee.clip!="Guard"
		check(attack,id+" normal attack")
	check(max_error<.002 and sampled>=800,"grip samples %d worst %.5f mm"%[sampled,max_error*1000])
	for id in ["gloves","neck","ring"]:
		var item=r.make_gear(id,0)
		d.bag.append(item)
		var model=p.model_key
		r.equip(d.bag.size()-1)
		p.outfit(d.gear)
		check(model==p.model_key and not Gear.MODELS.has(id),id+" stat only")
	var keep=d.gear.weapon.duplicate(true)
	check(app.save(),"save equipped gear")
	var loaded=Run.new(app.save_folder)
	check(loaded.restore() and loaded.d.gear.weapon==keep and loaded.d.gear.feet.id=="wings","equipped gear persistence")
	await shop_and_stacks()
	if not shots.is_empty():await gallery()
	completed=true

func shop_and_stacks():
	var r=app.run
	var d=r.d
	var hero=app.player
	var shop=""
	for id in d.objects:
		if d.objects[id].kind=="shop":
			shop=id
			break
	check(shop!="","traveling merchant in field")
	if shop=="": return
	var home:Vector3=hero.position
	hero.position=d.objects[shop].pos+Vector3.UP*.04+Vector3.RIGHT*1.28
	app.follow(0.,true)
	await frames(7)
	var full=r.trophy("slime_gel",0)
	full.count=19
	d.bag=[full]
	for i in 19: d.bag.append(r.potion("hp"))
	var id=r.drop(r.trophy("slime_gel",0),hero.position)
	await frames(15)
	check(app.current==id and app.can_pick_up_current(),"full grid still offers partial stack")
	tap(KEY_E)
	await frames(3)
	check(d.bag.size()==20 and full.count==20 and d.objects[id].used,"E fills stack")
	var saved=Run.new(app.save_folder)
	check(saved.restore() and saved.d.bag[0].count==20,"pickup saves merged count")
	app.find_nearby()
	check(shop in app.nearby,"merchant accessible")
	app.interact(shop)
	app.action("source/bag")
	app.action("select/0")
	await frames(4)
	var cash=d.gold
	app.action("sell")
	check(d.bag.size()==19 and d.gold==cash+200,"merchant accepts whole stack")
	app.back()
	hero.position=home
	hero.velocity=Vector3.ZERO
	app.follow(0.,true)
	await frames(5)

func gallery():
	var r=app.run
	var d=r.d
	var p=app.player
	r.message=""
	app.toast=""
	d.bag.clear()
	for kind in Loot.ELITES:
		var id=Loot.ELITES[kind][2]
		if id!=d.gear.weapon.id:d.bag.append(r.make_gear(id,3))
	for i in 2:
		for kind in Loot.ELITES:
			var t=r.trophy(Loot.ELITES[kind][i],i+1)
			t.count=1+d.bag.size()%4
			d.bag.append(t)
	for kind in ["moss_slime","old_treant"]:
		var t=r.trophy(Loot.NORMAL[kind][0],0)
		t.count=20
		d.bag.append(t)
	app.action("bag")
	app.toast=""
	app.action("worn/weapon")
	await frames(9)
	await capture("inventory")
	app.action("select/17")
	await frames(5)
	await capture("trophy")
	app.back()
	p.face=Vector3(.92,0.,-.39).normalized()
	d.face=p.face
	app.set_zoom(.58)
	await frames(90)
	await capture("field")
	for i in 5:
		var item=d.bag.pop_at(0 if i%2==0 else 6)
		r.drop(item,p.position+app.pad.RIGHT*(i-2)*1.36-app.pad.FORWARD*1.56)
	await frames(12)
	await capture("drops")
