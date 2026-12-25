extends "res://tests/cave_gear_effects_test.gd"
const Roll=preload("res://data/crimson_loot.gd")
const Icons=preload("res://scripts/ui/bag_icons.gd")
const Models=preload("res://scripts/gear_models.gd")
const Cast=preload("res://scripts/combat/crimson/roster.gd")
const Vigil=preload("res://assets/font/Vigil.ttf")

func roll_table():
	var names:={}
	var all:={}
	for key in Cast.ROWS:
		var counts:=[0,0,0,0,0]
		for n in 100:
			if key=="crimson_22":
				var winner:=Roll.bride(n)
				if winner!="":all[winner]=3
				counts[Roll.BRIDE.find(winner) if winner!="" else 3]+=1
			else:
				var pick:=Roll.draw(key,n)
				if not pick.is_empty():all[pick[0]]=pick[1]
				counts[pick[1] if not pick.is_empty() else 4]+=1
		if key=="crimson_22":check(counts==[15,15,15,55,0],"15 × 3 exclusive, 55 regular")
		elif Cast.ROWS[key].rank==1:check(counts==[0,35,25,10,30],key+" elite split")
		else:check(counts[0]==Roll.NORMAL[key][1] and counts[4]==100-counts[0],key+" common split")
	all.bride_tear=2
	check(all.size()==29 and Icons.REGALIA.size()==29 and Roll.TROPHIES.size()==20,"full catalog")
	for id in all:
		var obj:Dictionary=r.make_gear(id,3) if all[id]==3 else r.trophy(id,all[id])
		var title:String=r.name_of(obj)
		var image:Image=Icons.icon(id).get_image()
		var ok:bool=image.get_size()==Vector2i(20,20)
		for y in 20:
			for x in 20:ok=ok and image.get_pixel(x,y).a in [0.,1.]
		for ch in title+r.describe(obj):
			if ch.unicode_at(0)>0x4e00 and not Vigil.has_char(ch.unicode_at(0)):
				ok=false
				print("missing glyph ",ch)
		check(ok and title!="" and not names.has(title) and not id in d.pool,"identity, icon & CJK "+title)
		names[title]=1
		check(Models.MODELS.has(id)==(obj.slot in ["weapon","chest","feet","head"]),"rig policy "+id)
		if all[id]!=3:
			d.bag.clear()
			var price:int=[10,30,80][all[id]]
			var before:int=d.gold
			var l1:String=r.drop(obj,Z)
			var l2:String=r.drop(r.trophy(id,all[id]),Z)
			check(r.pickup(l1) and r.pickup(l2) and d.bag.size()==1 and d.bag[0].count==2 and r.sell(0) and d.gold==before+2*price,"pickup, stack & sell "+title)
		else:
			check(r.sale_price(obj)==(200 if obj.slot=="weapon" else 120),"legend price "+title)

func payout():
	var temp_dir=DirAccess.create_temp("regalia")
	var flags:={}
	for seed_value in 120:
		var session=Run.new(temp_dir.get_current_dir())
		session.new_preview(seed_value,4)
		var state=session.d
		state.layout={"biome":"crimson","procession":1,"spawns":[]}
		state.objects={"forge":{"kind":"forge","pos":Z,"used":false}}
		var legendary:=false
		for key in Roll.ELITES:
			state.enemies[key]={"kind":key,"id":key,"rank":1,"dead":true,"owner":""}
			var before:int=state.objects.size()
			if not session.kill(key,key,1,Z) or state.objects.size()>before+1 or session.kill(key,key,1,Z):
				check(false,"single kill ledger")
			for o in state.objects.values():
				if o.kind=="loot" and o.item.kind=="gear":legendary=true
		if legendary and not flags.has("lock"):
			check(not session.court_reforge("forge") and not Roll.eligible(state),"ground item disables second chance")
			flags.lock=true
		if not legendary and not flags.has("claim"):
			var cash=state.gold
			var count:int=state.bag.size()
			while state.bag.size()<20:session._store_item(session.potion("hp"))
			var rng=session._loot.state
			check(not session.court_reforge("forge") and session._loot.state==rng and Roll.eligible(state),"full bag keeps roll")
			state.bag.resize(count)
			check(session.court_reforge("forge") and state.bag.size()==count+1 and state.gold==cash and state.bag.back().quality==3,"free once")
			check(session.save() and session.restore() and not session.court_reforge("forge"),"claim survives save")
			state=session.d
			flags.claim=true
		state.enemies.crimson_boss={"kind":"crimson_22","id":"crimson_boss","rank":2,"dead":true}
		state.locked=true
		state.objects.clear()
		var ok=session.kill("crimson_boss","crimson_22",2,Z)
		var counts:={}
		for o in state.objects.values():
			counts[o.item.kind]=counts.get(o.item.kind,0)+1
			if o.item.kind=="gear":flags[o.item.id if o.item.id in Roll.BRIDE else "gear"]=true
		if not ok or counts!={"gear":1,"potion":1,"book":1,"trophy":1} or session.kill("crimson_boss","crimson_22",2,Z):check(false,"boss drops "+str(counts))
	check(flags.size()==6,"all four boss outcomes and both reforge paths "+str(flags))

func test():
	await fixture()
	roll_table()
	payout()
	var a:Dictionary=enemy("aaa",Z*1.04)
	var b:Dictionary=enemy("bbb",Z*3.)
	arm("fate_brush")
	for i in 6:strike(a,i+1)
	check(a.seals==5,"5 seal maximum")
	approx(strike(a,7,5,1,.4),225.,"5 seals pay once")
	approx(strike(a,7,5,2,1.),100.,"tremor does not explode again")
	arm("envoy_ring")
	d.mp=0.
	strike(a,8)
	var pre:float=a.hp
	c.weapon_damage(a,1.,false,2,true,{"hits":0})
	approx(pre-a.hp,130.,"yin consumed by art")
	approx(d.mp,3.,"mana gain")
	c.weapon_damage(a,1.,false,2,true,{"hits":1})
	approx(d.mp,3.,"no double mana")
	d.gear.erase("ring")
	arm("lotus_heart")
	for i in 7:approx(strike(a,10+i),100.+4.*mini(i+1,5),"eye "+str(i))
	approx(strike(b,18),104.,"new target")
	d.elapsed+=3.
	approx(strike(b,19),104.,"gaze expires")
	arm("vow_knot")
	strike(a,20)
	pre=a.hp
	c.regalia.advance(c,true)
	c.regalia.advance(c,true)
	approx(pre-a.hp,100.,"tether snaps exactly once")
	c.regalia.advance(c,false)
	strike(a,21)
	check(not c.state.has("silk"),"knot cooldown")
	d.elapsed+=5.
	strike(a,22)
	d.elapsed+=3.
	pre=a.hp
	c.regalia.advance(c,true)
	approx(pre-a.hp,0.,"expired cord")
	c.regalia.advance(c,false)
	d.gear.erase("neck")
	arm("river_trident")
	c.state.v3={"serial":24,"action":5,"slam_step":1,"ratio":.8}
	c.regalia.release(c,true)
	check(not c.state.has("court_waves"),"partial charge")
	c.state.v3.ratio=1.
	c.regalia.release(c,true)
	c.regalia.release(c,true)
	check(c.state.court_waves.size()==1 and c.state.court_waves[0].rays.size()==3,"three lanes, one cast")
	pre=a.hp
	for i in 30:
		d.elapsed+=DT
		c.regalia.advance(c,false)
	approx(pre-a.hp,60.,"overlapping waves hit once")
	var blade:=arm("moon_blade")
	for i in 5:
		strike(a,30+i)
		strike(b,30+i)
		check(blade.cuts==i+1,"one count per swing")
	c.state.v3.serial=35
	c.regalia.release(c,false)
	c.regalia.release(c,false)
	pre=a.hp
	var other:float=b.hp
	d.elapsed+=.5
	c.regalia.advance(c,false)
	approx(pre-a.hp,150.,"moon first")
	approx(other-b.hp,150.,"moon pierces")
	check(not c.state.has("court_waves"),"wave cleared")
	arm("shade_boots")
	c.regalia.advance(c,false)
	for i in 8:
		hero.position+=Z*.23
		c.regalia.advance(c,true)
	pre=a.hp
	d.elapsed+=.49
	c.regalia.advance(c,false)
	approx(pre-a.hp,0.,"ghost waits")
	d.elapsed+=.16
	c.regalia.advance(c,false)
	approx(pre-a.hp,60.,"ghost enters target")
	arm("phoenix_crown")
	var haste:float=r.stats().haste
	d.hp=25.
	r.hurt(6.,true)
	approx(r.stats().haste,haste*1.25,"blood moon haste")
	approx(r.hurt(10.,true),8.,"blood moon guard")
	d.elapsed+=6.01
	r.tick(.01)
	approx(r.stats().haste,haste,"6 seconds and still on cooldown")
	d.elapsed+=39.
	r.tick(.01)
	check(r.blood_moon(),"moon cooldown reset")
	arm("bridal_robe")
	r.hurt(999.,true)
	approx(d.hp,r.stats().hp*.25,"ward restores quarter hp")
	check(r.save() and r.restore(),"ward saved")
	d=r.d
	d.gear.chest=r.make_gear("bridal_robe",3)
	r.hurt(999.,true)
	approx(d.hp,0.,"one ward across reload and duplicate copy")
	arena.free()
	print("Crimson gear checks=",checks," failures=",failures)
	quit(int(failures>0))
