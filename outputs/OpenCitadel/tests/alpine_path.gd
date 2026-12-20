extends RefCounted
## Independent test driver. Read only the public floor queries and prop
## footprints, then follow the centres through actual physics/input.
const Nav=preload("res://scripts/world/trail_nav.gd")
const DIRECTIONS=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
static func route(world,d:Dictionary,origin:Vector3,to:Vector3,allow_exit:=false) -> PackedVector3Array:
	var nav:=Nav.new(world,d)
	var goal:=nav.cell(to)
	var start:=nav.cell(origin)
	var prev:={start:start}
	var queue:=[start]
	var target:=start
	var best:=INF
	var k:=0
	while k<queue.size():
		var q:Vector2i=queue[k]
		k+=1
		var gap:=q.distance_squared_to(goal)
		if gap<best:
			target=q
			best=gap
			if gap==0:break
		for dir:Vector2i in DIRECTIONS:
			var next:=q+dir
			if prev.has(next):continue
			if absf(nav.floor_y(next)-nav.floor_y(q))>nav.max_step+.001: continue
			if not allow_exit and world.in_arena(nav.center(next)):continue
			if nav._solid.has(next) and nav._solid[next].any(func(o):return not o.get("used",false)):continue
			prev[next]=q
			queue.append(next)
	var result:=PackedVector3Array()
	if best>2:return result
	var previous:=Vector2i.ZERO
	while target!=start:
		var dir:Vector2i=prev[target]-target
		if dir!=previous:result.append(nav.center(target)+Vector3.UP*nav.floor_y(target))
		previous=dir
		target=prev[target]
	result.append(nav.center(start)+Vector3.UP*nav.floor_y(start))
	result.reverse()
	return result
