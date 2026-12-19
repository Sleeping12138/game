extends Node3D
## Only the simulation calls tick(). No pause-sensitive timers in _process().
const Castle = preload("res://scripts/world/castle.gd")
const Plan = preload("res://scripts/world/layout.gd")
const Props = preload("res://scripts/world/props.gd")
const FALL_DAMAGE = 12.0
const ARENA_LIMIT = 8.55
const CAMERA = Vector3(.5572,.6157,-.5572)
const BIN = 8.0
const PADDING := 8.0
const EMPTY: Array = []

var run
var _landscape
var _sight := 21.2
var d: Dictionary
var _bins = {}
var _tiles = {}
var _unpainted: Dictionary = {}
var _prewarm: Array[Dictionary] = []
var _staged_id := -1
var _finish_room: Callable
# Keep a padded window so the much more frequent visibility sweeps only visit
# nearby modules. Loot ids can be reused at a new position, so always retest them.
var _window_center := Vector3.INF
var _tile_window: Array[Dictionary] = []
var _prop_window: Array = []
var _near = []
var _props = {}
var _spikes: Array[Vector3] = []
var _safe = []
var _barrier: Node3D
var _last = Vector3.INF
var _last_count = 0
var _last_angel = false
var _last_secret = false
var _sweep = 0.0
var _occlude: Array = []
var _flames: Array = []

func trial():
	Castle.trial(self)

func setup(state):
	run = state
	d = state.d
	if d.layout.is_empty():
		var plan = Plan.new()
		d.layout = plan.generate(d.seed+(d.get("floor",1)-1)*65537)
		d.objects = plan.objects
		d.pos = d.layout.spawn
		d.safe_pos = d.pos
		d.face = Vector3(-1,0,1).normalized()
		if not d.layout.retries.is_empty():
			push_warning("World generation retries: "+str(d.layout.retries))
	if d.layout.get("open_field",false):
		_landscape=preload("res://scripts/world/field_paint.gd").new(d.layout.tiles[0].phase)
	for t in d.layout.tiles:
		var v = Vector3(t.size.x*.5+.01,0,t.size.y*.5+.01)
		var first = _bucket(t.pos-v)
		var last = _bucket(t.pos+v)
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var k = Vector2i(x,y)
				if not _bins.has(k): _bins[k] = []
				_bins[k].append(t)
	_barrier = Node3D.new()
	_barrier.position = d.layout.boss
	add_child(_barrier)
	Props.barrier(_barrier)
	_barrier.visible = d.locked
	_refresh(d.pos)
	_animate(d.pos)

static func _bucket(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/BIN),floori(p.z/BIN))

static func _distance(t: Dictionary, p: Vector3) -> float:
	var center: Vector3 = t.pos
	var size: Vector2 = t.size
	return maxf(absf(p.x-center.x)-size.x*.5,absf(p.z-center.z)-size.y*.5)

func ground(p: Vector3) -> float:
	for t in _bins.get(_bucket(p),EMPTY):
		if _distance(t,p)<=.001: return Plan.height(t,p)
	return -99.

func visible_at(p: Vector3) -> bool:
	for t in _bins.get(_bucket(p),EMPTY):
		if d.seen.has(t.id) and _distance(t,p)<=.01: return true
	return false

func active(o: Dictionary) -> bool:
	if o.used: return false
	match o.kind:
		"portal": return d.boss_dead
		"angel": return d.angel
	return true

func is_safe(p: Vector3) -> bool:
	for center in _safe:
		if Vector2(p.x-center.x,p.z-center.z).length_squared() <= 17.64:
			return true
	return false

func in_arena(p: Vector3) -> bool:
	var v = p-d.layout.boss
	return maxf(absf(v.x),absf(v.z))<=8.8

func spikes() -> Array[Vector3]:
	return _spikes

func _window(p: Vector3):
	_window_center = p
	_tile_window.clear()
	_prop_window.clear()
	_safe.clear()
	for t in d.layout.tiles:
		if _distance(t,p) <= 27.0 + PADDING:
			_tile_window.append(t)
		elif _tiles.has(t.id):
			_tiles[t.id].visible = false
	for id in d.objects:
		var o: Dictionary = d.objects[id]
		if o.kind=="shop" or o.kind=="forge" or (o.kind=="angel" and d.angel):
			_safe.append(o.pos)
		if o.kind=="loot" or o.pos.distance_squared_to(p)<=(30+PADDING)*(30+PADDING):
			_prop_window.append(id)
		elif _props.has(id):
			_props[id].visible = false

func _complete_stage():
	_finish_room.call()
	_finish_room = Callable()
	_unpainted.erase(_staged_id)
	_staged_id = -1

func _build(node,t,mode,stage=false):
	if t.get("field",false):
		_landscape.build(node,t,mode)
		return Callable()
	return Castle.build(node,t,mode,stage)

func _paint(t: Dictionary, stage := false):
	if _staged_id == t.id:
		_complete_stage()
		return
	var remainder:Callable = _build(_tiles[t.id],t,Castle.Build.VISUAL,stage)
	if remainder.is_valid():
		_staged_id = t.id
		_finish_room = remainder
	else:
		_unpainted.erase(t.id)

func _refresh(p: Vector3):
	if p.distance_squared_to(_window_center) >= PADDING*PADDING or _last_count!=d.objects.size() or _last_angel!=d.angel:
		_window(p)
	_last = p
	_last_count = d.objects.size()
	_last_angel = d.angel
	_last_secret = d.objects.get("wall",{}).get("used",false)
	_occlude.clear()
	_flames.clear()
	_near.clear()
	_prewarm.clear()
	if _landscape:
		# Include the furthest orthographic screen corner, camera lag and shake.
		var view=get_viewport().get_visible_rect().size
		_sight=clampf((8.*view.x/maxf(view.y,1.)+13.9)*.707107+1.25,21.2,26.6)
	for t in _tile_window:
		var dist := _distance(t,p)
		var reveal := _sight if _landscape else (8.1 if t.has("axis") else 5.3)
		if dist<reveal and (_last_secret or (t.kind!="hidden" and t.kind!="secret")):
			d.seen[t.id] = true
		var show_tile: bool = dist<=((_sight+.4) if _landscape else 24.0) and d.seen.has(t.id)
		var node: Node3D = _tiles.get(t.id)
		if not node:
			if dist > 27.0: continue
			node = Node3D.new()
			node.name = "Tile"+str(t.id)
			node.position = t.pos
			node.visible = show_tile
			# Physics is always complete at the original activation distance. Only
			# invisible meshes and lights may be postponed. Build off-tree first.
			_build(node,t,Castle.Build.FULL if show_tile else Castle.Build.COLLISION)
			if not show_tile: _unpainted[t.id] = true
			add_child(node)
			_tiles[t.id] = node
		elif show_tile and _unpainted.has(t.id):
			# A teleport, load, or wall break must never expose an unfinished room.
			_paint(t)
		if not show_tile and _staged_id != t.id and _unpainted.has(t.id):
			if dist<reveal+7.0 or (dist<=27.0 and d.seen.has(t.id)):
				_prewarm.append(t)
		node.visible = show_tile
		if dist<10 and show_tile:
			_occlude.append_array(node.get_meta("occluders",EMPTY))
			_flames.append_array(node.get_meta("flames",EMPTY))
	for id in _prop_window:
		var o: Dictionary = d.objects[id]
		if o.pos.distance_squared_to(p)>30*30:
			if _props.has(id): _props[id].visible = false
			continue
		var node: Node3D = _props.get(id)
		if not node and active(o):
			node = Node3D.new()
			node.position = o.pos
			Props.build(node,o)
			add_child(node)
			_props[id] = node
		if node:
			node.visible = visible_at(o.pos)
			_near.append(id)

func _animate(p: Vector3):
	_spikes.clear()
	for id in _near:
		var n: Node3D = _props.get(id)
		if not n: continue
		var o = d.objects.get(id)
		if not o or not active(o):
			n.queue_free()
			_props.erase(id)
			continue
		if o.kind=="spike":
			var phase = fposmod(d.elapsed+absf(o.pos.z+o.pos.x)*.03,2.8)
			if phase>=1.85: _spikes.append(o.pos)
			n.get_node("Thorns").position.y = clampf((phase-1.78)*14.,0.,1.)*.75-.75
			n.get_node("Warning").visible = phase>=1.0 and phase<1.85
		elif o.kind=="wall":
			# Cut away only the upper masonry along the player's view ray.
			var delta = o.pos-p
			var distance = delta.dot(o.normal)/CAMERA.dot(o.normal)
			var side = o.normal.cross(Vector3.UP)
			var obstructed = distance>0 and distance<5.3 and absf((delta-distance*CAMERA).dot(side))<3.65
			n.get_node("High").visible = not obstructed
		elif o.kind=="loot":
			n.position.y = o.pos.y + .11*sin(d.elapsed*3.)
			n.rotation.y = d.elapsed
		elif o.kind=="portal":
			n.get_node("Core").rotation.z = d.elapsed*.8
	for lamp in _flames:
		var phase = d.elapsed*4.8 + lamp.global_position.x*1.7+lamp.global_position.z
		lamp.light_energy = 2.84+.46*sin(phase)+.21*cos(phase*2.6)
		var sparks = lamp.get_child(0)
		sparks.position = Vector3(.085*sin(phase),fposmod(phase*.23,.78),.075*cos(phase))
	for node in _occlude:
		var dv = node.global_position-(p+Vector3.UP*.85)
		var depth = dv.dot(CAMERA)
		node.visible = depth<=0 or (dv-depth*CAMERA).length_squared()>node.get_meta("radius2",4.0)

func tick(dt: float, player: CharacterBody3D):
	var p = player.global_position
	var q = p-d.layout.boss
	if not d.locked and not d.boss_dead and maxf(absf(q.x),absf(q.z))<7.9:
		d.locked = true
		d.flawless = true
		d.safe_pos = d.layout.boss+Vector3(clampf(q.x,-7,7),.05,clampf(q.z,-7,7))
	_barrier.visible = d.locked
	if d.locked:
		p.x = d.layout.boss.x+clampf(q.x,-ARENA_LIMIT,ARENA_LIMIT)
		p.z = d.layout.boss.z+clampf(q.z,-ARENA_LIMIT,ARENA_LIMIT)
		player.global_position = p
	if p.y < -4.5:
		if d.locked and not in_arena(d.safe_pos): d.safe_pos = d.layout.boss+Vector3(4,0,0)
		p = d.safe_pos + Vector3.UP*.08
		player.global_position = p
		player.velocity = Vector3.ZERO
		run.hurt(FALL_DAMAGE,true)
	elif player.is_on_floor() and absf(ground(p)-p.y)<.17:
		for t in _bins.get(_bucket(p),EMPTY):
			if _distance(t,p)<-.6 and t.grade==Vector2.ZERO:
				d.safe_pos = p
				break
	_sweep += dt
	if _sweep>.35 or p.distance_squared_to(_last)>.22 or _last_count!=d.objects.size() or _last_angel!=d.angel or _last_secret!=d.objects.get("wall",{}).get("used",false):
		_sweep = 0
		_refresh(p)
	elif _staged_id >= 0:
		_complete_stage()
	elif not _prewarm.is_empty():
		# At most one hidden floor or wall pass between visibility sweeps.
		_paint(_prewarm.pop_front(),true)
	_animate(p)
