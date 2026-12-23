extends "res://tests/forest_terrain.gd"
## Real stepped boxes, dry bridges, deep water and a missing terrain column.
func actor(at:Vector3=A)->Dictionary:
	await begin()
	var enemy:Dictionary=c.spawn_enemy("test","goblin_guard",at)
	enemy.aggro=true
	enemy.wait=20.
	c._wake()
	await physics_frame
	return enemy

func test():
	make_pass(A,B)
	for i in 3: map.shelf(i+2,-2.,1.,5.,(i+1)*.3)
	map.shelf(5.,-2.,4.,5.,.9)
	var enemy:=await actor()
	var goal:=B+UP*.9
	c.cc.pull(enemy,goal,.188)
	sim(12)
	check(enemy.pos.distance_to(goal)<.005,"pull climbs walkable steps")
	c.cc.pull(enemy,A,.188)
	sim(12)
	check(enemy.pos.distance_to(A)<.005,"pull descends steps without hovering")
	make_pass(A,B,false)
	map.shelf(-2.,-2.,5.,5.,0.)
	map.shelf(5.,-2.,4.,5.,0.)
	enemy=await actor()
	c.cc.impulse(enemy,X,5.,10.6,.73)
	sim(65)
	check(enemy.pos.x<3. and enemy.pos.x>2.7 and enemy.down>0. and enemy.lift==0.,"throw ends over solid terrain before missing column")
	var flier:Dictionary=c.spawn_enemy("flier","cursed_raven",Vector3(2.,0.,.5))
	c._wake()
	flier.aggro=true
	c.state.raven=flier.id
	c.state.mark=3.
	c.state.marked_at=B
	check(c.rules.launch(flier,20,B),"dive across gap")
	var cast:Dictionary=c.rules.active(flier)
	sim(ceili((cast.wind+cast.flight*.5)*60.))
	check(map.ground(flier.pos)<-4.5,"flier above void")
	c.cc.impulse(flier,Z,3.,7.,.8)
	check(flier.cast and not c.cc.displaced(flier),"no forced displacement over missing ground")
	sim(20)
	check(map.ground(flier.pos)>-1. and flier.pos.y==0.,"dive ends over legal terrain")
	make_pass(A,B)
	enemy=await actor(A+Z)
	c.rules.water=Bank.new()
	c.cc.pull(enemy,B+Z,.033)
	sim(2)
	check(enemy.pos.x<=2. and enemy.pos.x>1.7 and not c.rules.water.covers_feet(enemy.pos),"short pull cannot skip the river")
	enemy=c.spawn_enemy("bridge","goblin_guard",A)
	c._wake()
	c.cc.pull(enemy,B,.033)
	sim(2)
	check(enemy.pos.distance_to(B)<.005,"same path along bridge stays walkable")
	make_pass(A,B)
	enemy=await actor()
	d.layout.boss=B+X*6.
	c.cc.pull(enemy,B,.05)
	sim(3)
	check(enemy.pos.x<2.71 and enemy.pos.x>2.4 and not c.rules.in_bounds(enemy.pos),"gather stops before sealed arena")
	print("Warrior CC terrain checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)
