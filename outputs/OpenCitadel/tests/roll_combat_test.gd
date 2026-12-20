extends "res://tests/combat_test.gd"
## Run with --headless --fixed-fps 60 -s tests/roll_combat_test.gd.
## Fix the defender in range and vary only the roll clock written before combat.
var hurt_events := 0

func begin_fight():
	await fixture()
	hurt_events = 0
	c.feedback.connect(func(kind):
		if kind=="hurt": hurt_events += 1
	)

func defended() -> bool:
	return d.hp==d.base.hp and hurt_events==0 and c.state.cause=="" and c.state.knock.is_zero_approx()

func injured(source:String) -> bool:
	return d.hp<d.base.hp and hurt_events==1 and c.state.cause==source

func test():
	# Direct contact at the exact boundaries of the 60 Hz damage window.
	for frame in [3,4,12,20,21,25,54]:
		await begin_fight()
		d.roll_cd = maxf(0.,.90-frame*DT)
		c.hurt(12.,-Z,"contact")
		var safe:bool = frame>=4 and frame<=20
		var ok:bool = defended() if safe else injured("contact") and c.state.knock.z<0.
		check(ok,"碰撞与翻滚第 %d 帧相交，预期闪避 %s" % [frame,safe])

	for cd in [.70,.48]:
		await begin_fight()
		map.spikes_at.append(hero.position)
		d.roll_cd = cd
		sim(1)
		check(defended() if cd==.70 else injured("spike"),"地刺伤害与反馈，剩余冷却 %.2f" % cd)

		# A forced knockdown is subject to the same invincibility window.
		await begin_fight()
		d.roll_cd = cd
		c.hurt(12.,X,"heavy",true)
		var outcome:bool = defended() if cd==.70 else injured("heavy") and c.state.knock.x>0.
		check(outcome,"重击伤害、击退和反馈，剩余冷却 %.2f" % cd)
		d.roll_cd = 0.
		sim(15)
		check(hurt_events==(0 if cd==.70 else 1),"同一碰撞不会在闪避结束后补判")

	await begin_fight()
	d.roll_cd = .70
	c.hurt(10.,X,"contact")
	check(defended(),"首段伤害可闪避")
	for i in 26:
		d.roll_cd -= DT
		sim(1)
	c.hurt(10.,X,"contact")
	check(injured("contact"),"闪避结束第二段独立命中")

	await begin_fight()
	d.roll_cd = .70
	var hp = d.hp
	var taken = r.hurt(15.,true)
	check(taken==15. and d.hp==hp-15.,"翻滚期间的坠落类纯伤害不可闪避")
	print("roll combat checks: ",checks,"  failed: ",failures)
	arena.free()
	quit(1 if failures else 0)
