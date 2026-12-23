extends RefCounted
## Adapted from MadManBroz's main.gd (_grid_mesh / _make_water) and
## beach.gd (cell-centred interpolation). MIT © 2026 MadManBroz, see third_party.
## One mesh per 8 m parcel. All attributes are derived from immutable 10×10
## samples, including the apron, so neighbours can be built in either order.
const STEPS := [-10, 1, 10, -1]
const DIR := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
const START := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
const MAX_SHIFT := .06
const MAX_WAVE := .12
const RIM_FLOOR := -10.0
const CARDINAL := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
const FORD := preload("res://scripts/world/watershed.gd").DECK

var _vertices := PackedVector3Array()
var _indices := PackedInt32Array()
var _uv := PackedVector2Array()
var _velocity := PackedVector2Array()
var _mask := PackedColorArray()
var _level := PackedFloat32Array()
var _bed := PackedFloat32Array()
var _flow := PackedVector2Array()
var _offset: float
var _origin_y: float
var _steps: int
var _rocks := PackedVector3Array()
# Optional CPU copy built directly from generated vertices, before upload.
# Each metre cell keeps its own edge because a neighbour may be a different level.
var _probes := PackedVector3Array()

# Highlands stores the wet mask, not the original channel path. Find the
# river connected to the ford, then flood *backwards* from its east outlet.
# An isolated lake gets no through-current. No save dictionary is written.
static func _distances(heights: Dictionary, starts: Array[Vector2i], upstream: bool) -> Dictionary:
	var queue := starts.duplicate()
	var dist := {}
	for p in queue: dist[p] = 0
	var head := 0
	while head < queue.size():
		var p: Vector2i = queue[head]
		head += 1
		for direction: Vector2i in CARDINAL:
			var q := p + direction
			if dist.has(q) or not heights.has(q): continue
			if upstream and heights[q] < heights[p]: continue
			dist[q] = dist[p] + 1
			queue.append(q)
	return dist

static func _drainage(heights: Dictionary) -> Dictionary:
	var ford := Vector2i(FORD.get_center())
	if not heights.has(ford): return {}
	var outlet: Array[Vector2i] = []
	var east := ford.x
	for p: Vector2i in _distances(heights, [ford], false):
		if p.x > east:
			east = p.x
			outlet.clear()
		if p.x == east: outlet.append(p)
	var distance := _distances(heights, outlet, true)
	var field := {}
	for p: Vector2i in distance:
		var flow := Vector2.ZERO
		for direction: Vector2i in CARDINAL:
			var q := p + direction
			if distance.has(q) and distance[q] < distance[p] and heights[q] <= heights[p]:
				flow += Vector2(direction)
		field[p] = flow.normalized()
	return field

static func has_water(depth: PackedFloat32Array) -> bool:
	for z in 8:
		for x in 8:
			if depth[11 + x + 10*z] > 0.: return true
	return false

static func with_currents(tiles: Array) -> Array:
	var heights := {}
	for t: Dictionary in tiles:
		if t.has("flow") or not t.has("levels") or not has_water(t.depth): continue
		var origin := Vector2i(roundi(t.pos.x)-4, roundi(t.pos.z)-4)
		for z in 8:
			for x in 8:
				var i := (z+1)*10 + x+1
				if t.depth[i] > 0.: heights[origin + Vector2i(x,z)] = t.levels[i]
	if heights.is_empty(): return tiles
	var field := _drainage(heights)
	if field.is_empty(): return tiles
	var result := tiles.duplicate()
	for k in result.size():
		var t: Dictionary = result[k]
		if t.has("flow") or not t.has("levels") or not has_water(t.depth): continue
		var origin := Vector2i(roundi(t.pos.x)-5, roundi(t.pos.z)-5)
		var flow := PackedVector2Array()
		flow.resize(100)
		for z in 10:
			for x in 10:
				var i := z*10+x
				if t.depth[i] > 0.: flow[i] = field.get(origin+Vector2i(x,z), Vector2.ZERO)
		result[k] = t.duplicate()
		result[k].flow = flow
	return result

static func _base(t: Dictionary, i: int) -> float:
	return t.levels[i] if t.has("levels") else t.water

static func level_at(t: Dictionary, i: int, offset := 0.) -> float:
	if not t.has("depth") or t.depth[i] <= 0.: return -INF
	return _base(t, i) + clampf(offset, -minf(MAX_SHIFT, .8*t.depth[i]), MAX_SHIFT)

static func impact_at(t: Dictionary, i: int) -> float:
	if not t.has("depth") or t.depth[i] <= 0.: return 0.
	var drop := 0.
	for d: int in STEPS:
		if t.depth[i+d] > 0.:
			drop = maxf(drop, _base(t, i+d) - _base(t, i))
	return smoothstep(.08, .85, drop)

# Uphill artist vectors cannot reverse a fall. Away from a slope, take the
# authored tangent or the west-to-east lowland drainage of Highlands v7.
static func _current(t: Dictionary, i: int) -> Vector2:
	if t.has("flow"): return t.flow[i]
	if t.has("levels") and _base(t, i) < 0.:
		return Vector2(.62, 0.)
	return Vector2.ZERO

static func flow_at(t: Dictionary, i: int) -> Vector2:
	if not t.has("depth") or t.depth[i] <= 0.: return Vector2.ZERO
	var slope := Vector2.ZERO
	for side in 4:
		var j: int = i + STEPS[side]
		if t.depth[j] > 0.:
			slope += DIR[side] * (_base(t, i) - _base(t, j))
		elif t.has("surface") and t.surface[j] <= -98.:
			slope += DIR[side]
	return slope.normalized() if slope.length_squared() > .000001 else _current(t, i)

# Position relative to the metre cell. Only the 1–4 cells touching a point
# constrain its vertical clearance. Apply the same offset to both sides of
# a drop. Keep a shallow bed covered and a neighbouring dry ledge exposed.
func _shift(i: int, u: Vector2) -> float:
	var shift := _offset
	if shift == 0.: return 0.
	var highest := _level[i]
	var bank := INF
	for z in range(-int(u.y == 0.), 1 + int(u.y == 1.)):
		for x in range(-int(u.x == 0.), 1 + int(u.x == 1.)):
			var n := i + z*10 + x
			if is_finite(_level[n]):
				shift = maxf(shift, -.8*(_level[n] - _bed[n]))
				highest = maxf(highest, _level[n])
			else:
				bank = minf(bank, _bed[n])
	return minf(shift, maxf(0., bank - highest - .004))

# UV = depth in metres, 0 (water) or 1 + vertical fall distance (curtain).
# UV2 = horizontal current. RGBA = distance to dry ground, whitewater,
# safe displacement fraction (up to MAX_WAVE), distance down the curtain.
func _top(i: int, origin: Vector2, u: Vector2):
	var y := _level[i]
	var shift := _shift(i, u)
	var depth := 0.
	var weight := 0.
	var shore := 1.
	var impact := 0.
	var motion := 1.
	var flow := Vector2.ZERO
	var slope := Vector2.ZERO
	for z in range(-1, 2):
		for x in range(-1, 2):
			var n := i + x + 10*z
			var v := Vector2(x+.5, z+.5) - u
			var gap := (v.abs() - Vector2(.5,.5)).max(Vector2.ZERO).length()
			if gap >= 1.: continue
			if not is_finite(_level[n]):
				shore = minf(shore, gap)
				# At a world outlet the water spills beyond the last column.
				if _bed[n] <= -98.:
					impact = maxf(impact,.6*(1.-gap))
					slope += v*(1.-gap)
				continue
			var drop := y - _level[n]
			if absf(drop) > .0001:
				motion = minf(motion, gap * 2.)
				var power := smoothstep(.02, .65, absf(drop))
				impact = maxf(impact, power * (1.-gap) * (.56 if drop > 0. else 1.))
				slope += v * drop * (1.-gap)
				continue
			var d := y + shift - _bed[n]
			if gap == 0.: motion = minf(motion, .9*d/MAX_WAVE)
			var w := maxf(0., 1.-absf(v.x)) * maxf(0., 1.-absf(v.y))
			depth += w*d
			flow += w*_flow[n]
			weight += w
	flow /= weight
	if slope.length_squared() > .000001: flow = slope.normalized()
	var p := origin + u
	for rock in _rocks:
		shore = minf(shore, maxf(0., p.distance_to(Vector2(rock.x, rock.y)) - rock.z))
	_vertices.append(Vector3(p.x, y + shift - _origin_y, p.y))
	_uv.append(Vector2(depth / weight, 0.))
	_velocity.append(flow)
	_mask.append(Color(shore, impact, minf(motion, shore * 2.), 0.))

func _grid(i: int, origin: Vector2):
	var first := _vertices.size()
	var stride := _steps + 1
	for z in stride:
		for x in stride:
			_top(i, origin, Vector2(x,z) / _steps)
			if not _probes.is_empty():
				var cell := int(origin.y+4)*8+int(origin.x+4)
				_probes[(cell*stride+z)*stride+x] = Vector3(
					_vertices[-1].y+_origin_y, _mask[-1].b, _velocity[-1].length())
			if x == 0 or z == 0: continue
			var a := first + (z-1)*stride + x-1
			_indices.append_array([a, a+1, a+stride, a+1, a+stride+1, a+stride])

# Only the upstream parcel owns the connecting curtain. The outward curve
# keeps the sheet off the exposed cliff wall without moving either seam.
func _curtain(i: int, origin: Vector2, side: int):
	var j: int = i + STEPS[side]
	var to := _level[j] if is_finite(_level[j]) else maxf(_bed[j], RIM_FLOOR)
	if _level[i] <= to + .0001: return
	var normal: Vector2 = DIR[side]
	var rows := 3 if _level[i] - to > .09 else 1
	var first := _vertices.size()
	for x in _steps+1:
		var u: Vector2 = START[side].lerp(START[(side+1)%4], float(x)/_steps)
		var shift := _shift(i, u)
		var y := _level[i] + shift
		var lower := to + shift if is_finite(_level[j]) else minf(y, to)
		var arc := minf(.13, (y-lower)*.12)
		# Pin the outer edge to the cliff at a bend or a change of
		# drop height. Across parcels the same apron decides both ends.
		if _steps > 1 and (x == 0 or x == _steps):
			var across: int = STEPS[(side + (3 if x == 0 else 1)) % 4]
			var next := j + across
			var lower_next := _level[next] if is_finite(_level[next]) else maxf(_bed[next], RIM_FLOOR)
			if _level[i + across] != _level[i] or lower_next != to: arc = 0.
		for k in rows+1:
			var f := float(k)/rows
			var p := origin + u + normal * (4.*f*(1.-f)*arc)
			_vertices.append(Vector3(p.x, lerpf(y,lower,f)-_origin_y, p.y))
			_uv.append(Vector2(.25, 1.+f*(y-lower)))
			_velocity.append(normal)
			_mask.append(Color(1., smoothstep(.02,.65,y-lower), 0., f))
			if k == 0 or x == 0: continue
			var a := first + (x-1)*(rows+1) + k-1
			# A negative offset can lower the lip below a dry neighbour
			# on only one end of a strip. Keep the remaining triangle.
			if _vertices[a].y - _vertices[a+1].y > .0001:
				_indices.append_array([a, a+rows+1, a+1])
			if _vertices[a+rows+1].y - _vertices[a+rows+2].y > .0001:
				_indices.append_array([a+rows+1, a+rows+2, a+1])

func _generate(t: Dictionary, subdivisions: int, offset: float):
	_steps = clampi(subdivisions, 1, 8)
	_origin_y = t.pos.y
	_offset = clampf(offset, -MAX_SHIFT, MAX_SHIFT)
	for i in 100:
		var y := _base(t, i)
		var bed: float = t.surface[i] if t.has("surface") else y - t.depth[i]
		var wet: bool = t.depth[i] > 0. and bed < y
		_level.append(y if wet else -INF)
		_bed.append(bed)
		_flow.append(_current(t, i) if wet else Vector2.ZERO)
	for z in 8:
		for x in 8:
			var i := (z+1)*10+x+1
			if not is_finite(_level[i]): continue
			var origin := Vector2(x-4,z-4)
			_grid(i, origin)
			for side in 4: _curtain(i, origin, side)

static func build(tile: Dictionary, material: ShaderMaterial, subdivisions := 2, offset := 0.,
		rocks := PackedVector3Array(), probes := PackedVector3Array()) -> MeshInstance3D:
	if not tile.has("depth") or not has_water(tile.depth): return null
	var g := new()
	g._probes = probes
	# XZ centre in world coordinates and radius for each emergent rock.
	for rock in rocks:
		var dx: float = rock.x - tile.pos.x
		var dz: float = rock.y - tile.pos.z
		if maxf(absf(dx), absf(dz)) < 5.+rock.z:
			g._rocks.append(Vector3(dx, dz, rock.z))
	g._generate(tile, subdivisions, offset)
	if g._vertices.is_empty(): return null
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = g._vertices
	data[Mesh.ARRAY_TEX_UV] = g._uv
	data[Mesh.ARRAY_TEX_UV2] = g._velocity
	data[Mesh.ARRAY_COLOR] = g._mask
	data[Mesh.ARRAY_INDEX] = g._indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	var surface := MeshInstance3D.new()
	surface.name = "WaterSurface"
	surface.mesh = mesh
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.extra_cull_margin = MAX_WAVE
	return surface
