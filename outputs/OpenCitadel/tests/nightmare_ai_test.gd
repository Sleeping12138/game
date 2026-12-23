extends "res://tests/combat_test.gd"
## godot --headless --fixed-fps 60 -s tests/nightmare_ai_test.gd
const Skills=preload("res://data/forest_actions.gd").SKILLS

func field():
	await fixture()
	d.nightmare=true
	map.safe_at=X*50.

func fighter(kind:String,at:Vector3,wait:=0.)->Dictionary:
	var e:Dictionary=c.spawn_enemy(kind,kind,at)
	e.aggro=true
	e.wait=wait
	return e

func opening():
	r=Run.new(temp)
	r.new_game(354)
	check(r.save(),"保存噩梦新局")
	await fixture(true,true)
	check(d.nightmare and d.enemies.forest_00.tutorial and d.enemies.forest_01.tutorial,"噩梦续玩保留两名教学怪")
	var clear:=true
	for i in 900:
		sim(1)
		if c.fighting or d.hp<100.: clear=false
	check(clear,"噩梦森林出生点 15 秒不引战")

func pacing():
	for tutorial in [false,true]:
		await fixture()
		if tutorial: d.nightmare=true
		var e:Dictionary=c.spawn_enemy("forest_00" if tutorial else "guard","goblin_guard",Z*8.)
		sim(1)
		check(not e.aggro and c.rules._sense(e)==6.4,"普通与教学怪仍保持原警戒")
		c.rules.place(e,Z*3.)
		c.rules.launch(e,10,hero.position)
		check(is_equal_approx(e.cool[10],Skills[10].cd*(.56 if tutorial else 1.)),"教学怪加快出招，旧版基准不变")
	await field()
	var group:=[]
	for i in 5:
		group.append(c.spawn_enemy(str(i),"goblin_guard",Z*(8.+i*.2)))
	sim(1)
	c._damage_enemy(group[4],1.,false,true)
	check(group.filter(func(e): return e.aggro).size()==4 and not group[4].aggro,"四怪围攻上限也约束受击拉怪")
	c.rules.disengage(group[0])
	group[0].wait=5.
	sim(1)
	check(group[4].aggro,"脱战释放名额")
	await field()
	var brood:=fighter("broodmother",Z*4.,8.)
	fighter("venom_spider",Z*5.,8.)
	fighter("toxic_mushroom",Z*6.,8.)
	fighter("forest_wolf",Z*7.,8.)
	c._wake()
	c.rules.launch(brood,26,hero.position)
	sim(245)
	check(c.near.size()==6 and c.near.filter(func(e): return e.aggro).size()==4,"孵化幼蛛也受四怪上限约束")
	await field()
	var guard:=fighter("goblin_guard",Z*8.)
	sim(1)
	check(is_equal_approx(guard.pos.z,8.-2.35*1.2*DT),"追击移速提高两成")
	hero.position=guard.home-Z*24.5
	sim(1)
	check(guard.aggro,"24.5 米仍在追击")
	hero.position=guard.home-Z*25.25
	sim(1)
	check(not guard.aggro and guard.pos==guard.home,"超出追击范围回营")
	await field()
	d.locked=true
	hero.position=map.boss_at+Z*6.
	var boss:=fighter("morgas",map.boss_at)
	c._wake()
	c.rules._steer(boss,DT,6.,hero.position)
	check(is_equal_approx(boss.pos.z,3.5*DT),"鹿神移动每秒 3.5 米")
	c.rules.launch(boss,33,hero.position)
	check(boss.cool[33]==Skills[33].cd*.54 and boss.time==Skills[33].wind,"鹿神缩短冷却且保留前摇")

func attack_intervals():
	# Measure actual launches. A faster cooldown alone cannot bypass recovery.
	for row in [["goblin_guard",1.5,9,1.30],["goblin_archer",6.,11,1.85],["stone_giant",2.5,27,1.97]]:
		await field()
		var anchor:Vector3=Z*row[1]
		var enemy:=fighter(row[0],Vector3.ZERO)
		var starts:=[]
		var last:=0
		var wind_ok:=true
		for frame in 600:
			hero.position=anchor
			d.hp=100.
			sim(1)
			if not enemy.cast or last==enemy.cast: continue
			last=enemy.cast
			var cast:Dictionary=c.rules.active(enemy)
			wind_ok=wind_ok and cast.id==row[2] and is_equal_approx(cast.wind,Skills[cast.id].wind)
			starts.append(frame)
		check(starts.size()>=5 and (starts.back()-starts.front())*DT/(starts.size()-1)<=row[3],row[0]+" 连续攻击频率")
		check(wind_ok,row[0]+" 保留招式预警时间")

func formations():
	await field()
	var guard:=fighter("goblin_guard",Z*3.)
	var archer:=fighter("goblin_archer",Z*6.+X*2.)
	sim(1)
	check(c.rules._formation_target(guard,3.).x>0. and c.rules._formation_target(archer,6.)==Z*6.,"盾兵和弓手沿同一方向一前一后站位")
	check(guard.skill==10 and archer.skill==11,"举盾掩护射箭")
	check(archer.cool[11]==Skills[11].cd*.56 and archer.time==Skills[11].wind,"普通敌人缩短冷却且保留前摇")
	await field()
	var wolf:=fighter("forest_wolf",Z*4.)
	fighter("cursed_raven",Z*6.,5.)
	sim(1)
	check(absf(wolf.pos.x)>0. and wolf.skill==0,"狼先向队友侧翼包抄")
	sim(55)
	check(wolf.skill==13 and absf(wolf.pos.x)>1.,"绕至侧面再突进")
	await field()
	var frog:=fighter("fen_frog",Z*4.)
	var ally:=fighter("goblin_guard",Z*3.+X*2.,5.)
	sim(1)
	check(frog.pos.x>0. and frog.skill==0,"巨蛙向同伴一侧就位")
	sim(105)
	check(hero.position.x>0. and hero.position.distance_to(ally.pos)<3.,"卷舌将人拉向同伴")

func cooperation():
	await field()
	var bow:=fighter("goblin_archer",Z*6.)
	var second:Dictionary=c.spawn_enemy("second","goblin_archer",Z*7.)
	second.aggro=true
	sim(15)
	check(bow.skill==11 and second.skill==0,"两名弓手错开起手")
	sim(5)
	check(second.skill==11 and bow.age-second.age>=.28,"第二支箭延后至少 0.28 秒")
	await field()
	var mushroom:=fighter("toxic_mushroom",Z*2.)
	var spider:=fighter("venom_spider",Z*4.)
	sim(1)
	check(spider.skill==7 and mushroom.skill==0,"飞丝控制先于蘑菇攻击")
	sim(75)
	check(c.state.web>0. and mushroom.skill==5,"束足后蘑菇跟进")
	await field()
	var raven:=fighter("cursed_raven",Z*4.)
	var reinforcement:Dictionary=c.spawn_enemy("ally","goblin_guard",Z*14.)
	sim(1)
	check(raven.skill==19 and not reinforcement.aggro,"乌鸦标记前远处敌人保持警戒")
	sim(90)
	check(c.state.mark>0. and reinforcement.aggro,"乌鸦命中后呼援")
	for interrupted in [false,true]:
		await field()
		var matron:=fighter("goblin_matron",Z*4.)
		var giant:=fighter("stone_giant",Z*5.,5.)
		var guard:=fighter("goblin_guard",Z*3.,5.)
		giant.hp=giant.max_hp*.5
		guard.hp=1.
		sim(1)
		check(c.rules.active(matron).ally==giant.id,"圣母优先选择受伤精英")
		if interrupted: c.rules.defend(matron,1.,true)
		sim(86)
		if interrupted:
			check(giant.hp==giant.max_hp*.5 and giant.shield==0.,"打断摇铃阻止治疗和护盾")
		else:
			check(is_equal_approx(giant.hp,giant.max_hp*.62) and giant.shield>0.,"摇铃成功治疗精英 12% 并套盾")

func test():
	await opening()
	await pacing()
	await attack_intervals()
	await formations()
	await cooperation()
	print("nightmare AI checks: ",checks,"  failed: ",failures)
	arena.free()
	quit(int(failures>0))
