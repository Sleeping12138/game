extends "res://tests/routes.gd"
## godot --headless --fixed-fps 60 -s res://tests/open_walk.gd
## Append -- --survey, -- --physical 14 or -- --direct 354 for individual checks.
## Inherits the existing test input driver with an isolated save folder under .godot.
## A 2 m raster is sampled from the ground itself. No generator edges are read.
const Plan = preload("res://scripts/world/layout.gd")
const DIRS = [Vector2i(2,0), Vector2i(0,2), Vector2i(-2,0), Vector2i(0,-2)]
const FIRST = Vector2i(1,1)
const FLAT = Vector3(1,0,1)
const WALK_SEEDS = [1,14,354]
var reached := 0
var tested := 0
var open_samples := 0
var total_checks := 0
var fallbacks := 0
var walks := 0
var walk_frames := 0

# Include the hero radius plus a steering margin. Breakables remain intact.
func occupy(land: Dictionary,p: Vector3,rx: float,rz: float):
	var start=Vector2i(floori((p.x-rx-1)/2)*2+1,floori((p.z-rz-1)/2)*2+1)
	for x in range(start.x,ceili(p.x+rx)+1,2):
		for z in range(start.y,ceili(p.z+rz)+1,2):
			if absf(x-p.x)<=rx and absf(z-p.z)<=rz:
				land.erase(Vector2i(x,z))

func ground_grid(layout: Dictionary, objects: Dictionary) -> Dictionary:
	var land={}
	for t in layout.tiles:
		# The auxiliary jumping course and the sealed cache are optional.
		if t.kind in ["platform","secret","hidden"]: continue
		var x0=roundi(t.pos.x-t.size.x*.5)
		var z0=roundi(t.pos.z-t.size.y*.5)
		for x in range(x0+1,x0+roundi(t.size.x),2):
			for z in range(z0+1,z0+roundi(t.size.y),2):
				land[Vector2i(x,z)]=t
	for t in layout.tiles:
		var offset=t.get("block",V)
		for q in t.get("remnants",[]): occupy(land,t.pos+q,.95,.95)
		if offset!=V: occupy(land,t.pos+offset,1.16,1.16)
	for o in objects.values():
		if o.kind in ["crate","pot","barrel"] and not o.used:
			occupy(land,o.pos,1.1,1.1)
		if o.kind=="wall" and not o.used:
			occupy(land,o.pos,1.1 if o.normal.x else 4.6,1.1 if o.normal.z else 4.6)
	return land

func passable(a: Dictionary,b: Dictionary,point: Vector2i) -> bool:
	if a.id==b.id: return true
	if a.grade==Vector2.ZERO and b.grade==Vector2.ZERO: return absf(a.pos.y-b.pos.y)<.05
	var at=Vector3(point.x,0,point.y)
	return absf(Plan.height(a,at)-Plan.height(b,at))<.05

func inside_boss(p: Vector2i,center: Vector3) -> bool:
	return maxf(absf(p.x-center.x),absf(p.y-center.z))<8.15

func scan(plan: Dictionary,objects: Dictionary,measure: bool) -> Dictionary:
	var land=ground_grid(plan,objects)
	if not land.has(FIRST): return {}
	var queue=[FIRST]
	var prev={FIRST:FIRST}
	var i=0
	var entry=null
	var broad=0
	while i<queue.size():
		var here: Vector2i=queue[i]
		i+=1
		var exits=0
		for delta in DIRS:
			var adj: Vector2i=here+delta
			if not land.has(adj) or not passable(land[here],land[adj],here+delta/2): continue
			if inside_boss(adj,plan.boss):
				# Do not allow the route to a merchant to depend on defeating the boss.
				if entry==null:
					entry=adj
					prev[entry]=here
				continue
			if not prev.has(adj):
				prev[adj]=here
				queue.append(adj)
			if measure:
				var far=adj+delta
				if land.has(far) and not inside_boss(far,plan.boss) and passable(land[adj],land[far],adj+delta/2):
					exits+=1
		if exits>=3: broad+=1
	var available=land.size()
	for p in land:
		if inside_boss(p,plan.boss): available-=1
	if measure:
		reached+=queue.size()
		tested+=available
		open_samples+=broad
	return {"prev":prev,"entry":entry,"ratio":float(queue.size())/maxi(1,available)}

func approach(prev: Dictionary,p: Vector3):
	var center=Vector2i(floori(p.x/2)*2+1,floori(p.z/2)*2+1)
	var chosen=null
	var best=2.2
	for dx in [-2,0,2]:
		for dz in [-2,0,2]:
			var q=center+Vector2i(dx,dz)
			var dist=Vector2(q).distance_to(Vector2(p.x,p.z))
			if dist<best and prev.has(q):
				chosen=q
				best=dist
	return chosen

func validate_seed(value: int) -> float:
	var gen=Plan.new()
	var layout=gen.generate(value)
	if not layout.get("open_field",false):
		printerr("FAIL open field missing for seed ",value)
		faults+=1
		return 0
	if layout.fallback: fallbacks+=1
	var result=scan(layout,gen.objects,true)
	if result.is_empty() or result.entry==null:
		printerr("FAIL no walkable boss approach ",value)
		faults+=1
		return 0
	for key in ["shop","forge","altar","oath_1"]:
		if key not in gen.objects and key not in ["shop","forge"]: continue
		total_checks+=1
		if not gen.objects.has(key) or approach(result.prev,gen.objects[key].pos)==null:
			printerr("FAIL seed ",value," unreachable ",key)
			faults+=1
	if result.ratio<.95:
		printerr("FAIL less than 95% main ground reachable seed ",value," ",result.ratio)
		faults+=1
	return result.ratio

# Consecutive cardinal segments are combined, without smoothing through corners.
func path_to(prev: Dictionary,dest) -> Array:
	if dest==null: return []
	var points=[]
	var p: Vector2i=dest
	var old=Vector2i.ZERO
	while p!=FIRST:
		var delta=p-prev[p]
		if old!=delta: points.push_front(Vector3(p.x,0,p.y))
		old=delta
		p=prev[p]
	points.push_front(Vector3(FIRST.x,0,FIRST.y))
	return points

func crossing(prev: Dictionary, kind: String):
	# Measure both directions, including the two transitions at the summit.
	# The route to the foot of the feature is computed on the raster.
	var route=[]
	var tiles=d.layout.tiles
	for t in tiles:
		if t.kind!=kind: continue
		route=[tiles[t.src].pos,t.pos,tiles[t.dst].pos]
		if kind=="ramp":
			for other in tiles:
				if other.kind=="stairs" and other.dst==t.dst:
					route.append(other.pos)
					route.append(tiles[other.src].pos)
					break
		break
	check(route.size()==(5 if kind=="ramp" else 3),"feature present "+kind)
	if faults: return
	var path=path_to(prev,approach(prev,route[0]))
	check(not path.is_empty(),"approach "+kind)
	if faults: return
	for p in path:
		if not await march(p): return
	for direction in 2:
		for p in route:
			if not await march(p): return
			check(absf(p.y-player.position.y)<.09 and not d.locked,"height and free passage "+kind)
		route.reverse()
	path.reverse()
	for p in path:
		if not await march(p): return
	await march(V)
	print("  crossed ",kind," and returned via ",route)

# Terrain checks use the actual capsule and stream the live collision bodies.
# Do not tick enemy AI while isolating terrain. No teleports and no jumps.
func march(to: Vector3) -> bool:
	var initial_hp=d.hp
	var limit=ceili(((to-player.position)*FLAT).length()/5./DT)+35
	for i in limit:
		var v=(to-player.position)*FLAT
		if v.length()<.061 and player.is_on_floor(): return true
		await physics_frame
		walk_frames+=1
		player.move_step(DT,v.normalized() if v.length()>.06 else V,false,5.,false)
		world.tick(DT,player)
		d.pos=player.position
		d.face=player.face
		if d.pos.y<-.45 or d.hp<initial_hp: break
	check(false,"terrain stop -> "+str(to))
	return false

func round_trip(points:Array,key:String):
	check(not points.is_empty(),"path to "+key)
	if points.is_empty(): return
	for p in points:
		if not await march(p): return
	check(near(key),"visible, active and in interaction range "+key)
	check(not d.locked,"shop or forge before boss lock")
	if key in ["shop","forge"]: check(world.is_safe(player.position),"sanctuary "+key)
	if key=="shop": check(run.refresh() and d.refreshes==1,"merchant free refresh")
	if key=="oath_1": check(run.open_chest(key) and not run.open_chest("oath_0"),"single reward")
	if key=="altar": check(not run.offer(key).is_empty() and not d.objects[key].used,"altar preview")
	if key=="forge":
		snapshot()
		var pos=d.pos
		var seen=d.seen.duplicate()
		var stock=d.stock.duplicate(true)
		var layout=d.layout
		var id=d.run_id
		await start(d.seed,true)
		check(d.run_id==id and d.layout==layout and d.pos==pos and d.refreshes==1 and d.stock==stock,"layout, position and shop reload")
		check(d.seen.has_all(seen.keys()) and world.is_safe(player.position) and near(key),"fog and safe zone reload")
	print("  reached ",key," ",player.position)
	points.reverse()
	for p in points:
		if not await march(p): return
	await march(V)

func field_walk(value: int):
	await start(value)
	print("Physical seed ",value)
	check(world.visible_at(V) and not world.visible_at(d.layout.boss),"spawn fog")
	var before=walk_frames
	for i in 8:
		var dir=X.rotated(UP,i*PI*.25)
		var first_frame=walk_frames
		if not await march(dir*16.): return
		check(player.position.dot(dir)>=15.93 and absf(player.position.y)<.08,"16 m on open floor")
		if not await march(V): return
		check(walk_frames-first_frame<=386,"no detour for radial out and back")
		walks+=1
	print("  8 radial returns, 256 m, ",walk_frames-before," physics frames, revealed ",d.seen.size())
	check(d.layout.get("open_field",false),"physical test requires open field")
	if faults: return
	var data=scan(d.layout,d.objects,false)
	check(not data.is_empty() and data.entry!=null,"physical test has a route to boss")
	if faults: return
	for kind in ["ramp","bridge"]:
		await crossing(data.prev,kind)
		if faults: return
	for key in ["shop","forge","altar","oath_1"]:
		if d.objects.has(key):
			await round_trip(path_to(data.prev,approach(data.prev,d.objects[key].pos)), key)
			if faults: return
	var path=path_to(data.prev,data.entry)
	for p in path:
		if not await march(p): return
	check(d.locked and not world.active(d.objects.portal),"boss arena entered while gate inactive")
	var out=(path[-2]-path[-1]).normalized()
	for i in 40:
		await physics_frame
		walk_frames+=1
		player.move_step(DT,out,false,5.,false)
		world.tick(DT,player)
		d.pos=player.position
		check(world.in_arena(d.pos) and d.locked,"arena perimeter collision")
	snapshot()
	var saved=d.pos
	await start(value,true)
	check(d.locked and d.pos==saved and not world.active(d.objects.portal),"locked arena reload")
	print("  locked and reloaded ",d.pos)

func direct_field(value:int):
	# Fresh run. Normal combat, no direct writes to player state or monster data.
	await start(value)
	check(d.layout.get("open_field",false),"physical test requires open field")
	if faults: return
	var data=scan(d.layout,d.objects,false)
	check(not data.is_empty() and data.entry!=null,"physical test has a route to boss")
	if faults: return
	var points=path_to(data.prev,data.entry)
	for p in points:
		if d.locked: break
		p.y=world.ground(p)
		if not await walk(p,.16,false,1200):
			check(false,"live route blocked -> "+str(p))
			return
	check(d.locked and d.kills==0 and d.gear.weapon.id=="rust","live boss: no required kills")
	if not d.locked:return
	note("direct entry, "+str(value))
	check(await duel(combat.boss),"three-phase battle")
	if not d.boss_dead:return
	check(phase_seen.size()==3 and not d.locked and world.active(d.objects.portal),"unlocked portal")
	var outside=d.layout.boss+(points[-2]-points[-1]).normalized()*10.5
	check(await walk(outside,.2) and not world.in_arena(player.position),"leave cleared arena")
	check(await walk(d.objects.portal.pos,.7),"return to live gate")
	check(near("portal") and run.end_run("portal") and not run.can_continue(),"leave by portal")
	note("portal settled, phases="+str(phase_seen.keys()))

func test():
	temp=ProjectSettings.globalize_path("res://.godot/"+temp.get_file())
	var minimum=1.
	var samples=100
	var args=OS.get_cmdline_user_args()
	if args.has("--direct"):
		await direct_field(int(args[-1]))
	elif args.has("--physical"):
		await field_walk(int(args[-1]))
	else:
		for value in range(1,samples+1):
			minimum=minf(minimum,validate_seed(value))
			if tested==0:break
		if tested>0:
			if open_samples<reached*.8:
				printerr("FAIL fewer than 80% of reachable samples have 3 clear directions")
				faults+=1
			print("Mainland seeds=1..",samples," raster=2m outside boss, sealed cache and platforms; viable samples=",reached,"/",tested," min=",minimum," any 3 cardinal rays >=4m=",open_samples,"/",reached," service checks=",total_checks, " fallbacks=",fallbacks," failures=",faults)
		if not faults and not args.has("--survey"):
			for value in WALK_SEEDS:
				await field_walk(value)
				if faults:break
		if not faults and not args.has("--survey"):
			for value in WALK_SEEDS:
				await direct_field(value)
				if faults:break
	if room: room.free()
	print("OPEN_WALK radial round trips=",walks," terrain frames=",walk_frames," combat frames=",frames," failures=",faults)
	quit(int(faults>0))
