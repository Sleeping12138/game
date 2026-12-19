extends SceneTree
## Headless exploration benchmark. Only player inputs and menu actions are scripted.
## Run with --headless --fixed-fps 60 -s tests/balance.gd -- <seed>
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const Hero = preload("res://scripts/knight.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const DT = 1.0/60
const FLAT = Vector3(1,0,1)
var run
var d: Dictionary
var hero
var world
var combat
var graph := {}
var visited := {}
var actor_hits = {}
var halt = ""
var boss_time = 0.0
var boss_start = 0.0
var hero_hp = 0.0
var pots = 0
var broken = 0
var rooms = 0
var books = 0

func _initialize():
	call_deferred("play")

func play():
	var args = OS.get_cmdline_user_args()
	var seed_value = int(args[0]) if not args.is_empty() else 354
	run = Run.new("user://balance_"+str(seed_value)+"_"+str(Time.get_ticks_usec()))
	run.new_game(seed_value)
	d = run.d
	world = World.new()
	hero = Hero.new()
	combat = Combat.new()
	root.add_child(world)
	root.add_child(hero)
	root.add_child(combat)
	world.setup(run)
	hero.position = d.pos
	combat.setup(run,world,hero)
	for t in d.layout.tiles:
		graph[t.id]=[]
	for edge in d.layout.links:
		graph[edge[0]].append(edge[1])
		graph[edge[1]].append(edge[0])
	for t in d.layout.tiles:
		if t.kind=="boss":
			graph[t.id].clear()
			for adj in graph.values(): adj.erase(t.id)
	await physics_frame
	await visit(0,-1)
	if not halt:
		await boss_route()
	if not halt:
		await walk(d.objects.portal.pos)
	if not halt and (not world.active(d.objects.portal) or hero.position.distance_to(d.objects.portal.pos)>2.1):
		halt="portal missing"
	if not halt and (d.seen.size()!=d.layout.tiles.size() or d.kills!=d.layout.spawns.size()): halt="incomplete exploration"
	if not halt and (not run.end_run("portal") or run.can_continue()): halt="settlement failed"
	print("RESULT seed=",seed_value," result=",halt if halt else "portal"," elapsed=",snappedf(d.elapsed,.01)," rooms=",rooms," seen=",d.seen.size(),"/",d.layout.tiles.size()," kills=",d.kills,"/",d.layout.spawns.size()," up=",d.level-1," skills=",d.skills.size()," passives=",d.passives.size()," books=",books," chests=",d.choices.size()," gold=",d.earned,"-",d.spent,"=",d.gold," breakables=",broken," potions=",pots," hp=",roundi(d.hp)," bossCause=",d.combat.get("boss_cause","unknown")," bossTime=",snappedf(boss_time,.01)," bossHP=",roundi(combat.boss.hp)," heroAtEntry=",roundi(hero_hp)," weapon=",d.gear.weapon.id,"+",d.gear.weapon.level," hits=",actor_hits)
	quit(int(not halt.is_empty()))

func boss_route():
	var queue = [0]
	var prev = {0:-1}
	var target = -1
	var connections = {}
	for t in d.layout.tiles: connections[t.id]=[]
	for edge in d.layout.links:
		if d.layout.tiles[edge[1]].kind=="boss": target=edge[1]
		connections[edge[0]].append(edge[1])
		connections[edge[1]].append(edge[0])
	while not queue.is_empty():
		var next = queue.pop_front()
		for n in connections[next]:
			if not prev.has(n):
				prev[n]=next
				queue.append(n)
	var path = []
	while target!=0:
		path.push_front(target)
		target=prev[target]
	for id in path:
		await walk(d.layout.tiles[id].pos)
		if halt: return
	await loot()
	rooms+=1

func visit(id:int, parent:int):
	if halt: return
	var t = d.layout.tiles[id]
	var first = not visited.has(id)
	visited[id]=true
	if first:
		if t.has("cell"): rooms+=1
		if t.kind=="secret" and not d.objects.wall.used:
			await smash("wall")
		if t.kind=="platform":
			await leap(parent,id)
		else:
			await walk(t.pos)
		if halt: return
		if t.has("cell"):
			for e in d.enemies.values():
				if e.dead or e.rank==2 or e.home.distance_to(t.pos)>7: continue
				await hunt(e)
			await loot()
			if halt: return
			if t.kind=="shop":
				for i in range(d.bag.size()-1,-1,-1):
					if d.bag[i].kind=="gear": run.sell(i)
				for i in 2:
					for j in 2: run.buy(0)
					if i==0: run.refresh()
			if t.kind=="forge":
				while run.forge(d.gear.weapon): continue
			if t.kind=="altar" and d.hp>35: run.accept("altar")
			if t.kind=="reward": run.open_chest("oath_1")
			if t.kind=="hidden":
				run.read_letter("letter")
				await walk(d.objects.vault.pos)
				if not halt: run.open_chest("vault")
			await loot()
			for obj_id in d.objects.keys():
				var o = d.objects[obj_id]
				if o.used or o.kind not in ["crate","barrel","pot"] or (o.pos-t.pos).length()>9: continue
				await smash(obj_id)
				if halt: return
				await loot()
			await walk(t.pos)
		elif t.kind=="platform" and t.pos.distance_to(d.objects.summit.pos)<.1:
			run.open_chest("summit")
			await loot()
		for n in graph[id]:
			if n==parent or visited.has(n): continue
			await visit(n,id)
			if halt: return
			if d.layout.tiles[n].kind=="platform":
				await leap(n,id)
			else:
				await walk(t.pos)

func leap(a,b):
	var src = d.layout.tiles[a]
	var dst = d.layout.tiles[b]
	var step = ((dst.pos-src.pos)*FLAT).normalized()
	var from = src.pos+step*(src.size.x*.5-.62)
	await walk(from,.11)
	if halt: return
	await tick(step,true)
	await walk(dst.pos,.32)
	if halt: return
	for i in 60:
		if hero.is_on_floor(): return
		await tick(Vector3.ZERO)
		if halt: return

func loot():
	for id in d.objects.keys():
		var o=d.objects[id]
		if halt or o.kind!="loot" or o.used or o.pos.distance_to(hero.position)>5.5: continue
		if o.pos.distance_to(hero.position)>2.0:
			await walk(o.pos,1.45)
		if halt or o.pos.distance_to(hero.position)>2.1: continue
		if o.item.kind=="book":
			if run.learn_drop(id): books+=1
		elif o.item.kind=="potion":
			if o.item.id=="hp": run.pickup(id)
		else:
			var old = d.gear.get(o.item.slot)
			if not old or run.item_stats(o.item).get("atk",0)>run.item_stats(old).get("atk",0):
				run.wear_drop(id)
			elif d.bag.size()<14:
				run.pickup(id)

func smash(id):
	var o = d.objects[id]
	for i in 330:
		if halt or o.used: return
		var delta = (o.pos-hero.position)*FLAT
		var v = delta.normalized()
		var dist = delta.length()
		if dist < 1.65 and d.face.dot(v)>.94: v = Vector3.ZERO
		await tick(v,false,dist<2.5)
		if o.used: broken+=1

func target():
	var best = 11.
	var foe
	for e in combat.near:
		if e.dead or (e.rank==2)!=d.locked or not world.visible_at(e.pos): continue
		var dist = e.pos.distance_to(hero.position)
		if dist<best and (e.aggro or dist<5.2):
			foe=e
			best=dist
	return foe

func walk(p, tolerance=.37):
	for i in 500:
		if halt: return
		var e = target()
		if e:
			await hunt(e)
			if halt: return
			if e.dead: await loot()
			continue
		var v = (p-hero.position)*FLAT
		if v.length()<tolerance: return
		await tick(v.normalized(),i>180 and i%80==0)
	if not halt: halt="blocked "+str(hero.position)+" -> "+str(p)

func hunt(e):
	for i in 2400:
		if halt or e.dead: return
		var delta = (e.pos-hero.position)*FLAT
		var dist = delta.length()
		var v = delta.normalized()
		var reach = run.stats().reach
		var jump = false
		if dist<reach-.17 and d.face.dot(v)>.97: v = Vector3.ZERO
		if e.mode=="wind":
			match e.action:
				"pounce","dive": jump=e.time<.15
				"sword","quake","sweep","combo","shock","arrow","orb": jump=e.time<.28
				"charge","rush": 
					if e.time<.62 and absf(delta.cross(e.face).y)<2:
						v = e.face.cross(Vector3.UP)
				"boom":
					if e.time<.72: v = -delta.normalized()
		if e.kind=="bat" and e.lift>1.72 and dist<reach and e.mode=="idle": jump=true
		var skill = -1
		for k in d.skills.size():
			var s = d.skills[k]
			if s.cd>0 or d.mp<run.SKILLS[s.id].mp: continue
			if (s.id=="wave" and dist<5) or (s.id in ["spin","roar"] and dist<2.6):
				skill=k
				break
		await tick(v,jump,dist<reach+.55,skill,d.energy>=100 and e.rank>0)
	if not halt: halt="stalled vs "+str([e.id,e.kind,e.pos,hero.position])

func tick(v, jump=false, attack=false, skill=-1, ult=false):
	if halt: return
	await physics_frame
	run.tick(DT)
	hero.move_step(DT,v,jump,run.stats().speed,false)
	world.tick(DT,hero)
	d.pos=hero.position
	d.face=hero.face
	if d.locked and boss_start==0:
		boss_start=d.elapsed
		hero_hp=d.hp
	var hp=d.hp
	combat.tick(DT,attack,skill,ult)
	d.pos=hero.position
	if d.hp<hp:
		var key=d.combat.cause
		actor_hits[key]=actor_hits.get(key,0)+1
	if d.boss_dead and boss_time==0: boss_time=d.elapsed-boss_start
	if d.hp<=0:
		halt="death "+d.combat.cause
		return
	while d.pending: run.choose("atk")
	if d.hp<run.stats().hp-28 and run.drink("hp"): pots+=1
	if d.elapsed>1600: halt="timeout"
