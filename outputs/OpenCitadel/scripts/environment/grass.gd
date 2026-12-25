extends RefCounted
## Dylearn grass integration. One opaque batch per dry parcel, no gameplay nodes.
## Each field owns its material and receives the game's pause-aware clock.
const Terraces := preload("res://scripts/world/terraces.gd")
const TEMPLATE := preload("res://assets/environment/grass/grass.tres")
const HABITATS := {"moss":0., "heath":1./3., "ash":2./3., "ruin":1.}
const FULL_RANGE := [8., 12., 16.]
const DENSITY := [0.37, 0.67, 1.]
const FPS := [8., 12., 16.]
const CANDIDATES := 306
const STRIDE := 16 # 3 transform rows plus INSTANCE_CUSTOM.
const OFFSCREEN := Vector3(0., -1000., 0.)

var material: ShaderMaterial = TEMPLATE.duplicate()
var density := 1.0:
	set(value):
		density = clampf(value, 0., 1.)
		_refresh_density()
var _phase: float
var _quality: int
var _soil: ShaderMaterial
var _mesh: ArrayMesh
var _batches: Dictionary[int, Vector3] = {}
var _eye := Vector3.ZERO
var _last_time := -1.
var _trail := OFFSCREEN
var _debug := 0

func _init(phase: float, quality: int = 1):
	_phase = phase
	material.set_shader_parameter("phase", phase)
	_mesh = _tuft()
	set_quality(quality)

func bind_soil(surface: ShaderMaterial):
	_soil = surface
	_soil.set_shader_parameter("phase", _phase)
	_soil.set_shader_parameter("clouds_enabled", true)
	_soil.set_shader_parameter("cloud_debug", _debug == 3)
	_soil.set_shader_parameter("elapsed", maxf(_last_time, 0.))

func set_debug(mode: int):
	_debug = clampi(mode, 0, 3)
	material.set_shader_parameter("debug_mode", _debug)
	if _soil: _soil.set_shader_parameter("cloud_debug", _debug == 3)

func set_quality(tier: int):
	_quality = clampi(tier, 0, 2)
	material.set_shader_parameter("framerate", FPS[_quality])
	material.set_shader_parameter("simple_wind", _quality == 0)
	_refresh_density()

func tick(seconds: float, player: Vector3):
	var dt := seconds - _last_time
	# Follow the feet with a short, decaying trail instead of querying actors.
	# Don't drag a trail across teleport, restart, or load boundaries.
	if _last_time < 0. or dt < 0. or _trail.distance_squared_to(player) > 9.:
		_trail = player
	else:
		_trail = _trail.lerp(player, 1. - exp(-dt * 9.))
	_last_time = seconds
	material.set_shader_parameter("elapsed", seconds)
	material.set_shader_parameter("foot", player)
	material.set_shader_parameter("trail", _trail)
	if _soil: _soil.set_shader_parameter("elapsed", seconds)
	if player.distance_squared_to(_eye) > 4.:
		_eye = player
		_refresh_density()

func _refresh_density():
	# Store IDs rather than keeping unloaded resources alive.
	for id in _batches.keys():
		var batch := instance_from_id(id) as MultiMesh
		if batch == null:
			_batches.erase(id)
		else:
			_set_count(batch, _batches[id])

func _set_count(batch: MultiMesh, center: Vector3):
	var falloff := smoothstep(FULL_RANGE[_quality], 23., center.distance_to(_eye))
	var dist=center.distance_to(_eye)
	var screen=1.-smoothstep(6.,24.,dist)*.45
	var fraction: float = DENSITY[_quality] * density * (1. - 0.74 * falloff)*screen
	var count := ceili(batch.instance_count * fraction)
	if batch.visible_instance_count != count: batch.visible_instance_count = count

# Keep each root on its turf, including the offshore corners of one-metre
# terrace steps. Level ground keeps free scatter instead of a visible grid.
static func _anchor(p: Vector3, d: PackedFloat32Array, i: int) -> Vector3:
	var x := p.x - floorf(p.x)
	var z := p.z - floorf(p.z)
	var dx := int(x > .70) - int(x < .22)
	var dz := int(z > .78) - int(z < .22)
	var corner := d[i + dx + dz * 10] != d[i]
	if dx != 0 and (corner or d[i + dx] != d[i]): p.x -= dx * .30
	if dz != 0 and (corner or d[i + dz * 10] != d[i]): p.z -= dz * .22
	return p

# Transform rows and four custom values, ready for a single GPU upload.
func _scatter(t: Dictionary, meadow: Array = []) -> PackedFloat32Array:
	var data := PackedFloat32Array()
	if not t.has("depth") or t.kind in ["boss","high","stairs","ramp","bridge","hidden"]: return data
	var rng := RandomNumberGenerator.new()
	rng.seed = t.seed ^ 0x51de
	var biome: float = HABITATS.get(t.biome, 0.)
	if Vector2(t.pos.x,t.pos.z-8.).length()<=18.: biome=0.
	var depths: PackedFloat32Array = t.depth
	var alpine: bool=t.has("surface")
	var levels: PackedFloat32Array=t.get("surface",depths)
	var abundance: float=t.get("grass_density",1.)
	if abundance<=0.: return data
	var paths:PackedByteArray=t.get("trail",PackedByteArray())
	var stone:PackedByteArray=t.get("rock",PackedByteArray())
	var forest:float=1.16 if t.has("forest") and not t.forest.is_empty() else 1.
	var entry:bool=t.kind=="entry"
	var cleared:bool=t.kind not in ["field","entry"]
	var blocked:=t.has("block")
	var obstacle:Vector3=t.get("block",Vector3.ZERO)
	var offset := 0
	data.resize(CANDIDATES * STRIDE)
	data.fill(0.)
	var deck: Rect2 = t.get("deck", Rect2())
	if t.has("deck"): deck = deck.grow(.44)
	# Scatter independently of the gameplay RNG. A random prefix covers the
	# entire parcel even at low density and after a quality change.
	var origin: Vector3 = t.pos
	for i in CANDIDATES:
		var p := Vector3(rng.randf_range(-3.94, 3.94), 0., rng.randf_range(-3.94, 3.94))
		var cell := (floori(p.z)+5)*10+floori(p.x)+5
		var depth := depths[cell]
		if depth > 0. or (alpine and paths[cell]>0): continue
		p = _anchor(p, levels, cell)
		var q := Vector2(p.x + origin.x, p.z + origin.z)
		if q.length_squared() < 7.7 or deck.has_point(q): continue
		if q.y>=2. and q.y<19. and absf(q.x-(1.5-maxf(q.y-14.,0.)*.25))<1.:continue
		if meadow.has(cell): continue
		if entry and q.distance_squared_to(Vector2(2.7,1.35)) < .64: continue
		if cleared and p.length_squared() < 12.25: continue
		if blocked:
			if Vector2(p.x-obstacle.x, p.z-obstacle.z).length_squared() < .82: continue
		var bank := 1. - smoothstep(0., .54, -depth)
		var patch := sin(q.x*.66+q.y*.48)+cos(q.y*.73-q.x*.25)
		var chance := .37 + .33 * patch + .48 * bank
		if alpine:
			var hardness:float=stone[cell]/255.
			chance*=abundance*forest*(1.-smoothstep(.14,.87,hardness))
			if rng.randf()>=chance: continue
			p.y=levels[cell]-origin.y-.008
		else:
			# Match the worn traces in soil.gdshader; concentrate along wet banks.
			var road := absf(q.x - .51*q.y - 4.2*sin(.167*q.y+_phase) + 4.2*sin(_phase))
			var track := absf(q.y + .79*q.x + 4.6*sin(.145*q.x+.53*_phase) - 4.6*sin(.53*_phase))
			if rng.randf() > chance * smoothstep(.50, 1.54, minf(road,track)): continue
			p.y=Terraces.cap(depth)-origin.y-.008
		data[offset] = 1.
		data[offset + 3] = p.x
		data[offset + 5] = 1.
		data[offset + 7] = p.y
		data[offset + 10] = 1.
		data[offset + 11] = p.z
		data[offset + 12] = rng.randf()
		data[offset + 13] = bank
		data[offset + 14] = biome
		data[offset + 15] = rng.randf()
		offset += STRIDE
	data.resize(offset)
	return data

func build(root: Node3D, t: Dictionary, meadow: Array = []):
	var data := _scatter(t, meadow)
	if data.is_empty(): return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _mesh
	@warning_ignore("integer_division")
	batch.instance_count = data.size() / STRIDE
	batch.buffer = data
	var node := MultiMeshInstance3D.new()
	node.name = "Grass"
	node.multimesh = batch
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = .8
	_batches[batch.get_instance_id()] = t.pos
	_set_count(batch, t.pos)
	root.add_child(node)

# Three triangles per curved blade. Width faces the game's isometric camera;
# staggered roots give each tuft depth without transparent billboard cards.
static func _tuft() -> ArrayMesh:
	var right := Vector3(1., 0., 1.).normalized()
	var front := Vector3(1., 0., -1.).normalized()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in 7:
		var s := float(i-3)/3.
		var h: float = [0.58, 0.94, 0.61, 1.07, 0.72, 0.99, 0.55][i]
		var root := right * s * .26 + front * (.164 * sin(i*2.37))
		var lean := right * (s * .128 + .058 * cos(i * 1.66))
		var width := right * (.037+.013*cos(i*1.93))
		var middle := root + lean * .215 + Vector3.UP * h * .53
		var tip := root + lean + Vector3.UP * h
		var start := verts.size()
		verts.append_array([root - width, root + width, middle - width*.81, middle + width*.81, tip])
		for v in [0.,0.,.53,.53,1.]:
			normals.append(Vector3.UP)
			uv.append(Vector2(float(i%3)*.5, v))
		for n in [0,1,2,2,1,3,2,3,4]: indices.append(start+n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
