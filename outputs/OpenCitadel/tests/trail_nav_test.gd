extends "res://tests/combat_test.gd"
## A cliff straddles x=4, the boundary between the first two 8 m parcels.
## Exercise the walking graph, physical rays and hero capsule sweeps.
const Nav=preload("res://scripts/world/trail_nav.gd")
class Pass extends Node3D:
	var ledges:=[]
	func shelf(x:float,z:float,w:float,h:float,y:float):
		ledges.append([Rect2(x,z,w,h),y])
		var body:=StaticBody3D.new()
		var col:=CollisionShape3D.new()
		col.shape=BoxShape3D.new()
		col.shape.size=Vector3(w,y+3,h)
		body.position=Vector3(x+w*.5,(y-3.)*.5,z+h*.5)
		body.add_child(col)
		add_child(body)
	func ground(p):
		var at:=Vector2(p.x,p.z)
		for i in range(ledges.size()-1,-1,-1):
			if ledges[i][0].has_point(at): return ledges[i][1]
		return -99.
	func visible_at(_p): return true
	func in_arena(_p): return false
	func is_safe(_p): return false
	func spikes(): return []

func make_pass(start:Vector3,end:Vector3,ground:=true):
	if arena: arena.free()
	arena=Pass.new()
	root.add_child(arena)
	if ground: arena.shelf(-10,-10,20,20,0)
	r=Run.new(temp)
	r.new_game(1)
	d=r.d
	d.objects.clear()
	d.layout={"terrain":{"auto_step_height":.38},"spawn":end,"tiles":[],"spawns":[]}
	hero=CharacterBody3D.new()
	arena.add_child(hero)
	hero.position=end
	hero.collision_layer=2
	hero.collision_mask=1
	var shape:=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	shape.shape.radius=.32
	shape.shape.height=1.68
	shape.position.y=.84
	hero.add_child(shape)
	d.pos=end
	d.face=Combat.flat(start-end).normalized()
	c=Combat.new()
	arena.add_child(c)
	map=arena

func begin():
	c.setup(r,map,hero)
	await physics_frame
	await physics_frame

# Query the pathfinder directly. The probes are neither scene actors nor
# save data. Only the player takes part in the physics checks below.
func probe(id:String,at:Vector3) -> Dictionary:
	return {"id":id,"pos":at,"home":at,"clock":0.}

func follow_path(walker:Dictionary,goal:Vector3):
	var highest:float=walker.pos.y
	var farthest:float=walker.pos.z
	var max_step:=0.
	for i in 360:
		sim(1)
		walker.clock+=DT
		var direction:Vector3=c.trails.direction(walker,goal,16.,false)
		var old:Vector3=walker.pos
		walker.pos+=direction*.08
		walker.pos.y=map.ground(walker.pos)
		highest=maxf(highest,walker.pos.y)
		farthest=maxf(farthest,walker.pos.z)
		max_step=maxf(max_step,absf(walker.pos.y-old.y))
		if walker.pos.distance_to(goal)<.12:break
	check(walker.pos.distance_to(goal)<.12 and farthest>=2. and highest>=1.19,"detour across parcel via stairs")
	check(max_step<=.38,"path never scales the cliff or crosses a void")

func test():
	var start:=Vector3(1.5,0,.5)
	var end:=Vector3(6.5,1.2,.5)
	make_pass(start,end)
	map.shelf(4,-10,1,12,1.2)
	map.shelf(4,5,1,5,1.2)
	map.shelf(5,-10,5,20,1.2)
	for i in 3:
		map.shelf(i+2,2,1,3,(i+1)*.30)
	await begin()
	var walker:=probe("walk",start)
	follow_path(walker,end)
	follow_path(walker,start)
	make_pass(start,end)
	map.shelf(4,-10,6,20,1.2)
	await begin()
	var most:=0
	var stalled:=true
	walker=probe("cliff",start)
	for f in 240:
		var old:int=c.trails.expanded
		sim(1)
		walker.clock+=DT
		if not c.trails.direction(walker,end,16.,false).is_zero_approx():stalled=false
		most=maxi(most,c.trails.expanded-old)
	check(stalled and not c.trails.direct(start,end),"unreachable plateau")
	check(c.trails.searches>=1 and c.trails.searches<=3 and most<=Nav.CELLS_PER_ACTOR,"failed path backoff")
	var target:=Vector3(3.15,0,.5)
	make_pass(target,Vector3(4.85,0,.5))
	d.objects.box={"kind":"crate","pos":target,"used":false}
	map.shelf(3.6,-10,.8,20,6.)
	await begin()
	d.skills=[{"id":"spin","level":3,"cd":0.},{"id":"wave","level":1,"cd":0.}]
	sim(1,true,0)
	sim(1,true,1)
	sim(60,true)
	check(not c.clear_line(hero.position+UP,target+UP),"stone face blocks vision")
	check(not d.objects.box.used and c.state.bolts.is_empty() and d.skills[1].cd>0,"stone face blocks melee and shockwaves")
	make_pass(Vector3(3.1,0,.5),Vector3(4.9,0,.5))
	d.face=-X
	map.shelf(3.5,-10,1.,20,6.)
	await begin()
	d.skills=[{"id":"dash","level":3,"cd":0.}]
	await physics_frame
	sim(30,false,0)
	check(hero.position.x>=4.8 and c.state.dash<=0 and d.skills[0].cd>0,"dash cannot tunnel through a wall")
	target=Vector3(3.5,0,.5)
	make_pass(target,Vector3(5.5,4,.5))
	d.objects.box={"kind":"crate","pos":target,"used":false}
	map.shelf(5.,-10,5.,20,4.)
	d.face=-X
	await begin()
	sim(120,true)
	check(not d.objects.box.used,"melee rejects vertical separation")
	target=Vector3(3.68,0,.5)
	make_pass(target,Vector3(5.32,0,.5),false)
	map.shelf(-10,-10,14,20,0.)
	map.shelf(4,-10,1,20,-2.5)
	map.shelf(5,-10,5,20,0.)
	await begin()
	sim(100,true)
	check(c.clear_line(hero.position+UP,target+UP) and not c.melee_line(hero.position+UP,target+UP),"melee cannot cross a deep ravine despite clear eye ray")
	make_pass(Vector3(8.5,.3,.5),Vector3(2.5,0,.5))
	map.shelf(4,-10,6,20,.3)
	await begin()
	hero.velocity=Vector3.DOWN
	hero.move_and_slide()
	d.skills=[{"id":"dash","level":1,"cd":0.}]
	sim(20,false,0)
	check(hero.position.x>5.8 and absf(hero.position.y-.30)<.02,"grounded dash climbs a low riser")
	make_pass(start,end)
	map.shelf(4,-10,6,20,1.2)
	d.objects.box={"kind":"crate","pos":Vector3(-2.5,0,.5),"used":false}
	await begin()
	var cell:=Nav.cell(d.objects.box.pos)
	check(not c.trails.passable(cell),"crate blocks nav")
	d.objects.box.used=true
	check(c.trails.passable(cell),"broken crate releases nav cell")
	var probes:=[]
	for i in 12:probes.append(probe("probe"+str(i),start+Z*((i%5)-2)))
	most=0
	for f in 180:
		var old:int=c.trails.expanded
		sim(1)
		for item in probes:
			item.clock+=DT
			c.trails.direction(item,end,16.,false)
		most=maxi(most,c.trails.expanded-old)
	check(c.trails.searches>=12 and c.trails.searches<=24 and most<=Nav.CELLS_PER_TICK,"twelve path requests share per-frame budget and back off")
	make_pass(Vector3(2.8,0,.5),Vector3(5.2,.6,.5))
	map.shelf(4,-10,6,20,.6)
	await begin()
	check(not c.trails.connected(Vector2i(3,0),Vector2i(4,0)),"double riser is not walkable")
	print("Trail nav checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0))
