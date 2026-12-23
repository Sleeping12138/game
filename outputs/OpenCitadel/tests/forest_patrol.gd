extends "res://tests/combat_test.gd"
## Godot --headless --fixed-fps 60 -s tests/forest_patrol.gd
## A real map, real bodies, and the normal combat clock. Do not move the
## player during the opening: patrols must not start a fight on their own.
const Rules=preload("res://scripts/combat/forest.gd")

func opening():
	await fixture(true)
	var remote:Dictionary=d.enemies.morgas
	var walks:={}
	var stops:={}
	var clear:=true
	var rng_before:=[r._loot.state,r._combat.state,r._world.state]
	for i in 900:
		sim(1)
		for e in c.near:
			if e.stride>0. and c.actors[e.id].model.player.current_animation=="walk":
				walks[e.id]=true
			elif e.patrol_pause>0.: stops[e.id]=true
			if e.aggro or e.pos.distance_to(hero.position)<=Combat.Stats.TYPES[e.kind].sense: clear=false
	check(clear and d.hp==d.base.hp and d.kills==0 and not c.fighting,"出生点原地等待 15 秒不引战")
	check(walks.has("forest_00") and walks.has("forest_01") and walks.size()>=3,"入口两侧及新增怪物播放行走动画")
	check(stops.has("forest_00") and stops.has("forest_01"),"沿途停留")
	check(remote.pos==remote.home and remote.clock==0. and not c.actors.has(remote.id),"远处怪物休眠")
	check(rng_before==[r._loot.state,r._combat.state,r._world.state] and c.trails.expanded==0,"巡逻不消耗战斗随机数和追击寻路预算")
	for i in 120:
		if d.enemies.forest_01.has("patrol_to"): break
		sim(1)
	var saved:Dictionary=d.enemies.forest_01.duplicate(true)
	check(saved.has("patrol_to") and r.save(),"保存巡逻目标")
	sim(210)
	var expected:Dictionary=d.enemies.forest_01.duplicate(true)
	await fixture(true,true)
	check(saved==d.enemies.forest_01,"续玩保留巡逻状态和位置")
	sim(210)
	check(expected==d.enemies.forest_01,"同一存档重放路径一致")
	var guard:Dictionary=d.enemies.forest_01
	hero.position=guard.pos+X*1.2
	hero.position.y=map.ground(hero.position)
	sim(2)
	check(guard.aggro and not guard.has("patrol_to"),"靠近时停止巡逻并转入战斗")
	sim(32)
	check(guard.skill!=0 and guard.mode!="idle","正常启动攻击")
	hero.position=d.layout.spawn
	sim(1)
	hero.position=d.objects.shop.pos
	sim(1)
	check(not guard.aggro and not c.fighting,"安全区解除追击")
	hero.position=d.layout.spawn
	sim(225)
	check(guard.pos!=guard.home and not guard.aggro,"脱战后恢复巡逻")

func survey():
	await fixture(true)
	var active_kinds:={}
	var walkers:=0
	var safe:=true
	var bound:=true
	var grounded:=true
	for spawn in d.layout.spawns:
		var e:Dictionary=d.enemies[spawn.id]
		# Load physics around each camp and isolate the idle movement branch
		# so that the observer cannot bait a chase while measuring the route.
		hero.position=e.home
		d.pos=hero.position
		map.tick(DT,hero)
		c._wake()
		await physics_frame
		var far:=0.
		for i in 240:
			var previous:Vector3=e.pos
			c.rules._patrol(e,DT)
			if previous==e.pos: continue
			far=maxf(far,Combat.flat(e.pos-e.home).length())
			if not c.rules.dry(e.pos): safe=false
			if absf(e.pos.y-map.ground(e.pos))>.01 or absf(e.pos.y-previous.y)>c.trails.max_step+.012: grounded=false
			if e.rank==2 and not map.in_arena(e.pos): bound=false
			if e.rank!=2 and map.in_arena(e.pos): bound=false
			for trap in c.rules.patrol_hazards:
				if Combat.flat(e.pos-trap).length()<Combat.Stats.SPIKE_RADIUS: safe=false
		if far>Rules.PATROL_RADIUS+.01: bound=false
		if far>.3:
			walkers+=1
			active_kinds[e.kind]=true
		elif e.kind!="leaf_mantis": print("Short patrol ",e.id," ",e.kind," ",e.home," far=",far)
	print("Patrolling ",walkers,"/",d.layout.spawns.size()," kinds=",active_kinds.size())
	check(safe and grounded and bound,"走在干燥地面，避开安全区、地刺、悬崖与祭场边界")
	check(active_kinds.size()==21 and walkers==d.layout.spawns.filter(func(e):return e.kind!="leaf_mantis").size(),"21 种巡逻，枯叶螳螂静伏")
	var boss:Dictionary=d.enemies.morgas
	hero.position=d.layout.boss+Z*6.
	sim(1)
	check(d.locked and boss.aggro and not boss.has("patrol_to"),"只有进入祭场才触发首领战")

func test():
	await opening()
	await survey()
	print("Forest patrol checks=",checks," failures=",failures)
	arena.free()
	quit(int(failures>0 or checks<15))
