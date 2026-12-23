extends "res://tests/trail_nav_test.gd"
## Real physics bodies on the Pass fixture. All checks use combat's own travel.
const A:=Vector3(.5,0,.5)
const B:=Vector3(5.5,0,.5)
class Bank:
	func covers_feet(at:Vector3)->bool:
		return at.x>2. and at.x<4. and absf(at.z)>.75

func prepare_actor(kind:String,id:int)->Dictionary:
	await begin()
	var e:Dictionary=c.spawn_enemy("caster",kind,A)
	e.aggro=true
	e.wait=10.
	c._wake()
	check(c.rules.launch(e,id,hero.position),"起手 %d"%id)
	return e

func test():
	for record in [["forest_wolf",13],["briar_rider",22]]:
		make_pass(A,B)
		var trunk:=StaticBody3D.new()
		var collider:=CollisionShape3D.new()
		collider.shape=CylinderShape3D.new()
		collider.shape.radius=.38
		collider.shape.height=3.
		trunk.add_child(collider)
		trunk.position=Vector3(3.,1.5,.5)
		map.add_child(trunk)
		var mob:=await prepare_actor(record[0],record[1])
		sim(57 if record[1]==13 else 79)
		for i in 55:
			if mob.stun>0.: break
			sim(1)
		check(d.hp==d.base.hp and mob.pos.x<3. and mob.follow==0 and mob.stun>(1.35 if record[1]==13 else 2.15),"树干阻挡并取消追击 "+record[0])
	for record in [["goblin_archer",11],["stone_giant",29],["venom_spider",7]]:
		make_pass(A,B)
		map.shelf(3.,-2.,.6,5.,6.)
		var mob:=await prepare_actor(record[0],record[1])
		var cast:Dictionary=c.rules.active(mob)
		sim(160)
		check(cast.blocked and d.hp==d.base.hp and c.state.web==0.,"高台阻断 "+record[0])
	for record in [["old_treant",16],["stone_giant",28],["fen_frog",3]]:
		make_pass(A,B,false)
		map.shelf(-2.,-2.,5.,5.,0.)
		map.shelf(5.,-2.,4.,5.,0.)
		await prepare_actor(record[0],record[1])
		sim(165)
		if record[1]==3:
			check(d.hp<d.base.hp and hero.position.x>=5. and c.state.pull==0.,"舌头能越过沟，但不能拉下断桥")
		else:
			check(d.hp==d.base.hp,"地面波不能越过断桥 "+record[0])
	make_pass(A,B)
	await begin()
	c.trails.water=Bank.new()
	c.rules.water=c.trails.water
	check(c.trails.direct(A,B) and not c.trails.direct(A+Z,B+Z),"导航允许桥面，拒绝河道")
	var e:Dictionary=c.spawn_enemy("rider","briar_rider",A)
	c._wake()
	e.aggro=true
	e.wait=5.
	check(c.rules.launch(e,22,hero.position),"桥上直冲")
	sim(122)
	check(d.hp<d.base.hp and e.pos.x>5.,"留在桥上的冲锋能击中")
	make_pass(A,B)
	await begin()
	c.rules.water=Bank.new()
	e=c.spawn_enemy("mother","broodmother",A)
	c._wake()
	check(not c.rules.launch(e,25,Vector3(2.5,0.,2.)),"深水拒绝落网")
	check(c.rules.launch(e,26,Vector3(2.5,0.,2.)) and not c.rules.water.covers_feet(c.rules.active(e).point),"蛛卵另寻干地")
	print("Forest terrain checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)
