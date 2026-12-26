extends RefCounted
## Deterministic ground plan. The complete module list is persisted, including heights,
## walkable footprints, object identities and decoration seeds. Loot uses another stream.
const Watershed = preload("res://scripts/world/watershed.gd")
const Settings=preload("res://scripts/world/terrain_settings.gd")
const Highlands=preload("res://scripts/world/highlands.gd")
const Forest = preload("res://scripts/world/forest_spawns.gd")
const Statues = preload("res://scripts/world/statue_sites.gd")
const VERSION = 7
var config:Dictionary
const OpenLand = preload("res://scripts/world/open_land.gd")
const Z = Vector3.BACK
var rng = RandomNumberGenerator.new()
var tiles: Array
var rooms: Dictionary
var objects: Dictionary
var links: Array
var failed: Array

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

func _random_floor(flat = false):
	return OpenLand.new().build(self,flat)

func _dress():
	for t in rooms.values():
		var p = t.pos
		match t.kind:
			"entry":
				_object("tablet",p+Vector3(2.7,0,1.35),"tablet")
			"boss":
				_object("portal",p+Z*3.4,"portal")
				_object("angel",p+Vector3(-4.2,0,-4.2),"angel")
				continue
			"shop","forge","altar":
				_object(t.kind,p,t.kind)
			"reward":
				# Keep the optional clearing on its seeded route. The remaining
				# chests get their own sites once the terrain and camps are known.
				_object("chest",p,"oath_1",{"group":"oath_1"})
			"hidden":
				_object("letter",p,"letter")
				_object("chest",p+t.normal*2.4,"vault",{"group":"vault"})

func generate(seed_value: int, options=null, nightmare:=true, first_floor:=true) -> Dictionary:
	var resource=options if options!=null else Settings.preset(int(ProjectSettings.get_setting("terrain/preset",4)))
	config=resource.values()
	if config.world_seed>0:seed_value=config.world_seed
	config.world_seed=seed_value
	failed = []
	for attempt in 5:
		rng.seed = seed_value+attempt*5791
		tiles = []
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
		var layout = {"version":VERSION, "open_field":true, "tiles":tiles, "links":links, "spawns":[], "spawn":Vector3.ZERO, "boss":boss, "retries":failed.duplicate(), "fallback":attempt==4, "rng_state":rng.state}
		if valid(layout):
			var basin=Watershed.new()
			basin.river_width=config.river_width
			basin.lake_density=config.lake_density
			basin.area_factor=Settings.area_factor(config)
			basin.apply(layout,objects)
			var forest:Forest
			var terrain:=Highlands.new()
			if terrain.build(layout,objects,config):
				forest=_place_encounters(layout,nightmare)
			if forest:
				# Only actual trees survive as obstacles in the playable layout.
				for tile in tiles:
					if tile.has("block") and not tile.has("prop"):
						tile.erase("block")
				if first_floor:
					# Search the actual forest, not the invisible placeholders that
					# maintain the old spawn stream. Carry over reserved paths.
					var clearings:=Forest.new()
					clearings._survey(layout,objects,true)
					clearings._flood(Highlands.at(layout.spawn))
					clearings.reserved=forest.reserved
					forest=clearings
					Statues.scatter(forest,layout,objects,terrain)
				forest.finish_groves(layout)
				preload("res://scripts/world/boss_arena.gd").clear_forest(layout)
				return layout
		failed.append(rng.seed)
	push_error("Invalid fallback "+str(seed_value))
	return {}

# Preserve the sparse pass and its random stream on every existing success.
# Only a complete plan may commit camps, guarded chests or fog to the map.
func _place_encounters(layout:Dictionary,nightmare:bool) -> Forest:
	for dense in [false,true]:
		var forest:=Forest.new(dense)
		var draft:=layout.duplicate()
		var props:=objects.duplicate()
		if forest.populate(draft,props,true,Vector3.INF,nightmare):
			layout.merge(draft,true)
			objects=props
			return forest
	return null

# Loaded v7 layouts may already be cached for saving. Copy only the changed
# parcels and their containers, leaving biome, terrain and gameplay data intact.
static func without_field_columns(layout:Dictionary) -> Dictionary:
	var result:=layout
	for i in layout.tiles.size():
		var tile:Dictionary=layout.tiles[i]
		if tile.get("prop","")!="ruin":continue
		if is_same(result,layout):
			result=layout.duplicate()
			result.tiles=layout.tiles.duplicate()
		var cleared:=tile.duplicate()
		cleared.erase("prop")
		cleared.erase("block")
		result.tiles[i]=cleared
	return result

static func valid(layout: Dictionary, speed = 5.0, jump = 8.0, gravity = 20.0) -> bool:
	if layout.has("terrain"):return layout.validation.ok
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
	if tile.has("ground"):
		return tile.ground[clampi(floori(p.z-tile.pos.z)+5,0,9)*10+clampi(floori(p.x-tile.pos.x)+5,0,9)]
	if tile.has("heights"): return Watershed.floor_at(tile,p)
	return tile.pos.y + (p.x-tile.pos.x)*tile.grade.x + (p.z-tile.pos.z)*tile.grade.y
