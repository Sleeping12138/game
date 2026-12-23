extends "res://tests/combat_test.gd"
## CharacterBody3D sweep and enemy state tests on the original combat fixture.
var foe:Dictionary

func spawn(kind:String):
	await fixture()
	map.safe_at=Vector3(80,0,80)
	hero.position=Vector3(0,0,-1.42)
	d.pos=hero.position
	foe=c.spawn_enemy("sample",kind,Vector3.ZERO)
	foe.aggro=true
	c._wake()
	await physics_frame

func obstacle(pos:Vector3,size:Vector3):
	var body:=StaticBody3D.new()
	var col:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	col.shape=box
	body.add_child(col)
	body.position=pos
	arena.add_child(body)

func probe()->Vector2:
	var peak:=0.
	var aligned:=true
	for n in 56:
		sim(1)
		peak=maxf(peak,foe.lift)
		var col:CollisionShape3D=c.actors[foe.id].shape
		aligned=aligned and is_equal_approx(col.global_position.y-col.shape.height*.5,foe.pos.y+foe.lift+.025)
	check(aligned,"capsule follows lift on every tick")
	check(not foe.has("v3_air") and foe.lift==0. and foe.stun>0.,"natural landing and recovery")
	return Vector2(peak,foe.pos.z)

func test():
	await spawn("goblin_guard")
	check(c.rules.launch(foe,9,hero.position),"begin basic guard slash")
	check(c.rules.launch_enemy(foe,1.82,Z),"launch guard")
	check(not foe.cast and c.state.casts[0].broken==0.,"interrupt guard windup")
	check(not c.rules.launch_enemy(foe,1.82,Z),"cannot relaunch until landing")
	var measures:=probe()
	check(absf(measures.x-1.82)<.01 and measures.y>.15 and measures.y<.4,"peak and horizontal push "+str(measures))
	check(foe.hp==foe.max_hp and d.hp==d.base.hp,"no landing damage or ghost attack")
	sim(20)
	check(foe.mode!="stun" and foe.stun==0.,"AI resumes")
	await spawn("goblin_guard")
	obstacle(Vector3(0.,2.1,0.),Vector3(4.,.2,4.))
	await physics_frame
	check(c.rules.launch_enemy(foe,1.82,Z),"launch below a ceiling")
	var max_height:=0.
	for n in 58:
		sim(1)
		max_height=maxf(max_height,foe.lift)
	check(max_height>.6 and max_height<.7 and foe.lift==0.,"ceiling clips flight, then gravity resumes "+str(max_height))
	await spawn("goblin_guard")
	obstacle(Vector3(0.,1.8,.55),Vector3(4.,4.,.2))
	await physics_frame
	check(c.rules.launch_enemy(foe,1.82,Z),"launch in front of wall")
	measures=probe()
	check(measures.y<.1 and measures.x>1.75,"wall blocks lateral push "+str(measures))
	await spawn("goblin_matron")
	check(c.rules.launch_enemy(foe,1.82,Z),"elite launch")
	var elite:=0.
	for n in 55:
		sim(1)
		elite=maxf(elite,foe.lift)
	check(elite>.9 and elite<1.1,"elite resistance "+str(elite))
	await spawn("stone_giant")
	check(not c.rules.launch_enemy(foe,1.82,Z) and c.rules.knock_scale(foe)==0.,"stone giant immunity")
	await spawn("morgas")
	check(not c.rules.launch_enemy(foe,1.82,Z) and c.rules.knock_scale(foe)==0.,"boss immunity")
	await spawn("forest_wolf")
	check(c.rules.launch_enemy(foe,1.82,Z),"save during launch")
	sim(12)
	var saved:=foe.duplicate(true)
	check(r.save(),"serialize in-flight velocity and lift")
	sim(12)
	var future:=foe.duplicate(true)
	await fixture(false,true)
	foe=d.enemies.sample
	var col:CollisionShape3D=c.actors.sample.shape
	check(foe==saved and is_equal_approx(col.position.y-col.shape.height*.5,.025+foe.lift),"restore physical shape and actor")
	sim(12)
	check(foe==future,"deterministic continuation after reload")
	c.rules.disengage(foe)
	check(not foe.has("v3_air") and foe.lift==0. and foe.pos==foe.home,"retreat resets launch")
	print("Launch checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)
