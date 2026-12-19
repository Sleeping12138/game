extends "res://tests/combat_test.gd"
## Run with --headless --fixed-fps 60 -s tests/roll_combat_test.gd.
## Fix the defender in range and vary only the roll clock written before combat.
var hurt_events := 0

func begin_fight(boss_present:bool = false):
	await fixture([["boss",X*24]] if boss_present else [])
	hero.position = X*26
	d.pos = hero.position
	d.locked = true
	d.flawless = true
	hurt_events = 0
	c.feedback.connect(func(kind):
		if kind=="hurt": hurt_events += 1
	)

func defended() -> bool:
	return d.hp==d.base.hp and d.flawless and hurt_events==0 and c.state.cause=="" and c.state.knock.is_zero_approx()

func injured(source:String) -> bool:
	return d.hp<d.base.hp and not d.flawless and hurt_events==1 and c.state.cause==source

func test():
	# Verify both sides of the 60 Hz damage window with a projectile that
	# intersects the player on this exact frame. Verify normal play as well.
	for frame in [3,4,12,20,21,25,54]:
		await begin_fight()
		d.roll_cd = maxf(0.,.90-frame*DT)
		c.project("arrow",hero.position+UP+Z*.56,-Z,10.,9.,12.,"archer")
		sim(1)
		var safe:bool = frame>=4 and frame<=20
		var ok:bool = defended() if safe else injured("archer") and c.state.knock.z<0.
		check(ok,"箭矢与翻滚第 %d 帧相交，预期闪避 %s" % [frame,safe])

	for cd in [.70,.48]:
		await begin_fight()
		map.spikes_at.append(hero.position)
		d.roll_cd = cd
		sim(1)
		check(defended() if cd==.70 else injured("spike"),"地刺伤害和无伤记录，剩余冷却 %.2f" % cd)

		# Advance the real boss AI through telegraph, contact and recovery.
		await begin_fight(true)
		var b = c.boss
		b.mode = "wind"
		b.action = "sweep"
		b.time = DT
		b.face = X
		sim(1)
		d.roll_cd = cd
		sim(1)
		check(b.mode=="act" and b.strikes==1,"守门人横扫判定接触")
		var outcome:bool = defended() if cd==.70 else injured("boss") and c.state.knock.x>0.
		check(outcome,"守门人横扫伤害、击退和无伤记录，剩余冷却 %.2f" % cd)
		d.roll_cd = 0.
		sim(15)
		check(b.mode=="rest" and hurt_events==(0 if cd==.70 else 1),"同一横扫不会在闪避结束后补判")

	# A later hit in a combo remains dangerous after the first was dodged.
	await begin_fight(true)
	c.boss.mode = "wind"
	c.boss.action = "combo"
	c.boss.time = DT
	c.boss.face = X
	sim(1)
	d.roll_cd = .70
	sim(1)
	check(c.boss.strikes==1 and defended(),"守门人连击首段可闪避")
	for i in 26:
		d.roll_cd -= DT
		sim(1)
	check(c.boss.strikes==2 and injured("boss"),"守门人连击次段独立命中")

	await begin_fight()
	d.roll_cd = .70
	var hp = d.hp
	var taken = r.hurt(15.,true)
	check(taken==15. and d.hp==hp-15. and not d.flawless,"翻滚期间的坠落类纯伤害不可闪避")
	print("roll combat checks: ",checks,"  failed: ",failures)
	arena.free()
	quit(1 if failures else 0)
