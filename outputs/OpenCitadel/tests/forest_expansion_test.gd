extends "res://tests/combat_test.gd"
## Fixed-step coverage of new releases, interrupted weak points, secondary
## hit clocks and save/load. Uses the existing private sandbox fixture.
const Book=preload("res://forest_skills/book.gd")
const Actions=preload("res://data/forest_actions.gd")
const GAP=[1.5,4.,1.6,1.8,1.65,3.,5.,2.,4.,3.,3.,4.,2.,4.,2.,5.,4.,0.]
var e:Dictionary
var a:Dictionary

func start_cast(id:int,half:=false):
	await fixture()
	map.safe_at=Vector3(90.,0.,90.)
	var kind:String=Book.MODELS[Book.species(id)]
	var gap:float=GAP[id-40]
	hero.position=Z*gap
	d.pos=hero.position
	d.face=-Z
	e=c.spawn_enemy("sample",kind,Vector3.ZERO)
	e.aggro=true
	e.wait=30.
	if half or id in [43,53]: e.hp=e.max_hp*.38
	c._wake()
	check(id in c.rules.choose(e,gap),"legal "+Actions.SKILLS[id].name)
	check(c.rules.launch(e,id,hero.position),"launch %d"%id)
	a=c.rules.active(e)

func reload_frame():
	var before:Dictionary=d.combat.duplicate(true)
	var actor:Dictionary=e.duplicate(true)
	check(r.save(),"save")
	await fixture(false,true)
	map.safe_at=Vector3(90.,0.,90.)
	e=d.enemies.sample
	check(e==actor and before==d.combat,"restore active timers, contacts and aim")
	a=c.rules.active(e)

func releases():
	for id in range(40,57):
		await start_cast(id)
		var name:String=Actions.SKILLS[id].name
		var frames:=ceili(a.wind*60.)-2
		sim(frames)
		check(not a.released and d.hp==d.base.hp and c.forest_view.active.has(a.uid),name+" visible before hit")
		if id in [40,42,46,49,51,55,56]: await reload_frame()
		sim(4)
		check(a.released,name+" released")
		if id==49: check(a.hit and a.hits.size()==1,"wire contact")
		if id==43:
			check(e.frenzy and e.enraged,"berserker fury")
			var goblin=c.actors.sample.model
			check(goblin._pupils and goblin._pupils.material_override==goblin._rage,"eyes turn red on release")
		if id==53:
			check(e.awakened and e.enraged,"bear awakens")
			var bear=c.actors.sample.model
			check(bear._crest and not bear._crest.visible,"shattered back crest")
		if id in [46,48,56]: check(c.state.casts.size()==3,"three trajectories")
		sim(ceili(maxf(.0,a.recovery-a.t+.08)*60.))
		if id in [43,53]: check(d.hp==d.base.hp,"no invisible threshold hit")
		else: check(d.hp<d.base.hp,name+" hit within reach")
		if id==41: check(c.state.poison>0,"venom")
		if id==42: check(a.hits.size()==3,"three axe windows")
		if id in [40,55]: check(a.hits.size()==2,"two hit windows")
		if id==52: check(a.hit and c.state.knock.length()>0.,"roar pushes")
		sim(300)
		check(c.state.casts.is_empty() and c.forest_view.active.is_empty(),"cleanup "+name)

func counters():
	for id in [46,47]:
		await start_cast(id)
		sim(15)
		hero.position=-Z*1.4
		c.rules.defend(e,1.,true)
		check(e.stun>1. and a.broken>=0.,"strike charged tail")
		hero.position=Z*1.4
		sim(180)
		check(d.hp==d.base.hp and c.state.casts.is_empty(),"no delayed sparks after interrupt")
	for id in [47,50,56]:
		await start_cast(id)
		hero.position+=UP*1.1
		sim(335)
		check(d.hp==d.base.hp,"jump wave %s"%id)
	await start_cast(49)
	hero.position+=Z
	sim(73)
	c.rules.hit_objects(2.3,-Z,hero.position+UP*.75)
	check(a.broken==0.,"cut red thread")
	hero.position-=Z
	sim(50)
	check(d.hp==d.base.hp,"cut removes tripwire")
	await start_cast(55,true)
	sim(107)
	check(c.state.casts.any(func(cast): return cast.id==57 and not cast.released),"delayed echo")
	await reload_frame()
	var echo:Dictionary=c.state.casts.filter(func(cast): return cast.id==57).front()
	sim(65)
	check(echo.released and echo.hits.size()==1 and a.hits.size()==2,"return and delayed echo survive save")
	await start_cast(42)
	sim(52)
	await reload_frame()
	sim(85)
	check(a.hits.size()==3,"first slash preserved, no replay")
	await start_cast(43)
	sim(86)
	check(c.rules.launch(e,42,hero.position) and is_equal_approx(c.rules.active(e).beat*1.4,Actions.AXE_BEAT),"accelerated combo")
	await start_cast(53)
	sim(115)
	e.wait=0.
	sim(94)
	check(e.get("repeat_pounce",false) or e.previous==51,"bear selects pounce")
	hero.position+=X*1.85
	sim(42)
	check(e.previous==51 and e.repeats==2,"double pounce reacquires once")
	await start_cast(46)
	sim(32)
	c._damage_enemy(e,999.)
	sim(120)
	check(c.state.casts.is_empty() and d.hp==d.base.hp,"death cancels secondary projectiles")
	await fixture()
	e=c.spawn_enemy("sample","leaf_mantis",Vector3.ZERO)
	hero.position=Z*4.
	sim(12)
	check(not e.aggro and c.actors.sample.model._litter.visible and not c.actors.sample.model.figure.visible,"hidden leaf silhouette")
	hero.position=Z*2.
	sim(21)
	check(e.aggro and e.skill==44 and c.actors.sample.model.figure.visible,"ambush close up")

func alternating_strikes():
	for id in [40,42]:
		await start_cast(id)
		var model=c.actors.sample.model
		var rig:Skeleton3D=model.rig
		var first:=rig.find_bone("upper_arm.R" if id==42 else "neck.L")
		var other:=rig.find_bone("upper_arm.L" if id==42 else "neck.R")
		var beat:float=a.get("beat",Actions.SECOND_BITE)
		sim(roundi(a.wind*60.))
		check(absf(rig.get_bone_pose_rotation(first).x)>absf(rig.get_bone_pose_rotation(other).x),"primary strike %d"%id)
		sim(roundi(beat*60.))
		check(absf(rig.get_bone_pose_rotation(first).x)<absf(rig.get_bone_pose_rotation(other).x),"opposite side %d"%id)
		var pose:=rig.get_bone_pose(other)
		await reload_frame()
		c._wake()
		check(c.actors.sample.model.rig.get_bone_pose(other).is_equal_approx(pose),"restore opposite strike %d"%id)

func test():
	await releases()
	await counters()
	await alternating_strikes()
	arena.free()
	print("FOREST EXPANSION checks=",checks," failures=",failures)
	quit(int(failures>0))
