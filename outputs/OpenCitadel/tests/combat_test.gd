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

func fixture(real:bool=false, restored:bool=false):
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
		# This fixture exercises the original action timings before save migration.
		# Nightmare suites opt in to the current rules on their test actors.
		r.d.erase("nightmare")
	d = r.d
	if real:
		map.setup(r)
	elif not restored:
		d.face = Z
		d.layout = {"spawn":Vector3.ZERO,"boss":map.boss_at,"spawns":[]}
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
	await fixture()
	d.face = Vector3.LEFT
	sim(22,true)
	check(d.energy==0 and c.swing>0 and not d.objects.box.used,"背向木箱空挥")
	sim(39)
	d.face = X
	sim(65,true)
	check(d.energy==0 and d.objects.box.used and d.gold>=4,"木箱破坏不涨能量")
	var gold = d.gold
	sim(56)
	sim(1,true)
	sim(22)
	var delay = c.state.next
	sim(24,true)
	check(delay>c.state.next and c.state.next>0,"连按不能跳过间隔")
	sim(36,true)
	check(c.swing>0 and c.state.next>delay-.01 and d.gold==gold and d.energy==0,"长按循环，木箱不重复掉落")
	d.energy = 100
	var full = r.stats()
	d.hp = full.hp / 2.0
	sim(1,false,-1,true)
	check(d.ult==5.2 and d.energy==0 and is_equal_approx(r.stats().atk,full.atk*1.25),"半血天赋只生效一次，狂刃风暴不再叠加变身倍率")
	sim(65,true)
	check(d.energy==0,"风暴期间不充能")
	hero.position = map.safe_at
	sim(540)
	check(d.ult==0 and is_equal_approx(r.stats().haste,1.0) and is_equal_approx(r.stats().reach,2.3),"风暴到期恢复")
	await fixture()
	hero.position = UP*1.4
	d.face = X
	sim(20,true)
	check(not d.objects.box.used,"空中剑击无法命中低矮木箱")
	d.face = Z
	d.skills = [{"id":"wave","level":3,"cd":0.0},{"id":"dash","level":3,"cd":0.0},{"id":"roar","level":3,"cd":0.0}]
	sim(1,false,0)
	var bolts = c.state.bolts
	check(bolts.size()==3 and bolts[1].pos.y>2 and bolts[1].dir==Z and bolts[0].dir.x*bolts[2].dir.x<0,"空中裂地斩三波向前散开")
	sim(17)
	check(d.mp<39 and d.skills[0].cd>3,"技能成功耗魔启动冷却")
	sim(1,false,0)
	check(d.mp>36 and d.skills[0].cd>9 and d.skills[0].cd<10 and c.state.bolts.size()==3,"冷却拒绝施放且不重扣")
	hero.position = Vector3.ZERO
	sim(1,false,2)
	check(c.state.shout>0 and d.skills[2].cd>0,"三级战吼释放并进入冷却")
	sim(12,false,1)
	check(hero.position.z>2.5 and d.skills[1].cd>0,"三级冲锋向前移动")
	sim(40)
	check(c.state.bolts.is_empty() and c.state.shout<=0 and c.state.dash<=0,"离场的裂地斩和施法效果按时结束")
	await fixture()
	d.skills = [{"id":"spin","level":3,"cd":0.0}]
	sim(1,false,0)
	check(c.state.spin>0 and c.state.spin_r>3,"三级旋风斩增程")
	sim(138)
	check(c.state.spin<=0,"旋风斩按时结束")
	await fixture()
	map.spikes_at.append(Z*.88)
	sim(2)
	check(d.hp<d.base.hp and c.state.cause=="spike","地刺伤害英雄")
	var life = d.hp
	hero.position = UP
	sim(197)
	check(d.hp==life,"跳离真实碰撞，地刺不重复伤害")
	await fixture()
	var barrier = StaticBody3D.new()
	var block = CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(4,3,.3)
	barrier.add_child(block)
	barrier.position = Vector3(0,1,3)
	arena.add_child(barrier)
	await physics_frame
	await physics_frame
	c.project("wave",UP,Z,10,9,1.5,"")
	sim(12)
	check(c.state.bolts.size()==1,"裂地斩到墙前仍在飞行")
	sim(12)
	check(c.state.bolts.is_empty(),"裂地斩撞墙消失")
	barrier.free()
	await physics_frame
	c.project("wave",UP,Z,10,9,1.5,"")
	sim(24)
	check(c.state.bolts.size()==1 and c.state.bolts[0].pos.z>3,"移除墙后裂地斩继续飞行")
	hero.position = map.safe_at
	d.skills = [{"id":"wave","level":1,"cd":0.0}]
	sim(200)
	sim(1,false,0)
	c.hurt(10.,X,"contact")
	check(d.hp==d.base.hp and d.skills[0].cd==0 and c.state.bolts.is_empty(),"安全区阻止伤害和施法")
	await fixture(true)
	hero.position = d.layout.boss+X*2
	d.face = -X
	sim(5,true)
	check(d.locked and d.enemies.size()==World.Plan.Forest.FIELD_COUNT+1 and c.fighting and not map.active(d.objects.portal),"进入祭场，鹿神封锁传送门")
	check(r.save(),"挥击中存档")
	var state = d.combat.duplicate(true)
	await fixture(true,true)
	check(d.combat==state and c.swing>0 and d.locked and d.enemies.size()==World.Plan.Forest.FIELD_COUNT+1,"恢复挥击状态与祭场封锁")
	sim(100)
	check(c.swing<0 and d.kills==0 and d.xp==0 and not r.can_exit_floor() and d.enemies.morgas.hp<390,"挥击命中鹿神，不产生虚假击杀或经验")
	print("combat checks: ",checks,"  failed: ",failures)
	arena.free()
	quit(1 if failures else 0)
