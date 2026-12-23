extends "res://tests/forest_duels.gd"
## godot --headless --fixed-fps 60 -s tests/soft_contact_test.gd
## Keep the real controller, combat tick and floor. Only hold the AI's next decision.
const Motion = preload("res://data/movement.gd")

class Controls extends Stick:
	var roll_vector := Vector3.ZERO
	var sprint := false
	func running()->bool: return sprint

var controls := Controls.new()

func encounter(kind:String, distance:float) -> Dictionary:
	var e := await prepare(kind)
	e.aggro = true
	e.wait = 20.
	d.locked = e.rank==2
	hero.position = e.pos-Z*distance
	d.pos = hero.position
	return e

func drive(direction:Vector3, skill:=-1):
	controls.input = direction
	hero.drive(DT,controls,r.stats().speed,true,c.state.dash<=0.)
	controls.presses.clear()
	d.roll_cd = hero.roll_cooldown
	d.face = hero.face
	d.pos = hero.position
	sim(1,false,skill)

func overlap():
	var e := await encounter("goblin_guard",0.)
	sim(1)
	var first := Combat.flat(hero.position-e.pos).length()
	check(r.save(),"分离途中存档")
	sim(35)
	var gap := Combat.flat(hero.position-e.pos).length()
	check(first>0. and first<gap and gap>.45,"完全重合时逐步分开")
	check(d.hp==d.base.hp and e.hp==e.max_hp,"接触本身不造成伤害")
	var end:Vector3 = hero.position
	await fixture(false,true)
	sim(35)
	check(hero.position.is_equal_approx(end) and d.enemies.goblin_guard.pos.is_equal_approx(e.pos),
		"读档后分离方向与终点一致")

func press(kind:String) -> float:
	var e := await encounter(kind,2.5)
	var start:Vector3 = e.pos
	var stayed_in_front := true
	for i in 60:
		drive(Z)
		if hero.position.z>=e.pos.z: stayed_in_front=false
	check(stayed_in_front and e.pos.z-hero.position.z>.25,kind+" 持续向前不能穿身")
	if e.rank==2:
		d.gear.erase("weapon")
		sim(20,true)
		check(e.hp<e.max_hp,"贴身时空手也能打到首领")
		for i in 100:
			var normal := Combat.flat(hero.position-e.pos).normalized()
			drive((normal.cross(UP)-normal*.25).normalized())
			if hero.position.z>e.pos.z: break
		check(hero.position.z>e.pos.z and hero.position.x>e.pos.x+.5,"贴边绕到首领背后")
	return Combat.flat(e.pos-start).length()

func pass_through(roll:bool):
	var label := "翻滚" if roll else "冲锋"
	var distance:float = Motion.DISTANCE if roll else Stats.DASH_RANGE[0]
	var e := await encounter("morgas",distance-.2)
	drive(Vector3.ZERO)
	var start:Vector3 = hero.position
	if roll: controls.presses.roll=true
	else: d.skills=[{"id":"dash","level":1,"cd":0.}]
	var followed_path := true
	for i in ceili((Motion.DURATION if roll else distance/Stats.DASH_SPEED)/DT):
		drive(Vector3.ZERO,0 if i==0 and not roll else -1)
		var t := (i+1)*DT
		var expected:float = Motion.travel(t) if roll else Stats.DASH_SPEED*t
		if expected<distance and absf(hero.position.z-start.z-expected)>.01: followed_path=false
	check(followed_path and hero.position.z>e.pos.z,label+" 按原轨迹穿过首领")
	sim(45)
	check(hero.position.z-e.pos.z>.8,label+" 结束后在另一侧分开")

func shield_advance():
	var e := await encounter("goblin_guard",2.1)
	c._wake()
	c.rules.launch(e,10,hero.position)
	sim(35)
	controls.sprint=true
	var gap := INF
	for i in 70:
		drive(Z)
		gap=minf(gap,e.pos.z-hero.position.z)
	controls.sprint=false
	check(gap>.6 and e.pos.z<e.home.z-1.2 and d.hp==d.base.hp,"迎面奔跑不能穿过正在举盾逼近的战士")

func tight_spaces():
	var e := await encounter("goblin_guard",.2)
	var other:Dictionary = c.spawn_enemy("other","goblin_guard",hero.position-Z*.2)
	other.aggro=true
	c._wake()
	var before:Vector3 = hero.position
	for guard in [e,other]: c.rules.launch(guard,9,before)
	sim(24)
	check(absf(hero.position.x-before.x)>.5 and e.pos==e.home and other.pos==other.home,
		"两侧挤压时沿侧向脱离，攻击预警位置不变")

	e = await encounter("morgas",.1)
	e.pos = map.boss_at-Z*8.
	hero.position = e.pos-Z*.1
	sim(60)
	check(c.rules.in_bounds(hero.position,Motion.BODY_RADIUS) and hero.position.distance_to(e.pos)>1.5,
		"贴祭场边缘时沿边分开")

	e = await encounter("morgas",.15)
	var wall := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(8.,4.,.5)
	wall.add_child(col)
	arena.add_child(wall)
	wall.position=hero.position-Z*.65+UP
	await physics_frame
	await physics_frame
	sim(60)
	check(hero.position.z>wall.position.z+.55 and hero.position.distance_to(e.pos)>1.5,
		"被首领压在墙边可侧滑脱离，不穿墙")

func test():
	await overlap()
	await tight_spaces()
	await shield_advance()
	var small := await press("spiderling")
	var normal := await press("goblin_guard")
	var elite := await press("stone_giant")
	var boss := await press("morgas")
	check(small>normal and normal>elite and elite<.35 and boss<.001,
		"体型越大越难推动，首领不动，位移 %.3f / %.3f / %.3f / %.3f"%[small,normal,elite,boss])
	await pass_through(true)
	await pass_through(false)
	var e := await encounter("moss_slime",0.)
	hero.position += UP*2.
	sim(10)
	check(Combat.flat(hero.position-e.pos).is_zero_approx(),"跳到怪物上方时不受阻挡")
	e.dead=true
	hero.position=e.pos
	sim(10)
	check(hero.position==e.pos,"死亡怪物不阻挡")
	print("Soft contact checks=",checks," failures=",failures)
	arena.free()
	quit(1 if failures else 0)
