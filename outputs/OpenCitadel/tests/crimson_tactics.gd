extends "res://tests/crimson_rites.gd"
## Rehearse real warrior casts and terrain limits in isolated preview saves.
const Book=preload("res://scripts/warrior_skills/book.gd")
const Motion=preload("res://data/movement.gd")

func probe_arts(e:Dictionary):
	var pin:Vector3=hero.position
	var start:Vector3=e.pos
	for id in [1,16]:
		hero.position=pin
		hero.velocity=Vector3.ZERO
		hero.face=c.flat(start-pin).normalized()
		d.face=hero.face
		c.arts.clear()
		c.warrior.cancel()
		c.cc.release(e,true)
		r.place(e,start)
		hero.move_and_collide(Vector3.DOWN*.091)
		e.aggro=true
		e.wait=16.
		e.hp=e.max_hp
		if e.rank==2:
			c.state.opening=0.
			e.phase=2
			e.hp=795.
			e.porcelain=2.2
			e.mirror=hero.position.lerp(e.pos,.69)
		d.energy=100
		d.ult=0.
		d.blood=0.
		d.mp=50.
		d.skills.clear()
		d.gold=500
		c.state.erase("reaction")
		c.state.knock=Vector3.ZERO
		if id==1:check(app.run.study(Book.IDS[id]),"study spin")
		var before:float=e.hp
		var pool:={}
		for other in c.near:
			if not other.dead:pool[other.id]=other.hp
		var started:bool=c.arts.request(id)
		check(started,Book.NAMES[id]+" starts "+e.kind)
		if not started:continue
		var ledger:Dictionary=c.arts.ctx
		var seen:={}
		for frame in 210:
			tick()
			for key in ledger.units:
				if str(key).ends_with(":"+e.id):seen[key]=true
			if not c.arts.id:break
		print(e.kind," ",Book.NAMES[id]," hp loss=",before-e.hp," hits=",ledger.hits," beats=",seen.size())
		# A 7m storm can legitimately clip other enemies near the bridge.
		# The total includes those units. Their ledgers must also be unique.
		var loss:=0.
		for key in pool:loss+=pool[key]-d.enemies[key].hp
		check(not seen.is_empty() and seen.size()<=(7 if id==1 else 12) and ledger.hits==ledger.units.size(),e.kind+" one debit per actual beat")
		check(before>e.hp and is_equal_approx(loss,ledger.total) and not e.dead and not d.defeated.has(e.id),e.kind+" single health ledger")
		r._reset_move(e)
		e.wait=5.
	hero.position=pin

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	app.start_crimson(354)
	await frames(7)
	bind_game()
	r=c.rules
	var boat:=await enter(5,1.53)
	r._cast(boat,1)
	tick(53)
	check(boat.beached>0. and r.dry(boat.bank) and c.flat(boat.bank-boat.home).length()<3.6,"landing after pole")
	var carp:=await enter(12,2.1)
	r._cast(carp,0)
	tick(76)
	check(carp.eddy>2.32,"pool lifetime")
	var yaksha:Dictionary=d.enemies.crimson_19
	if yaksha in c.near:check(not r._free_current(yaksha),"current exclusive")
	r._cast(carp,2)
	tick(92)
	check(carp.beached>0. and r.dry(carp.bank) and c.flat(carp.pos-carp.bank).length()<1.23,"stranded carp")
	yaksha=await enter(19,2.65)
	r._cast(yaksha,0)
	tick(92)
	check(yaksha.flow>2.38 and yaksha.pushed<=1.2,"river flow cap")
	tick(153)
	check(yaksha.pushed<=1.2001 and yaksha.flow==0.,"push expires")
	r._cast(yaksha,2)
	for lane in yaksha.volumes:
		check(is_equal_approx(lane.span,.325) and lane.damage==13.,"trident guard")
	var spirit:=await enter(8,1.37)
	r._cast(spirit,2)
	tick(24)
	c.warrior.s.action=4
	check(is_equal_approx(r.direct(spirit,true,4,{}),1.),"launcher has no reveal bonus")
	c.warrior.s.action=0
	check(r.launch_enemy(spirit,1.7,hero.face) and spirit.volumes.is_empty(),"launch clears shriek")
	var demon:=await enter(7,2.3)
	r._cast(demon,0)
	for k in 94:
		hero.position+=Vector3.UP.cross(demon.face)*.006
		tick()
	check(r.controlled("roll") and demon.glow>0.,"moving through both windups locks roll")
	hit(demon)
	check(not r.controlled("roll"),"hit releases lock")
	var judge:=await enter(21,2.7)
	r._cast(judge,0)
	tick(62)
	r._cast(judge,1)
	var ring:Dictionary=judge.volumes[0]
	check(not Patterns.contains(ring,ring.p+ring.axis*2.63) and Patterns.contains(ring,ring.p-ring.axis*2.63),"prison opening")
	var sedan:=await enter(16,1.66)
	var saved_at:Vector3=sedan.pos
	var narrow:Vector3=r.ground(Vector3(7.,0.,.8))
	r.place(sedan,narrow)
	sedan.face=Vector3.RIGHT
	sedan.hp=80.
	sedan.next_move=3
	var choice:int=r._choose_move(sedan,1.3)
	check(choice in [0,-1] and 2.+absf(sedan.pos.z)-1.1>=1.4,"bridge retains lateral exit")
	r.place(sedan,saved_at)
	r._reset_move(sedan)
	await probe_arts(sedan)
	var twins:=await enter(18,1.74)
	await probe_arts(twins)
	var lotus:=await enter(20,2.1)
	r._cast(lotus,0)
	hero.face=lotus.face
	d.face=hero.face
	var hp:float=d.hp
	tick(82)
	check(d.hp==hp,"turn away")
	r._cast(lotus,0)
	hero.face=-lotus.face
	d.face=hero.face
	tick(82)
	check(d.hp<hp,"face the eyes")
	r._reset_move(lotus)
	await probe_arts(lotus)
	var boss:=await enter(22,1.76)
	await probe_arts(boss)
	boss.hp=751.
	boss.phase=2
	c.state.opening=0.
	boss.porcelain=0.
	boss.erase("memory")
	var before_route:Vector3=hero.position
	var start_at:Vector3=boss.pos
	for k in 12:
		var outward:=Vector3.RIGHT.rotated(Y,k*TAU/12.)
		hero.position=r.ground(boss.home+outward*(d.layout.arena_radius-.68))+Y*.04
		r.place(boss,r.ground(boss.home+outward*4.55))
		boss.face=outward
		var spots:Array=r._moon_spots(boss)
		check(spots.size()==2 and r.in_bounds(spots[0],1.4) and r.in_bounds(spots[1],1.4) and r.flat(spots[0]-hero.position).length()<=5. and r.flat(spots[0]-spots[1]).length()>=3.2,"two open oath sites near rim "+str(k))
	r.place(boss,start_at)
	hero.position=before_route
	boss.face=c.flat(hero.position-boss.pos).normalized()
	r._cast(boss,5)
	check(boss.action_code==2204,"rehearse original before copy")
	r._cast(boss,0)
	var axis:Vector3=boss.volumes[0].axis
	hero.position=r.ground(boss.pos+boss.face.rotated(Y,1.3)*3.)+Y*.04
	tick(59)
	var second:Vector3=boss.volumes[1].axis
	check(axis.dot(second)<.57,"second direction sampled on first strike")
	hero.position=r.ground(boss.pos-boss.face*3.)+Y*.04
	tick(18)
	check(second.is_equal_approx(boss.volumes[1].axis),"second bearing stays locked")
	r._cast(boss,5)
	check(boss.volumes.size()==1 and boss.volumes[0].has("span") and boss.volumes[0].axis.is_equal_approx(axis),"only original first whip repeats")
	r._cast(boss,1)
	var initial:Vector3=boss.volumes[0].p
	hero.position=r.ground(boss.pos+Y.cross(boss.face)*3.6)+Y*.04
	tick(44)
	var next:Vector3=boss.volumes[1].p
	check(initial.distance_to(next)>2. and not boss.volumes[2].get("sampled",false),"separate historic bead marks")
	r._cast(boss,2)
	hero.position=r.ground(boss.pos+boss.face*2.3)+Y*.037
	tick(34)
	hit(boss)
	check(boss.breaks==1 and boss.mode=="wind","one light strike on lifted veil")
	hit(boss)
	check(boss.stun>=1.79 and boss.volumes.is_empty(),"second strike interrupts bride")
	boss.stun=0.
	boss.wait=0.
	r._cast(boss,7)
	d.hp=70.
	c.state.erase("reaction")
	tick(350)
	check(is_equal_approx(70.-d.hp,15.*100./105.) and boss.porcelain==0.,"unresolved oath hits exactly once")
	hero.position=r.ground(boss.home-r.GATE*4.1)+Y*.03
	boss.hp=310.
	tick(110)
	check(boss.phase==3 and boss.pos.distance_to(boss.home)<.05,"phase III rooted at centre")
	for k in 12:
		boss.face=Vector3.RIGHT.rotated(Y,k*TAU/12.)
		var line:Vector3=r._moon_axis(boss)
		check(r.path_clear(boss.pos,r.ground(boss.pos+line*8.05),1.2),"dry corridor reaches rim "+str(k))
	boss.face=c.flat(hero.position-boss.pos).normalized()
	r._cast(boss,9)
	app.world.set_environment_quality(0)
	app.pad.mobile=true
	app.ui.refresh_insets()
	tick(61)
	check(r.path_clear(boss.pos,r.ground(boss.pos+boss.face*8.05),1.2),"moonlit corridor")
	await picture("moon-low-touch")
	app.pad.mobile=false
	app.ui.refresh_insets()
	boss.hp=178.
	r._cast(boss,11)
	tick(39)
	var previous_kills:int=d.kills
	c._damage_enemy(boss,2000.)
	hp=d.hp
	tick(324)
	check(d.boss_dead and not boss.volumes and d.hp==hp and d.kills==previous_kills+1,"death cancels pending last waves")
	await close_game()
	print("Crimson tactics checks=",checks," failures=",failed)
	quit(int(failed>0))
