extends SceneTree
## Fixed-step regression. Runs the same hit windows, bodies, rays and attack states as main.
const Run = preload("res://scripts/run/run.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const World = preload("res://scripts/world/world.gd")
const DT = 1.0/60.0
const Z = Vector3.BACK
const X = Vector3.RIGHT
const UP = Vector3.UP
var r
var c
var d
var map
var hero
var arena
var temp: String
var checks = 0
var failures = 0

class Pad extends Node3D:
	var boss_at: Vector3 = Vector3(24,0,0)
	var spikes_at: Array[Vector3] = []
	var safe_at: Vector3 = Vector3(4,0,4)
	func ground(_p): return 0.0
	func in_arena(p): return maxf(absf(p.x-boss_at.x),absf(p.z-boss_at.z))<8.8
	func is_safe(p): return (p-safe_at).length()<2
	func spikes(): return spikes_at
	func visible_at(_p): return true

func _initialize():
	temp = "user://combat_tests_"+str(Time.get_ticks_usec())
	test.call_deferred()

func check(ok:bool, rule:String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ",rule)
	else:
		print("PASS ",rule)

func fixture(types:Array, real:bool=false, restored:bool=false):
	if arena:
		arena.free()
	arena = Node3D.new()
	root.add_child(arena)
	map = World.new() if real else Pad.new()
	arena.add_child(map)
	r = Run.new(temp)
	if restored:
		check(r.restore(),"读取存档")
	else:
		r.new_game(354)
	d = r.d
	if real:
		map.setup(r)
	elif not restored:
		d.face = Z
		d.layout = {"spawn":Vector3.ZERO,"boss":map.boss_at,"spawns":[]}
		for i in types.size():
			d.layout.spawns.append({"kind":types[i][0],"id":str(i),"pos":types[i][1]})
		d.objects["box"] = {"kind":"crate","pos":Vector3(2,0,0),"used":false}
	hero = CharacterBody3D.new()
	hero.collision_layer = 2
	hero.collision_mask = 1
	var shape = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = .32
	shape.shape.height = 1.64
	shape.position.y = .82
	hero.add_child(shape)
	arena.add_child(hero)
	hero.position = d.pos
	c = Combat.new()
	arena.add_child(c)
	c.setup(r,map,hero)
	await physics_frame
	await physics_frame

func sim(n:int, hold:bool=false, skill:int=-1, ult:bool=false):
	for i in n:
		r.tick(DT)
		if map is World:
			map.tick(DT,hero)
		c.tick(DT,hold,skill if i==0 else -1,ult and i==0)
		d.pos = hero.position

func test():
	await fixture([["slime",Z*1.8],["guard",Z*1.7+X*.29],["slime",-Z*2]])
	for e in d.enemies.values(): e.stun = 3.0
	d.face = Vector3.LEFT
	sim(22,true)
	check(d.energy==0 and c.swing>0,"空挥")
	sim(39)
	d.face = X
	sim(65,true)
	check(d.energy==0 and d.objects.box.used and d.gold>=4,"木箱破坏不涨能量")
	sim(56)
	d.face = Z
	sim(1,true)
	sim(22)
	var first = d.enemies["0"]
	check(d.energy==5 and first.hp>=10 and first.hp<first.max_hp and d.enemies["1"].hp<46,"单击一挥同时命中两名目标只充能一次")
	check(d.enemies["2"].hp==22,"不吸附后方")
	sim(24,true)
	check(d.energy==5,"连按不能跳过间隔")
	sim(36,true)
	check(d.energy==10 and first.dead and d.kills==1,"长按循环，死亡只奖一次")
	d.energy = 100
	d.hp = 50
	sim(1,false,-1,true)
	check(d.ult==10 and d.energy==0 and is_equal_approx(r.stats().atk,27.0),"半血天赋与战神仅各乘一次")
	sim(65,true)
	check(d.energy==0,"战神期间不充能")
	hero.position = Vector3(4,0,4)
	sim(540)
	check(d.ult==0 and is_equal_approx(r.stats().haste,1.0) and is_equal_approx(r.stats().reach,2.3),"战神到期恢复")
	await fixture([["slime",Z*1.55],["bat",Z*1.51-X*.65]])
	d.enemies["0"].stun = 8
	d.enemies["1"].stun = 8
	hero.position = UP*1.4
	sim(20,true)
	check(d.enemies["0"].hp==22 and d.enemies["1"].hp<24,"空中剑击只命中相交高度")
	d.skills = [{"id":"wave","level":3,"cd":0.0},{"id":"dash","level":3,"cd":0.0},{"id":"roar","level":3,"cd":0.0}]
	sim(18,false,0)
	check(d.enemies["1"].dead and d.enemies["0"].hp==22,"空中裂地斩三波高度判定")
	check(d.mp<39 and d.skills[0].cd>3,"技能成功耗魔启动冷却")
	sim(1,false,0)
	check(d.mp>38 and d.skills[0].cd<4,"冷却拒绝施放且不重扣")
	hero.position = Vector3.ZERO
	d.enemies["0"].stun = 0.0
	sim(1,false,2)
	check(d.enemies["0"].weaken>6 and d.enemies["0"].sunder,"三级战吼破甲与降攻")
	sim(12,false,1)
	check(hero.position.z>2.5 and d.enemies["0"].stun>.7 and d.enemies["0"].hp<22,"三级冲锋移动、命中及眩晕")
	await fixture([["guard",Z*3.1]])
	d.enemies["0"].stun = 8
	d.skills = [{"id":"spin","level":3,"cd":0.0}]
	sim(139,false,0)
	check(d.enemies["0"].hp<9 and c.state.spin<=0,"三级旋风斩增程、多段命中后结束")
	await fixture([["guard",Z*1.77]])
	d.enemies["0"].stun = 5.0
	map.spikes_at.append(Z*.88)
	sim(2)
	check(d.hp<100 and d.enemies["0"].hp==32,"地刺同时伤害双方")
	hero.position = UP
	sim(197)
	check(d.hp>86 and d.enemies["0"].dead and d.kills==1,"跳离真实碰撞，地刺杀敌计一次")
	await fixture([["archer",Z*5.3],["guard",Z*2.3]])
	var barrier = StaticBody3D.new()
	var block = CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(4,3,.3)
	barrier.add_child(block)
	barrier.position = Vector3(0,1,3)
	arena.add_child(barrier)
	await physics_frame
	await physics_frame
	sim(18)
	check(not d.enemies["0"].aggro,"遮挡射线阻止发现")
	c.project("arrow",Z*5+UP,-Z,10,9,12,"archer")
	d.enemies["1"].stun = 10
	sim(40)
	check(d.hp==100,"箭矢撞墙消失")
	barrier.free()
	await physics_frame
	c.project("arrow",Z*5+UP,-Z,10,9,12,"archer")
	sim(40)
	check(d.hp<100 and d.enemies["1"].hp==46,"箭矢无怪物友伤")
	hero.position = map.safe_at
	var life = d.hp
	sim(200,true)
	check(d.hp==life and not d.enemies["0"].aggro,"安全区阻止攻击")
	await fixture([["guard",Z*2.1]])
	sim(14,true)
	var hp = d.enemies["0"].hp
	hero.position = X*-15
	sim(130)
	check(hp<46 and not d.enemies["0"].aggro and d.enemies["0"].hp==hp,"脱战不回血")
	await fixture([["mage",Z*6]])
	sim(100)
	check(d.enemies.size()==2,"术士召唤")
	if d.enemies.size()>1:
		c._damage_enemy(d.enemies.values()[1],100)
	check(d.kills==0 and d.xp==0 and d.gold==0,"临时召唤物无收益")
	await fixture([["knight",Z*4],["mushroom",X*1.33],["bat",-Z*1.6]])
	sim(96)
	check(d.enemies["1"].dead and d.hp<100 and d.enemies["0"].hp==122,"火药蘑菇原地引爆无友伤")
	sim(62)
	check(d.enemies["0"].pos.z<1.6 and d.enemies["2"].pos.z>-.2,"精英冲撞、钟楼蝠俯冲")
	await fixture([],true)
	# Fight two slimes at their actual generated spawn points.
	var slimes:=0
	for spawn in d.layout.spawns:
		if spawn.kind!="slime": continue
		hero.position = spawn.pos-Z*1.45
		d.face = Z
		sim(125,true)
		if d.enemies[spawn.id].dead: slimes+=1
		if slimes==2: break
	sim(61)
	check(slimes==2 and d.kills>=2 and d.pending>0,"随机地图实景两只泥团怪可升级")
	hero.position = d.layout.boss+X*2
	d.face = -X
	sim(5)
	check(d.locked and c.boss.aggro,"随机地图战区封锁和 Boss 激活")
	c._damage_enemy(c.boss,170)
	check(c.boss.phase==2 and c.boss.hp==220,"跨越 60% 进入第二阶段")
	sim(11)
	check(r.save(),"带 Boss 战斗存档")
	var snapshot = d.enemies.duplicate(true)
	var state = d.combat.duplicate(true)
	await fixture([],true,true)
	check(d.enemies==snapshot and d.combat==state and d.locked,"恢复命中集合、Boss 阶段、攻击前摇与战区状态")
	sim(100)
	c._damage_enemy(c.boss,115)
	check(c.boss.phase==3 and c.boss.hp==105,"跨越 30% 进入第三阶段")
	sim(124)
	var before_boss=d.kills
	c._damage_enemy(c.boss,250)
	c._damage_enemy(c.boss,250)
	check(d.boss_dead and not d.locked and d.kills==before_boss+1 and map.active(d.objects.portal),"过量伤害结算一次，解禁传送门")
	await fixture([["boss",X*24]])
	var b = c.boss
	hero.position = X*26+UP*.95
	d.locked = true
	d.flawless = true
	c._damage_enemy(b,182)
	sim(160)
	check(b.action=="shock" and d.flawless and d.hp==100,"Boss 低波可跳")
	hero.position = X*26
	b.mode = "idle"
	b.new_phase = true
	sim(150)
	check(not d.flawless and d.hp<100,"地面受到冲击波伤害并失去无伤资格")
	print("combat checks: ",checks,"  failed: ",failures)
	arena.free()
	quit(1 if failures else 0)
