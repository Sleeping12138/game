extends "res://tests/abyss_loot_test.gd"
const Items=preload("res://data/ember_loot.gd")
const Roster=preload("res://scripts/combat/ember/roster.gd")
const NORMALS=["","cinder_shard","cast_scale","cinder_shard","hound_collar","blaze_shoe","cinder_shard","kiln_cog","cast_scale","kiln_cog","cast_scale","rite_coin","kiln_cog","kiln_cog","cast_scale","cinder_shard","rite_coin"]
const PRIZES=["forge_gloves","whale_plate","chain_blade","return_sword","mirage_neck","maw_helm","twins_ring"]
const RARE=["anvil_horn","whale_bone","marked_chain","blade_spring","scarlet_wing","maw_ring","sun_seal"]
func reset(seed_value:int):
	game.new_preview(seed_value,3)
	game.d.layout={"biome":"ember","ember_encounters":true,"ember_exit":Vector3.RIGHT*4.,"ember_angel":Vector3.LEFT*4.}

func percentiles():
	for n in range(1,26):
		for roll in 100:
			var data:={}
			var v=Items.reward(n,roll,data)
			var expect:=[]
			if n<17:
				if n in [4,5]:expect=[NORMALS[n],1]
				elif roll<20:expect=[NORMALS[n],0]
			elif n!=24:
				var index=6 if n==25 else n-17
				if roll<35:expect=["kiln_ingot",1]
				elif roll<60:expect=[RARE[index],2]
				elif roll<70:expect=[PRIZES[index],3]
				check(Items.reward(n,64,data)==[] and data.size()==1,"unique group")
			check(v==expect,"source %d draw %d"%[n,roll])
			if v:seen[v[0]]=v[1]
	seen[Items.SWORD]=3
	check(seen.size()==22 and Icons.EMBER.size()==22,"roster")
	for n in range(17,24):
		var misses:={}
		for m in range(1,5):Items.reward(17+(n-17+m)%7,99,misses)
		check(Items.guaranteed(misses) and Items.reward(n,0,misses)==[PRIZES[n-17],3],"chosen fifth")
		check(Items.reward(17+(n-17+5)%7,99,misses)==[],"single guarantee")
	check(Items.reward(21,99,{17:true,18:false,19:false,20:false})==[],"no pity after legendary")

func foe(n:int)->Dictionary:
	var id:="ember_boss" if n==24 else "kiln_%02d"%n
	var item={"id":id,"kind":Roster.slug(n),"rank":Roster.stats(Roster.slug(n)).rank,"dead":true,"owner":""}
	game.d.enemies[id]=item
	return item

func kill(n:int,lo:int,hi:int):
	var e:=foe(n)
	var rng=RandomNumberGenerator.new()
	var limits=Run.Def.COINS[e.rank]
	for i in 10000:
		rng.seed=i
		var sample=rng.state
		rng.randi_range(limits[0],limits[1])
		var roll=rng.randi_range(0,99)
		if roll>=lo and roll<=hi:
			game._loot.state=sample
			break
	check(game.kill(e.id,e.kind,e.rank,Vector3.ZERO,0.,true),"secondary kill "+str(n))
	check(not game.kill(e.id,e.kind,e.rank,Vector3.ZERO),"no reroll "+str(n))

func finds(id:String)->Array:
	var prizes:=[]
	for key in game.d.objects:
		if game.d.objects[key].get("item",{}).get("id")==id:prizes.append(key)
	return prizes

func ledger():
	for n in range(1,23):
		reset(n)
		kill(n,60 if n>=17 else 0,69 if n>=17 else 10)
		check(finds(PRIZES[n-17] if n>=17 else NORMALS[n]).size()==1,"live roll "+str(n))
	for first in [23,25]:
		reset(121+first)
		for n in range(17,21):kill(n,85,99)
		var e=foe(first)
		check(not game.kill(e.id,e.kind,1,Vector3.ZERO) and game.d.kills==4,"twin still alive")
		check(game.save() and game.restore() and Items.guaranteed(game.d.ember_groups),"guarantee restored")
		kill(48-first,80,99)
		check(game.save() and game.restore(),"after guarantee")
		var state=game._loot.state
		check(finds("twins_ring").size()==1 and game.d.kills==5 and game.d.ember_groups.size()==5 and not game.kill(e.id,e.kind,1,Vector3.ZERO) and state==game._loot.state,"twins paid once")
		kill(21,90,99)
		check(finds("mirage_neck").is_empty(),"sixth independent")

func bosses():
	for revived in [true,false]:
		var dir=DirAccess.create_temp("ember_unlocks")
		game=Run.new(dir.get_current_dir())
		reset(77)
		var e=foe(24)
		game.d.locked=true
		game.d.flawless=true
		e.egg=true
		check(not game.kill(e.id,e.kind,2,Vector3.ZERO),"egg no award")
		e.egg=false
		e.laid=true
		e.remaining=1 if revived else 0
		e.revived=revived
		for i in 20:game.d.bag.append(game.potion("mp"))
		game.d.skills=[{"id":"wave","level":1}]
		check(game.kill(e.id,e.kind,2,Vector3.ZERO,1.),"first kill")
		var key=finds(Items.SWORD)[0]
		var drop=game.d.objects[key]
		check(game.d.angel and game.d.objects.has("portal") and not game.pickup(key) and not drop.used,"full pack win")
		check(drop.item.quality==3 and drop.item.affixes.size()==3 and drop.item.white!=revived,"appearance")
		check(finds("hp").size()+finds("mp").size()==1 and finds("wave").size()==1,"potion and manual")
		check(game.save() and game.restore() and finds(Items.SWORD).size()==1,"full pack persists")
		check(game.end_run("death"),"terminal commit")
		game=Run.new(dir.get_current_dir())
		reset(13)
		check(game.d.gear.weapon.id=="rust" and Items.SWORD in game.d.pool and Items.WHITE not in game.d.pool and game.d.white_flame!=revived,"unlocks after death")
		var again=game.make_gear(Items.SWORD)
		check(again.level==0 and again.quality==3 and again.white!=revived,"fresh sword")
		e=foe(24)
		game.d.pool=["sword"]
		game.d.locked=true
		check(game.kill(e.id,e.kind,2,Vector3.ZERO) and finds("sword").size()==1 and finds(Items.SWORD).is_empty(),"repeat boss current pool")
	game=Run.new(temp.get_current_dir())

func inventory():
	reset(419)
	var d:Dictionary=game.d
	var icons:=[]
	for id in seen:
		var q=seen[id]
		var icon:=Icons.icon(id).get_image()
		check(icon.get_size()==Vector2i(20,20) and icon.detect_alpha()==Image.ALPHA_BIT and icon.get_data() not in icons,"sprite "+id)
		icons.append(icon.get_data())
		if q==3:
			var gear=game.make_gear(id,3)
			check(Models.MODELS.has(id)==(gear.slot in ["chest","weapon","head"]),"model "+id)
			check(game.sale_price(gear)==(200 if gear.slot=="weapon" else 120),"sale "+id)
			check(game.pickup(game.drop(gear,Vector3.ZERO)) and game.equip(0),"equip "+id)
			var aff=gear.affixes.duplicate()
			game.earn(500)
			check(game.forge(gear) and gear.level==1 and gear.affixes==aff,"forge "+id)
		else:
			for j in 21:game.pickup(game.drop(game.trophy(id,q),Vector3.ZERO))
			check(d.bag.size()==2 and d.bag[0].count==20 and d.bag[1].count==1,"stack limit "+id)
			var gold:int=d.gold
			check(not game.equip(0) and not game.forge(d.bag[0]),"trophy only")
			check(game.sell(0) and d.gold==gold+[10,30,80][q]*20,"stack sale "+id)
		d.bag.clear()
	var stack=game.trophy("kiln_cog",0)
	stack.count=19
	d.bag.append(stack)
	for i in 19:d.bag.append(game.potion("mp"))
	var one=game.drop(game.trophy("kiln_cog",0),Vector3.ZERO)
	var two=game.drop(game.trophy("kiln_cog",0),Vector3.ZERO)
	check(game.pickup(one) and stack.count==20 and not game.pickup(two) and not d.objects[two].used,"full bag partial stack")
	check(game.sell(0) and game.pickup(two) and not game.pickup(two),"claim once after sale")
func details():
	reset(106)
	var h:=DetailProbe.new()
	h.run=game
	h.d=game.d
	h.font=preload("res://assets/font/Vigil.ttf")
	var pack=preload("res://scripts/ui/bag_panel.gd").new()
	pack.h=h
	for id in PRIZES+[Items.SWORD]:
		var gear=game.make_gear(id,3)
		gear.affixes={"speed":.24,"mult":.12,"crit":.036}
		gear.level=Run.Def.FORGE_COSTS.size()
		h.d.gear[gear.slot]=gear.duplicate(true)
		h.last_pixel=0.
		pack._unique_details(gear,game)
		check(h.last_pixel<243.,"bag text "+gear.id)
		h.last_pixel=0.
		h.item_detail(18,32,418,gear)
		check(h.last_pixel<447.,"merchant text "+gear.id+" "+str(h.last_pixel))
		h.last_pixel=0.
		h.item_detail(40,119,668,gear)
		check(h.last_pixel<522.,"ground text "+gear.id)
		check(h.cut.is_empty(),"glyphs and text widths "+gear.id+" "+str(h.cut))
		h.cut.clear()
	h.free()

func _initialize():
	percentiles()
	ledger()
	bosses()
	inventory()
	details()
	print("Ember loot checks=",checks," failures=",failures," items=",seen.size())
	quit(int(failures>0))
