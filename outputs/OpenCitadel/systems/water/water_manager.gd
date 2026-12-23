extends Node3D
## One visual water field per world. Add at world origin, then setup() once.
## Source parcels are immutable. No controller binding, collision, saves or RNG.
const Config = preload("res://systems/water/water_config.gd")
const Geometry = preload("res://systems/water/water_geometry.gd")
const Simulation = preload("res://systems/water/water_simulation.gd")
const Reflection = preload("res://systems/water/water_reflection.gd")
const Interaction = preload("res://systems/water/water_interaction.gd")
const ShaderSource = preload("res://systems/water/shaders/water.gdshader")
const ATTRIBUTES := [&"shallow_color",&"middle_color",&"deep_color",&"abyss_color",&"opacity",
	&"wave_amplitude",&"wave_speed",&"wave_frequency",&"flow_direction",&"flow_speed",
	&"foam_width",&"foam_density",&"foam_color",&"reflection_strength"]
var config: Config
var surface := ShaderMaterial.new()
var effects := Interaction.new()
var simulation: Simulation
var mirror: Reflection
var quality := 2:
	set(value):
		quality = clampi(value,0,2)
		if config: _configure()
var reflections := true:
	set(value):
		reflections = value
		if mirror and not value: mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
var foam := true:
	set(value):
		foam = value
		_scan_in = 0.
var interactions := true:
	set(value):
		interactions = value
		if config: _clear()

var _camera: Camera3D
var _tiles: Dictionary[Vector2i,Dictionary] = {}
var _bounds: Dictionary[MeshInstance3D,AABB] = {}
var _probes: Dictionary[Vector2i,PackedVector3Array] = {}
const STEPS := 3
var _phase := 0.
var _streamed := false
var _dirty := true
var _warm := false
var _pending := 0.
var _last_frame := -1
var _last_focus := Vector2.INF
var _obstacles := PackedVector3Array()
var _rocks_by_cell: Dictionary[Vector2i,PackedVector3Array] = {}
var _seconds := 0.
var _size := 0
var _hz := 0
var _width := 0
var _visible_tiles := 0
var _near_water := false
var _scan_in := 0.
var _centre_y := 0.

# A live world supplies a quality setting and builds meshes lazily on the
# owning parcel. The standalone preview still constructs its whole diorama.
func setup(tiles: Array, camera: Camera3D, preset: Config, rocks := PackedVector3Array(), game_quality := -1):
	_streamed = game_quality >= 0
	_camera = camera
	config = preset
	_obstacles = rocks
	for circle in rocks: register_rock(Vector3(circle.x,0.,circle.y),circle.z)
	surface.shader = ShaderSource
	for key in ATTRIBUTES: surface.set_shader_parameter(key,config.get(key))
	if not tiles.is_empty(): _phase = tiles[0].get("phase",0.)
	surface.set_shader_parameter("phase",_phase)
	var falls := PackedVector3Array()
	for t in Geometry.with_currents(tiles):
		if not t.has("depth") or not Geometry.has_water(t.depth): continue
		_tiles[Vector2i(roundi(t.pos.x/8.),roundi(t.pos.z/8.))] = t
		for z in 8:
			for x in 8:
				var i := 11+x+10*z
				if Geometry.impact_at(t,i) > .8:
					falls.append(Vector3(t.pos.x+x-3.5,Geometry.level_at(t,i,config.height_offset),t.pos.z+z-3.5))
		if not _streamed: build_tile(self,t)
	add_child(effects)
	effects.setup(surface,config,falls)
	mirror = Reflection.new()
	add_child(mirror)
	mirror.setup(camera,surface,[] if _streamed else _tiles.values(),config.height_offset)
	if _streamed: quality = game_quality
	else: quality = mini(config.mobile_quality,config.quality) if OS.has_feature("mobile") else config.quality
	visibility_changed.connect(_clear)

func build_tile(parent: Node3D, parcel: Dictionary):
	var key := Vector2i(roundi(parcel.pos.x/8.),roundi(parcel.pos.z/8.))
	if not _tiles.has(key): return
	var t := _tiles[key]
	var probes := PackedVector3Array()
	if _streamed: probes.resize(64*(STEPS+1)*(STEPS+1))
	var node := Geometry.build(t,surface,STEPS,config.height_offset,_obstacles,probes)
	if not node: return
	if _streamed:
		node.name = "Water"
		_probes[key] = probes
		mirror.add_banks(parent,[t],config.height_offset,t.pos)
	else:
		node.position = t.pos
	node.layers = 4
	var box := node.get_aabb().grow(.13)
	box.position += t.pos
	_bounds[node] = box
	node.tree_exiting.connect(_release.bind(node,key),CONNECT_ONE_SHOT)
	parent.add_child(node)
	_scan_in = 0.

func _release(node: MeshInstance3D, key: Vector2i):
	_bounds.erase(node)
	_probes.erase(key)
	_scan_in = 0.

# Match the three wind waves and mesh triangles. The local GPU disturbance
# stays visual and never feeds back into the swimmer, float probes or AI.
func _vertex_y(p: Vector2, sample: Vector3, t: float, amp: float) -> float:
	p *= config.wave_frequency
	var a := p.dot(Vector2(1.31,.83))-t*6.2832/4.2+_phase
	var b := p.dot(Vector2(-1.69,2.46))-t*6.2832/2.9+1.3
	var c := p.dot(Vector2(.77,-4.24))-t*3.47+_phase*.3
	var power := amp*(.83+.46*sample.z*config.flow_speed)
	return sample.x+clampf(power*(sin(a)+.4*sin(b)+.22*sin(c)),-.12,.12)*sample.y

func wave_height(at: Vector3, level: float) -> float:
	var x := floori(at.x)+4
	var z := floori(at.z)+4
	var key := Vector2i(x>>3,z>>3)
	if not _probes.has(key): return level
	var data := _probes[key]
	var cell := (z&7)*8+(x&7)
	const STRIDE := STEPS+1
	var p := Vector2(at.x,at.z)
	var metre := p.floor()
	var u := (p-metre)*STEPS
	var v := u.floor().min(Vector2(STEPS-1,STEPS-1))
	var f := u-v
	var side := 1
	if f.x+f.y>1.:
		v += Vector2.ONE
		f = Vector2.ONE-f
		side = -1
	var start := (cell*STRIDE+int(v.y))*STRIDE+int(v.x)
	if _tiles[key].depth[_cell(p)] <= 0.: return level
	var t := _seconds*config.wave_speed
	var amp := config.wave_amplitude*(.78+.22*sin(t*.19)+.10*sin(t*.71+1.))
	var q := metre+v/STEPS
	return (1.-f.x-f.y)*_vertex_y(q,data[start],t,amp) + \
		f.x*_vertex_y(q+Vector2.RIGHT*side/STEPS,data[start+side],t,amp) + \
		f.y*_vertex_y(q+Vector2.DOWN*side/STEPS,data[start+side*STRIDE],t,amp)

func track_enemy(node: Node):
	if node is CharacterBody3D: track(node)

func track(actor: Node3D):
	effects.track(actor)

func untrack(actor: Node3D):
	effects.untrack(actor)

func _clear():
	mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	effects.mist(Vector2.ZERO,null)
	effects.reset()
	if simulation: simulation.reset()
	_scan_in = 0.

func _configure():
	_dirty = true
	_scan_in = 0.
	surface.set_shader_parameter("quality",quality)
	surface.set_shader_parameter("sim_on",false)
	effects.set_quality(quality)
	_warm = _streamed and quality > 0
	if simulation:
		surface.set_shader_parameter("dep",null)
		simulation.free()
		simulation = null
	_size = 0
	_hz = 0
	_width = 0
	if quality == 0:
		mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		mirror.size = Vector2i(2,2)
		return
	_size = clampi(snappedi(roundi(config.simulation_resolution*(1. if quality==2 else 2./3.)),4),32,128)
	_hz = clampi(config.simulation_hz if quality==2 else config.simulation_hz>>1,10,60)
	_width = config.reflection_resolution if quality==2 else config.reflection_resolution>>1
	simulation = Simulation.new()
	add_child(simulation)
	simulation.setup(_size,_hz)
	surface.set_shader_parameter("dep",simulation.depth_texture())
	_scan_in = 0.

func stats() -> Dictionary:
	var active := is_visible_in_tree() and _visible_tiles > 0
	return {"visible_tiles":_visible_tiles if active else 0,
		"sim_size":_size if active and _near_water else 0,
		"sim_hz":_hz if active and _near_water else 0,
		"reflection_width":_width if active and reflections else 0,
		"rings":effects.active_count() if active else 0}

static func _cell(p: Vector2) -> int:
	return (((floori(p.y)+4)&7)+1)*10+((floori(p.x)+4)&7)+1

func _tile(p: Vector2) -> Dictionary:
	var key := Vector2i((floori(p.x)+4)>>3,(floori(p.y)+4)>>3)
	return _tiles.get(key,{})

func level_at(p: Vector2) -> float:
	return Geometry.level_at(_tile(p),_cell(p),config.height_offset)

# Bank dressing is deterministic. Index only cells inside each rock's
# foam radius, including neighbouring parcels, for the moving GPU window.
func register_rock(at: Vector3, radius: float):
	var pad := radius+.42
	for z in range(floori(at.z-pad),floori(at.z+pad)+1):
		for x in range(floori(at.x-pad),floori(at.x+pad)+1):
			var key := Vector2i(x,z)
			if not _rocks_by_cell.has(key): _rocks_by_cell[key] = PackedVector3Array()
			_rocks_by_cell[key].append(Vector3(at.x,at.z,radius))

func _sample(p: Vector2) -> Vector4:
	var t := _tile(p)
	var i := _cell(p)
	var y := Geometry.level_at(t,i,config.height_offset)
	if not is_finite(y): return Vector4.ZERO
	var flow := Geometry.flow_at(t,i)
	var impact := Geometry.impact_at(t,i)
	if impact == 0. and config.flow_direction.dot(flow)>0.:
		flow = config.flow_direction.normalized()*flow.length()
	flow *= config.flow_speed
	var key := Vector2i(p.floor())
	if _rocks_by_cell.has(key):
		for obstacle in _rocks_by_cell[key]:
			var gap := p.distance_to(Vector2(obstacle.x,obstacle.y))-obstacle.z
			if gap < -.04: return Vector4.ZERO
			impact = maxf(impact,(1.-smoothstep(0.,.42,gap))*minf(flow.length(),1.)*.52)
	var depth: float = y-t.surface[i] if t.has("surface") else t.depth[i]
	return Vector4(depth,flow.x,flow.y,impact)

func _impulse(p: Vector2, radius: float, power: float):
	if simulation and _near_water: simulation.impulse(p,radius,power)

func _scan(focus: Vector2):
	_visible_tiles = 0
	_near_water = false
	var closest := INF
	var planes := _camera.get_frustum()
	for node in _bounds:
		if not node.is_visible_in_tree(): continue
		var box := _bounds[node]
		var outside := false
		for plane: Plane in planes:
			if plane.is_point_over(box.get_support(-plane.normal)):
				outside = true
				break
		if outside: continue
		_visible_tiles += 1
		var corner := Vector2(box.position.x,box.position.z)
		var edge := Vector2(box.end.x,box.end.z)
		var dist := focus.distance_squared_to(focus.clamp(corner,edge))
		if dist < closest:
			closest = dist
			_centre_y = box.end.y-.13
	_near_water = closest < 100.

# Sample motion once per physics step, even on uncapped desktop displays.
# A sub-millisecond render delta would misclassify a small step as a hard landing.
func _physics_process(dt: float):
	if _streamed:
		# Pause pooled emitters on the same physics boundary as the run.
		var mode := Node.PROCESS_MODE_INHERIT if Engine.get_physics_frames()==_last_frame else Node.PROCESS_MODE_DISABLED
		if effects.process_mode != mode: effects.process_mode = mode
		return
	_contacts(dt)

func _contacts(dt: float):
	if interactions and _visible_tiles and is_visible_in_tree():
		effects.advance(dt,_seconds,level_at,_impulse)

# The run can be suspended by menus and hit stop without pausing SceneTree.
# Queue at most one GPU refresh per rendered frame, after the camera follows.
func sync(seconds: float):
	var dt := seconds-_seconds
	_seconds = seconds
	_dirty = true
	_last_frame = Engine.get_physics_frames()
	surface.set_shader_parameter("clock",seconds)
	if dt>0. and dt<=.15:
		_pending += dt
		_contacts(dt)
	elif dt != 0.:
		_pending = 0.
		_clear()

func _process(dt: float):
	if not config or not is_visible_in_tree() or not is_instance_valid(_camera): return
	if _streamed:
		if not _dirty: return
		dt = _pending
		_pending = 0.
		_dirty = false
		if _warm:
			_warm = false
			effects.warm_spray(_camera)
	else:
		_seconds += dt
	var focus := Vector2.ZERO
	if not effects.contacts.is_empty() and is_instance_valid(effects.contacts[0].body):
		var at := effects.contacts[0].body.global_position
		focus = Vector2(at.x,at.z)
	_scan_in -= dt
	if _scan_in <= 0. or focus.distance_squared_to(_last_focus)>16.:
		_last_focus = focus
		_scan(focus)
		_scan_in = .15
		effects.mist(focus,_camera if foam and _visible_tiles>0 else null)
	if _visible_tiles == 0:
		mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if simulation and _near_water:
		simulation.update(dt,focus,_sample,level_at)
		surface.set_shader_parameter("sim_origin",simulation.origin)
	surface.set_shader_parameter("sim_on",simulation != null and _near_water)
	surface.set_shader_parameter("focus",focus)
	surface.set_shader_parameter("clock",_seconds)
	surface.set_shader_parameter("foam_on",foam)
	surface.set_shader_parameter("reflection_on",reflections)
	if reflections and quality > 0:
		mirror.refresh(dt,_width,config.reflection_hz*(1. if quality==2 else .5),_centre_y)
