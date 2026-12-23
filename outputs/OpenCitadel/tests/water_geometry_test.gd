extends SceneTree
## godot --headless --path . -s tests/water_geometry_test.gd -- [seeds...]
const STEPS := 3
const Geometry := preload("res://systems/water/water_geometry.gd")
const Plan := preload("res://scripts/world/layout.gd")
const Basin := preload("res://preview/water/forest_basin.gd")
var failed := 0
var wet := 0
var shared := 0
var falls := 0
var rocks := PackedVector3Array()
var boundary := {}

func check(ok: bool, reason: String):
	if not ok:
		if failed < 10: push_error(reason)
		failed += 1

func verify(t: Dictionary, offset: float):
	var old := hash(t)
	var node := Geometry.build(t, null, STEPS, offset, rocks)
	var area := 0
	if t.has("depth"):
		for z in 8:
			for x in 8:
				var i := (z+1)*10+x+1
				var y := Geometry.level_at(t, i, offset)
				if t.depth[i] <= 0.:
					check(y == -INF, "wet query on dry ground")
					continue
				area += 1
				check(y > t.surface[i], "water under ground")
				check(Geometry.flow_at(t, i).is_finite(), "bad velocity")
	check(hash(t) == old, "modified terrain")
	check((area > 0) == (node != null), "wet mask vs mesh")
	if node == null: return
	wet += area
	check(node.get_child_count() == 0, "created extra children")
	var a := node.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var flow: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var mask: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var coverage := 0.
	var source_levels := PackedFloat32Array()
	source_levels.resize(v.size())
	for k in range(0, index.size(), 3):
		var a0 := index[k]
		var a1 := index[k+1]
		var a2 := index[k+2]
		var normal := (v[a2]-v[a0]).cross(v[a1]-v[a0])
		check(normal.length_squared() > .00000001, "degenerate face")
		if uv[a0].y > 0.:
			falls += 1
			continue
		check(normal.y > 0., "inverted top")
		coverage += normal.y*.5
		var p := (v[a0]+v[a1]+v[a2])/3.
		var i := (floori(p.z)+5)*10+floori(p.x)+5
		check(t.depth[i] > 0., "surface on dry cell")
		for j in [a0,a1,a2]:
			source_levels[j] = t.levels[i]
			check(v[j].y + t.pos.y - mask[j].b*Geometry.MAX_WAVE > t.surface[i], "trough below bed")
	check(is_equal_approx(coverage, float(area)), "wet area vs mesh")
	for k in v.size():
		if uv[k].y > 0.: continue
		check(uv[k].x > 0. and flow[k].is_finite(), "invalid attributes")
		if maxf(absf(v[k].x),absf(v[k].z)) != 4.: continue
		var world: Vector3 = t.pos + v[k]
		var key := Vector3i(roundi(world.x*STEPS), roundi(source_levels[k]*1000.), roundi(world.z*STEPS))
		if boundary.has(key):
			var other: Array = boundary[key]
			if other[0] != t.cell:
				shared += 1
				check(absf(other[4]-world.y) < .00001, "geometry seam at " + str(world))
				check(other[1].is_equal_approx(mask[k]) and other[2].is_equal_approx(flow[k]) and
					other[3].is_equal_approx(uv[k]), "attribute seam at " + str(world))
		else: boundary[key] = [t.cell,mask[k],flow[k],uv[k],world.y]
	node.free()

func run():
	var stage := Node3D.new()
	root.add_child(stage)
	var basin := Basin.new()
	basin.build(stage, 354, false)
	rocks = basin.rocks
	check(is_same(Geometry.with_currents(basin.tiles), basin.tiles), "overwrote authored flow")
	var impact := 0
	for t in basin.tiles:
		for z in 8:
			for x in 8:
				var i := (z+1)*10+x+1
				if Geometry.impact_at(t,i) > .9:
					impact += 1
					check(Geometry.flow_at(t,i).y < -.95, "uphill direction at fall")
	check(impact > 0 and not rocks.is_empty(), "preview rock and fall fixtures")
	for rise in [0.,.06,-.06]:
		boundary.clear()
		for t in basin.tiles: verify(t, rise)
	stage.free()
	rocks.clear()
	var seeds := OS.get_cmdline_user_args()
	if seeds.is_empty(): seeds.append("354")
	for seed_value in seeds:
		var plan := Plan.new().generate(int(seed_value))
		check(plan.get("version",0) == 7, "missing seeded terrain")
		var original := hash(plan.tiles)
		var directed := Geometry.with_currents(plan.tiles)
		check(hash(plan.tiles) == original, "modified generated terrain")
		var running := 0
		var calm := 0
		for t in directed:
			if not t.has("flow"): continue
			for z in 8:
				for x in 8:
					var i := (z+1)*10+x+1
					if t.depth[i] <= 0.: continue
					if t.flow[i] == Vector2.ZERO: calm += 1
					else: running += 1
		check(running > 10 and calm > 0, "missing seeded river or lakes")
		for rise in [0.,.06,-.06]:
			boundary.clear()
			for t in directed: verify(t, rise)
	check(wet > 0 and shared > 0 and falls > 0, "missing coverage")
	print("water_geometry seeds=",seeds," wet_cells=",wet," shared_vertices=",shared," fall_triangles=",falls," failed=",failed)
	quit(int(failed > 0))

func _initialize(): run.call_deferred()
