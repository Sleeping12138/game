extends SceneTree
## Percentile boundaries, live reward paths and inventory round trips without campaign saves.
const Run=preload("res://scripts/run/run.gd")
const Loot=preload("res://data/abyss_loot.gd")
const Icons=preload("res://scripts/ui/bag_icons.gd")
const Models=preload("res://scripts/gear_models.gd")
const Guide=preload("res://scripts/ui/forest.gd")
const Normal={
	1:["old_copper",15],2:["violet_shard",20],3:["shell_chip",20],4:["shell_chip",15],
	5:["",0],6:["shell_chip",15],7:["old_copper",20],8:["old_copper",20],9:["",0],
	10:["violet_shard",100],11:["float_sac",15],12:["violet_shard",20],
	13:["violet_shard",20],14:["float_sac",20],15:["old_copper",20],
}
const Elites={
	16:["spine_plate","roll_plate"],17:["violet_sting","sting_lance"],19:["mane_bone","quake_gloves"],
	20:["ember_core","ember_maul"],21:["mirror_core","prism_neck"],22:["deep_claw","tide_axe"],
}
var checks:=0
var failures:=0
var seen:={}
var temp:=DirAccess.create_temp("crystal_prizes")
var game=Run.new(temp.get_current_dir())

func check(ok:bool,label:String):
	checks+=1
	if ok:return
	if failures<12:printerr("FAIL ",label)
	failures+=1

func reset(seed_value:int):
	game.new_preview(seed_value,2)
	game.d.layout={"biome":"azure","abyss":true,"abyss_exit":Vector3.RIGHT*4.,"abyss_angel":Vector3.LEFT*4.}

func expected(n:int,roll:int)->Array:
	if n in Normal:return [Normal[n][0],0] if roll<Normal[n][1] else []
	if n not in Elites or roll>=70:return []
	if roll<35:return ["radiant_ore",1]
	if roll<60:return [Elites[n][0],2]
	return [Elites[n][1],3]

func bonus(n:int,roll:int)->int:
	if n==9:return 30
	return 10 if n==5 and roll<25 else 0

func victim(n:int,key:String,exposed:=false)->Dictionary:
	var foe={"kind":"abyss_%02d"%n,"rank":2 if n==23 else 1 if n in Elites else 0,"id":key,
		"owner":"","dead":true,"exposed":1.0 if exposed else 0.0,"part":"tail" if exposed else "body"}
	game.d.enemies[key]=foe
	return foe

func percentiles():
	var ids=Run.EnemyData.AbyssRoster.IDS
	check(ids.size()==22 and 18 not in ids,"roster")
	for n in ids:
		var kind:="abyss_%02d"%n
		var guide:=Guide.mine_rewards(n)
		for roll in 100:
			var got=Loot.reward(kind,roll)
			check(got==expected(n,roll) and Loot.extra_gold(kind,roll)==bonus(n,roll),"roll %d / %d"%[n,roll])
			if not got.is_empty():
				seen[got[0]]=got[1]
				var name:String=Run.EQUIPMENT[got[0]].title if got[1]==3 else Loot.TROPHIES[got[0]]
				check(name in guide,"guide "+name)
		check(not guide.is_empty() and "弱点" not in guide and "破绽" not in guide,"guide copy")
	check(seen.size()==17 and seen.has_all(Icons.CAVE.keys()),"17 unique prizes")
	check(Guide.mine_cue({"special":"心核暴露","mode":"act"})=="","no opening cue")
	check(Guide.mine_cue({"special":"水晶弹幕","mode":"act"})=="水晶弹幕","normal warning remains")

func ledger():
	reset(841)
	var d:Dictionary=game.d
	var sample:=RandomNumberGenerator.new()
	var actual:={}
	var rewards={}
	for n in Normal.keys()+Elites.keys():
		for k in 120:
			d.objects.clear()
			var key:="test_%s_%s"%[n,k]
			var e:=victim(n,key,k%2==0)
			var coins:int=d.gold
			var xp:int=d.xp
			var pending:int=d.pending
			var need:int=game.need_xp()
			sample.state=game._loot.state
			var base:=sample.randi_range(10,18) if e.rank==0 else sample.randi_range(52,80)
			var roll:=0 if n in [9,10] else sample.randi_range(0,99)
			var prize:=expected(n,roll)
			check(game.kill(key,e.kind,e.rank,Vector3.ZERO),"accepted "+key)
			check(d.gold-coins==base+bonus(n,roll) and d.xp-xp+(d.pending-pending)*need==[10,30][e.rank],"coins and xp "+key)
			check(d.objects.size()==int(not prize.is_empty()),"one payout "+key)
			if not d.objects.is_empty():
				var it:Dictionary=d.objects.values()[0].item
				check(prize==[it.id,it.quality],"specific prize "+key)
				check(it.affixes.size()==3 if it.kind=="gear" else it.kind=="trophy" and it.count==1,"quality "+key)
				actual[it.id]=true
			if prize.is_empty() or prize[1]!=3:
				check(game._loot.state==sample.state,"one roll "+key)
			var before=[d.gold,d.kills,d.xp,d.objects.size(),game._loot.state]
			check(not game.kill(key,e.kind,e.rank,Vector3.ZERO) and before==[d.gold,d.kills,d.xp,d.objects.size(),game._loot.state],"duplicate "+key)
	check(actual.size()==17 and actual.has_all(seen.keys()),"all prizes reached in actual ledger")
	for owner in ["abyss_boss","summoner","image"]:
		var part:=victim(1,owner)
		part.owner=owner
		check(not game.kill(part.id,part.kind,part.rank,Vector3.ZERO),"no child reward")
	# Identical enemy and loot RNG, with and without an exposed part.
	for n in Elites:
		for k in 36:
			var key:="pair_%d_%d"%[n,k]
			var start=game._loot.state
			for exposed in [false,true]:
				d.objects.clear()
				var e:=victim(n,key,exposed)
				var cash=d.gold
				game._loot.state=start
				game.kill(key,e.kind,e.rank,Vector3.ZERO)
				var item={} if d.objects.is_empty() else d.objects.values()[0].item.duplicate(true)
				item.erase("uid")
				var value=[d.gold-cash,game._loot.state,item]
				if exposed:check(rewards[key]==value,"same payoff for all hits "+key)
				else:rewards[key]=value
				d.defeated.erase(key)

func bosses():
	var qualities:={}
	var slots:={}
	var potions:={}
	for seed_value in 84:
		reset(seed_value)
		var d:Dictionary=game.d
		var e:=victim(23,"abyss_boss")
		check(not game.kill(e.id,e.kind,e.rank,Vector3.ZERO),"not before fight")
		d.locked=true
		var manual=seed_value%2==1
		if manual:d.skills=[{"id":"spin","level":1}]
		var oracle=RandomNumberGenerator.new()
		oracle.state=game._loot.state
		var base=oracle.randi_range(130,170)
		check(game.kill(e.id,e.kind,e.rank,Vector3.ZERO,0.),"boss kill")
		check(d.gold==base+(0 if manual else 55),"book compensation")
		var kinds:=[]
		for o in d.objects.values():
			if o.kind!="loot":continue
			var it:Dictionary=o.item
			kinds.append(it.kind)
			if it.kind=="gear":
				check(it.id in d.pool and not it.id in seen and it.affixes.size()==it.quality,"gear from current pool")
				slots[it.id]=true
				qualities[it.quality]=true
			if it.kind=="book":check(manual and it.id=="spin","eligible manual")
			if it.kind=="potion":potions[it.id]=true
		check(kinds.count("gear")==1 and kinds.count("potion")==1 and kinds.count("book")==int(manual),"three rewards or compensation")
		check(not game.kill(e.id,e.kind,e.rank,Vector3.ZERO),"one boss payment")
	check(slots.size()>1 and qualities.size()>1 and potions.has_all(["hp","mp"]),"random boss pool")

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
			check(Models.MODELS.has(id)==(gear.slot in ["chest","weapon"]),"model "+id)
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
	reset(732)
	var e:=victim(10,"cart")
	d=game.d
	var t=game.trophy("violet_shard",0)
	t.count=19
	d.bag.append(t)
	for j in 19:d.bag.append(game.potion("hp"))
	game.kill(e.id,e.kind,e.rank,Vector3.RIGHT)
	var first=d.objects.keys()[0]
	check(game.pickup(first) and t.count==20,"full bag merge")
	var other:=victim(10,"cart2")
	game.kill(other.id,other.kind,other.rank,Vector3.LEFT)
	var last=d.objects.keys().back()
	check(not game.pickup(last) and not d.objects[last].used,"full bag keeps prize")
	var before=[d.gold,d.kills,game._loot.state,d.objects.duplicate(true)]
	check(game.save() and game.restore(),"reload")
	d=game.d
	check(not game.kill(other.id,other.kind,other.rank,Vector3.ZERO) and before==[d.gold,d.kills,game._loot.state,d.objects],"no reroll")
	check(game.sell(0) and game.pickup(last) and not game.pickup(last),"claim once after sale")

# Use the live font, wrapping and gear comparisons with long affix names.
class DetailProbe extends "res://scripts/ui/panels.gd":
	var last_pixel:=0.
	var cut:=[]
	func tx(_x,y,text,sz=20,_color=PAPER,width=-1,_center=false):
		last_pixel=maxf(last_pixel,y+sz*.65)
		if width>0 and font.get_string_size(text,0,-1,sz).x>width:cut.append(text)
		for c in str(text):
			if c.unicode_at(0)>=0x3000 and not font.has_char(c.unicode_at(0)):cut.append(c)

func details():
	reset(106)
	var h:=DetailProbe.new()
	h.run=game
	h.d=game.d
	h.font=preload("res://assets/font/Vigil.ttf")
	var pack=preload("res://scripts/ui/bag_panel.gd").new()
	pack.h=h
	for pair in Elites.values():
		var gear=game.make_gear(pair[1],3)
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
	print("Mine loot checks=",checks," failures=",failures," items=",seen.size())
	quit(int(failures>0))
