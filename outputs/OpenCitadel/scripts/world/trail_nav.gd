extends RefCounted
## Per encounter walking graph. Cells are indexed in world space across parcel
## boundaries. Height and scenery are static, destructible props stay live.
const DIRECTIONS = [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]
const CELLS_PER_TICK := 96
const CELLS_PER_ACTOR := 32
const RETRY := 1.5
const REFRESH := .28
const ARRIVED := .16
var max_step:float
var water # Set for grounded monster routes only. Bridges remain walkable.
var _world
var _height:={}
var _solid:={}
var _wide:={}
var _tracks:={}
var _stuck:={}
var _remaining:=0
var searches:=0
var expanded:=0

func _init(world, d:Dictionary):
	_world=world
	max_step=float(d.layout.terrain.auto_step_height)
	for t in d.layout.tiles:
		if t.has("block"): _obstacle(t.pos+t.block,.55,.55)
		for offset in t.get("forest",[]): _obstacle(t.pos+offset,.35,.35)
		for offset in t.get("remnants",[]): _obstacle(t.pos+offset,.52,.52)
	for o in d.objects.values():
		match o.kind:
			"statue":
				var radius:float=preload("res://scripts/world/statue_sites.gd").RADIUS[o.statue]
				_obstacle(o.pos,radius,radius)
			"crate","pot","barrel":
				_obstacle(o.pos,.50,.50,o)
			"wall":
				_obstacle(o.pos,.55 if o.normal.x else 4.15,.55 if o.normal.z else 4.15,o)

static func cell(p:Vector3) -> Vector2i:
	return Vector2i(floori(p.x),floori(p.z))

static func center(q:Vector2i) -> Vector3:
	return Vector3(q.x+.5,0.,q.y+.5)

func _obstacle(p:Vector3,rx:float,rz:float,object:Dictionary={}) -> void:
	for z in range(floori(p.z-rz-.6),ceili(p.z+rz+.6)):
		for x in range(floori(p.x-rx-.6),ceili(p.x+rx+.6)):
			var q:=Vector2i(x,z)
			if absf(x+.5-p.x)<rx+.42 and absf(z+.5-p.z)<rz+.42:
				if not _solid.has(q): _solid[q]=[]
				_solid[q].append(object)
			if absf(x+.5-p.x)>=rx+.59 or absf(z+.5-p.z)>=rz+.59: continue
			if not _wide.has(q): _wide[q]=[]
			_wide[q].append(object)

func floor_y(q:Vector2i) -> float:
	if not _height.has(q): _height[q]=_world.ground(center(q))
	return _height[q]

func passable(q:Vector2i,wide:=false) -> bool:
	var y:=floor_y(q)
	if y < -5.: return false
	var obstacles:=_wide if wide else _solid
	if obstacles.has(q):
		for o in obstacles[q]:
			if not o.get("used",false): return false
	var p:=center(q)
	p.y=y
	if _world.is_safe(p) or (water and water.covers_feet(p+Vector3.UP*.02)): return false
	# A wide capsule crosses the edge of a one metre cell.
	if wide:
		for d in DIRECTIONS:
			if floor_y(q+d)>y+max_step+.001: return false
	return true

func connected(a:Vector2i,b:Vector2i,wide:=false) -> bool:
	return absf(floor_y(a)-floor_y(b))<=max_step+.001 and passable(b,wide)

func begin_step():
	_remaining=CELLS_PER_TICK

func forget(id:String):
	_tracks.erase(id)
	_stuck.erase(id)

# A capsule may graze a corner even when both cell centres are free.
# Realign to the current cell first. If that also fails, use the same
# backoff as for an unreachable goal instead of searching every frame.
func progress(e:Dictionary,forward:float,dt:float) -> void:
	if forward>dt*.2:
		_stuck.erase(e.id)
		return
	var stopped:float=_stuck.get(e.id,0.)+dt
	_stuck[e.id]=stopped
	if stopped<.32 or not _tracks.has(e.id): return
	var t:Dictionary=_tracks[e.id]
	_stuck.erase(e.id)
	if t.get("aligned",false):
		t.failed=true
		t.until=e.clock+RETRY
	else:
		_begin(e,t.target,t.wide,true)

# Direct paths are only used if all touched cell edges are traversable. The
# two cardinal neighbours of a diagonal corner must both allow passage.
func direct(a:Vector3,b:Vector3,wide:=false) -> bool:
	var prev:=cell(a)
	var n:=ceili(a.distance_to(b)*3.)
	for i in range(1,n+1):
		var next:=cell(a.lerp(b,float(i)/n))
		if next==prev: continue
		if not connected(prev,next,wide): return false
		if prev.x!=next.x and prev.y!=next.y:
			for q in [Vector2i(prev.x,next.y),Vector2i(next.x,prev.y)]:
				if not connected(prev,q,wide) or not connected(next,q,wide): return false
		prev=next
	return true

# In addition to real physics rays, reject grounded melee over a chasm.
# Jumping attacks, flying projectiles and spells still use their 3D hitboxes.
func within_reach(a:Vector3,b:Vector3) -> bool:
	var lower:=minf(floor_y(cell(a)),floor_y(cell(b)))
	var n:=ceili(a.distance_to(b)*3.)
	for i in range(1,n):
		if floor_y(cell(a.lerp(b,float(i)/n)))<lower-1.6: return false
	return true

func _begin(e:Dictionary,target:Vector3,wide:bool,align:=false) -> Dictionary:
	var start:=cell(e.pos)
	var track:={"target":target,"until":e.clock+REFRESH,"wide":wide,"path":[],"index":0,
		"aligned":align,"direct":not align and direct(e.pos,target,wide)}
	_tracks[e.id]=track
	if align: track.path.append(center(start))
	if not track.direct:
		searches+=1
		track.job={"queue":[start],"first":0,"previous":{start:start},"start":start,"goal":cell(target)}
	return track

# Bounded cardinal flood, resumed on following physics steps. The leash is
# applied to the whole route, not just the destination. There are no jump links.
func _advance(track:Dictionary,e:Dictionary,leash:float):
	var job:Dictionary=track.job
	var prev:Dictionary=job.previous
	var queue:Array=job.queue
	var limit:=mini(CELLS_PER_ACTOR,_remaining)
	while limit>0 and job.first<queue.size():
		var q:Vector2i=queue[job.first]
		job.first+=1
		limit-=1
		_remaining-=1
		expanded+=1
		# A player can stand at the edge of a cell occupied by a prop.
		# Approach from an adjacent free cell and let collision decide.
		var at_edge:bool=Vector2i(job.goal-q).length_squared()==1 and not passable(job.goal,track.wide) and absf(floor_y(q)-floor_y(job.goal))<=max_step+.001
		if q==job.goal or at_edge:
			while q!=job.start:
				track.path.push_front(center(q))
				q=prev[q]
			track.erase("job")
			track.until=e.clock+REFRESH
			return
		for dir in DIRECTIONS:
			var next:Vector2i=q+dir
			if prev.has(next): continue
			var delta:=center(next)-Vector3(e.home.x,0,e.home.z)
			if delta.length_squared()>=leash*leash or not connected(q,next,track.wide): continue
			queue.append(next)
			prev[next]=q
	if job.first==queue.size():
		track.erase("job")
		track.until=e.clock+RETRY
		track.failed=true

func direction(e:Dictionary,target:Vector3,leash:float,wide:bool) -> Vector3:
	var track:Dictionary=_tracks.get(e.id,{})
	if not track.is_empty() and not track.has("job"):
		var change:=cell(target)-cell(track.target)
		if track.get("failed",false):
			if e.clock<track.until and change.length_squared()<9: return Vector3.ZERO
			track={}
		elif e.clock>=track.until and (change!=Vector2i.ZERO or track.direct):
			track={}
	if track.is_empty(): track=_begin(e,target,wide)
	if track.has("job"):
		_advance(track,e,leash)
		if track.has("job") or track.has("failed"): return Vector3.ZERO
	var next:=target
	if not track.direct:
		while track.index<track.path.size():
			next=track.path[track.index]
			if Vector2(next.x-e.pos.x,next.z-e.pos.z).length()>ARRIVED: break
			track.index+=1
		if track.index==track.path.size():
			next=target
			if cell(next)!=cell(track.target):
				forget(e.id)
				return Vector3.ZERO
	return Vector3(next.x-e.pos.x,0,next.z-e.pos.z).normalized()
