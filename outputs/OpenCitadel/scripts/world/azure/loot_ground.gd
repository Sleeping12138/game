extends RefCounted
## Read the same persisted support grid as the mine AI. A kill must neither
## depend on streamed physics nor advance the loot random stream.
const Ground = preload("res://scripts/combat/abyss_ground.gd")
const Plan = preload("res://scripts/world/azure/plan.gd")
const Radius = preload("res://data/movement.gd").BODY_RADIUS

static func resolve(c, e:Dictionary, at:Vector3) -> Vector3:
	var grid:Ground = c.abyss.world
	var point := grid.snap(at)
	if e.rank == 2:
		# All three rewards use the same elevation. The graded arena centre
		# is always clear, even if a finishing hit was at the very rim.
		for offset in [Vector3.ZERO, Vector3.LEFT*.45, Vector3.RIGHT*.45]:
			var side:Vector3 = point + offset
			if not grid.open(side,Radius) or not is_equal_approx(grid.ground(side),point.y) \
					or Ground.length2(side,c.d.layout.boss)>c.d.layout.arena_radius**2:
				return c.d.layout.boss
		return point
	var supported := grid.open(point,Radius) and grid.permitted(point)
	if supported and absf(at.y-point.y)<.56 and e.kind not in ["abyss_02","abyss_08","abyss_11","abyss_13","abyss_14","abyss_22"]:
		return point
	# Prefer the player's bank. If swimming or falling, return to the last
	# supported bank, then the actor's known accessible spawn.
	for source:Vector3 in [c.player.global_position,c.d.safe_pos,e.home]:
		var shore := grid.snap(source)
		if not grid.open(shore,Radius):continue
		if source!=e.home and Ground.length2(shore,point)>32.*32.:continue
		if supported and Ground.length2(grid.travel(shore,point,Radius),point)<.0001:
			return point
		return _nearest(grid,shore,point)
	return c.d.layout.spawn

static func _nearest(grid:Ground, shore:Vector3, point:Vector3) -> Vector3:
	# Search the local approach to the kill only. A route around the whole
	# lake could otherwise select the opposite bank. Keep one-cell steps
	# connected and leave room to pass the sides of props.
	var best := shore
	var distance := Ground.length2(best,point)
	var toward := Ground.flat(point-shore).normalized()
	var start := Plan.cell(floori(shore.x),floori(shore.z))
	var queue := PackedInt32Array([start])
	var visited := {start:true}
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var center := Plan.point(i)
		var p := Vector3(center.x,grid.floors[i],center.y)
		var range2 := Ground.length2(p,point)
		if range2 < distance:
			distance = range2
			best = p
		if range2 < .001:break
		for step:int in Plan.DIR:
			var j := i+step
			if j<0 or j>=grid.solids.size() or visited.has(j) or grid.solids[j] or absf(grid.floors[j]-p.y)>Ground.STEP:continue
			visited[j] = true
			var xy := Plan.point(j)
			var next := Vector3(xy.x,grid.floors[j],xy.y)
			var from_hero := next-shore
			if toward.dot(next-point)>.71 or toward.dot(from_hero)<-1.:continue
			if absf(toward.cross(from_hero).y)>2.5:continue
			if not grid.open(next,Radius) or not grid.permitted(next):continue
			queue.append(j)
	return best
