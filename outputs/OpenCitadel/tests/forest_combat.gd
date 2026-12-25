extends "res://tests/combat_test.gd"
## Exercise real combat and its render adapter. Pad isolates the attack from terrain.
const Catalog=preload("res://data/forest_actions.gd").SKILLS
const Roster=preload("res://forest_skills/book.gd").MODELS
const GAP=[0.,2.,1.,4.,2.,2.,2.,4.,1.,1.,3.,6.,2.,3.,1.,2.,3.,3.,1.,4.,1.5,2.,5.,2.,2.,4.,3.,2.,3.,5.,5.,4.,3.,2.,5.,4.,4.,2.,4.]
var e:Dictionary
var a:Dictionary

func cast(id:int):
	await fixture()
	map.safe_at=Vector3(80.,0.,80.)
	var idx:=floori((id-1)/2.) if id<=20 else mini(14,10+floori((id-21)/3.))
	var kind:String=Roster[idx+1]
	var at:Vector3=map.boss_at if idx==14 else Vector3.ZERO
	hero.position=at+Z*GAP[id]
	d.pos=hero.position
	d.face=-Z
	e=c.spawn_enemy("morgas" if idx==14 else "foe",kind,at)
	e.aggro=true
	e.wait=20. # Only one cast per trial. Cooldowns and movement timeline still run.
	if idx==14:
		d.locked=true
		d.flawless=true
		e.phase=3
		e.hp=100.
	match id:
		2,6,26: e.hp=e.max_hp*.37
		18: e.follow=18
		23:
			e.face=-Z
			e.follow=23
		34: e.phase=1
	if id==34: e.hp=e.max_hp
	check(id in c.rules.choose(e,GAP[id]),"AI 在对应条件下允许 "+Catalog[id].name)
	c._wake()
	check(c.rules.launch(e,id,hero.position),"启动 %02d %s"%[id,Catalog[id].name])
	a=c.rules.active(e)

func snapshot():
	var before=d.combat.duplicate(true)
	var enemies=d.enemies.duplicate(true)
	check(r.save(),"保存时间轴")
	await fixture(false,true)
	map.safe_at=Vector3(80.,0.,80.)
	check(d.combat==before and d.enemies==enemies,"恢复技能、朝向、命中记录和召唤关系")
	e=d.enemies["morgas" if d.locked else "foe"]
	a=d.combat.casts.front() if d.combat.casts else {}

func test():
	for id in range(1,39):
		await cast(id)
		if a.is_empty(): continue
		var label:String=Catalog[id].name
		sim(ceili(a.wind*60.-.01)-1)
		check(d.hp==d.base.hp and not a.released and c.forest_view.active.has(a.uid) and c.forest_view.active[a.uid].id==id,label+" 预警独立且不提前伤害")
		check(e.cool.has(id) and not c.rules._ready_skill(e,id),label+" 起手即计冷却")
		sim(ceili((maxf(a.recovery,a.wind+a.flight)-a.t+.05)*60.))
		var connected:bool=a.hit and d.hp<d.base.hp if Catalog[id].power>0. else not a.hit and d.hp==d.base.hp
		if id==25: connected=d.hp==d.base.hp and d.combat.web>0.
		check(a.released and connected,label+" 伤害与辅助判定")
		match id:
			2: check(e.used_once and is_equal_approx(e.pos.z,-1.4),"滚露只触发一次")
			3:
				sim(26)
				check(is_equal_approx(hero.position.z,2.8),"拉近且至多 1.2 米")
			5,6,8,17,24: check(d.combat.poison==3,"林毒三跳")
			7: check(d.combat.web>0.,"中丝减速")
			10: check(is_equal_approx(e.pos.z,1.6),"举盾直进")
			12: check(is_equal_approx(e.pos.z,-1.6),"后撤再射箭")
			18: check(is_equal_approx(absf(e.pos.x),1.8),"侧滑")
			19: check(d.combat.raven==e.id and d.combat.mark>0.,"记录鸦印")
			26: check(a.health==[18.] and e.eggs==1,"落卵")
			28: check(e.exposed>2.,"踏震后破甲")
			31: check(e.shield==12.,"独处护盾")
			37,38: check(a.hits.size()==2 and d.base.hp-d.hp>15.,"两次独立命中")
		sim(ceili((a.duration-a.t+.1)*60.))
		check(not c.forest_view.active.has(a.uid) and not c.state.casts.has(a),label+" 回收")
	await conditions()
	await counters()
	await stages()
	print("Forest combat checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)

func conditions():
	await cast(5)
	sim(78)
	var next:float=c.state.poison_next
	c.rules.poison()
	check(c.state.poison_next==next,"同时中毒不重置计时")
	await snapshot()
	var life:float=d.hp
	sim(30)
	check(d.hp<life and c.state.poison==2,"读档后仅一跳")
	sim(130)
	check(c.state.poison==0 and c.state.poison_immunity>0.,"毒结束后短暂无毒")
	c.rules.poison()
	check(c.state.poison==0,"免疫生效")
	await cast(7)
	sim(80)
	d.roll_cd=.85
	sim(1)
	d.roll_cd=.35
	sim(1)
	c.rules.apply_web()
	check(c.state.web==0. and c.state.web_immunity>0.,"翻滚挣脱并免疫")
	await cast(19)
	sim(84)
	await snapshot()
	var mark:Vector3=c.state.marked_at
	hero.position+=X*2.5
	e.wait=0.
	sim(64)
	check(e.skill==20 and e.aim==mark,"回掠锁定旧位置")
	life=d.hp
	sim(85)
	check(d.hp==life and c.state.mark==0.,"侧移避开回掠")
	await cast(26)
	sim(159)
	await snapshot()
	sim(85)
	check(a.spawned and d.enemies.size()==3,"存档后只孵出两只幼蛛")
	await snapshot()
	c._damage_enemy(e,500.)
	sim(1)
	check(d.kills==1 and d.enemies.values().all(func(m): return m.dead) and c.state.casts.is_empty(),"母死清场，幼蛛无奖励")
	await cast(38)
	sim(210)
	check(a.hits.size()==1,"折返前只命中去程")
	await snapshot()
	life=d.hp
	sim(63)
	check(a.hits.size()==2 and d.hp<life,"鹿影读档沿原路回来")
	life=d.hp
	await snapshot()
	sim(35)
	check(d.hp==life,"已命中的鹿影不会重复结算")

func counters():
	await cast(25)
	sim(65)
	hero.position=a.point+X*2.25-Z
	d.face=Z
	sim(20,true)
	check(a.broken<0. and a.health.min()==2.,"初始铁剑一击后丝结剩 2 点生命")
	sim(60,true)
	check(a.broken>=0.,"第二剑破丝结")
	await cast(26)
	sim(92)
	sim(82,true)
	check(a.broken<0. and a.health==[2.],"初始铁剑两击后蛛卵剩 2 点生命")
	sim(60,true)
	check(a.broken>=0. and e.stun>0.,"第三剑击破卵，蛛母失衡")
	sim(84)
	check(d.enemies.size()==1,"碎卵不孵化")
	await cast(31)
	hero.position=Z*1.6
	sim(17,true)
	check(e.stun>1.3 and e.cool[31]>8. and e.shield==0.,"普攻断铃仍有冷却")
	await cast(10)
	sim(40)
	check(c.rules.defend(e,10.,true)==4.,"盾前减伤")
	hero.position=e.pos-X
	check(c.rules.defend(e,10.,true)==10. and e.stun==1.,"侧击破盾")
	await cast(6)
	sim(50)
	c._damage_enemy(e,100.)
	sim(100)
	check(d.hp==d.base.hp and c.state.casts.is_empty(),"死亡取消毒雾")
	await cast(11)
	var obstacle:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	collision.shape=BoxShape3D.new()
	collision.shape.size=Vector3(2,3,.2)
	obstacle.add_child(collision)
	obstacle.position=Z*3.+UP
	arena.add_child(obstacle)
	await physics_frame
	await physics_frame
	sim(110)
	check(d.hp==d.base.hp and a.blocked,"实体障碍挡住箭矢")
	await cast(32)
	hero.position=Z
	sim(90)
	check(d.hp==d.base.hp,"晚祷内圈安全")
	for id in [16,28,35]:
		await cast(id)
		sim(roundi(a.wind*60.))
		hero.position+=UP
		sim(92)
		check(d.hp==d.base.hp,Catalog[id].name+" 跳过低波")
	await cast(37)
	for step in 142:
		var start:=48 if step<110 else 114
		d.roll_cd=.90-(step-start)*DT if step>=start else 0.
		sim(1)
	check(d.hp==d.base.hp and a.hits=={0:false,1:false},"相隔 1.1 秒两次翻滚可分别躲避")
	await cast(6)
	var spider:Dictionary=c.spawn_enemy("spider","venom_spider",Z*5.)
	check(7 not in c.rules.choose(spider,3.),"菌伞泄压与飞丝错开")
	await cast(3)
	spider=c.spawn_enemy("spider","venom_spider",-Z)
	check(7 not in c.rules.choose(spider,5.),"不同时准备拉拽和黏网")
	sim(65)
	check(c.state.pull>0. and not c.rules._ready_skill(spider,7),"拖拽中不追加减速")
	await cast(13)
	var raven:Dictionary=c.spawn_enemy("raven","cursed_raven",Z*5.)
	check(not c.rules._ready_skill(raven,20),"回掠与奔袭错开")
	sim(82)
	check(a.hit and 14 not in c.rules.choose(e,1.),"奔袭命中取消追击爪")
	await cast(31)
	c.rules.interrupt(e,.1)
	var guard:Dictionary=c.spawn_enemy("guard","goblin_guard",X*2.)
	var archer:Dictionary=c.spawn_enemy("archer","goblin_archer",-X*3.)
	guard.hp=guard.max_hp*.8
	archer.hp=archer.max_hp*.4
	c._wake()
	c.rules.launch(e,31,hero.position)
	sim(87)
	check(guard.shield==0. and archer.shield==18. and e.shield==0.,"庇护选择生命比例最低的普通哥布林")
	c._damage_enemy(e,500.)
	check(archer.shield==0.,"施法者死亡即解除庇护")

func stages():
	await cast(33)
	e.phase=1
	e.hp=235.
	sim(47)
	c._damage_enemy(e,1.)
	sim(5)
	check(e.phase==2 and e.mode=="phase" and d.hp==d.base.hp and c.state.casts.is_empty(),"60% 阶段取消未放横扫")
	sim(60)
	check(e.skill==35 and e.mode=="wind","转阶段首发根浪")
	c._damage_enemy(e,117.)
	sim(1)
	check(e.phase==3 and e.first_silver and c.state.casts.is_empty(),"30% 阶段")
	hero.position=map.boss_at+Z*5.
	sim(65)
	check(e.skill==38,"首次合规奔角附带鹿影")
	c._damage_enemy(e,999.)
	sim(1)
	check(not d.locked and d.boss_dead and d.angel_rolled and d.flawless and d.kills==1 and c.state.casts.is_empty(),"无伤击杀，解锁与天使判定")
	check(not r.kill(e.id,e.kind,2,e.pos) and d.kills==1,"首领奖励不可重复")
