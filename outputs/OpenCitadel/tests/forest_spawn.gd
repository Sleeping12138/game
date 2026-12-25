extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/forest_spawn.gd
## Sample real world queries and movement obstacles, independent of the sampler.
const Plan=preload("res://scripts/world/layout.gd")
const Nav=preload("res://scripts/world/trail_nav.gd")
const World=preload("res://scripts/world/world.gd")
const Run=preload("res://scripts/run/run.gd")
const Data=preload("res://data/enemies.gd")
const FLAT:=Vector3(1,0,1)
var checks:=0
var failures:=0
var sample:=""
var folder:String
var run

func _initialize():
	verify.call_deferred()

func check(ok:bool, label:String):
	checks+=1
	if ok: return
	failures+=1
	if failures<20: printerr("FAIL ",sample," ",label)

func routes(world, nav) -> Dictionary:
	var start:=Nav.cell(world.d.layout.spawn)
	var distances:={start:0}
	var queue:=[start]
	var at:=0
	var reached_arena:=false
	while at<queue.size():
		var cell:Vector2i=queue[at]
		at+=1
		for dir in Nav.DIRECTIONS:
			var q:Vector2i=cell+dir
			if distances.has(q) or nav._solid.has(q): continue
			if absf(nav.floor_y(cell)-nav.floor_y(q))>nav.max_step+.001: continue
			if world.in_arena(Nav.center(q)):
				reached_arena=true
				continue
			distances[q]=distances[cell]+1
			queue.append(q)
	check(reached_arena,"shrine approach")
	return distances

func check_field_chests(world,nav,hops:Dictionary):
	var d:Dictionary=world.d
	var positions:Array[Vector3]=[]
	for id in ["oath_0","oath_1","oath_2"]:
		if not d.objects.has(id):
			check(false,"missing "+id)
			continue
		var chest:Dictionary=d.objects[id]
		var p:Vector3=chest.pos
		var cell:=Nav.cell(p)
		check(chest.kind=="chest" and chest.group==id and not chest.used and not chest.has("guards"),"independent "+id)
		check(hops.has(cell) and nav.passable(cell,true) and absf(world.ground(p)-p.y)<.001,"reachable "+id)
		check(not world.is_safe(p) and not world.visible_at(p),"exploration required "+id)
		for other:Vector3 in positions:
			check(((p-other)*FLAT).length()>=40.,"separate areas "+id)
		positions.append(p)

func inspect_world(preset:int, key:int):
	sample="preset=%d seed=%d"%[preset,key]
	run.new_game(key)
	var d:Dictionary=run.d
	var plan:=Plan.new()
	var cfg=Plan.Settings.preset(preset)
	d.layout=plan.generate(key,cfg)
	d.objects=plan.objects
	if key==354:
		cfg.tree_density=0.
		cfg.grass_density=0.
		var sparse:=Plan.new()
		check(sparse.generate(key,cfg).spawns==d.layout.spawns and sparse.objects==d.objects,"vegetation stream")
	var world:=World.new()
	root.add_child(world)
	world.setup(run)
	var nav:=Nav.new(world,d)
	var hops:=routes(world,nav)
	check_field_chests(world,nav,hops)
	var ranks:=[0,0,0]
	var kinds:={}
	var groups:={}
	var ids:={}
	var tiles:={}
	for t in d.layout.tiles:
		if t.has("cell"): tiles[t.cell]=t
	var spawns:Array=d.layout.spawns
	var centers:={}
	for member in spawns:
		if not centers.has(member.group): centers[member.group]=member.pos
	check(spawns.size()==361,"population")
	for s in spawns:
		var stats:Dictionary=Data.TYPES[s.kind]
		ranks[stats.rank]+=1
		kinds[s.kind]=true
		check(not ids.has(s.id),"duplicate "+s.id)
		ids[s.id]=true
		if not groups.has(s.group): groups[s.group]=[]
		groups[s.group].append(s.kind)
		var cell:=Nav.cell(s.pos)
		check(absf(world.ground(s.pos)-s.pos.y)<.001 and nav.passable(cell,true),s.id+" ground")
		if stats.rank==2:
			check(s.id=="morgas" and s.pos==d.layout.boss,"boss address")
			continue
		check(hops.has(cell),s.id+" reachable before sealing")
		var tile:Dictionary=tiles[Plan.Watershed._cell(s.pos)]
		var i:=floori(s.pos.x-tile.pos.x)+5+10*(floori(s.pos.z-tile.pos.z)+5)
		check(tile.kind=="field" and tile.has("depth") and tile.depth[i]<=0. and not world.is_safe(s.pos),s.id+" dry field")
		for other in spawns:
			if other==s: continue
			var gap:=Vector3((s.pos-other.pos)*FLAT).length()
			if s.group!=other.group:
				check(gap>=10.,s.id+" overlaps "+other.id)
			else:
				# Adjacent escorts flank the leader. The two paths to the
				# centre are clear even when a rock blocks the diagonal.
				var connected:bool=nav.direct(s.pos,other.pos)
				if not connected:
					var center:Vector3=centers[s.group]
					connected=nav.direct(s.pos,center) and nav.direct(center,other.pos)
				check(gap>=3. and gap<=8.01 and connected,s.id+" pair")
	check(ranks==[340,20,1] and kinds.size()==22,"nightmare population mix")
	var nearby:=0
	for s in spawns.slice(48,-1):
		var radius:float=(s.pos*FLAT).length()
		check(radius>=11.,s.id+" outside the entrance")
		if radius<19.: nearby+=1
	check(nearby>=2,"additional patrols near the entrance")
	var along_trails:=0
	for s in spawns.slice(72,-1):
		var cell:=Nav.cell(s.pos)
		for z in range(-5,6):
			var found:=false
			for x in range(-5,6):
				if x*x+z*z>25: continue
				var p:=Nav.center(cell+Vector2i(x,z))
				var tile:Dictionary=tiles.get(Plan.Watershed._cell(p),{})
				if not tile.has("trail"): continue
				var index:=floori(p.x-tile.pos.x)+5+10*(floori(p.z-tile.pos.z)+5)
				if tile.trail[index]==88:
					found=true
					break
			if found:
				along_trails+=1
				break
	check(along_trails>=10,"additional camps cover the main trails")
	check(groups.values().all(func(g):return g.size()<=5),"at most five per encounter")
	check(groups.values().filter(func(g):return g[0] in Plan.Forest.ELITES and g.size()>=3).size()==20,"twenty elite camps")
	check(groups.values().any(func(g):return g.size()>=3 and g[0] not in Plan.Forest.ELITES),"mixed patrols")
	for pairing in [["fen_frog","goblin_archer"],["goblin_matron","goblin_guard"],["venom_spider","toxic_mushroom"],["forest_wolf","cursed_raven"]]:
		check(groups.values().any(func(g):return g.slice(0,2)==pairing),"missing "+str(pairing))
	check(spawns[0].kind=="moss_slime" and spawns[1].kind=="goblin_guard","tutorial order")
	for s in spawns.slice(0,2):
		check(groups[s.group].size()==1 and s.pos.length()>Data.TYPES[s.kind].sense and hops.get(Nav.cell(s.pos),99)<=24,"starter fork "+s.kind)
	for z in range(-9,9):
		for x in range(-9,9):
			var q:=Nav.cell(d.layout.boss)+Vector2i(x,z)
			check(nav.passable(q,true) and nav.floor_y(q)==d.layout.boss.y,"level empty arena")
	check(not world.active(d.objects.portal) and not run.can_exit_floor() and not run.advance_floor(),"closed portal")
	world.free()
	return true

func compact_map():
	sample="240 m forest"
	var plan:=Plan.new()
	var cfg=Plan.Settings.preset(3)
	cfg.map_width=240
	cfg.map_depth=240
	var layout=plan.generate(354,cfg)
	check(not layout.fallback and layout.spawns.size()==181,"full compact population")
	# Resume where a new camp would have appeared, keeping the old roster.
	var arrival:Vector3=layout.spawns[72].pos
	var old:Array=layout.spawns.slice(0,72)
	var boss:Dictionary=layout.spawns.back()
	layout.spawns=old+[boss]
	Plan.Forest.new().reinforce(layout,plan.objects,arrival,{})
	check(layout.spawns.size()==181 and layout.spawns.slice(0,72)==old and layout.spawns.back()==boss,"retain compact map camps")
	check(layout.spawns.slice(72,-1).all(func(s):return ((s.pos-arrival)*FLAT).length()>12.),"clear return point on compact map")

func migration():
	sample="migration"
	run.new_game(354)
	var d:Dictionary=run.d
	var plan:=Plan.new()
	d.layout=plan.generate(354,null,false)
	d.erase("nightmare") # Legacy map without a roster or guardian assignments.
	d.objects=plan.objects
	d.pos=d.layout.spawns[0].pos
	d.safe_pos=d.pos
	d.layout.spawns=[]
	run.earn(52)
	var before:=[d.pos,d.safe_pos,d.gold,d.hp,d.kills,d.layout.tiles.duplicate(true),d.objects.duplicate(true)]
	check(run.save() and run.restore(),"read unpopulated snapshot")
	d=run.d
	var world:=World.new()
	root.add_child(world)
	world.setup(run)
	var master:=Vector3(-2.7,0.,-1.35)+Vector3(d.layout.spawn)
	master.y=world.ground(master)
	before[6].master={"kind":"master","pos":master,"used":false}
	check([d.pos,d.safe_pos,d.gold,d.hp,d.kills,d.layout.tiles,d.objects]==before,"retain map, position and progress")
	check(d.layout.spawns.size()==Plan.Forest.FIELD_COUNT+1 and d.layout.spawns.all(func(s):return s.pos.distance_to(d.pos)>8.),"seat away from return position")
	var seated:Array=d.layout.spawns.duplicate(true)
	check(run.save() and run.restore() and run.d.layout.spawns==seated,"persist migrated roster")
	world.free()
	d=run.d
	world=World.new()
	root.add_child(world)
	world.setup(run)
	check(d.layout.spawns==seated,"no second seating")
	var player:=CharacterBody3D.new()
	world.add_child(player)
	player.position=d.layout.boss
	d.locked=true
	world.tick(.01,player)
	check(world.get_node("ShrineBoundary").visible and not world._props.has("portal"),"locking line")
	await physics_frame
	await physics_frame
	for z in [-8.79,-4.,0.,4.,8.79]:
		for x in [-8.79,-4.,0.,4.,8.79]:
			var p:Vector3=d.layout.boss+Vector3(x,0,z)
			var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*4.,p-Vector3.UP)
			var hit:=player.get_world_3d().direct_space_state.intersect_ray(query)
			check(not hit.is_empty() and hit.position.distance_to(p)<.005,"physical floor "+str(p))
	d.boss_dead=true
	d.locked=false
	world.tick(.01,player)
	check(not world.get_node("ShrineBoundary").visible and world._props.has("portal") and run.can_exit_floor(),"open immediately on victory")
	world.free()
	d.layout.spawns=[]
	d.flawless=true
	d.angel=true
	world=World.new()
	root.add_child(world)
	world.setup(run)
	check(d.layout.spawns.is_empty() and d.flawless and d.angel and world.active(d.objects.portal),"keep previous victory")
	world.free()
	return true

func verify():
	folder=ProjectSettings.globalize_path("user://forest_spawn_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()])
	run=Run.new(folder)
	for preset in range(1,5):
		for key in [1,14,354,888]:
			check(inspect_world(preset,key)==true,"survey completed")
	compact_map()
	check(await migration()==true,"migration completed")
	for slot in ["run","profile"]: run._store.clear(slot)
	DirAccess.remove_absolute(folder)
	print("Forest spawns checks=",checks," failures=",failures)
	quit(int(failures>0))
