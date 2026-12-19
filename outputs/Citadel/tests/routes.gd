extends SceneTree
## Input-driven physics rehearsal. Run with --headless --fixed-fps 60.
## Only the synthetic thumbstick, attack/jump/skill buttons, pickup/level decisions
## and portal interaction are automated. No direct writes to HP, XP, transforms or loot.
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
const DIRECT_SEED = 1031
const BRANCH_SEED = 44358
var exit_direction := Vector3.ZERO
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
var frames = 0
var phase_seen = {}
var hits = {}
var actions = {}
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
		phase_seen.clear()
		hits.clear()
		actions.clear()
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
	pad.clear()
	if v.length_squared()>.001:
		pad.touch(0,"move",Vector2.ZERO)
		pad.drag(0,Vector2(v.dot(pad.RIGHT),-v.dot(pad.FORWARD))*70)
	if attack: pad.touch(1,"attack",Vector2.ZERO)
	if jump:
		pad.touch(2,"jump",Vector2.ZERO)
		jumps += 1
	if skill>=0: pad.touch(3,"s"+str(skill+1),Vector2.ZERO)
	if ult: pad.touch(4,"ult",Vector2.ZERO)
	run.tick(DT)
	var delta = pad.move()
	player.move_step(DT,delta,pad.presses.has("jump"),run.stats().speed,run.double_jump())
	world.tick(DT,player)
	d.pos = player.position
	d.face = player.face
	var slot = -1
	for i in 3:
		if pad.presses.has("s"+str(i+1)): slot=i
	combat.tick(DT,pad.active("attack"),slot,pad.presses.has("ult"))
	d.pos = player.position
	player.pose(DT,delta.length_squared()>.01,combat.swing,d.ult>0)
	if d.locked:
		if not phase_seen.has(combat.boss.phase):
			note("Boss 阶段 "+str(combat.boss.phase))
			phase_seen[combat.boss.phase] = d.elapsed
		actions[combat.boss.action]=true
	while d.pending>0 and d.hp>0:
		check(run.choose("atk"),"升级选择")
		note("升级至 %d，选攻击" % d.level)

func walk(dest:Vector3, radius:float=.17, hold:bool=false, limit:int=1600) -> bool:
	for i in limit:
		var diff = combat.flat(dest-player.position)
		if diff.length()<=radius and absf(player.position.y-dest.y)<1.65: return true
		if d.hp<=0: return false
		await step(diff.normalized(),hold)
	return false

func near(id:String) -> bool:
	var o = d.objects[id]
	return world.active(o) and world.visible_at(o.pos) and player.position.distance_squared_to(o.pos)<5.75 and absf(player.position.y-o.pos.y)<1.7

func duel(e:Dictionary, cast:bool=false, limit:int=5200) -> bool:
	var side = 1.
	var previous = ""
	for i in limit:
		if e.dead or d.hp<=0: break
		var off = combat.flat(e.pos-player.position)
		var dist = off.length()
		var target = off.normalized()
		var move = target if dist>1.45 or player.face.dot(target)<.87 else V
		var jump = false
		var danger = false
		var shoot = -1
		var style = e.action
		var winding = e.mode=="wind"
		if winding and style in ["charge","rush"]:
			var right = e.face.cross(UP).normalized()
			if previous!="sidestep":
				var towards_center = combat.flat((d.layout.boss if e.rank==2 else e.home)-player.position)
				side = 1.0 if towards_center.dot(right)>0 else -1.0
			previous = "sidestep"
			var offset = absf(off.dot(right))
			move = right*side if offset<2.0 else V
			danger = true
		else:
			previous = ""
		if winding and style in ["shock","quake","sweep","sword","combo"]:
			var window = .238
			if style=="shock": window = .24-dist/9.31
			if style=="quake": window = .34
			jump = player.is_on_floor() and e.time<window
		if style=="shock" and e.mode=="act" and dist>3:
			var remaining = dist/9.31-(1.16-e.time)
			jump = player.is_on_floor() and remaining>.11 and remaining<.24
		if winding and style=="pounce":
			jump = player.is_on_floor() and e.time<.035
		if e.mode=="act" and style in ["charge","rush"]:
			move = V
			danger = true
		if cast and not d.skills.is_empty() and d.skills[0].cd==0 and d.mp>=12 and dist<4.6 and not danger and player.face.dot(target)>.92:
			shoot = 0
		await step(move,not danger and dist<3.25,jump,shoot,d.energy>=100)
	return e.dead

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
# hidden rooms, optional jumps or a shortcut through a sealed arena.
func journey(point:Vector3, boss:bool=false) -> bool:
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
		if n==dst and boss:
			exit_direction=combat.flat(tiles[prev[dst]].pos-d.layout.boss).normalized()
			return await walk(d.layout.boss+exit_direction*5.,.2)
		if not await walk(tiles[n].pos,.20): return false
	return true

func approach_boss():
	check(await journey(d.layout.boss,true),"沿主道直达")
	check(d.locked,"战区封锁")
	note("进入王座厅，已有击杀 %d" % d.kills)

func death_and_restart():
	print("--- 随机地图直达，验证死亡重开 ---")
	await start()
	snapshot()
	await approach_boss()
	for i in 4400:
		if d.hp<=0: break
		await step()
	note("不还击，死亡来源 "+combat.state.cause)
	check(d.hp<=0 and combat.state.cause=="boss","死亡")
	check(run.end_run("death") and not run.can_continue(),"死亡终态")
	var old = d.run_id
	await start()
	check(old!=d.run_id and d.level==1 and d.gold==0 and d.kills==0 and d.gear.weapon.id=="rust" and run.profile.history[0].reason=="death","战绩保留，新局重置")

func finish():
	note("战斗结束，击杀 %d，金币 %d，技能施放 %d，战神 %d，跳跃 %d" % [d.kills,d.gold,skill_count,ult_count,jumps])
	print("Boss 招式 ",actions.keys()," 受击 ",hits)
	check(d.boss_dead and not d.locked and d.hp>0,"胜利并解锁")
	check(phase_seen.size()==3 and actions.has("shock"),"Boss 三阶段与冲击波")
	if d.hp<=0 or not d.boss_dead: return
	check(await walk(d.layout.boss+exit_direction*5),"战后走动")
	check(await walk(d.layout.boss+exit_direction*10),"战后离开")
	check(not world.in_arena(player.position) and world.active(d.objects.portal),"战后探索")
	check(await walk(d.objects.portal.pos,.7),"折返传送门")
	check(near("portal") and run.end_run("portal") and not run.can_continue(),"主动进门结算")
	note("退出战区、折返、进门结算")

func direct():
	print("--- 随机地图直达，铁剑 ---")
	await approach_boss()
	check(d.kills==0 and d.gear.weapon.id=="rust","不清怪即可进场")
	check(await duel(combat.boss),"铁剑击败 Boss")
	await finish()

func branch():
	print("--- 随机地图先强化 ---")
	temp += "_branch"
	await start(BRANCH_SEED)
	var knight = d.enemies["foe_27"]
	check(knight.kind=="knight","随机地图精英")
	check(await journey(knight.home),"抵达精英营地")
	check(await duel(knight),"精英战")
	await pickup("sword")
	await pickup("wave")
	check(d.level==2 and d.gear.weapon.id=="sword" and d.skills.size()==1,"经验与长剑")
	check(await journey(d.objects.oath_1.pos),"抵达宝箱")
	check(near("oath_1") and run.open_chest("oath_1"),"开宝箱")
	await pickup("wave")
	check(not d.skills.is_empty() and d.skills[0].level==2,"同名书升级")
	snapshot()
	var before = d.pos
	var kills = d.kills
	await start(BRANCH_SEED,true)
	check(before==d.pos and d.kills==kills and not d.skills.is_empty() and d.skills[0].level==2 and d.gear.weapon.id=="sword","实景恢复")
	check(await journey(d.objects.altar.pos),"抵达祭坛")
	if near("altar"):
		run.offer("altar")
		check(run.accept("altar") and run.double_jump(),"祭坛轻羽")
	else:
		check(false,"祭坛")
	note("献祭轻羽")
	var floor_y=player.position.y
	await step(V,false,true)
	for i in 16: await step()
	await step(V,false,true)
	for i in 18: await step()
	check(player.position.y>floor_y+2,"实景二段跳")
	await approach_boss()
	check(await duel(combat.boss,true),"持长剑击败守门人")
	check(skill_count>0 and ult_count>0,"裂地斩与战神")
	await finish()

func test():
	await death_and_restart()
	await direct()
	await branch()
	print("M1 route frames: ",frames,"  failed: ",faults)
	room.free()
	quit(1 if faults else 0)
