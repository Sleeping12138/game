extends SceneTree
## godot --headless -s tests/watershed_test.gd -- [number of seeds] [first seed]
## Sample actual 1 m cells, independent of the generator's graph and route choices.
const Plan = preload("res://scripts/world/layout.gd")
const Store = preload("res://scripts/run/store.gd")
const DIR = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const EPS := 0.001
var failures := 0
var current := 0
var seeds_done := 0
var store
var distinct := {}
var lowest_span := INF
var lowest_relief := INF
var max_rise := 0.0
var total_water := 0
var total_area := 0

func _initialize():
	var args := OS.get_cmdline_user_args()
	var count := int(args[0]) if args.size() else 12
	var first := int(args[1]) if args.size() > 1 else 1
	if count < 1 or (args.size() > 1 and not args[1].is_valid_int()):
		printerr("Usage: -- [number of seeds] [first seed]")
		quit(2)
		return
	var root_dir := ProjectSettings.globalize_path("user://watershed_%d_%d" % [OS.get_process_id(),Time.get_ticks_usec()])
	store = Store.new(root_dir)
	for value in range(first,first+count):
		current = value
		if survey(): seeds_done += 1
	store.clear("run")
	DirAccess.remove_absolute(root_dir)
	check(seeds_done == count, "survey did not finish for every seed")
	if count > 1: check(distinct.size() > 1, "all seeds produced identical water masks")
	print("Watershed seeds=",seeds_done," distinct=",distinct.size()," coverage=",snappedf(100.0*total_water/maxi(1,total_area),0.01),"% min_span_m=",lowest_span," min_relief_m=",snappedf(lowest_relief,0.01)," max_axis_rise=",snappedf(max_rise,.001)," failures=",failures)
	quit(int(failures != 0))

func check(ok, label):
	if not ok:
		if failures < 20: printerr("FAIL seed=",current," ",label)
		failures += 1
	return ok

func survey() -> bool:
	var gen := Plan.new()
	var layout := gen.generate(current)
	if not check(layout.get("open_field",false) and Plan.valid(layout),"invalid field graph"): return false
	var terrain := {}
	var wet := {}
	var parcels := {}
	var low := INF
	var high := -INF
	var farthest_error := 0.0
	for t in layout.tiles:
		if not t.get("field",false) or t.kind in ["hidden","secret"]: continue
		var base := Vector2i(roundi(t.pos.x)-4,roundi(t.pos.z)-4)
		var raised: bool = t.has("heights")
		if raised:
			if not check(t.heights.size()==81 and t.get("depth",[]).size()==100 and t.has("water"),"bad terrain arrays at "+str(base)): return false
			var local_rise := 0.0
			var floor_grid:PackedFloat32Array = t.get("walk", t.heights)
			for i in 81:
				if i%9!=8: local_rise=maxf(local_rise,absf(floor_grid[i+1]-floor_grid[i]))
				if i<72: local_rise=maxf(local_rise,absf(floor_grid[i+9]-floor_grid[i]))
			max_rise=maxf(max_rise,local_rise)
			check(local_rise<=layout.terrain.max_height-layout.terrain.min_height+EPS,"unbounded face at %s, rise %.4f m"%[base,local_rise])
			parcels[base] = t
		for z in 8:
			for x in 8:
				var cell := base+Vector2i(x,z)
				var y := Plan.height(t,Vector3(cell.x+.5,0,cell.y+.5))
				if not is_finite(y): return check(false, "invalid floor "+str(cell))
				terrain[cell] = y
				if not raised: continue
				var i:=(z+1)*10+x+1
				var depth:float=t.depth[i]
				var expected:float=t.levels[i]-t.surface[i]
				if depth<=0.:expected=minf(-.025,expected)
				farthest_error=maxf(farthest_error,absf(depth-expected))
				if depth > 0.0:
					wet[cell] = t.levels[i]
				elif t.kind == "field":
					low = minf(low,y)
					high = maxf(high,y)
	if not check(not parcels.is_empty() and not wet.is_empty(),"no terrain or water"): return false
	check(farthest_error < EPS, "depth diverges from bed by %f m" % farthest_error)
	check(is_finite(high-low) and high-low >= 4.9, "dry ground has less than 4.9 m relief")
	var seam := measure_seams(parcels)
	check(seam < EPS,"seam mismatch %f m" % seam)
	check(not wet.has(cell_at(layout.spawn)), "player in water")
	check(layout.spawns.size()==Plan.Forest.FIELD_COUNT+1 and gen.objects.has("portal"), "unexpected population or missing portal")
	for s in layout.spawns:
		check(not wet.has(cell_at(s.pos)),s.id+" in water")
	for id in gen.objects:
		var o = gen.objects[id]
		check(not wet.has(cell_at(o.pos)), "object %s at %s in water" % [id,o.pos])
	var visible := in_view(wet,layout.spawn)
	var span := longest_span(wet)
	var radius := largest_interior(wet)
	check(visible > 0, "no water in starting camera footprint")
	check(span >= 24, "no connected water body spans three parcels")
	check(radius >= 4, "no lake contains a 7 m wide interior")
	reachability(terrain,layout,gen.objects)
	round_trip(layout)
	total_area += terrain.size()
	total_water += wet.size()
	distinct[wet.hash()] = true
	lowest_span = minf(lowest_span,span)
	lowest_relief = minf(lowest_relief,high-low)
	print("seed=%d water=%d m2 span=%d m lake_width>=%d m in_view=%d relief=%.2f m seam=%.6f m" % [current,wet.size(),span,2*radius-1,visible,high-low,seam])
	return true

func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x),floori(p.z))

func measure_seams(parcels: Dictionary) -> float:
	# Check the 9 shared vertices, plus both rows overlapping the depth halo.
	var maximum := 0.0
	for base in parcels:
		var a = parcels[base]
		for side in [Vector2i.RIGHT,Vector2i.DOWN]:
			var b = parcels.get(base + side*8)
			if b == null: continue
			var horizontal: bool = side == Vector2i.RIGHT
			var seam := 8 if horizontal else 72
			for j in 9:
				var i := j*9 if horizontal else j
				maximum = maxf(maximum,absf(a.heights[i+seam]-b.heights[i]))
			for j in 8:
				for k in 2:
					var i := (j+1)*10+k if horizontal else k*10+j+1
					var offset := 8 if horizontal else 80
					maximum = maxf(maximum,absf(a.depth[i+offset]-b.depth[i]))
	return maximum

func in_view(wet: Dictionary, spawn: Vector3) -> int:
	# Open-field camera at 38 degrees. Project each wet cell into a 16:9 viewport.
	var count := 0
	var basis := Basis.looking_at(-Vector3(1,sqrt(2.0)*tan(deg_to_rad(38)),-1),Vector3.UP)
	for p in wet:
		var v := Vector3(p.x+.5,wet[p],p.y+.5) - spawn - Vector3.UP*.66
		if absf(basis.x.dot(v)) < 8.*16./9. and absf(basis.y.dot(v)) < 8.: count += 1
	return count

func longest_span(wet: Dictionary) -> int:
	# A smattering of unconnected ponds must not count as a long river.
	var remaining := wet.duplicate()
	var best := 0
	for p in wet:
		if not remaining.erase(p): continue
		var lo: Vector2i = p
		var hi: Vector2i = p
		var queue := [p]
		while not queue.is_empty():
			var here: Vector2i = queue.pop_back()
			lo = lo.min(here)
			hi = hi.max(here)
			for step in DIR:
				if remaining.erase(here+step): queue.append(here+step)
		best = maxi(best,maxi(hi.x-lo.x,hi.y-lo.y)+1)
	return best

func largest_interior(wet: Dictionary) -> int:
	# Erode one ring at a time to find the largest fully wet odd square.
	var core := wet
	var radius := 0
	while not core.is_empty():
		radius += 1
		var next := {}
		for p in core:
			var inside := true
			for dz in range(-1,2):
				for dx in range(-1,2):
					if not core.has(p+Vector2i(dx,dz)):
						inside = false
						break
				if not inside: break
			if inside: next[p] = true
		core = next
	return radius

func reachability(terrain: Dictionary, layout: Dictionary, objects: Dictionary):
	# A shallow ford is walkable. The sealed arena cannot be used as a shortcut.
	# This samples terrain only. open_walk.gd also includes solid props and physics.
	var start := cell_at(layout.spawn)
	if not check(terrain.has(start),"missing spawn ground"): return
	var seen := {start:true}
	var stack := [start]
	var exit_reached := false
	while not stack.is_empty():
		var p: Vector2i = stack.pop_back()
		for step in DIR:
			var q: Vector2i = p+step
			if seen.has(q) or not terrain.has(q) or absf(terrain[p]-terrain[q]) > layout.terrain.auto_step_height+EPS: continue
			if maxf(absf(q.x+.5-layout.boss.x),absf(q.y+.5-layout.boss.z)) < 8.0:
				exit_reached = true
				continue
			seen[q] = true
			stack.append(q)
	check(exit_reached,"no land or ford route to exit")
	for s in layout.spawns:
		if s.kind!="morgas": check(seen.has(cell_at(s.pos)),"no terrain route to "+s.id)
	for key in ["shop","forge","altar","oath_0","oath_1","oath_2"]:
		if objects.has(key):
			check(seen.has(cell_at(objects[key].pos)), "no terrain route to "+key)

func round_trip(layout: Dictionary):
	# Use the same binary envelope, checksum and recovery code as a normal save.
	if not check(store.write("run",{"revision":1,"layout":layout}), "save failed"): return
	var saved: Dictionary = store.latest("run").get("layout",{})
	check(saved.get("spawns",[])==layout.spawns,"spawns changed on load")
	if not check(saved.get("tiles",[]).size()==layout.tiles.size(),"tile count changed on load"): return
	for t in layout.tiles:
		if not t.has("heights"): continue
		var other = saved.tiles[t.id]
		if not check(t.ground == other.get("ground") and t.surface == other.get("surface") and t.levels == other.get("levels") and t.heights == other.get("heights") and t.depth == other.get("depth") and t.water == other.get("water"), "water or bed changed at tile "+str(t.id)): return
		var p: Vector3 = t.pos+Vector3(.42,0,-2.36)
		if not check(is_equal_approx(Plan.height(t,p),Plan.height(other,p)), "restored floor mismatched at "+str(p)): return
