extends RefCounted
## Deterministic ground plan. The complete module list is persisted, including heights,
## walkable footprints, object identities and decoration seeds. Loot uses another stream.
const VERSION = 3
const ROOMS = 44
const PITCH = 24.0
const ROUTE_WIDTH = 6.0
const ANGLE = 0.7853981634
const DIR = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const ENTRY = Vector2i.ZERO
const FOES = ["slime", "guard", "archer", "bat", "mushroom"]
const ELITES = ["knight", "mage"]
const UP = Vector3.UP
const X = Vector3.RIGHT
const Z = Vector3.BACK
var rng = RandomNumberGenerator.new()
var tiles: Array
var rooms: Dictionary
var objects: Dictionary
var spawns: Array
var links: Array
var failed: Array

func _pick(pool: Array):
	return pool[rng.randi_range(0,pool.size()-1)]

func _pop(pool: Array):
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

func _tile(p: Vector3, s: Vector2, kind: String) -> Dictionary:
	var t = {"pos":p, "size":s, "kind":kind, "id":tiles.size(), "seed":rng.randi(), "exits":[], "grade":Vector2.ZERO}
	tiles.append(t)
	return t

func _room(cell: Vector2i, kind: String, height = 0.0):
	var p = Vector3(cell.x*PITCH,height,cell.y*PITCH)
	var t = _tile(p,Vector2.ONE*(18.0 if kind=="boss" else 15.0),kind)
	t.cell = cell
	rooms[cell] = t

func _connect(a: Vector2i, b: Vector2i, kind = ""):
	var src = rooms[a]
	var dst = rooms[b]
	var dir = b-a
	var v = Vector3(dir.x,0,dir.y)
	var start = src.pos+v*src.size.x*.5
	var end = dst.pos-v*dst.size.x*.5
	var length = (end-start).dot(v)
	var rise = end.y-start.y
	var size = Vector2(length,ROUTE_WIDTH)
	if dir.x == 0: size = Vector2(ROUTE_WIDTH,length)
	if kind == "":
		kind = _pick(["ramp","stairs"]) if rise != 0 else "bridge"
	var path = _tile((start+end)*.5,size,kind)
	path.grade = Vector2(dir)*(rise/length)
	path.axis = dir
	path.src = src.id
	path.dst = dst.id
	src.exits.append(dir)
	dst.exits.append(-dir)
	links.append([src.id,path.id])
	links.append([path.id,dst.id])
	if kind == "secret":
		_object("wall",start-v*.5,"wall",{"normal":v})

func _object(kind: String, p: Vector3, id = "", attrs = {}):
	if id == "":
		id = kind+"_"+str(objects.size())
	var o = {"kind":kind,"pos":p,"used":false}
	o.merge(attrs)
	objects[id] = o

func _enemy(kind, p, id = ""):
	spawns.append({"kind":kind, "pos":p, "id":id if id!="" else "foe_"+str(spawns.size())})

func _platforms(cell: Vector2i, delta: Vector2i):
	var from = rooms[cell]
	var v = Vector3(delta.x,0,delta.y)
	from.exits.append(delta)
	var previous = from.id
	# 1.9 m clear gap, 0.6 m rise. Even a single base jump has 3.58 m of reach.
	for i in 3:
		var p = from.pos+v*(11.0+i*5.1)+UP*([.6,1.2,.75][i])
		var pad = _tile(p,Vector2.ONE*3.2,"platform")
		links.append([previous,pad.id])
		previous = pad.id
		if i == 2:
			_object("chest",p,"summit",{"group":"summit"})

func _free_neighbors(c: Vector2i, visited: Dictionary) -> Array:
	var available = []
	for step in DIR:
		var n = c+step
		if n.x < -7 or n.x > 1 or n.y < -1 or n.y > 7 or visited.has(n):
			continue
		available.append(n)
	return available

func _random_floor(flat = false):
	# Reserve the first fork and a lane which never requires an ability, a key or a kill.
	var cells = {ENTRY: -1,Vector2i.DOWN: ENTRY,Vector2i.LEFT: ENTRY}
	var boss_cell = Vector2i(-rng.randi_range(4,7),rng.randi_range(2,6))
	var current = Vector2i.LEFT
	while current != boss_cell:
		var last = current
		if current.x == boss_cell.x or (current.y < boss_cell.y and rng.randf()<.43):
			current += Vector2i.DOWN
		else:
			current += Vector2i.LEFT
		cells[current] = last
	var queue = [ENTRY,Vector2i.DOWN,Vector2i.LEFT]
	while cells.size() < ROOMS:
		if queue.is_empty():
			return false
		var c = _pick(queue)
		var available = _free_neighbors(c,cells)
		if available.is_empty():
			queue.erase(c)
		else:
			var child = _pick(available)
			cells[child] = c
			queue.append(child)
	var leaves = []
	var choices = []
	for c in cells:
		if c==boss_cell or c==ENTRY: continue
		choices.append(c)
		if not cells.values().has(c):
			leaves.append(c)
	var roles = {ENTRY:"entry", boss_cell:"boss"}
	if not flat and rng.randf()<.70 and not leaves.is_empty():
		var crypt = _pop(leaves)
		choices.erase(crypt)
		roles[crypt] = "hidden"
	for role in ["shop","forge","reward","altar"]:
		if role == "reward" and rng.randf()>.85: continue
		if role == "altar" and rng.randf()>.77: continue
		roles[_pop(choices)] = role
	for c in cells:
		var h = 1.5 if rng.randf()<.46 else 0.0
		if c==ENTRY: h=0.0
		if c==Vector2i.LEFT or c==Vector2i.DOWN: h=1.5
		if roles.get(c) == "hidden": h=rooms[cells[c]].pos.y
		_room(c,roles.get(c,"hall"),h)
	var balconies = []
	for c in cells:
		if c != ENTRY:
			_connect(cells[c],c,"secret" if roles.get(c)=="hidden" else ("stairs" if c==Vector2i.DOWN else ("ramp" if c==Vector2i.LEFT else "")))
		if roles.get(c) in ["hidden","boss"]: continue
		for step in DIR:
			var n = c+step
			if not cells.has(n):
				if not roles.has(c): balconies.append([c,step])
			elif rooms[c].id < rooms[n].id and cells[n]!=c and roles.get(n) not in ["hidden","boss"]:
				if rng.randf()<.34:
					_connect(c,n)
	if balconies.is_empty(): return false
	var balcony = _pick(balconies)
	_platforms(balcony[0],balcony[1])
	# Fixed unit mix, randomized habitat. Health and damage never depend on the hero.
	var pool = []
	var count = 0
	while not choices.is_empty():
		var cell = _pop(choices)
		var p = rooms[cell].pos
		if pool.is_empty(): pool = FOES.duplicate()
		if count%8==5:
			_enemy(ELITES[(count>>3)%2],p+Z)
		else:
			_enemy(_pop(pool),p+Z*rng.randf_range(-2,2))
			if count%3==1:
				_enemy(_pick(FOES),p+Vector3(3.7,0,-2.8))
		if count%3==0: _object("spike",p+Vector3(-1.65,0,2.8))
		count+=1
	return true

func _dress():
	for t in rooms.values():
		var p = t.pos
		match t.kind:
			"entry":
				_object("tablet",p+Vector3(2.7,0,1.35),"tablet")
			"boss":
				_enemy("boss",p,"boss")
				_object("portal",p+Z*3.4,"portal")
				_object("angel",p+Vector3(-4.2,0,-4.2),"angel")
				continue
			"shop","forge","altar":
				_object(t.kind,p,t.kind)
			"reward":
				for i in 3:
					_object("chest",p+X*(i-1)*2.9,"oath_"+str(i),{"group":"oath"})
			"hidden":
				_object("letter",p,"letter")
				_object("chest",p+Z*3,"vault",{"group":"vault"})
		for j in rng.randi_range(1,3):
			var corner = [X+Z,X-Z,-X-Z,-X+Z][j]
			var delta = corner*rng.randf_range(4.3,5.65)
			_object(_pick(["barrel","pot","crate"]),p+delta)

func generate(seed_value: int) -> Dictionary:
	failed = []
	for attempt in 5:
		rng.seed = seed_value+attempt*5791
		tiles = []
		spawns = []
		rooms = {}
		objects = {}
		links = []
		if attempt==4:
			rng.seed = 112403
			_random_floor(true)
		elif not _random_floor():
			failed.append(rng.seed)
			continue
		_dress()
		var boss = objects.portal.pos-Z*3.4
		var layout = {"version":VERSION, "tiles":tiles, "links":links, "spawns":spawns, "spawn":Vector3.ZERO, "boss":boss, "retries":failed.duplicate(), "fallback":attempt==4, "rng_state":rng.state}
		if valid(layout):
			return layout
		failed.append(rng.seed)
	push_error("Invalid fallback "+str(seed_value))
	return {}

static func valid(layout: Dictionary, speed = 5.0, jump = 8.0, gravity = 20.0) -> bool:
	var graph = {}
	var needed = ["entry","boss","shop","forge","platform","stairs","ramp"]
	for t in layout.tiles:
		graph[t.id] = []
		needed.erase(t.kind)
	if not needed.is_empty(): return false
	for link in layout.links:
		var a = layout.tiles[link[0]]
		var b = layout.tiles[link[1]]
		var d = (Vector2(a.pos.x,a.pos.z)-Vector2(b.pos.x,b.pos.z)).abs()
		var gap = d-(a.size+b.size)*.5
		var distance = maxf(gap.x,gap.y)
		if minf(gap.x,gap.y) > -2.0: return false
		if a.kind=="platform" or b.kind=="platform":
			var root = jump*jump-2*gravity*absf(a.pos.y-b.pos.y)
			if root < 0 or distance+1.0 > speed*(jump+sqrt(root))/gravity: return false
		else:
			if absf(distance)>.001 or maxf(a.grade.length(),b.grade.length()) > .43: return false
			var mid = a.pos.lerp(b.pos,a.size.x/(a.size.x+b.size.x) if gap.x>gap.y else a.size.y/(a.size.y+b.size.y))
			if absf(height(a,mid)-height(b,mid))>.01: return false
		graph[a.id].append(b.id)
		graph[b.id].append(a.id)
	var seen = {0:true}
	var q = [0]
	while not q.is_empty():
		for key in graph[q.pop_back()]:
			if not seen.has(key):
				seen[key] = true
				q.append(key)
	return seen.size()==layout.tiles.size()

static func height(tile, p: Vector3) -> float:
	return tile.pos.y + (p.x-tile.pos.x)*tile.grade.x + (p.z-tile.pos.z)*tile.grade.y
