extends "res://tests/combat_test.gd"
## Real combat step, save round trips, contacts and simulation-time boundaries.
const Reaction = preload("res://data/hit_reaction.gd")
var hurt_events := 0

func impact():
	c.hurt(7.,-Z,"contact")

func reaction() -> String:
	return Reaction.kind(d.combat)

func test():
	await window()
	await mixed_sources()
	await simultaneous_contacts()
	await interrupted_actions()
	await force_down()
	print("hit reaction checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0))

func window():
	await fixture()
	check(r.save(),"原有存档无需新增必填字段")
	await fixture(false,true)
	check(reaction()=="" and not Reaction.locked(c.state) and not Reaction.immune(c.state),"载入旧档无硬直和保护")
	c.hurt(1.,Vector3.ZERO,"contact")
	check(reaction()=="light" and Reaction.age(c.state)==0.,"首次扣血触发轻伤")
	sim(18)
	check(reaction()=="" and not Reaction.locked(c.state),"0.30 秒结束轻伤")
	sim(72)
	c.hurt(1.,Vector3.ZERO,"contact")
	check(reaction()=="heavy","1.50 秒内第二次触发重伤")
	sim(24)
	check(reaction()=="","0.40 秒结束重伤")
	sim(7)
	c.hurt(1.,Vector3.ZERO,"contact")
	check(reaction()=="heavy","三击跨度大于 2 秒，只保留最近两击")
	check(r.save(),"保存最近两击")
	await fixture(false,true)
	sim(89)
	c.hurt(1.,Vector3.ZERO,"contact")
	check(reaction()=="down" and Reaction.locked(c.state),"恢复后最近三击跨度恰好 2 秒也击倒")
	await fixture()
	c.hurt(1.,Vector3.ZERO,"contact")
	sim(121)
	c.hurt(1.,Vector3.ZERO,"contact")
	check(reaction()=="light","超过 2 秒从轻伤重新计数")
	c.hurt(1000.,Vector3.ZERO,"heavy",true)
	check(d.hp==0 and reaction()=="" and not Reaction.immune(c.state),"致死伤害优先，不触发起身")

func mixed_sources():
	await fixture()
	r._combat.seed=4 # The first roll keeps the weapon for the frame-106 counter.
	hurt_events=0
	c.feedback.connect(func(k):
		if k=="hurt": hurt_events+=1
	)
	hero.position=map.safe_at
	sim(1)
	c.hurt(9.,X,"contact")
	hero.position=Vector3.ZERO
	d.roll_cd=.70
	sim(1)
	impact()
	d.roll_cd=0.
	c.hurt(0.,X,"contact")
	check(hurt_events==0 and d.hp==d.base.hp and reaction()=="","安全区、闪避、零伤害不累计受击")
	map.spikes_at.append(hero.position)
	sim(1)
	check(reaction()=="light" and c.state.cause=="spike","地刺计为一次")
	map.spikes_at.clear()
	impact()
	sim(1)
	check(reaction()=="heavy" and c.state.cause=="contact","碰撞和地刺共用受击窗口")
	impact()
	impact()
	check(hurt_events==3 and reaction()=="down","同帧第三击击倒，第四击无额外伤害")
	var hp:float=d.hp
	var knock:Vector3=c.state.knock
	c.hurt(99.,X,"contact")
	check(d.hp==hp and c.state.knock==knock and hurt_events==3 and c.state.cause=="contact","倒地不受追加伤害和击退")
	sim(49)
	var age:=Reaction.age(c.state)
	c.tick(0.,true,0,true)
	check(Reaction.age(c.state)==age and Reaction.protected_time(c.state)==0.,"暂停冻结倒地时间，起身保护尚未开始")
	check(r.save(),"倒地途中保存")
	await fixture(false,true)
	check(reaction()=="down" and is_equal_approx(Reaction.age(c.state),age),"完整恢复倒地进度")
	sim(56)
	check(Reaction.locked(c.state),"第 105 帧仍在起身")
	sim(1,true)
	check(not Reaction.locked(c.state) and Reaction.protected_time(c.state)>.99 and c.swing>=0.,"第 106 帧可反击，起身保护生效")
	c.hurt(10.,X,"heavy",true)
	check(d.hp==hp and reaction()=="","起身后重击也不会再次造成伤害或击倒")
	sim(29)
	var shield:=Reaction.protected_time(c.state)
	check(r.save(),"保护途中保存")
	await fixture(false,true)
	check(is_equal_approx(Reaction.protected_time(c.state),shield),"保护时长从读档位置恢复")
	check(r.hurt(3.,true)==3. and d.hp==hp-3.,"保护不抵消坠落类纯伤害")
	sim(30)
	c.hurt(1.,X,"contact")
	check(d.hp==hp-3. and not Reaction.locked(c.state),"第 165 帧仍受保护")
	sim(1)
	c.hurt(1.,X,"contact")
	check(d.hp<hp-3. and reaction()=="light" and Reaction.protected_time(c.state)==0.,"第 166 帧保护结束，连击已清空")

func simultaneous_contacts():
	await fixture()
	hurt_events=0
	c.feedback.connect(func(k):
		if k=="hurt": hurt_events+=1
	)
	var life:float=d.hp
	for volley in 2:
		for direction in [X,-X,Z,-Z]:
			c.hurt(1.,direction,"contact")
		check(hurt_events==3 and reaction()=="down","四个方向同帧接触，只有前三次扣血")
		if volley==0:
			check(d.hp<life and Reaction.age(c.state)==0.,"同帧三连击进入倒地")
			life=d.hp
			sim(57)
	check(d.hp==life and is_equal_approx(Reaction.age(c.state),57.*DT),"倒地时再次受击不延长倒地")
	sim(49)
	check(not Reaction.locked(c.state) and Reaction.protected_time(c.state)>.99,"再次被击仍准时起身")

func interrupted_actions():
	await fixture()
	r._combat.seed=4 # Exercise recovery while still armed.
	d.skills=[{"id":"dash","level":1,"cd":0.},{"id":"wave","level":1,"cd":0.}]
	d.energy=100
	sim(1,true,0)
	var mp:float=d.mp
	var cooldown:float=d.skills[0].cd
	var wait:float=c.state.next
	check(c.swing>=0. and c.state.dash>0. and wait>0. and cooldown>0.,"确认冲锋和普通攻击均已启动")
	for i in 3: c.hurt(1.,Vector3.ZERO,"contact")
	var start:Vector3=hero.position
	check(c.state.dash==0. and c.swing<0. and c.state.next==wait and d.mp==mp and d.skills[0].cd==cooldown,"击倒取消冲锋和挥击，保留冷却与消耗")
	sim(75,true,1,true)
	sim(1,true,1,true)
	check(hero.position==start and c.swing<0. and d.energy==100 and d.ult==0. and d.skills[1].cd==0. and c.state.bolts.is_empty(),"倒地无法主动攻击、冲锋、释放技能或大招")
	sim(30,true)
	check(c.swing>=0. and d.skills[0].cd<cooldown,"起身后继续攻击，技能冷却照常推进")

func force_down():
	await fixture()
	c.hurt(9.,X,"heavy",true)
	check(reaction()=="down" and c.state.cause=="heavy","强制倒地伤害首次命中直接击倒")
	await fixture()
	c.hurt(9.,X,"contact")
	check(reaction()=="light" and c.state.cause=="contact","相同数值的普通伤害按连击累计")
