extends "res://tests/warrior_arts_test.gd"
## Real input and simulation clocks. Run with ART_HZ=30, 60 and 120,
## matching --fixed-fps. All saves live in the inherited private folder.

var w

func until_time(seconds):
	for tick in rate*3:
		if not s.id or s.t+.00001>=seconds:return
		await physics_frame

func normal_at(phase):
	tap(KEY_J)
	for tick in rate:
		await physics_frame
		if w.s.action==1 and w.s.phase>=phase:return
	check(false,"normal reaches requested phase")

func tap_latency(held_frames):
	await reset([],true)
	key(KEY_J,true)
	for i in rate:
		if i==held_frames:key(KEY_J,false)
		await physics_frame
		if i<held_frames:
			check(not w.s.action and w.s.clip=="DiagonalL" and not w.s.charging and foe.hp==2000.,"wind-up only on press")
		if foe.hp<2000.:return i+1
	return -1

func basic_links():
	var instant=await tap_latency(0)
	var held_frames=roundi(rate/15.)
	var tap_hit=await tap_latency(held_frames)
	print("TAP ",rate," Hz | held ",held_frames," ticks, hit ",tap_hit,", instant tap hit ",instant)
	check(instant>0 and tap_hit>0 and tap_hit<=instant+1,"a short press shares the wind-up")
	var serial=w.s.serial
	check(app.stop>0.,"first contact has hit stop")
	tap(KEY_J)
	await frames(ceili(rate*.47))
	check(w.s.serial==serial+1 and w.s.action==2 and foe.hp<1986.,"one tap during hit stop advances exactly one swing")
	await reset([],false)
	await normal_at(.25)
	tap(KEY_J)
	await frames(ceili(rate*.35))
	check(w.s.action==2,"tap before the old combo window survives")
	await reset([],false)
	await normal_at(.46)
	key(KEY_D,true)
	tap(KEY_J)
	await physics_frame
	key(KEY_D,false)
	check(w.s.action==1 and p.face.z>.99,"first swing stays locked through contact")
	await frames(ceili(.12*rate))
	check(w.s.action==2 and p.face.dot(app.pad.view_axes.x)>.999,"new direction takes effect on the second swing")
	await reset([],false)
	key(KEY_J,true)
	await frames(ceili(rate*.36))
	check(w.s.charging and not w.s.action,"long press still charges")
	key(KEY_J,false)
	await physics_frame
	check(w.s.action==5,"release is heavy only")
	for i in rate:
		if w.s.phase>.74:break
		await physics_frame
	tap(KEY_J)
	await physics_frame
	check(s.queue==B.BASIC and w.s.action==5,"heavy still owns its recovery")
	await frames(ceili(.18*rate))
	check(w.s.action==1 and not s.queue,"late tap returns to light sword after a heavy")

func full_chain():
	await reset([13,1,3,8])
	await normal_at(.43)
	var max_spin_error=0.
	var counts=[]
	for row in [[KEY_U,13,.70],[KEY_I,1,.63],[KEY_O,3,1.29],[KEY_P,8,0.]]:
		var current=s.id
		var previous=s.ctx
		var mana=d.mp
		tap(row[0])
		# Hit stop freezes simulation but preserves the edge in pad.presses.
		for tick in ceili(rate*.12):
			if app.stop<=0.:break
			await physics_frame
		await physics_frame
		check(s.queue==row[1] and s.id==current and d.mp>=mana,"queued without spending "+B.NAMES[row[1]])
		for i in ceili(rate*.26):
			if s.id==row[1]:break
			if s.id==1:max_spin_error=absf(wrapf(p.rig.rotation.y,-PI,PI))
			await physics_frame
		check(s.id==row[1] and not s.queue and not w.s.action,"hand-off "+B.NAMES[row[1]])
		if s.id!=row[1]:return
		if current:counts.append(previous.hits)
		await until_time(row[2])
	await frames(ceili(rate*1.55))
	print("LINK ",rate," Hz | hits ",counts," yaw error ",max_spin_error," mana ",d.mp)
	check(counts==[2,5,10] and s.land>=0. and not s.id,"retain every pre-slam hit and land")
	check(max_spin_error<.001,"three complete spins before hand-off")
	check(d.mp>=5. and d.mp<12. and d.skills.all(func(item):return item.cd>0.),"pay for four casts once")

func decisions():
	await reset([13,1,10,4],false)
	await normal_at(.33)
	tap(KEY_J)
	await physics_frame
	check(w.buffered>0.,"normal queued")
	tap(KEY_U)
	await physics_frame
	check(not w.buffered and s.queue==13,"skill supersedes normal")
	await frames(ceili(.18*rate))
	check(s.id==13 and w.s.action==0,"only skill committed")
	tap(KEY_I)
	await physics_frame
	check(not s.queue and not d.skills[1].cd,"no distant auto-cast")
	await until_time(.67)
	tap(KEY_I)
	await physics_frame
	check(s.queue==1,"early spin accepted")
	key(KEY_S,true)
	key(KEY_D,true)
	tap(KEY_O)
	await physics_frame
	key(KEY_S,false)
	key(KEY_D,false)
	check(s.queue==10 and p.face.z>.99,"steering does not rotate an active cut")
	await frames(ceili(rate*.17))
	check(s.id==10 and s.axis.dot((app.pad.view_axes.z+app.pad.view_axes.x).normalized())>.99 and d.skills[1].cd==0. and d.skills[2].charges==2,"last valid choice and direction win")
	await until_time(.22)
	tap(KEY_J)
	await physics_frame
	check(s.queue==B.BASIC,"tap returns to basic")
	await frames(ceili(.15*rate))
	check(w.s.action==1 and not s.id and not s.queue,"released tap replays once")
	await frames(ceili(rate*.55))
	check(not w.s.action and not w.held and not s.id,"no automatic repeat")

func interruptions():
	for reason in ["pause","hit","roll","cost","replace"]:
		await reset([13,1],false)
		await normal_at(.35)
		tap(KEY_U)
		await physics_frame
		check(s.queue==13,"setup "+reason)
		match reason:
			"pause":
				app.push("pause")
				app.back()
			"hit":c.hurt(4.,Vector3.ZERO,"link",true)
			"roll":tap(KEY_L)
			"cost":d.mp=0.
			"replace":tap(KEY_J)
		await frames(ceili(.38*rate))
		check(not s.queue and not s.id and not d.skills[0].cd,"no stale cast after "+reason)
		if reason=="replace":check(w.s.action==2,"newer basic supersedes skill")
		if app.run.disarmed():
			await frames(ceili(rate*2.))
			p.position=c.state.dropped_weapon
			c.recover_weapon()
		if reason=="roll":await finish_roll()
	await reset([13,1],false)
	tap(KEY_U)
	await physics_frame
	await until_time(.70)
	app.pad.touch(8,"attack",Vector2.ZERO)
	await physics_frame
	check(s.queue==B.BASIC,"touch queues a normal")
	app.cancel_attack_touch(8)
	await frames(ceili(.4*rate))
	check(not s.queue and not w.s.action and not w.held,"dragging off cancels buffered attack")
	await reset([13,1],false)
	tap(KEY_U)
	await physics_frame
	await until_time(.68)
	tap(KEY_I)
	await physics_frame
	check(s.queue==1,"queue present before save")
	app.save()
	app.start(0,true)
	connect_app()
	w=c.warrior
	app.back()
	await frames(ceili(rate*.43))
	check(not s.queue and not s.id and not d.skills[1].cd,"restore current cast without a phantom follow-up")

func play():
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	w=c.warrior
	await frames(6)
	await basic_links()
	await full_chain()
	await decisions()
	await interruptions()
	completed=true
