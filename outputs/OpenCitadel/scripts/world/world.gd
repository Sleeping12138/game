extends Node3D
## Only the simulation calls tick(). No pause-sensitive timers in _process().
signal forest_quality_changed(tier: int)

const Castle = preload("res://scripts/world/castle.gd")
const Plan = preload("res://scripts/world/layout.gd")
const Props = preload("res://scripts/world/props.gd")
const WaterRenderer = preload("res://systems/water/water_manager.gd")
const ForestWater = preload("res://systems/water/presets/dark_forest_water.tres")
const Quality = preload("res://scripts/environment/quality.gd")
const ARENA_HALF := Plan.Forest.ARENA_HALF
const FALL_DAMAGE = 12.0
const BIN = 8.0
const PADDING := 8.0
# Canopy and distant shores are visible beyond the map-reveal distance.
const FOREST_DRAW_DISTANCE := 38.
const EMPTY: Array = []

var run
var _landscape
var water_renderer: WaterRenderer
var _sight := 21.2
var relief:Dictionary
var _detail:=27.
var _span:=8.
var _horizon:={}
var _horizon_visible:={}
var _horizon_center:=Vector3.INF
var _groups:={}
var _tier:int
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
var _last = Vector3.INF
var _last_count = 0
var _last_angel = false
var _last_win := false
var _boundary: Node3D
var _last_secret = false
var _sweep = 0.0
var _flames: Array = []

func trial():
	Castle.trial(self)

func setup(state, camera: Camera3D = null, observer: CharacterBody3D = null):
	run = state
	d = state.d
	if d.layout.is_empty():
		var plan = Plan.new()
		d.layout = plan.generate(d.seed+(d.get("floor",1)-1)*65537,null,d.get("nightmare",false))
		d.objects = plan.objects
		d.pos = d.layout.spawn
		d.safe_pos = d.pos
		d.face = Vector3(-1,0,1).normalized()
		if not d.layout.retries.is_empty():
			push_warning("World generation retries: "+str(d.layout.retries))
	if d.layout.get("open_field",false):
		if d.layout.get("version",0) in [4,5]:
			Plan.Watershed.new().upgrade(d)
		var roster:Array=d.layout.get("spawns",[])
		if not d.boss_dead and roster.is_empty() and d.enemies.is_empty():
			# A fresh dictionary also invalidates the immutable v7 save cache.
			d.layout=d.layout.duplicate()
			Plan.Forest.new().populate(d.layout,d.objects,false,d.pos)
		elif not roster.is_empty() and roster.back().kind=="morgas" \
				and roster.size()<=Plan.Forest.FIELD_COUNT and d.layout.get("forest_target",0)<Plan.Forest.FIELD_COUNT:
			# Count seats, not survivors. Never refill a kill on load, even if
			# the original map was too crowded for the entire new population.
			d.layout=d.layout.duplicate()
			d.layout.forest_target=Plan.Forest.FIELD_COUNT
			Plan.Forest.new().reinforce(d.layout,d.objects,d.pos,d.enemies)
		_landscape=preload("res://scripts/world/field_paint.gd").new(d.layout.tiles[0].phase,Quality.read(run.settings))
		_landscape.shrine=d.layout.boss
		_boundary=Node3D.new()
		_boundary.name="ShrineBoundary"
		_boundary.position=d.layout.boss
		Props.boundary(_boundary,ARENA_HALF)
		add_child(_boundary)
	relief=d.layout.get("terrain",{})
	_tier=Quality.read(run.settings)
	# Prepare the view before the water mirror copies the camera environment.
	if _landscape: forest_quality_changed.emit(_tier)
	# Pre-v7 saves have no rendered beds under their wet cells. Keep their
	# original material, also used by the standalone geometry tools.
	if _landscape and not relief.is_empty() and camera and observer:
		water_renderer=WaterRenderer.new()
		water_renderer.name="ForestWater"
		add_child(water_renderer)
		water_renderer.setup(d.layout.tiles,camera,ForestWater,PackedVector3Array(),_tier)
		_landscape.water.renderer=water_renderer
		water_renderer.track(observer)
		var soil: ShaderMaterial = _landscape.plane.material
		soil.set_shader_parameter("distant_shallow",ForestWater.shallow_color)
		soil.set_shader_parameter("distant_middle",ForestWater.middle_color)
		soil.set_shader_parameter("distant_deep",ForestWater.deep_color)
	_detail=FOREST_DRAW_DISTANCE if not relief.is_empty() else 27.
	_span=relief.get("chunk_size",8.)
	for t in d.layout.tiles:
		if not relief.is_empty() and t.has("cell"):
			var key=(Vector2(t.cell)*8./_span).floor()
			_groups[t.id]=key*_span+Vector2.ONE*(_span*.5-4.)
		var v = Vector3(t.size.x*.5+.01,0,t.size.y*.5+.01)
		var first = _bucket(t.pos-v)
		var last = _bucket(t.pos+v)
		for x in range(first.x,last.x+1):
			for y in range(first.y,last.y+1):
				var k = Vector2i(x,y)
				if not _bins.has(k): _bins[k] = []
				_bins[k].append(t)
	# Seat the master after the terrain exists, for new maps and saved maps alike.
	# The far side of the spawn seal is level and clear; leave combat zones intact.
	if _landscape and not d.objects.has("master"):
		var at: Vector3 = d.layout.spawn + Vector3(-2.7, 0.0, -1.35)
		at.y = ground(at)
		d.objects.master = {"kind":"master", "pos":at, "used":false}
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
	if o.kind=="portal": return d.boss_dead
	return o.kind!="angel" or d.angel

func is_safe(p: Vector3) -> bool:
	for center in _safe:
		if Vector2(p.x-center.x,p.z-center.z).length_squared() <= 17.64:
			return true
	return false

func in_arena(p: Vector3) -> bool:
	var v = p-d.layout.boss
	return maxf(absf(v.x),absf(v.z))<=ARENA_HALF

func spikes() -> Array[Vector3]:
	return _spikes

func _stream_distance(t:Dictionary,p:Vector3) -> float:
	if _span==8. or not _groups.has(t.id):return _distance(t,p)
	var delta:Vector2=(_groups[t.id]-Vector2(p.x,p.z)).abs()
	return maxf(delta.x,delta.y)-_span*.5

# Looking downhill can project the valley floor several parcels past the
# streaming radius. Reuse the exact rim here, without collision, props,
# encounters or live vegetation. This pass never reveals the tactical map.
func update_horizon(p:Vector3,offset:Vector3):
	# Intersect the view ray with valley level. Turning in place can move this
	# point far outside the last terrain sweep without moving the player.
	var valley:=p-offset*(maxf(0.,p.y)/offset.y)
	if valley.distance_squared_to(_horizon_center)<9.: return
	_horizon_center=valley
	var shown:={}
	# From low ground the nearest ridges can enter the corners during a turn.
	# They are already in the local streaming window.
	if not relief.is_empty():
		var candidates:Array=d.layout.tiles if p.y>1. else _tile_window
		for t in candidates:
			if t.kind=="hidden" or _distance(t,valley)>29. or _distance(t,p)<_sight:continue
			if _tiles.has(t.id) and _tiles[t.id].visible:continue
			if not _horizon.has(t.id):
				var proxy:=Node3D.new()
				proxy.position=t.pos
				if t.has("surface"):
					var simplified:Dictionary=t.duplicate()
					var y:PackedFloat32Array=t.surface.duplicate()
					for j in 100:
						if t.depth[j]>0.:y[j]=t.levels[j]
					simplified.surface=y
					_landscape.Terraces.new().paint(proxy,simplified,_landscape.plane.material,true)
				elif t.has("axis"):
					_landscape.build(proxy,t,Castle.Build.VISUAL)
				else:
					var plane:=MeshInstance3D.new()
					plane.mesh=_landscape.plane
					proxy.add_child(plane)
				if water_renderer: _exclude_ground(proxy)
				add_child(proxy)
				_horizon[t.id]=proxy
			_horizon[t.id].visible=true
			shown[t.id]=true
	for id in _horizon_visible:
		if not shown.has(id):_horizon[id].visible=false
	_horizon_visible=shown

func _window(p: Vector3):
	_window_center = p
	_tile_window.clear()
	_prop_window.clear()
	_safe.clear()
	for t in d.layout.tiles:
		if _stream_distance(t,p) <= maxf(27.,_detail) + PADDING:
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

# Terrain seen from below hides the mirrored scene. The reflection uses
# only exposed banks, leaving the real ground, grass and far proxies in view.
static func _exclude_ground(node: Node3D):
	for mesh in node.get_children():
		if mesh is VisualInstance3D and (mesh.name == &"Grass" or mesh.is_in_group("terrain_surface")):
			mesh.layers=2

func _build(node,t,mode,stage=false):
	if t.get("field",false):
		_landscape.build(node,t,mode)
		if water_renderer and mode!=Castle.Build.COLLISION: _exclude_ground(node)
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
	_last_win = d.boss_dead
	_last_secret = d.objects.get("wall",{}).get("used",false)
	_flames.clear()
	_near.clear()
	_prewarm.clear()
	if _landscape:
		# Keep fog-of-war discovery independent of the forest render distance.
		var view=get_viewport().get_visible_rect().size
		_sight=clampf((8.*view.x/maxf(view.y,1.)+13.9)*.707107+1.25,21.2,26.6)
	for t in _tile_window:
		var dist := _distance(t,p)
		var reveal := _sight if _landscape else (8.1 if t.has("axis") else 5.3)
		if dist<reveal and (_last_secret or (t.kind!="hidden" and t.kind!="secret")):
			d.seen[t.id] = true
		var stream:=_stream_distance(t,p)
		var show_tile: bool = dist<=((_sight+.4) if _landscape else 24.0) and d.seen.has(t.id)
		if not relief.is_empty() and t.kind!="hidden":
			show_tile=stream<=_detail
		var node: Node3D = _tiles.get(t.id)
		if not node:
			if stream > 27.0 and not show_tile: continue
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
			_flames.append_array(node.get_meta("flames",EMPTY))
	_horizon_center=Vector3.INF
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

func set_environment_quality(tier: int):
	if _landscape:
		_tier=tier
		forest_quality_changed.emit(tier)
		if water_renderer and water_renderer.quality!=tier: water_renderer.quality=tier
		_landscape.set_quality(tier)
		_landscape.tick(d.elapsed,d.pos)

func _animate(p: Vector3):
	if _boundary: _boundary.visible=d.locked and not d.boss_dead
	if water_renderer: water_renderer.sync(d.elapsed)
	if _landscape: _landscape.tick(d.elapsed,p)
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
		elif o.kind=="loot":
			# Keep loot on the same horizontal spot, visibly afloat even in deep pools.
			var water:float=_landscape.water.level_at(o.pos) if not relief.is_empty() else Plan.Watershed.WATER
			n.position.y = maxf(o.pos.y,water+.10) + .11*sin(d.elapsed*3.)
			n.rotation.y = d.elapsed
		elif o.kind=="master" and n.visible:
			n.get_node("WarriorMaster").pose(d.elapsed,p-o.pos,d.get("skills",EMPTY).size())
		elif o.kind=="shop" and n.visible:
			n.get_node("TravelingMerchant").pose(d.elapsed,p-o.pos)
		elif o.kind=="portal":
			n.get_node("Core").rotation.z = d.elapsed*.8
	for lamp in _flames:
		var phase = d.elapsed*4.8 + lamp.global_position.x*1.7+lamp.global_position.z
		lamp.light_energy = 2.84+.46*sin(phase)+.21*cos(phase*2.6)
		var sparks = lamp.get_child(0)
		sparks.position = Vector3(.085*sin(phase),fposmod(phase*.23,.78),.075*cos(phase))

func tick(dt: float, player: CharacterBody3D):
	var p = player.global_position
	if p.y < -4.5:
		if d.locked and not in_arena(d.safe_pos):
			d.safe_pos=d.layout.boss+Vector3.RIGHT*4.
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
	if _sweep>.35 or p.distance_squared_to(_last)>.22 or _last_count!=d.objects.size() or _last_angel!=d.angel or _last_win!=d.boss_dead or _last_secret!=d.objects.get("wall",{}).get("used",false):
		_sweep = 0
		_refresh(p)
	elif _staged_id >= 0:
		_complete_stage()
	elif not _prewarm.is_empty():
		# At most one hidden floor or wall pass between visibility sweeps.
		_paint(_prewarm.pop_front(),true)
	_animate(p)
