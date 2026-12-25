extends SceneTree
## Validate the fourth floor using only the exported parcels, never the
## generator's internal masks, routes or validation counters.
const Crimson := preload("res://scripts/world/crimson/plan.gd")
const Districts := preload("res://scripts/world/crimson/districts.gd")
const Motion := preload("res://data/movement.gd")
const W := 224
const DIR := [1,-1,W,-W]
const RUNS := 100
var current := 0
var failures := 0
var checks := 0
var altars := 0
var min_dry := W*W
var shared := 0
var outskirts := {}
var samples := PackedVector4Array() # collision height, depth, water line, rock
var coverage := PackedByteArray() # absent, rim only, interior
var walk := PackedByteArray() # unchecked, obstacle, reached

func check(ok:bool, note:String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		if failures<=20: printerr("FAIL crimson ",current," ",note)
	return ok

func cell(x:float,z:float) -> int:
	return (floori(z)+W/2)*W+floori(x)+W/2

func slot(p:Vector3) -> int:
	return cell(p.x,p.z)

func unpack(layout:Dictionary) -> bool:
	samples.resize(W*W)
	samples.fill(Vector4.ZERO)
	for data in [coverage,walk]:
		data.resize(W*W)
		data.fill(0)
	var outer := []
	var seams := 0
	for t in layout.tiles:
		if t.pos!=Vector3(8*t.cell.x,0,8*t.cell.y) or t.surface!=t.ground: return false
		if t.pos.length_squared()>32.*32.: outer.append([t.cell,t.ground,t.depth])
		var corner := slot(t.pos)-5*W-5
		for z in 10:
			for x in 10:
				var j := z*10+x
				var i := corner+z*W+x
				var value := Vector4(t.ground[j],t.depth[j],t.levels[j],t.rock[j])
				if not value.is_finite() or value.y<0.: return false
				if value.y>0. and (value.w!=0. or not is_equal_approx(value.x+value.y,value.z)): return false
				var inner := x>0 and z>0 and x<9 and z<9
				if coverage[i]:
					if samples[i]!=value or (inner and coverage[i]==2): return false
					seams += 1
				samples[i] = value
				coverage[i] = 2 if inner else maxi(1,coverage[i])
	shared += seams
	outskirts[hash(outer)] = true
	return seams>0 and not outer.is_empty()

# Inflate the actual cylindrical obstacles by the knight's radius. Unlike
# the generation check this starts from the final decor transforms.
func block(p:Vector3, radius:float):
	var r := radius+Motion.BODY_RADIUS+.02
	for z in range(floori(p.z-r),ceili(p.z+r)):
		for x in range(floori(p.x-r),ceili(p.x+r)):
			if Vector2(x+.5-p.x,z+.5-p.z).length_squared()<=r*r:
				walk[cell(x,z)] = 1

func landmarks(layout:Dictionary,sites:Dictionary):
	var gates := []
	var tree := false
	var bridge := false
	var drops := 0
	var view:=Districts.new(layout,sites)
	check(view.clusters>25 and view.tree_tokens>12,"outer districts present")
	check(view.clear_return(layout.spawn)==layout.spawn,"unchanged return at spawn")
	var fixtures:=0
	for t in view.tiles.values():
		if t.has("site"):
			fixtures+=1
			check(t.anchor==sites[t.site].pos and t.cell==Crimson.parcel(t.anchor),"same interaction cell "+t.site)
			for piece in Districts.obstacles(t.site,t.anchor):
				block(piece[0],piece[1])
				check(view.clear_return(piece[0])==t.anchor+Districts.NEAR*sqrt(2.),"recover from new fixture")
				var land:=samples[slot(piece[0])]
				var bottom:float=piece[0].y
				for pad in t.footings:
					if pad[0]==piece[0]:bottom-=pad[2]
				check(land.w==0. and land.y==0. and bottom<=land.x+.01 and land.x<=piece[0].y+.01,"fixture footing "+t.site)
		for a in t.decor:
			var p:Vector3 = a.pos
			match a.kind:
				"maple": block(p,.55*a.scale)
				"veins": block(p,1.13*a.scale)
				"god_tree":
					tree = Vector2(p.x,p.z)==Vector2(1.5,9.5) and samples[slot(p)].y==0.
					block(p,1.9)
				"bridge": bridge = Vector2(p.x,p.z)==Vector2(8,0)
				"bell_gate":
					gates.append(Vector2(p.x,p.z))
					for side in [-1.,1.]:
						block(p+Vector3(2.4*side,0,0).rotated(Vector3.UP,a.yaw),.32)
						block(p+Vector3(2.6*side,0,1.45).rotated(Vector3.UP,a.yaw),.44)
		for f in t.falls:
			var lower := samples[slot(f.at)]
			var upper := samples[slot(f.at-f.facing*.5)]
			if upper.y>0. and lower.y>0. and lower.z<upper.z and is_equal_approx(upper.z-lower.z,f.rise):
				drops += 1
	check(fixtures==sites.size(),"each site dressed")
	var tower := Vector2(layout.boss.x,layout.boss.z)
	check(tree and bridge and gates.has(Crimson.GATE),"fixed god tree, bridge and gate")
	check(gates.size()==2 and gates.has(tower+Crimson.NORTH*3.5),"second bell gate at the belfry")
	var pit := samples[cell(-1,-13)]
	check(pit.y>1.4 and pit.z< -1. and drops>0,"blood river falls into the deep basin")

func dry(i:int) -> bool:
	return coverage[i]==2 and samples[i].w==0. and samples[i].y==0. and walk[i]!=1

func routes(layout:Dictionary, sites:Dictionary):
	var start := slot(layout.spawn)
	if not check(start==cell(0,0) and dry(start),"fixed dry starting court"): return
	var limit:float = layout.terrain.auto_step_height
	var queue := PackedInt32Array([start])
	walk[start] = 2
	var head := 0
	while head<queue.size():
		var i := queue[head]
		head += 1
		for off in DIR:
			var j:int = i+off
			if walk[j] or not dry(j) or absf(samples[i].x-samples[j].x)>limit: continue
			walk[j] = 2
			queue.append(j)
	min_dry = mini(head,min_dry)
	check(layout.validation.walkable==2*layout.validation.inner_walkable,"double connected surface")
	check(layout.outer_road.size()==21,"outer bends")
	for turn in layout.outer_road:
		check(walk[cell(turn.x,turn.y)]==2,"reachable outer bend "+str(turn))
	# Check direct passage from bank to bank, not just reachability by a detour.
	for z in range(-2,2):
		for x in range(4,13):
			var i := cell(x,z)
			check(walk[i]==2 and walk[i-1]==2 and absf(samples[i].x-samples[i-1].x)<=limit,"bridge row %d x %d"%[z,x])
	check(walk[cell(Crimson.GATE.x,Crimson.GATE.y)]==2 and walk[slot(layout.boss)]==2,"both gate and belfry reachable")
	if sites.has("altar"):altars+=1
	check(sites.has_all(["master","shop","forge","cache_a","cache_b","cache_c"]),"all required sites placed")
	for key in sites:
		var p:Vector3 = sites[key].pos
		for at in [p+Districts.NEAR*1.8,p+Districts.NEAR*1.6+Districts.RIGHT*.88,p+Districts.NEAR*1.6-Districts.RIGHT*.88]:
			check(walk[slot(at)]==2,"frontal access "+key)
		check(walk[slot(p)]==2 and is_equal_approx(samples[slot(p)].x,p.y),"grounded dry route to "+key)

func _initialize():
	var plan := Crimson.new()
	for i in RUNS:
		current = 3*65537+(354 if i==0 else (i-1)*7919)
		var layout := plan.generate(current)
		if not check(not layout.is_empty() and not layout.fallback and layout.biome=="crimson","fresh fourth floor"): continue
		var replay := Crimson.new()
		check(replay.generate(current)==layout and replay.objects==plan.objects,"reproducible layout and sites")
		if not check(unpack(layout),"matching parcel seams, dry surfaces and water beds"): continue
		landmarks(layout,plan.objects)
		routes(layout,plan.objects)
	check(altars>0 and altars<RUNS,"altar varies between maps")
	check(outskirts.size()==RUNS,"unique outer terrain for each seed")
	print("Crimson seeds=",RUNS," uniqueOuter=",outskirts.size()," minDry=",min_dry," shared=",shared," checks=",checks," failures=",failures)
	quit(int(failures>0))
