extends "res://tests/abyss_actions.gd"
## Synthetic water and cliff edges over the normal mine support grid. The
## test actors, procs, defenses, kill ledger and inventory are all real.
const DropSite=preload("res://scripts/world/azure/loot_ground.gd")
const Plan=preload("res://scripts/world/azure/plan.gd")
const Gear=preload("res://scripts/combat/cave_effects.gd")

func barrier(h:float):
	for z in range(-30,-7):
		for x in [27,28]:mine.world.floors[Plan.cell(x,z)]=h

func place(p:Vector3)->Vector3:
	return DropSite.resolve(c,e,p)

func shores():
	build(2,X)
	var random_before=r._loot.state
	var spot:=BASE+X*.23-Z*.12
	check(place(spot+UP*5.).is_equal_approx(spot),"airborne drop projected vertically")
	barrier(-3.)
	for id in [2,8,11,13,14,22]:
		e.kind="abyss_%02d"%id
		for sign_side in [-1.,1.]:
			hero.position=BASE+X*(sign_side*4.)
			d.safe_pos=hero.position
			var expected:=29.5 if sign_side>0. else 26.5
			var drop:=place(BASE+UP*3.)
			check(is_equal_approx(drop.x,expected) and mine.world.open(drop,.32),"same bank "+e.kind+" "+str(expected))
			hero.position=BASE-UP*1.4
			check(place(BASE).is_equal_approx(drop),"last dry bank when swimming")
	hero.position=BASE+X*4.
	# The other bank is closer but unreachable without crossing deep water.
	check(place(BASE-2.*X).x>29.,"no crossing to a closer opposite bank")
	barrier(-99.)
	check(place(BASE-9.*UP).is_equal_approx(BASE+X),"pit")
	mine.world.blocks.append({"p":BASE+X,"r":.44})
	var clear:=place(BASE)
	check(mine.world.open(clear,.32) and clear.distance_to(BASE+X)>.75,"avoid dynamic rock")
	mine.world.blocks.clear()
	barrier(1.18)
	mine.world.floors[Plan.cell(28,-19)]=-.24
	mine.world.floors[Plan.cell(29,-19)]=.06
	mine.world.floors[Plan.cell(30,-19)]=.33
	mine.world.floors[Plan.cell(31,-19)]=.66
	mine.world.floors[Plan.cell(32,-19)]=.99
	check(is_equal_approx(place(BASE).y,-.24),"shallow ledge")
	check(random_before==r._loot.state,"placement does not touch loot RNG")
	build(23,X)
	check(place(BASE+X*10.).is_equal_approx(BASE),"boss trio fits inside arena")
	check(place(BASE+X*2.+UP*3.).is_equal_approx(BASE+X*2.),"boss drops on flat arena floor")

func equip_item(id:String):
	var gear=r.make_gear(id,3)
	d.gear[gear.slot]=gear
	c._sheet=r.stats()
	c._sheet.atk=10.
	c._sheet.crit=0.
	return gear

func hit(serial:int,action:=1,step:=0,ratio:=0.)->float:
	c.state.v3={"serial":serial,"action":action,"slam_step":step,"ratio":ratio}
	var before:float=e.hp
	c.weapon_damage(e,1.,true,action)
	return before-e.hp

func effects():
	build(17,X)
	var actor=mine.by_id[e.id]
	hero.position=BASE+X*2.5
	e.hp=300.
	e.max_hp=300.
	e.exposed=1.
	actor.exposed=true
	e.part="tail"
	equip_item("sting_lance")
	check(is_equal_approx(hit(1),12.5*DB.WEAK),"lance with moving part defense")
	equip_item("tide_axe")
	e.face=Z
	actor.face=Z
	check(is_equal_approx(hit(2),13.5*DB.WEAK),"pincer does not double the exposure multiplier")
	var gloves=equip_item("quake_gloves")
	hit(3)
	hit(4)
	check(is_equal_approx(hit(5),13.*DB.WEAK) and gloves.quake_count==0,"shockwave echo on live mine target")
	actor.exposed=false
	e.exposed=0.
	equip_item("ember_maul")
	hit(6,5,1,1.)
	hit(6,5,2,1.)
	var hp:float=e.hp
	d.elapsed+=2.
	Gear.pools(c)
	check(is_equal_approx(hp-e.hp,4.) and not c.state.has("cave_pools"),"one pool, two ticks in the mine")
	var next:Dictionary=c.spawn_enemy("second","abyss_01",BASE+Z*1.8)
	c._wake()
	var neck=equip_item("prism_neck")
	hp=next.hp
	var before:float=e.hp
	c.weapon_damage(e,1.,false,3,true,{"hits":0})
	check(neck.has("prism_ready") and is_equal_approx(hp-next.hp,(before-e.hp)*.4),"refraction between two streamed actors")
	var plate=equip_item("roll_plate")
	d.roll_cd=.8
	Gear.begin(c)
	d.roll_cd=.35
	Gear.begin(c)
	hp=d.hp
	mine.by_id[e.id].p=e.pos
	e.aggro=true
	var expected:float=10.*100./(100.+r.stats().def)*.75
	d.hp=70.
	c.hurt(10.,X,e.kind)
	check(absf(70.-d.hp-expected)<.001 and plate.has("guard_ready"),"post-roll guard in mine combat")

func test():
	await physics_frame
	shores()
	effects()
	arena.free()
	print("Cave ground and mine combat checks=",checks," failures=",failures)
	quit(int(failures>0))
