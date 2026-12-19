extends RefCounted
## Deterministic ground plan. The complete module list is persisted, including heights,
## walkable footprints, object identities and decoration seeds. Loot uses another stream.
const VERSION = 4
const OpenLand = preload("res://scripts/world/open_land.gd")
const FOES = ["slime", "guard", "archer", "bat", "mushroom"]
const ELITES = ["knight", "mage"]
const X = Vector3.RIGHT
const Z = Vector3.BACK
var rng = RandomNumberGenerator.new()
var tiles: Array
var rooms: Dictionary
var objects: Dictionary
var spawns: Array
var links: Array
var failed: Array

func _pop(pool: Array):
	return pool.pop_at(rng.randi_range(0,pool.size()-1))

func _tile(p: Vector3, s: Vector2, kind: String) -> Dictionary:
	var t = {"pos":p, "size":s, "kind":kind, "id":tiles.size(), "seed":rng.randi(), "exits":[], "grade":Vector2.ZERO}
	tiles.append(t)
	return t

func _object(kind: String, p: Vector3, id = "", attrs = {}):
	if id == "":
		id = kind+"_"+str(objects.size())
	var o = {"kind":kind,"pos":p,"used":false}
	o.merge(attrs)
	objects[id] = o

func _enemy(kind, p, id = ""):
	spawns.append({"kind":kind, "pos":p, "id":id if id!="" else "foe_"+str(spawns.size())})

func _random_floor(flat = false):
	return OpenLand.new().build(self,flat)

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
				_object("chest",p+t.normal*2.4,"vault",{"group":"vault"})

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
		var layout = {"version":VERSION, "open_field":true, "tiles":tiles, "links":links, "spawns":spawns, "spawn":Vector3.ZERO, "boss":boss, "retries":failed.duplicate(), "fallback":attempt==4, "rng_state":rng.state}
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
