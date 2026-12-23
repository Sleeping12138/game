extends "res://tests/routes.gd"
## godot --headless --fixed-fps 60 -s res://tests/open_walk.gd
## Append -- --area, -- --survey, -- --physical 14 or -- --direct 354 for individual checks.
## Inherits the existing test input driver with an isolated save folder under .godot.
## A 1 m raster is sampled from the ground itself. No generator edges are read.
const Plan = preload("res://scripts/world/layout.gd")
const Hike = preload("res://tests/alpine_path.gd")
const DIRS = Hike.DIRECTIONS
const FIRST = Vector2i.ZERO
const FLAT = Vector3(1,0,1)
const WALK_SEEDS = [1,14,354]
var all_ground := 0
var all_reached := 0
var all_broad := 0
var reached := 0
var tested := 0
var open_samples := 0
var total_checks := 0
var fallbacks := 0
var walks := 0
var walk_frames := 0
var metres_xz := 0.

# Sample actual tread centres independently of the generation flood.
func occupy(land: Dictionary,p: Vector3,rx: float,rz: float):
	for x in range(floori(p.x-rx),ceili(p.x+rx)):
		for z in range(floori(p.z-rz),ceili(p.z+rz)):
			if absf(x+.5-p.x)<=rx and absf(z+.5-p.z)<=rz:
				land.erase(Vector2i(x,z))

func ground_grid(layout: Dictionary, objects: Dictionary, uplands:Dictionary) -> Dictionary:
	var land={}
	for t in layout.tiles:
		if t.kind in ["platform","secret","hidden"]: continue
		var x0=roundi(t.pos.x-t.size.x*.5)
		var z0=roundi(t.pos.z-t.size.y*.5)
		for x in range(x0,x0+roundi(t.size.x)):
			for z in range(z0,z0+roundi(t.size.y)):
				var q:=Vector2i(x,z)
				land[q]=Plan.height(t,Vector3(x+.5,0,z+.5))
				if t.has("rock") and t.rock[(z-z0+1)*10+x-x0+1]>0:uplands[q]=true
	for t in layout.tiles:
		for q in t.get("remnants",[]): occupy(land,t.pos+q,.95,.95)
		for q in t.get("forest",[]): occupy(land,t.pos+q,.75,.75)
		if t.has("block"): occupy(land,t.pos+t.block,.96,.96)
	for o in objects.values():
		if o.kind in ["crate","pot","barrel"] and not o.used:
			occupy(land,o.pos,.94,.94)
		if o.kind=="wall" and not o.used:
			occupy(land,o.pos,1.1 if o.normal.x else 4.6,1.1 if o.normal.z else 4.6)
	return land

func inside_exit(p: Vector2i,center: Vector3) -> bool:
	return maxf(absf(p.x+.5-center.x),absf(p.y+.5-center.z))<8.15

func scan(plan: Dictionary,objects: Dictionary) -> Dictionary:
	var uplands:={}
	var land=ground_grid(plan,objects,uplands)
	if not land.has(FIRST): return {}
	var queue=[FIRST]
	var seen={FIRST:true}
	var i:=0
	var entry=null
	var plains:=0
	var limit:float=plan.terrain.auto_step_height+.001
	while i<queue.size():
		var here: Vector2i=queue[i]
		i+=1
		var exits:=0
		for delta in DIRS:
			var adj: Vector2i=here+delta
			if not land.has(adj) or absf(land[here]-land[adj])>limit: continue
			if inside_exit(adj,plan.boss):
				entry=adj
				continue
			if not seen.has(adj):
				seen[adj]=true
				queue.append(adj)
			var clear:=true
			for j in 3:
				var far:Vector2i=adj+delta
				if not land.has(far) or inside_exit(far,plan.boss) or absf(land[adj]-land[far])>limit:
					clear=false
					break
				adj=far
			if clear: exits+=1
		if exits>=3:all_broad+=1
		if not uplands.has(here):
			plains+=1
			if exits>=3:open_samples+=1
	var available:=0
	for p in land:
		if inside_exit(p,plan.boss):continue
		all_ground+=1
		if not uplands.has(p):available+=1
	all_reached+=queue.size()
	reached+=plains
	tested+=available
	return {"seen":seen,"entry":entry,"ratio":float(plains)/maxi(1,available)}

func approach(seen: Dictionary,p: Vector3):
	var center=Hike.Nav.cell(p)
	for dx in range(-2,3):
		for dz in range(-2,3):
			var q=center+Vector2i(dx,dz)
			if seen.has(q) and Hike.Nav.center(q).distance_to(p*FLAT)<2.2:return q
	return null

func validate_seed(value: int) -> float:
	var gen=Plan.new()
	var layout=gen.generate(value)
	if not layout.get("open_field",false):
		printerr("FAIL open field missing for seed ",value)
		faults+=1
		return 0
	if layout.fallback: fallbacks+=1
	var result=scan(layout,gen.objects)
	if result.is_empty() or result.entry==null:
		printerr("FAIL no walkable exit approach ",value)
		faults+=1
		return 0
	for s in layout.spawns:
		if s.kind!="morgas" and not result.seen.has(Hike.Nav.cell(s.pos)):
			printerr("FAIL seed ",value," unreachable encounter ",s.id)
			faults+=1
	for goal in layout.objectives:
		if not result.seen.has(Hike.Nav.cell(goal)):
			printerr("FAIL seed ",value," unreachable target ",goal)
			faults+=1
	for key in ["shop","forge","altar","oath_0","oath_1","oath_2"]:
		if key=="altar" and not gen.objects.has(key): continue
		total_checks+=1
		if not gen.objects.has(key) or approach(result.seen,gen.objects[key].pos)==null:
			printerr("FAIL seed ",value," unreachable ",key)
			faults+=1
	if result.ratio<.95:
		printerr("FAIL less than 95% non-mountain ground reachable seed ",value," ",result.ratio)
		faults+=1
	return result.ratio

func path_to(dest:Vector3,arena:=false) -> PackedVector3Array:
	return Hike.route(world,d,player.position,dest,arena)

func crossing(kind: String):
	var route:=[]
	var tiles=d.layout.tiles
	for t in tiles:
		if t.kind!=kind: continue
		var axis=Vector3(t.axis.x,0,t.axis.y)
		# End at the first tread on either bank. The centre of the
		# neighbouring 8 m parcel may now be on an unrelated bluff.
		route=[t.pos-axis*4.5,t.pos,t.pos+axis*4.5]
		if kind=="ramp":
			route[2]=tiles[t.dst].pos
			for other in tiles:
				if other.kind=="stairs" and other.dst==t.dst:
					route.append(other.pos)
					route.append(other.pos-Vector3(other.axis.x,0,other.axis.y)*4.5)
					break
		break
	check(route.size()==(5 if kind=="ramp" else 3),"feature present "+kind)
	if faults: return
	for i in [0,route.size()-1]:route[i].y=world.ground(route[i])
	var path=path_to(route[0])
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
# No teleports and no jumps.
func march(to: Vector3) -> bool:
	var initial_hp=d.hp
	# Measure the 3D route over hills, including long uninterrupted climbs.
	var span=(to-player.position)*FLAT
	var limit=ceili(slope_distance(span.normalized(),span.length(),player.position)/5./DT)+35
	for i in limit:
		var v=(to-player.position)*FLAT
		if v.length()<.061 and player.is_on_floor(): return true
		await physics_frame
		walk_frames+=1
		var before=player.position
		player.move_step(DT,v.normalized() if v.length()>.06 else V,false,5.,false)
		metres_xz+=((player.position-before)*FLAT).length()
		world.tick(DT,player)
		d.pos=player.position
		d.face=player.face
		if d.pos.y < d.layout.terrain.min_height-.1 or d.hp<initial_hp: break
	check(false,"terrain stop at "+str(d.pos)+" -> "+str(to)+" floor "+str(world.ground(d.pos)))
	return false

func round_trip(points:PackedVector3Array,key:String):
	check(not points.is_empty(),"path to "+key)
	if points.is_empty(): return
	for p in points:
		if not await march(p): return
	check(near(key),"visible, active and in interaction range "+key)
	check(not d.locked,"service route remains open")
	if key in ["shop","forge"]: check(world.is_safe(player.position),"sanctuary "+key)
	if key=="shop": check(run.refresh() and d.refreshes==1,"merchant free refresh")
	if key.begins_with("oath_"):
		check(run.open_chest(key) and not run.open_chest(key),"open once "+key)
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

func slope_distance(dir:Vector3,length_xz:=16.,origin:=Vector3.ZERO) -> float:
	# Radial tests start at the glade. For quest routes use the current position.
	var prev=origin
	var length=0.
	var steps=maxi(1,ceili(length_xz*4.))
	for i in range(1,steps+1):
		var p=origin+dir*(i*length_xz/steps)
		p.y=world.ground(p)
		length+=p.distance_to(prev)
		prev=p
	return length

# A ray may point directly at a cliff. Keep each destination in its
# 45 degree sector and at least 16 m along the requested compass direction.
func radial_points() -> Array:
	var points:=[]
	var scores:=[]
	for i in 8:
		points.append(V)
		scores.append(INF)
	var result=scan(d.layout,d.objects)
	for q in result.seen:
		var p:=Hike.Nav.center(q)
		if p.length_squared()<256:continue
		var i:=posmod(roundi(-atan2(p.z,p.x)*4./PI),8)
		var dir=X.rotated(UP,i*PI*.25)
		var along=p.dot(dir)
		if along<16.:continue
		var score=(p-dir*16.).length_squared()
		if score<scores[i]:
			scores[i]=score
			points[i]=p
	return points

func field_walk(value: int):
	await start(value)
	print("Physical seed ",value)
	check(world.visible_at(V) and not world.visible_at(d.layout.boss),"spawn fog")
	var before=walk_frames
	var destinations=radial_points()
	for i in 8:
		var dir=X.rotated(UP,i*PI*.25)
		var first_frame=walk_frames
		var start_distance=metres_xz
		# Aim for a tread centre at least 16 m out. Route around actual
		# cliffs and solid props, then measure against this walking path.
		var points=path_to(destinations[i])
		check(destinations[i]!=V and not points.is_empty(),"radial approach "+str(i)+" "+str(destinations[i]))
		if faults:return
		var prev:=V
		var cost:=0.
		var flat_length:=0.
		for p in points:
			var span:Vector3=(p-prev)*FLAT
			flat_length+=span.length()
			cost+=slope_distance(span.normalized(),span.length(),prev)
			if not await march(p):return
			prev=p
		check(player.position.dot(dir)>=15.93 and absf(player.position.y-world.ground(player.position))<.08,"16 m on sampled ground")
		points.reverse()
		for p in points:
			if not await march(p):return
		if not await march(V):return
		check(metres_xz-start_distance<=2.*flat_length+.16,"no extra detour beyond planned bends")
		var expected=ceili(2.*cost/5./DT)+4*points.size()
		check(walk_frames-first_frame<=expected,"radial path vs terrain distance %d/%d"%[walk_frames-first_frame,expected])
		walks+=1
	print("  8 radial returns of >=16 m per direction, ",walk_frames-before," physics frames, revealed ",d.seen.size())
	check(d.layout.get("open_field",false),"physical test requires open field")
	if faults:return
	for kind in ["ramp","bridge"]:
		await crossing(kind)
		if faults:return
	for key in ["shop","forge","altar","oath_0","oath_1","oath_2"]:
		if d.objects.has(key):
			await round_trip(path_to(d.objects[key].pos),key)
			if faults:return
	var path=path_to(d.objects.portal.pos,true)
	check(not path.is_empty(),"physical test has a route to portal")
	if faults:return
	for p in path:
		if not await march(p):return
	# The terrain-only march has not stepped combat yet.
	check(not near("portal") and not d.locked and not run.can_exit_floor(),"gate inactive on arrival")
	await step()
	check(d.locked and not near("portal"),"arena sealed")
	snapshot()
	var saved=d.pos
	await start(value,true)
	check(d.locked and d.pos==saved and not near("portal"),"sealed arena on reload")
	await defeat_morgas()
	check(near("portal") and run.can_exit_floor(),"gate opens on victory")
	snapshot()
	saved=d.pos
	await start(value,true)
	check(d.boss_dead and not d.locked and d.pos==saved and near("portal"),"open gate after reload")
	path.reverse()
	for p in path:
		if not await march(p):return
	check(not world.in_arena(player.position),"can walk back out of exit")
	print("  returned from portal ",saved)

func direct_field(value:int):
	await start(value)
	check(d.layout.get("open_field",false),"physical test requires open field")
	if faults:return
	await approach_portal()
	check(d.gear.weapon.id=="rust" and d.level>1 and d.kills==1,"direct route with initial gear and only Morgas defeated")
	finish()

func compare_area():
	# Compare reachable square metres after placing obstacles, using identical seeds.
	var old=Plan.Settings.preset(4)
	old.map_width=240
	old.map_depth=240
	var current=Plan.Settings.preset(4)
	var areas:Array[int]=[0,0]
	var seeds=preload("res://tests/alpine_generation.gd").seeds
	for value in seeds:
		for i in 2:
			var gen=Plan.new()
			var layout=gen.generate(value,old if i==0 else current)
			var result=scan(layout,gen.objects) if not layout.is_empty() else {}
			if result.is_empty() or result.entry==null:
				printerr("Missing route to shrine: ",value)
				faults+=1
				return
			areas[i]+=result.seen.size()
	var ratio:=float(areas[1])/areas[0]
	print("Mean reachable m² over %d seeds: %.1f -> %.1f (%.3fx)"%[seeds.size(),float(areas[0])/seeds.size(),float(areas[1])/seeds.size(),ratio])
	if absf(ratio-2.)>.1:
		printerr("Expected approximately twice the reachable area")
		faults+=1

func test():
	temp=ProjectSettings.globalize_path("res://.godot/"+temp.get_file())
	var minimum=1.
	var samples=100
	var args=OS.get_cmdline_user_args()
	if args.has("--area"):
		compare_area()
	elif args.has("--direct"):
		await direct_field(int(args[-1]))
	elif args.has("--physical"):
		await field_walk(int(args[-1]))
	else:
		for value in range(1,samples+1):
			minimum=minf(minimum,validate_seed(value))
			if tested==0:break
		if tested>0:
			if open_samples<reached*.8:
				printerr("FAIL fewer than 80% of reachable non-mountain samples have 3 clear directions")
				faults+=1
			print("All land seeds=1..",samples," raster=1m outside exit, sealed cache and platforms; walking access=",all_reached,"/",all_ground," any 3 cardinal rays >=4m=",all_broad,"/",all_reached)
			print("Non-mountain cells (rock=0); walking access=",reached,"/",tested," min=",minimum," any 3 cardinal rays >=4m=",open_samples,"/",reached," service checks=",total_checks, " fallbacks=",fallbacks," failures=",faults)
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
