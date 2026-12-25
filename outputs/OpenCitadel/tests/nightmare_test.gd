extends "res://tests/forest_play.gd"
## godot --headless --fixed-fps 60 -s tests/nightmare_test.gd
## Use the real menu, physics, HUD and save storage. Damage probes use a
## fixed attack and bypass travel so this stays independent of map geometry.
const Rules=preload("res://data/nightmare.gd")

func click(cmd:String):
	for i in 3: await process_frame
	for b in app.ui.actions:
		if b[1]!=cmd: continue
		var action:String=app.ui.pick(b[0].get_center())
		check(action==cmd,"选择 "+cmd)
		app.action(action)
		return
	check(false,"没有找到 "+cmd)

func warp(point:Vector3):
	hero.position=point
	hero.velocity=Vector3.ZERO
	d.pos=point
	app.world.tick(DT,hero)
	app.follow(0.,true)
	c.tick(DT,false)

func reload_run():
	app.back()
	check(app.page()=="pause","暂停并保存")
	app.action("home")
	check(app.resumable,"可以继续")
	app.action("continue")
	connect_game()
	check(app.page()=="pause" and d.nightmare and hero.roll_period==1.2,"恢复本局难度")
	app.back()

func resources():
	check(r.price(d.stock[0])==50 and r.price(d.stock[2])==15,"仅生命药水涨价")
	d.hp=40.
	d.mp=10.
	for i in 2: d.bag.append(r.potion("hp"))
	app.action("hp")
	check(d.hp==65. and d.potion_cd==8. and r.potion_count("hp")==1,"红药回复和冷却")
	app.action("bag")
	app.action("select/0")
	app.action("drink")
	for i in 4: await physics_frame
	check(d.hp==65. and d.potion_cd==8. and r.potion_count("hp")==1,"背包不能绕过冷却，暂停不计时")
	app.back()
	reload_run()
	check(not r.drink("hp") and d.potion_cd==8.,"存档保留冷却")
	r.tick(1.)
	check(is_equal_approx(d.mp,11.),"每秒恢复 1.0 魔法")
	r.tick(7.)
	check(r.drink("hp") and d.hp==r.stats().hp,"八秒后可再使用，治疗不超过生命上限")
	d.roll_cd=1.2-.1
	check(r.hurt(10.)==0.,"翻滚的第 0.1 秒可闪避")
	d.roll_cd=1.2-.4
	check(r.hurt(10.)>0. and r.double_jump(),"翻滚的第 0.4 秒可被击中，保留二段跳")
	d.roll_cd=0.

func ambush():
	var ids:=[]
	for mob in d.enemies.values():
		if mob.get("mist",-1)==0: ids.append(mob.id)
	var center:Vector3=d.layout.mists[0]
	check(ids.size()==2,"首个毒雾点有两名伏兵")
	warp(center+X*4.)
	check(ids.all(func(id):return not c.actors.has(id)),"进入前伏兵不可见")
	warp(center)
	check(ids.all(func(id):return c.actors.has(id) and not d.enemies[id].has("mist")),"进入毒雾激活伏兵")
	check(c.state.poison==0 and c.state.mist_time>0.,"触发时留出离开时间")
	for i in 59: c.tick(DT,false)
	check(c.state.poison==3,"毒雾停留一秒施加林毒")
	warp(d.objects.shop.pos)
	check(c.state.poison==0 and c.state.mist_time==0.,"进入安全区后清除毒雾")
	reload_run()
	check(ids.all(func(id):return not d.enemies[id].has("mist")),"伏击在读档后不重置")

func camps():
	var camp:Dictionary=d.layout.camps[0]
	var chest:Dictionary=d.objects[camp.chest]
	check(Rules.remaining(d)==4 and not r.open_chest(camp.chest),"四重祝福和营地封锁")
	var other:Dictionary=d.enemies[d.layout.camps[4].ids[0]]
	var guard:Dictionary=d.enemies[camp.ids[0]]
	check(guard.max_hp==Stats.TYPES[guard.kind].hp*2.2 and guard.guardian,"强化精英守卫")
	var escort:Dictionary=d.enemies[camp.ids[1]]
	check(escort.max_hp==Stats.TYPES[escort.kind].hp*1.7,"强化普通随从")
	c._damage_enemy(other,other.hp)
	check(guard.kind==other.kind and Rules.remaining(d)==4,"同种普通精英不能解除祝福")
	c._damage_enemy(guard,guard.hp)
	check(not Rules.blessed(d,guard.kind) and Rules.remaining(d)==3 and not r.open_chest(camp.chest),"解除一项祝福，随从仍然守箱")
	for id in camp.ids.slice(1): c._damage_enemy(d.enemies[id],999.)
	check(r.open_chest(camp.chest) and not r.open_chest(camp.chest),"清营后只开一次")
	while d.pending>0: r.choose("atk")
	reload_run()
	check(Rules.remaining(d)==3 and d.objects[camp.chest].used,"解除祝福与宝箱状态持久化")

func probe(e:Dictionary,action:int)->float:
	c.state.erase("reaction")
	c.rules.clear_conditions()
	var stats:Dictionary=r.stats()
	d.hp=stats.hp
	c.rules.nightmare_hit(e,action,10.,Vector3.ZERO)
	return (stats.hp-d.hp)*(100.+stats.def)/100.

func blessings():
	warp(d.layout.boss-Z*5.)
	var stag:Dictionary=d.enemies.morgas
	check(d.locked and stag.hp==1150. and Rules.remaining(d)==3,"可带祝福直接挑战")
	var ids:Dictionary=d.layout.guardians
	var fallen:Dictionary=d.defeated.duplicate()
	d.defeated.clear()
	check(is_equal_approx(probe(d.enemies.forest_00,1),10.),"教学怪伤害不变")
	check(is_equal_approx(probe(d.enemies[d.layout.camps[1].ids[1]],1),19.),"普通敌人伤害倍率")
	check(is_equal_approx(probe(d.enemies[ids.stone_giant],1),21.),"精英伤害倍率")
	check(is_equal_approx(probe(stag,34),23.4) and c.state.poison==3,"冲锋增伤且附带林毒")
	c.state.erase("reaction")
	c.rules.clear_conditions()
	d.roll_cd=1.1
	check(not c.rules.nightmare_hit(stag,34,10.,X) and c.state.poison==0,"闪避不附毒")
	d.roll_cd=0.
	stag.hp=700.
	stag.regen_clock=9.99
	c.rules.begin(DT)
	check(stag.hp==723.,"十秒触发回复 23 生命")
	c._sheet=r.stats()
	c._sheet.crit=0.
	c._sheet.atk=126.
	c._hit(stag,1.,X)
	check(is_equal_approx(stag.hp,623.),"岩甲提升到 26 防御")
	for id in ids.values(): d.defeated[id]=true
	stag.regen_clock=9.99
	c.rules.begin(DT)
	check(is_equal_approx(stag.hp,623.),"回春解除后不再治疗")
	c._hit(stag,1.,X)
	check(is_equal_approx(stag.hp,518.),"解除岩甲后 20 防御")
	check(is_equal_approx(probe(stag,34),18.) and c.state.poison==0,"解除冲锋和林毒")
	d.defeated=fallen

func test():
	app=load("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder=temp
	root.add_child(app)
	await click("choose")
	for i in 3: await process_frame
	check(app.ui.actions.all(func(button): return not button[1].begins_with("difficulty/")),"选人页没有难度切换")
	seed(354)
	await click("new")
	connect_game()
	app.set_physics_process(false)
	check(d.nightmare and d.enemies.size()==361 and Rules.remaining(d)==4,"从选人页进入噩梦")
	check(d.enemies.forest_00.max_hp==22. and d.enemies.forest_01.max_hp==42.,"教学怪生命不变")
	app.action("map")
	await click("back")
	await resources()
	ambush()
	camps()
	blessings()
	app.action("home")
	await click("choose")
	app.action("difficulty/normal")
	await click("new")
	check(app.page()=="overwrite","覆盖前仍需确认")
	await click("overwrite")
	connect_game()
	check(d.nightmare and Rules.remaining(d)==4 and hero.roll_period==1.2,"旧难度命令无效，覆盖后仍为噩梦")
	check(r.price(d.stock[0])==50 and r.potion_amount("hp")==25 and d.enemies.morgas.hp==1150.,"新局固定噩梦数值")
	check(r.profile.history[0].nightmare,"战绩保留噩梦标记")
	# Load an old snapshot through the actual Continue button.
	d.erase("nightmare")
	d.enemies.morgas.max_hp=390.
	d.enemies.morgas.hp=195.
	app.action("home")
	await click("continue")
	check(app.run.d.nightmare and app.player.roll_period==1.2 and app.run.d.enemies.morgas.hp==575.,"旧存档按生命比例切换到噩梦")
	app.sound.stop_all()
	app.free()
	for i in 4: await process_frame
	print("Nightmare adventure checks=",checks," failures=",failures)
	quit(1 if failures else 0)
