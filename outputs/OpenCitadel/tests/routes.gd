extends SceneTree
## Input-driven physics rehearsal. Run with --headless --fixed-fps 60.
## Movement, chest and altar rewards use the normal input and inventory APIs.
## Fatal damage is injected via Run.hurt for death and Combat._damage_enemy
## after arena entry. Fighting the full boss rotation is a separate test.
const Hero = preload("res://scripts/knight.gd")
const Controls = preload("res://scripts/controls.gd")
const Run = preload("res://scripts/run/run.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const World = preload("res://scripts/world/world.gd")
const DT = 1.0/60.0
const Z = Vector3.BACK
const X = Vector3.RIGHT
const V = Vector3.ZERO
const UP = Vector3.UP
# Ordinary map and loot seeds. Start each loot route with a clean unlock pool.
const DIRECT_SEED = 1012
const BRANCH_SEED = 43439
var run
var combat
var d
var world
var player
var room
var pad = Controls.new()
var temp: String
var skill_count = 0
var ult_count = 0
var jumps = 0
var sprint_branch:=false
var frames = 0
var hits = {}
var faults := 0

func _initialize():
	temp = "user://route_tests_"+str(Time.get_ticks_usec())
	pad.bind({})
	test.call_deferred()

func check(condition:bool, name:String):
	if not condition:
		faults += 1
		printerr("FAIL ",name," @ ",player.position," hp ",d.hp," time ",d.elapsed)

func note(msg:String):
	print("%6.2f s  HP %5.1f  %s" % [d.elapsed,d.hp,msg])

func start(value:int=DIRECT_SEED, resume:bool=false):
	if room:
		room.free()
	room = Node3D.new()
	root.add_child(room)
	world = World.new()
	room.add_child(world)
	run = Run.new(temp)
	if resume:
		check(run.restore(),"恢复")
	else:
		run.new_game(value)
		skill_count = 0
		ult_count = 0
		jumps = 0
		hits.clear()
	d = run.d
	world.setup(run)
	player = Hero.new()
	room.add_child(player)
	player.position = d.pos
	player.face = d.face
	player.velocity = d.get("motion",V)
	player.jumps = d.get("jumps",0)
	player.outfit(d.gear)
	combat = Combat.new()
	room.add_child(combat)
	combat.setup(run,world,player)
	combat.feedback.connect(_feedback)
	await physics_frame
	await physics_frame

func _feedback(kind:String):
	if kind=="cast": skill_count += 1
	if kind=="ult": ult_count += 1
	if kind=="hurt": hits[combat.state.cause] = hits.get(combat.state.cause,0)+1

func snapshot():
	d.motion = player.velocity
	d.jumps = player.jumps
	check(run.save(),"写入存档")

func step(v:Vector3=V, attack:bool=false, jump:bool=false, skill:int=-1, ult:bool=false):
	await physics_frame
	frames += 1
	if sprint_branch and v.length_squared()>.001 and pad.active("move"):
		pad.advance(DT)
		pad.presses.clear()
		for finger in [1,2,3,4]: pad.release(finger)
		pad.drag(0,pad.view_xy(v)*70.)
	else:
		pad.clear()
		if v.length_squared()>.001:
			pad.touch(0,"move",Vector2.ZERO)
			pad.drag(0,pad.view_xy(v)*70.)
			if sprint_branch:
				pad.drag(0,Vector2.ZERO)
				pad.drag(0,pad.view_xy(v)*70.)
	if attack: pad.touch(1,"attack",Vector2.ZERO)
	if jump:
		pad.touch(2,"jump",Vector2.ZERO)
		jumps += 1
	if skill>=0: pad.touch(3,"s"+str(skill+1),Vector2.ZERO)
	if ult: pad.touch(4,"ult",Vector2.ZERO)
	run.tick(DT)
	var delta = pad.move()
	var slot = -1
	for i in Run.Def.MAX_SKILLS:
		if pad.presses.has("s"+str(i+1)): slot=i
	var previous = combat.arts.serial
	var casting = combat.prepare_skill(DT,slot,pad.presses.has("ult"),delta,pad.presses.has("attack"))
	if combat.arts.serial != previous:
		if combat.arts.id==combat.Arts.B.U: ult_count += 1
		else: skill_count += 1
	if not casting:
		if sprint_branch:
			combat.warrior.drive(DT,pad,run.stats().speed,run.double_jump(),true)
		else:
			player.move_step(DT,delta,pad.presses.has("jump"),run.stats().speed,run.double_jump())
	world.tick(DT,player)
	d.pos = player.position
	d.face = player.face
	combat.tick(DT,pad.active("attack"),slot,pad.presses.has("ult"))
	d.pos = player.position
	if not combat.warrior:player.pose(DT,delta.length_squared()>.01,combat.swing,d.ult>0)
	while d.pending>0 and d.hp>0:
		check(run.choose("atk"),"升级选择")
		note("升级至 %d，选攻击" % d.level)

func walk(dest:Vector3, radius:float=.17, hold:bool=false, limit:int=1600) -> bool:
	var mark: Vector3 = player.position
	var stuck := 0
	for i in limit:
		var diff = combat.flat(dest-player.position)
		if diff.length()<=radius and absf(player.position.y-dest.y)<1.65: return true
		if d.hp<=0: return false
		# A walkable grid corner may still catch the capsule on the uphill return.
		var hop: bool = sprint_branch and player.is_on_floor() and stuck >= 8
		await step(diff.normalized(),hold,hop)
		if hop or combat.flat(mark-player.position).length() > .12:
			mark=player.position
			stuck=0
		else:
			stuck+=1
	return false

func near(id:String) -> bool:
	var o = d.objects[id]
	return world.active(o) and world.visible_at(o.pos) and player.position.distance_squared_to(o.pos)<5.75 and absf(player.position.y-o.pos.y)<1.7

func pickup(id:String):
	for key in d.objects:
		var o = d.objects[key]
		if o.kind=="loot" and not o.used and o.item.id==id:
			if not near(key):
				await walk(o.pos,.92)
			if near(key) and run.pickup(key):
				var idx = d.bag.size()-1
				if o.item.kind=="book":
					check(run.learn(idx),"学习 "+id)
				elif o.item.kind=="gear":
					check(run.equip(idx),"换装 "+id)
					player.outfit(d.gear)
				note("拾取并使用 "+id)
				return
	check(false,"拾取 "+id)

func closest_tile(p:Vector3) -> int:
	var best := INF
	var index := -1
	for t in d.layout.tiles:
		var distance:float=t.pos.distance_squared_to(p)
		if distance<best:
			best=distance
			index=t.id
	return index

# Follow the generated floor graph from our current location, without using
# hidden rooms, optional jumps or a shortcut through the exit.
func journey(point:Vector3, allow_exit:bool=false) -> bool:
	if d.layout.has("terrain"):
		var steps=preload("res://tests/alpine_path.gd").route(world,d,player.position,point,allow_exit)
		if steps.is_empty():return false
		for dest in steps:
			if not await walk(dest,.073,false,2400):
				printerr("hike stopped at ",player.position," goal ",dest)
				return false
		return true
	var tiles:Array=d.layout.tiles
	var edges:Dictionary={}
	for tile in tiles: edges[tile.id]=[]
	for pair in d.layout.links:
		edges[pair[0]].append(pair[1])
		edges[pair[1]].append(pair[0])
	var src:=closest_tile(player.position)
	var dst:=closest_tile(point)
	var queue:=[src]
	var prev:={src:-1}
	for current in queue:
		if current==dst: break
		for n in edges[current]:
			if prev.has(n): continue
			if n!=dst and tiles[n].kind in ["boss","secret","hidden","platform"]: continue
			prev[n]=current
			queue.append(n)
	if not prev.has(dst): return false
	var path:=[dst]
	while path[0]!=src: path.push_front(prev[path[0]])
	for n in path:
		if not await walk(tiles[n].pos,.20): return false
	return true

func defeat_morgas():
	check(d.locked and not d.boss_dead and d.enemies.morgas.aggro,"踏入祭场后封锁")
	check(not world.active(d.objects.portal) and not run.can_exit_floor() and not run.end_run("portal"),"鹿神存活时不能通关")
	var kills:int=d.kills
	combat._damage_enemy(d.enemies.morgas,d.enemies.morgas.hp)
	check(d.boss_dead and not d.locked and d.kills==kills+1 and d.defeated.has("morgas"),"击败鹿神解除封锁")
	check(d.pending>0 and not run.can_exit_floor(),"升级加点前不能进门")
	for i in 6:
		await step()
		if d.pending==0: break
	check(d.pending==0 and run.can_exit_floor() and world.active(d.objects.portal),"加点后传送门可用")

func approach_portal():
	check(d.enemies.size()==World.Plan.Forest.FIELD_COUNT+1 and not world.active(d.objects.portal),"幽暗森林首层阵容")
	check(await journey(d.objects.portal.pos,true),"沿主道直达祭场")
	check(d.kills==0 and d.level==1 and d.gear.weapon.id=="rust","无需清怪、升级或换装")
	await defeat_morgas()
	check(near("portal") and not d.locked and run.can_exit_floor(),"传送门可用")

func death_and_restart():
	print("--- 死亡重开 ---")
	await start()
	snapshot()
	run.hurt(500.,true)
	check(d.hp<=0,"致死伤害")
	check(run.end_run("death") and not run.can_continue(),"死亡终态")
	var old = d.run_id
	await start()
	check(old!=d.run_id and d.level==1 and d.gold==0 and d.kills==0 and d.gear.weapon.id=="rust" and run.profile.history[0].reason=="death","战绩保留，新局重置")

func finish():
	check(near("portal") and run.end_run("portal") and not run.can_continue(),"主动进门结算")
	note("进门结算，击杀 %d，金币 %d，技能施放 %d，跳跃 %d" % [d.kills,d.gold,skill_count,jumps])

func direct():
	print("--- 随机地图直达，初始装备 ---")
	await approach_portal()
	check(d.gear.weapon.id=="rust" and d.level>1 and d.pending==0 and d.kills==1,"初始武器直达，仅击败鹿神")
	finish()

func branch():
	print("--- 随机地图宝箱、技能与祭坛 ---")
	# Run past the patrol watching the chest using the normal double-push.
	sprint_branch=true
	temp += "_branch"
	await start(BRANCH_SEED)
	check(await journey(d.objects.oath_1.pos),"抵达宝箱")
	check(near("oath_1") and run.open_chest("oath_1"),"开宝箱")
	# With no known move the original upgrade-book roll pays out as coins.
	check(d.gold>=run.SKILLS.wave.price and d.skills.is_empty(),"空技能池的书折为金币")
	check(await journey(d.objects.master.pos),"返回出发点拜师")
	var budget:int=d.gold
	check(near("master") and run.study("wave") and d.gold==budget-run.SKILLS.wave.price,"大师传授裂地斩")
	check(not d.skills.is_empty() and d.skills[0].level==1,"学习裂地斩")
	snapshot()
	var before = d.pos
	var coins = d.gold
	await start(BRANCH_SEED,true)
	check(before==d.pos and d.gold==coins and d.objects.oath_1.used and not d.skills.is_empty() and d.skills[0].id=="wave","实景恢复")
	await step(V,false,false,0)
	check(skill_count==1 and combat.arts.id==6 and d.skills[0].cd>0,"实景释放裂地斩")
	for i in 66: await step()
	check(combat.arts.id==0, "裂地斩收势")
	# The lesson costs 80 coins. Break the roadside barrel to fund the offering.
	var barrel: Dictionary = d.objects.barrel_48
	check(await journey(barrel.pos),"抵达路边木桶")
	await step(combat.flat(barrel.pos-player.position).normalized(),true)
	for i in 30: await step()
	check(barrel.used and d.gold>coins,"普攻击碎木桶获得献祭费")
	check(await journey(d.objects.altar.pos),"抵达祭坛")
	if near("altar"):
		run.offer("altar")
		check(d.objects.altar.offer.reward!="feather" and run.accept("altar"),"祭坛有效奖励")
	else:
		check(false,"祭坛")
	note("祭坛献祭")
	var floor_y=player.position.y
	await step(V,false,true)
	for i in 16: await step()
	await step(V,false,true)
	for i in 18: await step()
	check(player.position.y>floor_y+2,"实景二段跳")
	await approach_portal()
	finish()

func test():
	await death_and_restart()
	await direct()
	await branch()
	print("M1 route frames: ",frames,"  failed: ",faults)
	room.free()
	quit(1 if faults else 0)
