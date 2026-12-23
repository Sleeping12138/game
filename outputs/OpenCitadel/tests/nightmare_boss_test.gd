extends "res://tests/combat_test.gd"
## godot --headless --fixed-fps 60 -s tests/nightmare_boss_test.gd
## Use the combat harness's level arena, real actors, cast renderer and save codec.
var stag:Dictionary

func start_stage(stage:int,gap:float):
	await fixture()
	d.nightmare=true
	d.locked=true
	d.flawless=true
	hero.position=map.boss_at+Z*gap
	d.pos=hero.position
	stag=c.spawn_enemy("morgas","morgas",map.boss_at)
	stag.aggro=true
	stag.phase=stage
	stag.hp=stag.max_hp*[0.,1.,.6,.25][stage]
	stag.wait=20.
	c._wake()

func reload_fight():
	var casts:Array=d.combat.casts.duplicate(true)
	var enemies:Dictionary=d.enemies.duplicate(true)
	check(r.save(),"保存噩梦祭场")
	await fixture(false,true)
	check(d.nightmare and d.combat.casts==casts and d.enemies==enemies,"恢复预警、命中、召唤和连段")
	stag=d.enemies.morgas

func cast(id:int)->Dictionary:
	check(c.rules.launch(stag,id,hero.position),"启动 "+str(id))
	return c.rules.active(stag)

func first_stage():
	await start_stage(1,2.)
	check(c.rules.choose(stag,2.).front()==37,"第一阶段近身双扫")
	var sweep:=cast(37)
	sim(57)
	check(sweep.hits.size()==1,"首击独立判定")
	await reload_fight()
	sim(68)
	check(c.rules.active(stag).hits.size()==2,"读档后第二击")
	await start_stage(1,4.)
	stag.wait=0.
	sim(1)
	check(stag.skill==34 and stag.nightmare_next==33,"奔角后准备回击")
	sim(56)
	hero.position+=X*2.
	sim(62)
	check(stag.skill==33 and stag.mode=="wind" and stag.face.z<0. and d.hp==d.base.hp,"冲锋可横移避开，回身前重新预警")

func phase_change():
	await start_stage(1,4.)
	cast(34)
	stag.hp=stag.max_hp*.701
	sim(2)
	check(stag.phase==1,"七成以上仍处于第一阶段")
	stag.hp=stag.max_hp*.70
	sim(15)
	check(stag.phase==2 and stag.mode=="phase" and c.state.casts.size()==2 and d.enemies.size()==1,"七成生命取消未放冲锋并预告双狼")
	for a in c.state.casts:
		check(a.omen=="wolf" and c.forest_view.active[a.uid].vertices>0,"狼群出现位置预警")
	await reload_fight()
	sim(48)
	var pack:Array=d.enemies.values().filter(func(e):return e.owner=="morgas")
	check(pack.size()==2 and pack.all(func(e):return e.kind=="forest_wolf" and e.aggro),"恰好召唤两匹狼")
	check(stag.skill==35,"召狼后首发根浪")
	await reload_fight()
	sim(78)
	check(d.enemies.size()==3,"读档不重复召狼")
	for wolf in d.enemies.values():
		if wolf.owner!="morgas": continue
		check(wolf.pos!=wolf.home or wolf.cast!=0,"召唤狼可在封锁区内追击")
		check(not c.rules.can_walk(wolf,map.boss_at+X*9.),"召唤狼不会跑出场外")
		check(c._target(wolf,0.,1.6),"封锁区内能攻击召唤狼")
	var first:Dictionary=d.enemies[pack.front().id]
	c._damage_enemy(first,1000.)
	check(first.dead and d.kills==0,"击杀召唤狼不重复发奖")
	stag.hp=stag.max_hp*.351
	sim(1)
	check(stag.phase==2,"超过三成半仍处于第二阶段")
	stag.hp=stag.max_hp*.35
	sim(1)
	check(stag.phase==3 and stag.mode=="phase" and stag.first_silver,"三成半生命进入狂暴")
	check(c.state.casts.any(func(a):return a.get("omen")=="rim") and not c.rules.has_cast(35),"转阶段清除未放根浪并预警外围荆棘")
	c._damage_enemy(stag,10000.)
	sim(2)
	check(d.boss_dead and not d.locked and c.state.casts.is_empty() and d.enemies.values().all(func(e):return e.dead),"首领死亡清除狼群与荆棘")

func second_stage():
	for jump in [false,true]:
		await start_stage(2,4.)
		cast(35)
		sim(83)
		check(d.hp==d.base.hp and c.state.casts.size()==2,"两道根浪有独立时间轴且不提前命中")
		for i in 100:
			hero.position.y=1. if jump and (i<28 or i>=68) else 0.
			sim(1)
		check(c.state.casts.all(func(a):return a.hit!=jump),"两次起跳可分别躲避根浪" if jump else "地面承受两次根浪")
	await start_stage(2,4.)
	var thorns:=cast(36)
	hero.position=thorns.origin+thorns.face*8.+UP.cross(thorns.face)*2.4
	sim(86)
	check(d.hp==d.base.hp and c.forest_view.active[thorns.uid].vertices>0,"荆棘生长前标示危险带")
	sim(12)
	check(thorns.hits.size()==1,"荆棘首次命中")
	await reload_fight()
	sim(110)
	thorns=c.state.casts.front()
	check(thorns.hits.size()==2 and c.forest_view.active[thorns.uid].vertices>0,"持续荆棘读档后仍可见且不会逐帧扣血")
	hero.position=thorns.origin+thorns.face*8.
	sim(150)
	check(thorns.hits.size()==2 and c.state.casts.is_empty(),"中间通道安全，持续荆棘按时消失")

func final_stage():
	await start_stage(3,2.)
	stag.previous=37
	var options:Array=c.rules.choose(stag,2.)
	check(options.front()!=37 and options.back()==37,"狂暴时双扫冷却完成也优先穿插其他招式")
	stag.cool={35:1.,36:1.}
	check(c.rules.choose(stag,2.)==[37],"其他招式冷却时无需干等")
	await start_stage(3,4.)
	var charge:=cast(38)
	var cross:Dictionary=c.state.casts.back()
	check(cross.omen=="cross" and absf(cross.face.dot(charge.face))<.001,"两条鹿影路径垂直相交")
	hero.position=map.boss_at+Z*4.+X*2.8
	sim(180)
	check(d.hp==d.base.hp and c.forest_view.active[cross.uid].vertices>0,"侧移躲开主线，横向鹿影独立预警")
	await reload_fight()
	sim(80)
	cross=c.state.casts.back()
	check(cross.hit and c.forest_view.active[cross.uid].ghost.visible and stag.pos==charge.point,"交叉鹿影独立命中且不会搬动首领")
	stag.wait=0.
	sim(75)
	check(stag.skill==35 and stag.nightmare_next==0,"交叉鹿影衔接双根浪")
	await start_stage(2,4.)
	stag.hp=stag.max_hp*.33
	sim(5)
	stag.wait=20.
	var rim:Dictionary=c.state.casts.front()
	hero.position=map.boss_at+Z*8.
	sim(115)
	check(d.hp==d.base.hp and c.forest_view.active[rim.uid].vertices>0,"外围荆棘先预警")
	await reload_fight()
	sim(216)
	rim=c.state.casts.front()
	check(rim.boundary<8. and d.hp<d.base.hp,"荆棘逐渐内压并伤害贴边玩家")
	hero.position=map.boss_at
	var life:float=d.hp
	sim(200)
	check(is_equal_approx(rim.boundary,6.) and d.hp==life,"压缩结束后保留中央安全区")

func last_fury():
	await start_stage(3,4.)
	stag.hp=stag.max_hp*.15
	sim(2)
	var shades:Array=c.state.casts.filter(func(a):return a.id==38)
	check(stag.phase==4 and shades.size()==3 and c.rules.has_cast(35),"15% 启动幽林末怒，三道鹿影和末怒根浪")
	check(shades.size()==3 and shades[2].t<shades[1].t and absf(shades[0].face.dot(shades[1].face))<.6,"鹿影错开预警并分向穿越祭场")
	hero.position=map.boss_at+X*3.
	sim(105)
	await reload_fight()
	var wave:Dictionary=c.state.casts.filter(func(a):return a.id==35).front()
	sim(213)
	check(stag.exposed==0. and c.forest_view.active[wave.uid].vertices>0,"根浪先显示金圈")
	hero.position=map.boss_at+X
	sim(95)
	check(not wave.hit and stag.exposed>1.9 and stag.phase==4,"中心安全且根浪结束后破甲两秒")
	sim(121)
	check(stag.exposed==0. and stag.mode!="phase","虚弱结束后恢复出招")
	c._damage_enemy(stag,10000.)
	sim(1)
	check(d.boss_dead and c.state.casts.is_empty(),"末怒结束后可击杀并解除祭场")
	await start_stage(3,4.)
	stag.hp=stag.max_hp*.14
	sim(32)
	c._damage_enemy(stag,10000.)
	sim(1)
	check(d.boss_dead and c.state.casts.is_empty(),"提前击杀取消尚未发出的鹿影")

func test():
	await first_stage()
	await phase_change()
	await second_stage()
	await final_stage()
	await last_fury()
	arena.free()
	print("Nightmare boss checks=",checks," failures=",failures)
	quit(int(failures>0))
