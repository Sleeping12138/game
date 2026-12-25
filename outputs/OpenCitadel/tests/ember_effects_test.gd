extends "res://tests/ember_encounters.gd"
## Control distances, attack stats and the combat clock. Use the actual stage,
## capsule and terrain queries, enemy defences, roll, reward and save routines.
const Gear=preload("res://scripts/combat/ember_equipment.gd")
const Landing=preload("res://scripts/world/ember/loot_ground.gd")
const Motion=preload("res://data/movement.gd")
const Y=Vector3.UP
var a:Dictionary
var b:Dictionary
var pos:Vector3
var axis:Vector3
var s:Dictionary
var r
func equip(id:String)->Dictionary:
	var item:Dictionary=r.make_gear(id,3)
	item.affixes.clear()
	r._store_item(item)
	check(r.equip(d.bag.size()-1),"wear "+id)
	app.player.outfit(d.gear)
	c._sheet=r.stats()
	c._sheet.atk=100.
	c._sheet.crit=0.
	return item
func close(x:float,y:float,label:String):
	check(absf(x-y)<.001,"%s   %.3f vs %.3f"%[label,x,y])
func strike(e:Dictionary,cut:int,n:int)->float:
	s.action=cut
	s.combo=cut if cut<5 else 0
	s.serial=n
	var hp:float=e.hp
	c.weapon_damage(e,1.,true,cut)
	return hp-e.hp
func fly(n:int):
	for i in n:
		d.elapsed+=1./60.
		c.fx.begin()
		Gear.tick(c,1./60.)
		c.fx.end(1./60.)
func defences():
	var plate=equip("whale_plate")
	d.hp=r.stats().hp
	var hp:float=d.hp
	var raw:float=(r.Def.RESISTANCE+r.stats().def)/r.Def.RESISTANCE
	close(r.hurt(raw*(hp*.15-.01)),hp*.15-.01,"below threshold")
	close(r.hurt(raw*.15*hp),hp*.15*.65,"threshold reduced")
	close(r.hurt(raw*.15*hp),hp*.15,"eight second cooldown")
	d.elapsed+=8.
	d.hp=hp
	close(c.Cave.incoming(c,raw*hp*.2,"spike"),hp*.2,"spike excluded")
	close(r.hurt(hp*.2,true),hp*.2,"magma excluded")
	d.combat.roar_shield=80.
	close(r.hurt(raw*hp*.2),0.,"roar protected")
	d.combat.roar_shield=0.
	close(r.hurt(raw*hp*.2),hp*.2*.65,"absorption did not spend guard")
	check(plate.whale_ready>d.elapsed,"cooldown saved on armour")
	r.unequip("chest")
	var helm=equip("maw_helm")
	hp=r.stats().hp
	d.hp=hp
	d.energy=99
	r.charge()
	close(r.Traits.barrier(d),hp*.12,"full fury barrier")
	raw=(r.Def.RESISTANCE+r.stats().def)/r.Def.RESISTANCE
	close(r.hurt(raw*3.),0.,"absorbed")
	r.charge()
	close(r.Traits.barrier(d),hp*.12-3.,"staying full does not recharge")
	close(r.hurt(raw*hp*.12),3.,"carryover")
	d.energy=99
	r.add_energy(5)
	close(r.Traits.barrier(d),0.,"cooldown")
	d.elapsed+=12.
	d.energy=99
	r.add_energy(5)
	close(r.Traits.barrier(d),hp*.12,"second crossing")
	check(app.save(),"save shield")
	var restored=Run.new(app.save_folder)
	check(restored.restore() and restored.d.gear.head==helm,"preserve barrier and cooldown")
	d.elapsed+=5.
	close(r.Traits.barrier(d),0.,"shield time")
	var ring=equip("twins_ring")
	var neck=equip("mirage_neck")
	d.mp=7.
	d.roll_cd=Motion.cooldown(d)-.17
	Gear.begin(c)
	c.hurt(12.,axis,"spike")
	close(d.mp,7.,"trap dodge is not a parry")
	var old_hp:float=d.hp
	check(not kiln.hit(a.pos,a.kind,13.),"real ember attack evaded")
	close(d.hp,old_hp,"no damage")
	close(d.mp,12.,"five mp gain")
	kiln.hit(a.pos,a.kind,13.)
	close(d.mp,12.,"no second gain")
	d.roll_cd=Motion.cooldown(d)-.56
	Gear.begin(c)
	check(ring.get("edge_end",0.)>d.elapsed,"edge mark")
	var art={"serial":3,"id":1,"hits":0}
	Gear.on_cast(c,{"id":16})
	check(neck.has("mirage_until"),"storm excluded")
	Gear.on_cast(c,art)
	var before:float=a.hp
	c.weapon_damage(a,1.,false,1,true,art)
	close(before-a.hp,125.,"mirage opening")
	before=a.hp
	c.weapon_damage(a,1.,false,1,true,art)
	close(before-a.hp,100.,"mirage spent")
	close(strike(a,5,33),100.,"heavy no edge")
	close(strike(a,1,34),125.,"first cut with mark")
	close(strike(a,2,35),100.,"only once")
	close(c.Cave.incoming(c,raw*8.,"spike"),8.,"trap preserves ward")
	close(r.hurt(raw*8.),6.,"first guarded")
	close(r.hurt(raw*8.),8.,"second unguarded")
	close(ring.twin_ready,d.elapsed+6.,"two parts trigger cooldown")
	r.unequip("neck")
	r.unequip("ring")
	d.roll_cd=0.
	d.hp=r.stats().hp
func test_chain():
	var weapon=equip("chain_blade")
	close(strike(a,4,40),100.,"initial launcher")
	close(strike(b,6,41),100.,"not this enemy")
	close(strike(a,6,41),180.,"marked")
	close(strike(a,6,41),100.,"once")
	strike(a,4,42)
	d.elapsed+=2.
	close(strike(a,6,43),100.,"expired")
	strike(a,4,44)
	equip("return_sword")
	check(not weapon.has("links"),"unequipped sword loses marks")
func test_flight():
	var w=d.gear.weapon
	Gear.on_cast(c,{"id":1})
	d.elapsed+=3.
	s.serial=100
	s.action=1
	Gear.swing(c,s)
	check(not c.state.has("ember_volley"),"late swing")
	Gear.on_cast(c,{"id":3})
	s.serial+=1
	Gear.swing(c,s)
	Gear.swing(c,s)
	check(c.state.ember_volley.size()==1 and w.return_ready==d.elapsed+4.,"one sword from one swing")
	var before:float=a.hp
	var other:float=b.hp
	fly(15)
	close(before-a.hp,30.,"one outgoing")
	check(app.save(),"save projectile")
	var restored=Run.new(app.save_folder)
	check(restored.restore() and restored.d.combat.ember_volley==c.state.ember_volley,"flight and hit ledger on disk")
	c.state.ember_volley=restored.d.combat.ember_volley
	fly(40)
	close(before-a.hp,60.,"two legs after restore")
	close(other-b.hp,60.,"second victim")
	Gear.on_cast(c,{"id":1})
	check(not w.has("return_until"),"cooldown")
	var barrier=StaticBody3D.new()
	var shape=CollisionShape3D.new()
	shape.shape=BoxShape3D.new()
	shape.shape.size=Vector3(3.,4.,.08)
	barrier.add_child(shape)
	c.add_child(barrier)
	barrier.global_position=pos+axis*2.1+Y
	barrier.look_at(pos+Y)
	await physics_frame
	await physics_frame
	check(not c.clear_line(pos+Y,b.pos+Y),"real wall")
	d.elapsed+=4.
	Gear.on_cast(c,{"id":10})
	s.serial+=1
	Gear.swing(c,s)
	before=a.hp
	other=b.hp
	fly(26)
	close(before-a.hp,60.,"bounce at wall")
	close(other-b.hp,0.,"no penetration")
	w=equip("phoenix_sword")
	for i in range(1,4):
		strike(a,i,110+i)
		strike(b,i,110+i)
	check(w.plumes==3,"three swings despite six targets")
	s.action=4
	s.serial+=1
	Gear.swing(c,s)
	before=a.hp
	other=b.hp
	fly(15)
	close(before-a.hp,80.,"two feather cap")
	close(other-b.hp,0.,"wall destroys feathers")
	check(not c.state.has("ember_volley"),"no lingering projectile")
	barrier.free()
	await physics_frame
	strike(a,1,130)
	strike(a,3,132)
	s.action=4
	s.serial+=1
	Gear.swing(c,s)
	check(c.state.ember_volley[0].shots.size()==2,"two connected cuts")
	b.pos=pos+axis*5.1
	other=b.hp
	fly(26)
	close(other-b.hp,0.,"four metre range")
	strike(a,1,134)
	equip("rust")
	check(not w.has("plumes"),"swap clears plumes")
func boss_rules():
	c.warrior.cancel()
	d.hp=r.stats().hp
	var boss:Dictionary=d.enemies.ember_boss
	visit(d.layout.boss+Vector3.BACK*2.)
	check(d.locked,"boss lock")
	equip("chain_blade")
	boss.exposed=90.
	strike(boss,4,200)
	check(not boss.has("v3_air"),"immune to launch")
	close(strike(boss,6,201),180.,"wheel still procs on boss")
	c.warrior.cancel()
	c._damage_enemy(boss,5000.)
	tick(96)
	var pin:Dictionary=d.enemies.tail_0
	check(boss.egg and not pin.dead,"three feathers up")
	var blade=equip("phoenix_sword")
	blade.plumes=3
	s.action=4
	s.combo=4
	s.serial=221
	app.player.position=pin.pos+Vector3.BACK*1.7
	app.player.face=Vector3.FORWARD
	Gear.swing(c,s)
	fly(30)
	close(pin.hp,2.,"three projectiles cannot destroy a tail")
	Gear._bonus(c,pin,120.)
	close(pin.hp,2.,"no echoes on tails")
	check(d.kills==0 and d.ember_groups.is_empty() and not d.boss_dead,"no phantom rewards")

func verify():
	await boot()
	r=app.run
	s=c.warrior.s
	a=d.enemies.kiln_04
	b=d.enemies.kiln_05
	pos=a.home
	visit(pos)
	axis=Vector3.ZERO
	for i in 16:
		var dir:=Vector3.RIGHT.rotated(Y,TAU*i/16.)
		if c.rules.continuous(pos,pos+dir*5.4) and c.clear_line(pos+Y,pos+dir*5.4+Y):
			axis=dir
			break
	check(axis!=Vector3.ZERO,"test corridor")
	app.player.position=pos
	app.player.face=axis
	d.face=axis
	a.pos=pos+axis*1.15
	b.pos=pos+axis*2.94
	c._wake()
	for e in [a,b]:
		e.hp=9999.
		e.max_hp=9999.
		e.exposed=999.
		e.wait=99.
		e.lift=0.
		e.erase("move_data")
	defences()
	test_chain()
	await test_flight()
	pos=d.enemies.kiln_18.home
	app.player.position=pos
	var cliffs:=0
	for i in 72:
		var q=pos+Vector3.RIGHT.rotated(Y,TAU*i/72.)*7.
		if c.world.ground(q)>=-.7:continue
		cliffs+=1
		var place=Landing.resolve(c,q)
		check(Landing.supported(c,place) and c.rules.continuous(pos,place,false),"magma moved onto connected bank")
	check(cliffs>0,"lava samples")
	boss_rules()
	print("Ember effects checks=",checks," failures=",failed," shore probes=",cliffs)
	app.free()
	await frames()
	quit(int(failed>0))
