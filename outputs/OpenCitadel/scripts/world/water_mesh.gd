extends RefCounted
## The inner 8 x 8 cells use the one-cell border to share depth samples and
## shore edges with adjacent parcels, even when those parcels aren't drawn.
const Waves = preload("res://scripts/environment/water_waves.gd")
const Buoy = preload("res://scripts/environment/water_buoy.gd")
const LIMITS = [1, 3, 5]
const CORNERS = [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]
const SIDES = [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]
const NEAR = [-1,1,-10,10]
const UP = Vector3.UP
const SIDE_CORNER := [3,1,0,2]
var _basins: Dictionary[Vector2i, Dictionary] = {}
var _waves: Waves
var _surface: ShaderMaterial
var _quality: int
var _floats: Array[Buoy] = []
var _active: Array[Buoy] = []
var _check_at := -1.
var _last_pos := Vector3.INF
var _level := -0.52
var _last := Vector3(0,0,-2.)
var _wading := false

# World installs its visual water manager before streaming the first tile.
# Without it, the original surface remains available for preview comparisons.
var moon
var renderer:
	set(value):
		renderer = value
		_waves.height_sampler = value.wave_height if is_instance_valid(value) else Callable()

func _init(phase: float, quality: int = 1):
	_waves = Waves.new(phase)
	_surface = _waves.surface
	set_quality(quality)

func set_quality(quality: int):
	_quality = clampi(quality, 0, 2)
	_surface.set_shader_parameter("quality",_quality)
	_check_at = -1.

# Query the active parcel instead of using the most recently built lake.
func level_at(at: Vector3) -> float:
	if not at.is_finite(): return -INF
	var x:=floori(at.x)+4
	var z:=floori(at.z)+4
	var key:=Vector2i(x>>3,z>>3)
	if not _basins.has(key): return -INF
	var tile:=_basins[key]
	var i:=((z&7)+1)*10+(x&7)+1
	if tile.depth[i]<=0.: return -INF
	return tile.levels[i] if tile.has("levels") else tile.water

# Static local level, independent of waves. A deck above the river stays dry.
func covers_feet(at: Vector3) -> bool:
	return level_at(at) > at.y

func calc_water_height(at: Vector3) -> float:
	var waterline:=level_at(at)
	return _waves.calc_water_height(at,waterline if is_finite(waterline) else _level)

func active_buoys() -> Array[MeshInstance3D]:
	var nodes: Array[MeshInstance3D] = []
	for body in _active:
		if is_instance_valid(body): nodes.append(body)
	return nodes

func _refresh_buoys(player: Vector3):
	_last_pos = player
	_check_at = _waves.sync_time + .2
	var close: Array[Buoy] = []
	for i in range(_floats.size()-1,-1,-1):
		var body := _floats[i]
		if not is_instance_valid(body):
			_floats.remove_at(i)
		elif player.distance_squared_to(body.anchor) < 22.*22. and body.get_parent().is_visible_in_tree():
			close.append(body)
	close.sort_custom(func(a, b): return player.distance_squared_to(a.anchor) < player.distance_squared_to(b.anchor))
	close.resize(mini(close.size(), LIMITS[_quality]))
	for body in _active:
		if is_instance_valid(body) and not close.has(body): body.visible = false
	for body in close:
		if not body.visible: body.reset_float(_waves)
	_active = close

func tick(seconds: float, player := Vector3.INF):
	# Spawn from moving feet only. Rings stay at their world coordinates as the
	# player moves on. All water shares the run clock, including pause/resume.
	var dt := seconds - _waves.sync_time
	_waves.tick(seconds)
	if seconds >= _check_at or dt < 0. or _last_pos.distance_squared_to(player) > 1.:
		_refresh_buoys(player)
	for body in _active:
		if not is_instance_valid(body): continue
		if dt < 0. or dt > .15:
			body.reset_float(_waves)
		elif dt > 0.:
			var steps := ceili(dt*60.-.00001)
			for j in steps: body.advance(dt/steps, _waves, _quality == 0)
	# The new surface owns its own interaction field.
	if is_instance_valid(renderer): return
	var waterline:=level_at(player)
	var wet := player.y < waterline and player.y > waterline-1.25
	if wet:
		var dx := player.x-_last.x
		var dz := player.z-_last.y
		if not _wading or (seconds-_last.z > .25 and dx*dx+dz*dz > .18):
			_surface.set_shader_parameter("trail",_last)
			_last = Vector3(player.x,player.z,seconds)
			_surface.set_shader_parameter("wake",_last)
	_wading = wet

static func _corner(depth: PackedFloat32Array, i: int) -> float:
	return .25 * (maxf(0.,depth[i])+maxf(0.,depth[i-1])+maxf(0.,depth[i-10])+maxf(0.,depth[i-11]))

func build(root: Node3D,t: Dictionary,b):
	if not t.has("depth"): return
	var depth: PackedFloat32Array = t.depth
	_level = t.water
	_basins[Vector2i(roundi(t.pos.x/8.),roundi(t.pos.z/8.))]=t
	var levels:PackedFloat32Array=t.get("levels",PackedFloat32Array())
	var deck: Rect2 = t.get("deck",Rect2())
	if deck.has_area(): deck = deck.grow(.85)
	if is_instance_valid(renderer):
		renderer.build_tile(root,t)
	else:
		_build_classic(root,t,depth,levels)

	# The seeded props and driftwood are shared by both renderers.
	var candidate := Vector3.INF
	var best := -INF
	var rng := RandomNumberGenerator.new()
	rng.seed = int(t.get("seed",0)) ^ 0x57617465
	for z in 8:
		for x in 8:
			var i := (z+1)*10+x+1
			if depth[i] <= 0.: continue
			var waterline:=levels[i] if not levels.is_empty() else _level
			var origin := Vector3(x-4,waterline-t.pos.y,z-4)
			var center := origin+Vector3(.5,0,.5)
			# Keep the timber clear of the deck, shore props and parcel seams.
			if depth[i] > .33 and x in range(1,7) and z in range(1,7):
				var world := Vector2(t.pos.x+center.x,t.pos.z+center.z)
				var clear := not deck.has_point(world)
				for n in [-11,-10,-9,-1,1,9,10,11]:
					if depth[i+n] < .12 or (not levels.is_empty() and absf(levels[i+n]-waterline)>.02): clear = false
				var score := depth[i] - (center.x*center.x+center.z*center.z)*.009
				if clear and score > best:
					best = score
					candidate = center
			if b and depth[i]<.42 and rng.randf()<.24:
				if deck.has_point(Vector2(t.pos.x+center.x,t.pos.z+center.z)): continue
				for k in 4:
					if depth[i+NEAR[k]]<=0.:
						_bank(b,rng,center,SIDES[k],t.pos)
						break
	if candidate.is_finite():
		var body := Buoy.new(candidate,t.pos+candidate,rng.randf_range(-.7,.7))
		if moon and t.has("surface"):
			moon.track(body,"drift",body.anchor,false)
			body.name="Driftwood"
		root.add_child(body)
		_floats.append(body)
		_check_at = -1.

func _build_classic(root: Node3D, t: Dictionary, depth: PackedFloat32Array, levels: PackedFloat32Array):
	var vertices := PackedVector3Array()
	var shores := PackedColorArray()
	var uvs := PackedVector2Array()
	var local_uv := PackedVector2Array()
	var indices := PackedInt32Array()
	for z in 8:
		for x in 8:
			var i := (z+1)*10+x+1
			if depth[i] <= 0.: continue
			var waterline:=levels[i] if not levels.is_empty() else _level
			var origin := Vector3(x-4,waterline-t.pos.y,z-4)
			var edges := Color(float(depth[i-1]<=0.),float(depth[i+1]<=0.),float(depth[i-10]<=0.),float(depth[i+10]<=0.))
			var first := vertices.size()
			for offset in CORNERS:
				vertices.append(origin+Vector3(offset.x,0,offset.y))
				shores.append(edges)
				local_uv.append(Vector2(offset))
				uvs.append(Vector2(_corner(depth,i+offset.x+10*offset.y),0))
			for index in [0,1,2,0,2,3]: indices.append(first+index)
			if not levels.is_empty():
				# Only the upstream cell owns the little fall. Seal low banks
				# through the highest wave crest. At the world rim the sheet
				# spills over the outside wall, offset to prevent Z-fighting.
				for k in 4:
					var n:int=i+NEAR[k]
					var dry:=depth[n]<=0.
					var next:float=t.surface[n] if dry else levels[n]
					var outlet:=next<=-98.
					var drop:=waterline-next
					if dry:
						if drop<-.11: continue
						drop=waterline+10.02 if outlet else drop+.11
					elif drop<=.001: continue
					var at:=vertices.size()
					var corner:int=SIDE_CORNER[k]
					var a:=vertices[first+corner]
					var c:=vertices[first+(corner+1)%4]
					var down:=UP*drop
					if outlet: down-=SIDES[k]*.056
					var j:=0
					for v in [c,a,a-down,c-down]:
						vertices.append(v)
						# Side UV.y encodes lip (1), wet bank (-1), or
						# outflow (2 + distance below the crest).
						var face:float=-1. if dry else 1.
						if outlet: face=2.+(drop if j>=2 else 0.)
						uvs.append(Vector2(.16,face))
						local_uv.append(Vector2(.5,.5))
						shores.append(Color(0.,0.,0.,0.))
						j+=1
					for index in [0,1,2,0,2,3]: indices.append(at+index)
	if vertices.is_empty(): return
	_waves.bind_classic_maps()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_COLOR]=shores
	data[Mesh.ARRAY_TEX_UV2]=local_uv
	data[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,_surface)
	var surface := MeshInstance3D.new()
	surface.name="Water"
	surface.mesh=mesh
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.extra_cull_margin = .12
	root.add_child(surface)

func _bank(b,rng: RandomNumberGenerator,p: Vector3,dir: Vector3, origin: Vector3):
	var tangent := dir.cross(UP)
	p += dir * rng.randf_range(.03,.31)
	if rng.randf()<.52:
		for i in range(rng.randi_range(2,4)):
			var v := p + tangent*rng.randf_range(-.32,.32) + dir*rng.randf_range(-.28,.03)
			var radius := rng.randf_range(.13,.45)
			var rot := Vector3(.08,rng.randf_range(-.8,.8),.11)
			if moon and is_instance_valid(renderer):continue
			if is_instance_valid(renderer): renderer.register_rock(v+origin,radius*.48)
			b.box(v,Vector3(radius,radius*.63,radius*.84),"#536173",rot)
			b.box(v+UP*radius*.32,Vector3(radius*.85,radius*.14,radius*.7),"#86958b",rot)
	else:
		for i in range(rng.randi_range(4,7)):
			var v := p + tangent*rng.randf_range(-.34,.34) + dir*rng.randf_range(-.1,.12)
			var height := rng.randf_range(.3,.76)
			if moon and is_instance_valid(renderer):continue
			b.box(v+UP*(height*.42),Vector3(.055,height,.057),"#899d58")
			if i%3==0:
				b.box(v+UP*height,Vector3(.082,.19,.086),"#d69c4d")
			b.box(v+UP*(height*.22),Vector3(.083,height*.84,.086),"#51814b",Vector3(.38,i*.85,.15))
