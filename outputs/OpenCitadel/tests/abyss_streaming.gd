extends "res://tests/combat_test.gd"
## The same generated map, actor stream and save codec as a campaign.
## Teleport to individual sites to avoid making this a route-length benchmark.
var folder=DirAccess.create_temp("dusk_abyss_stream")
var mine
var first={}
var roster={}
var seed_value:=354

func mount_map():
	if arena:arena.free()
	arena=Node3D.new()
	root.add_child(arena)
	map=World.new()
	arena.add_child(map)
	map.setup(r)
	hero=CharacterBody3D.new()
	hero.collision_layer=2
	hero.collision_mask=1
	arena.add_child(hero)
	hero.position=d.pos
	c=Combat.new()
	arena.add_child(c)
	c.setup(r,map,hero)
	mine=c.abyss
	await physics_frame

func checkpoint():
	d.pos=hero.position
	var roster_size=d.enemies.size()
	var record=d.defeated.duplicate()
	var clock=d.elapsed
	paused=true
	var saved=r.save()
	paused=false
	check(saved and d.elapsed==clock,"暂停存档不推进战斗与已探索地形")
	r=Run.new(folder.get_current_dir())
	check(r.restore(),"读取实际冒险存档")
	d=r.d
	await mount_map()
	check(d.enemies.size()==roster_size and d.defeated==record and d.elapsed==clock,"读档不重刷或跳帧")

func travel(at:Vector3):
	hero.position=at
	map.tick(DT,hero)
	c._wake()
	sim(1)

func visit(e:Dictionary):
	var w=mine.world
	var at=e.home
	var dist=3.4 if e.rank else 1.8
	for i in 24:
		var pos=w.snap(e.home+X.rotated(UP,i*TAU/24.)*dist)
		if e.abyss_id==10:pos=e.home.lerp(w.rails[e.home],.38)
		if w.open(pos,.35) and not w.wet(pos) and w.clear(e.home,pos,.53):
			at=pos
			break
	travel(at)

func test():
	await physics_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):seed_value=int(a.get_slice("=",1))
	r=Run.new(folder.get_current_dir())
	r.new_preview(seed_value,2)
	d=r.d
	d.forest_clear={}
	d.hp=20000.
	d.base.hp=20000.
	if not World.prepare_azure(d):
		printerr("无法生成实战地图")
		quit(1)
		return
	await mount_map()
	for id in d.enemies:
		var e=d.enemies[id]
		if first.has(e.abyss_id):continue
		first[e.abyss_id]=id
		roster[e.kind]=id
	check(first.size()==22 and not first.has(18),"保留 22 种")
	var cart_id=first[10]
	var cart=d.enemies[cart_id]
	visit(cart)
	sim(99)
	var model=mine.by_id[cart_id]
	check(cart.mode=="act" and model.a.dest.distance_to(mine.world.rails[cart.home])<.02,"矿车沿实际轨道起步")
	var timer=model.age
	var age=mine.field.list.front().age
	check(not cart.has("abyss_record"),"运行时不逐帧复制时间轴")
	await checkpoint()
	await checkpoint() # No physics tick between reload and the next save.
	cart=d.enemies[cart_id]
	model=mine.by_id[cart_id]
	check(is_equal_approx(timer,model.age) and is_equal_approx(age,mine.field.list.front().age),"恢复矿车位置与预警时间")
	sim(90)
	var damage=d.hp
	check(damage<20000. and not model.a.hits.is_empty(),"矿车抵达并结算")
	await checkpoint()
	sim(27)
	check(d.hp==damage,"同一趟读档不再伤害")
	cart=d.enemies[cart_id]
	c._damage_enemy(cart,4.)
	var life=cart.hp
	travel(d.layout.spawn)
	sim(2) # Actor retirement follows disengagement on the next wake pass.
	check(not mine.by_id.has(cart_id) and not cart.aggro and not cart.has("abyss_record"),"远离清理旧场地")
	var next_id=first[21]
	visit(d.enemies[next_id])
	sim(83)
	check(d.enemies[next_id].mode=="act","另一区域接敌")
	await checkpoint()
	check(not mine.by_id.has(cart_id) and d.enemies[cart_id].hp==life and mine.by_id[next_id].mode=="action","跨区读档无串招或回血")
	c._damage_enemy(d.enemies[next_id],9999.)
	travel(d.layout.spawn)
	await checkpoint()
	check(d.enemies[next_id].dead and d.defeated.has(next_id) and not mine.by_id.has(next_id),"已击败精英不回场")
	for i in first:
		if i in [10,21]:continue
		var e=d.enemies[first[i]]
		visit(e)
		var u=mine.by_id[e.id]
		if i==9:mine.use_mimic()
		for j in 255:
			sim(1)
			if u.counter and u.age>.41:break
		check(u.counter>0,"自然仇恨与起手 "+e.kind)
		if i==23:break
		travel(d.layout.spawn)
		await process_frame
	check(d.locked and mine.by_id.has("abyss_boss"),"真实场地封门")
	await checkpoint()
	check(d.locked and mine.by_id.abyss_boss.mode=="action","晶核大厅首领读档")
	print("Abyss field seed=",seed_value," roster=",roster.size()," checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0))
