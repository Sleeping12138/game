extends "res://tests/combat_test.gd"
## Direct deterministic checks using the game's real Combat, player stats, HP,
## saves, shields, visibility raycasts and equipment swapping. No loot overrides.
const Gear = preload("res://scripts/combat/cave_effects.gd")

func arm(id: String) -> Dictionary:
	var item: Dictionary = r.make_gear(id, 0)
	d.gear[item.slot] = item
	c._sheet = r.stats()
	c._sheet.crit = 0.
	c._sheet.atk = 100.
	return item

func enemy(id: String, at: Vector3):
	var e: Dictionary = c.spawn_enemy(id, "goblin_guard", at)
	e.wait = 90.
	e.exposed = 90.
	e.hp = 5000.
	e.max_hp = 5000.
	c._wake()
	return e

func strike(e: Dictionary, serial: int, action := 1, step := 0, ratio := 0.) -> float:
	c.state.v3 = {"serial":serial,"action":action,"slam_step":step,"ratio":ratio}
	var hp: float = e.hp
	c.weapon_damage(e, 1., true, action)
	return hp - e.hp

func approx(a: float, b: float, reason: String):
	check(absf(a - b) < .001, reason + " (%.3f, expected %.3f)" % [a,b])

func test():
	await fixture()
	var a: Dictionary = enemy("first", Z * 2.49)
	var b: Dictionary = enemy("second", Z * 2.5 + X)
	arm("sting_lance")
	approx(c._sheet.reach,3.2,"lance reach")
	approx(strike(a,1),100.,"inside threshold")
	a.pos = Z * 2.5
	approx(strike(a,2),125.,"2.5 m inclusive")
	approx(strike(a,3,5,1,1.),100.,"no lance bonus on charged attacks")
	var prev: float = a.hp
	c.weapon_damage(a,1.,false,1,true,{"hits":0})
	approx(prev - a.hp,100.,"no lance bonus on active arts")
	var gloves := arm("quake_gloves")
	strike(a,4)
	strike(b,4)
	check(gloves.quake_count == 1,"one count per swing across multiple targets")
	strike(a,5)
	d.elapsed += 3.
	strike(a,6)
	check(gloves.quake_count == 1,"three-second gap resets sequence")
	strike(a,7)
	a.shield = 25.
	prev = b.hp
	d.skills=[{"id":"blood","level":2,"branch":0,"cd":0.}]
	d.blood=3.
	d.hp=25.
	var energy = d.energy
	var mana = d.mp
	approx(strike(a,8),130.,"glove wave includes original target after shields")
	approx(prev-b.hp,30.,"secondary wave uses actual damage")
	approx(d.hp,30.,"only the direct strike siphons")
	check(energy==d.energy and mana==d.mp and gloves.quake_count==0,"secondary hit cannot re-proc")
	d.skills[0].branch=2
	d.skills[0].level=3
	d.mp=0.
	b.hp=1.
	Gear._bonus(c,b,1.)
	check(b.dead and d.kills==1 and d.mp==0. and d.blood==3.,"lethal secondary damage resolves once without mana or buff extension")
	b=enemy("replacement",2.5*Z + X)
	d.blood=0.
	strike(a,9)
	strike(a,11)
	check(gloves.quake_count==1,"miss between swings interrupts glove combo")
	d.gear.erase("hands")
	var axe := arm("tide_axe")
	approx(c._sheet.reach,2.4,"axe reach")
	a.face = -Z
	approx(strike(a,9),100.,"frontal attack")
	a.face = Z
	approx(strike(a,10),100.,"rear attack")
	a.face = X
	approx(strike(a,11),135.,"side attack")
	approx(strike(a,12),100.,"same target cooldown")
	b.face = X
	approx(strike(b,12),135.,"different target independent cooldown")
	arm("tide_axe")
	approx(strike(a,13),135.,"second weapon instance")
	d.gear.weapon=axe
	approx(strike(a,14),100.,"same weapon cooldown survives swap")
	d.elapsed+=2.
	approx(strike(a,15),135.,"side attack ready after two seconds")
	check(r.save(),"persist equipped cooldown")
	await fixture(false,true)
	a=d.enemies.first
	c._sheet=r.stats()
	c._sheet.atk=100.
	c._sheet.crit=0.
	approx(strike(a,16),100.,"cooldown restored")
	await fixture()
	a=enemy("first",2.*Z)
	var neck:=arm("prism_neck")
	c.weapon_damage(a,1.,false,3,true,{"hits":0})
	check(not neck.has("prism_ready"),"single target does not spend cooldown")
	b=enemy("second",2.*Z + X*4.01)
	c.weapon_damage(a,1.,false,3,true,{"hits":0})
	check(not neck.has("prism_ready"),"out of range")
	b.pos = 2.*Z + X*4.
	var wall:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(.3,4.,2.)
	wall.add_child(col)
	wall.position=2.*Z + X*2.
	arena.add_child(wall)
	await physics_frame
	await physics_frame
	c.weapon_damage(a,1.,false,3,true,{"hits":0})
	check(not neck.has("prism_ready"),"line of sight blocked")
	wall.free()
	await physics_frame
	prev=b.hp
	a.shield=20.
	c.weapon_damage(a,1.,false,10,false,{"hits":0})
	approx(prev-b.hp,32.,"4m exact boundary, first projectile, actual damage")
	prev=b.hp
	c.weapon_damage(a,1.,false,3,true,{"hits":0})
	approx(prev-b.hp,0.,"three-second refract cooldown")
	d.elapsed+=3.
	c.weapon_damage(a,1.,false,3,true,{"hits":1})
	c.weapon_damage(a,1.,false,3,false,{"hits":0,"kind":"echo"})
	approx(prev-b.hp,0.,"later hits and delayed effects ignored")
	c.weapon_damage(a,1.,false,3,true,{"hits":0})
	approx(prev-b.hp,40.,"next cast after cooldown")
	await fixture()
	a=enemy("first",2.*Z)
	b=enemy("second",2.*Z + X)
	arm("ember_maul")
	approx(c._sheet.reach,2.2,"maul reach")
	strike(a,20,5,1,.999)
	check(not c.state.has("cave_pools"),"partial charge does not ignite")
	strike(a,21,5,1,1.)
	strike(b,21,5,1,1.)
	strike(a,21,5,2,1.)
	strike(a,21,5,3,1.)
	check(c.state.cave_pools.size()==1,"one field across primary contacts and aftershocks")
	b.pos=2.*Z + 2.*X
	prev=a.hp
	var hp2:float=b.hp
	c._sheet.atk=800.
	d.elapsed+=.999
	Gear.pools(c)
	approx(prev-a.hp,0.,"no premature tick")
	d.elapsed+=.001
	Gear.pools(c)
	approx(prev-a.hp,20.,"first tick uses attack at original impact")
	approx(hp2-b.hp,0.,"leaving the field prevents damage")
	check(r.save(),"save active field")
	await fixture(false,true)
	a=d.enemies.first
	d.elapsed+=1.
	Gear.pools(c)
	approx(prev-a.hp,40.,"second tick after restore")
	check(not c.state.has("cave_pools"),"expires after two seconds")
	arm("ember_maul")
	strike(a,22,5,1,1.)
	prev=a.hp
	d.elapsed+=2.1
	Gear.pools(c)
	approx(prev-a.hp,40.,"one long tick resolves both due pulses without duplicates")
	await fixture()
	arm("roll_plate")
	d.hp=100.
	var base:float = Gear.incoming(c,10.,"contact")
	d.roll_cd=.50
	sim(1)
	d.roll_cd=.36
	sim(1)
	approx(Gear.incoming(c,10.,"spike"),base,"spike does not consume chest")
	c.state.roar_shield = 100.
	approx(Gear.incoming(c,10.,"contact"),0.,"fully absorbed hit does not consume chest")
	approx(c.state.roar_shield,100.-base,"shield still absorbs normal amount")
	c.state.roar_shield = 1.
	approx(Gear.incoming(c,10.,"contact"),(base-1.)*.75,"first uncovered hit reduced")
	approx(Gear.incoming(c,10.,"contact"),base,"only first hit")
	d.roll_cd=.50
	sim(1)
	d.roll_cd=.36
	sim(1)
	approx(Gear.incoming(c,10.,"contact"),base,"five-second cooldown")
	d.elapsed+=5.
	d.roll_cd=.50
	sim(1)
	d.roll_cd=.36
	sim(1)
	d.elapsed+=1.5
	approx(Gear.incoming(c,10.,"contact"),base,"guard ends after 1.5 seconds")
	d.roll_cd=.50
	sim(1)
	d.roll_cd=.36
	sim(1)
	d.elapsed+=1.49
	approx(Gear.incoming(c,10.,"poison"),base*.75,"enemy poison inside new guard window")
	print("CAVE EFFECTS checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0))
