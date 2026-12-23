extends RefCounted
## Hand-shaped preview in the same v7 lattice as Highlands._pack(). Always
## sample the world first, then copy the one-cell apron from that same field.
const Paint = preload("res://scripts/world/field_paint.gd")
const Castle = preload("res://scripts/world/castle.gd")
const Batch = preload("res://scripts/world/masonry.gd")
const START = Vector2(2.5,-3.5)
const U = Vector3.UP
const PHASE := 2.7
var lake_level := 0.
var pond_level := 1.05
var river_lip := 2.8
var tiles: Array[Dictionary] = []
var old_water := Node3D.new()
var rocks := PackedVector3Array()
var paint: Paint
var _field: Dictionary[Vector2i, Dictionary] = {}
var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _lights: Array = []
var _outcrops := SurfaceTool.new()

func build(root: Node3D, world_seed: int, mobile: bool):
	_rng.seed = world_seed ^ 0x51ab43
	_noise.seed = world_seed
	_noise.frequency = .17
	_noise.fractal_octaves = 3
	paint = Paint.new(PHASE, 1 if mobile else 2)
	paint.trees.material.set_shader_parameter("tint",Color("9abdd4"))
	old_water.name = "OriginalWater"
	root.add_child(old_water)
	for z in range(-29,29):
		for x in range(-29,29):
			_field[Vector2i(x,z)] = _cell(x+.5, z+.5)
	for z in range(-3,4):
		for x in range(-3,4):
			_parcel(root, Vector2i(x,z))
	_dress(root)

func surface(xz: Vector2) -> float:
	return _field[Vector2i(xz.floor())].ground

func _stream(z: float) -> float:
	return 2. + 2.5*sin((z-7.)*.46)*smoothstep(6.,10.,z)

func _cell(x: float, z: float) -> Dictionary:
	var grain := _noise.get_noise_2d(x,z)
	var q := Vector2(x,z)
	var line := 0.
	var depth := 0.
	var flow := Vector2.ZERO
	var upper := z >= 6.
	# A broad lake and a shallow shelf for the knight. The run between
	# (6.5,-3.5) and (-5,-3.5) crosses two parcel boundaries.
	var shore := Vector2((x+.5)*.9,z+.5).length() - 6.1 + grain
	var pond := (q - Vector2(-9.5,4.5)).length() + grain
	var stone := 0.
	if pond < 4.:
		line = 1.05
		shore = pond - 2.45
		if shore < 0.: depth = minf(.55,.16-.24*shore)
	elif upper:
		line = 2.8 + .07*floorf((z-6.)/4.)
		shore = absf(x-_stream(z)) - (2. if z<8. else 1.85+.5*grain)
		shore = minf(shore, q.distance_to(Vector2(3.,22.))-3.7+grain)
		if z>25. and shore<0.: shore = .5
		if shore < 0.:
			depth = minf(.56,.16-.20*shore)
			flow = Vector2(_stream(z-.5)-_stream(z+.5),-1.).normalized() * (1.-smoothstep(19.,24.,z))
	elif z>2. and x>-.5 and x<4.:
		shore = minf(shore,absf(x-2.)-2.35)
		flow = Vector2(0.,-1.) * smoothstep(2.,5.,z)
	if not upper and pond >= 4.:
		if z == -3.5:
			shore = maxf(x-5.,-6.-x)
		if shore < 0.:
			depth = minf(.12-.2*shore, clampf(.36+.25*(z+3.5),.23,1.2))
	# Keep a 14 cm step above the water around the ford. All collision
	# and all visible terrain are built from the very same samples.
	var y := line - depth
	if depth <= 0.:
		y = line + .14 + .24*floorf(maxf(0.,shore + grain*.65 - .68))
		if z < 6. and pond >= 4.:
			y = minf(y,1.5 + snappedf(grain*1.4,.24))
			if z <= -3. and x>-7. and x<8. and z>-6.: y = .14
		stone = clampf(maxf(0.,.14+grain*.36),0.,1.)
		if (upper and z<8.) or (pond < 4. and pond>2.7): stone = .72 + .25*grain
		if z>=4. and z<6. and absf(x-2.)<4.5:
			y = maxf(y,(z-3.5)*.68+snappedf(.35+grain,.23))
			stone = .86
	var rest := line
	# Inspector water levels move only the water. Bed and collision stay fixed.
	if depth > 0.:
		if pond < 4.: line = pond_level
		elif upper: line = river_lip + .07*floorf((z-6.)/4.)
		else: line = lake_level
	return {"level":line,"rest":rest,"ground":y,"depth":line-y,"flow":flow,"rock":roundi(stone*255.)}

func _parcel(root: Node3D, c: Vector2i):
	var t := {"pos":Vector3(c.x*8,0,c.y*8), "cell":c, "size":Vector2(8,8),
		"seed":_rng.randi(), "id":tiles.size(), "field":true, "exits":[], "grade":Vector2.ZERO,
		"kind":"field", "phase":PHASE, "biome":"moss", "water":0., "grass_density":1.3,
		"ground":PackedFloat32Array(), "surface":PackedFloat32Array(), "levels":PackedFloat32Array(),
		"depth":PackedFloat32Array(), "flow":PackedVector2Array(), "rock":PackedByteArray(),
		"trail":PackedByteArray(), "shade":PackedByteArray(), "forest":PackedVector3Array()}
	for z in 10:
		for x in 10:
			var here := c*8 + Vector2i(x-5,z-5)
			var d := _field[here]
			t.surface.append(d.ground)
			t.ground.append(d.ground)
			t.levels.append(d.level)
			t.depth.append(d.depth)
			t.flow.append(d.flow)
			t.rock.append(d.rock)
			t.trail.append(0)
			var neighbor: Dictionary = _field.get(here+Vector2i(-1,1),d)
			t.shade.append(clampi(roundi((neighbor.ground-d.ground)*85.),0,160))
	_plant(t)
	tiles.append(t)
	var tile := Node3D.new()
	tile.name = "Parcel%d" % t.id
	tile.position = t.pos
	root.add_child(tile)
	paint.build(tile,t,Castle.Build.FULL)
	var original: Node3D
	for node in tile.get_children():
		match node.name:
			&"Grass",&"TerrainSurface": node.layers = 2
			&"Water",&"Driftwood":
				if not original:
					original = Node3D.new()
					original.position = t.pos
					old_water.add_child(original)
				node.reparent(original,false)
				node.layers = 4

func _plant(t: Dictionary):
	var grove := PackedVector3Array()
	for q in [Vector2(-7.5,.5),Vector2(-6.5,2.5),Vector2(-6.5,4.5),Vector2(-2.5,5.5)]:
		var p: Vector3 = Vector3(q.x,surface(q),q.y)-t.pos
		if maxf(absf(p.x),absf(p.z))<4. and t.depth[(floori(p.z)+5)*10+floori(p.x)+5] < 0.:
			grove.append(p)
	for i in 16:
		var x := _rng.randi_range(0,7)
		var z := _rng.randi_range(0,7)
		var k := 11 + z*10 + x
		if t.depth[k] > -.22 or t.rock[k] > 180: continue
		var p := Vector3(x-3.5,t.surface[k],z-3.5)
		var q: Vector3 = p+t.pos
		# Keep the near-bank route and the sightline across the falls clear.
		if q.x>-7. and q.x<8. and absf(q.z+3.5)<1.6: continue
		if q.x>q.z and absf(q.x+q.z)<13. and q.x-q.z<24.: continue
		if absf(q.x-6.5)<1. and absf(q.z-2.5)<1.: continue
		if q.z>3. and q.z<8. and absf(q.x-2.)<4.: continue
		var clear := true
		for placed in grove:
			if p.distance_squared_to(placed) < 6.: clear = false
		if clear: grove.append(p)
	t.forest = grove

func _dress(root: Node3D):
	var b := Batch.new(root)
	_outcrops.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rocky outcrops, moss shelves and cattails. The submerged portions
	# reach the actual bed. The circle data goes only to the water visuals.
	for at in [Vector3(-3.5,1.4,.74),Vector3(-4.2,1.9,.36),Vector3(-3.8,.6,.26),
			Vector3(-4.8,-1.5,.48),Vector3(4.74,1.64,.68),Vector3(4.04,1.32,.31),
			Vector3(.24,4.72,.49),Vector3(3.70,4.65,.69),Vector3(3.11,4.29,.25),
			Vector3(-1.32,-5.32,.42),Vector3(2.9,8.36,.35),Vector3(.12,15.68,.38)]:
		_rock(b,at)
	var stone := StandardMaterial3D.new()
	stone.vertex_color_use_as_albedo = true
	stone.vertex_color_is_srgb = true
	stone.roughness = .94
	_outcrops.set_material(stone)
	var instance := MeshInstance3D.new()
	instance.name = "MossAndSlate"
	instance.mesh = _outcrops.commit()
	root.add_child(instance)
	for pair in [Vector2(-5.3,-2.),Vector2(5.8,.9),Vector2(4.06,-4.6),Vector2(-1.4,-5.9),
			Vector2(-.28,4.8),Vector2(-3.95,3.45),Vector2(4.26,4.08),Vector2(-6.,1.)]:
		_reeds(b,pair)
	for x in [-3.5,-2.5,-1.5,-.5,4.5,5.5,6.5,7.5]:
		var lip := surface(Vector2(x,6.5))
		var foot := surface(Vector2(x,5.5))
		if lip <= foot: continue
		for j in 5:
			var h := (lip-foot)*_rng.randf_range(.12,.64)
			b.box(Vector3(x-.4+j*.2,lip-h*.5,5.97),Vector3(.145,h,.11),
					["#436443","#2d5146","#819d48"][j%3])
	for p in [Vector2(-4.5,4.5), Vector2(6.5,2.5), Vector2(-3.5,8.5)]:
		var foot := Vector3(p.x,surface(p),p.y)
		Castle.brazier(root,b,foot)
		b.solid(foot+U*.45,Vector3(.46,.9,.46))
	_lights = root.get_meta("flames",[])
	b.finish()

func _rock(b: Batch, at: Vector3):
	var xz := Vector2(at.x,at.y)
	var cell := _field[Vector2i(xz.floor())]
	var r := at.z
	var level: float = cell.rest
	var base: float = cell.ground-.12
	var h: float = level + r*.84 - base
	if h <= .04: return
	if cell.depth > 0.: rocks.append(at)
	var foot := Vector3(xz.x,base,xz.y)
	# A broken, irregular cap of moss over a dark basalt core.
	var tilt := _rng.randf_range(-.25,.25)
	var yaw := _rng.randf_range(0.,TAU)
	var peak := foot+Vector3(.1*r,h,-.06*r)
	var band := PackedVector3Array()
	var cap := PackedVector3Array()
	for j in 7:
		var axis := Vector3(cos(yaw),0.,sin(yaw))
		var span := r*_rng.randf_range(.88,1.10)
		band.append(foot+axis*span+U*(level-base+r*_rng.randf_range(.09,.37)))
		cap.append(peak+axis*span*_rng.randf_range(.41,.79)+U*r*(tilt*axis.x-.12))
		yaw += TAU/7.
	for j in 7:
		var k := (j+1)%7
		var low_a := Vector3(band[j].x,base,band[j].z)
		var low_b := Vector3(band[k].x,base,band[k].z)
		_facet(low_a,low_b,band[k],Color("354253"))
		_facet(low_a,band[k],band[j],Color("414a5e"))
		_facet(band[j],band[k],cap[k],Color("606c7c"))
		_facet(band[j],cap[k],cap[j],Color("748081") if j%3 else Color("566262"))
		_facet(cap[j],cap[k],peak,Color("719053") if j%2 else Color("66834e"))
	b.solid(foot + U*h*.53,Vector3(r*1.52,h,1.52*r))

func _facet(a: Vector3, b: Vector3, c: Vector3, tint: Color):
	_outcrops.set_normal((c-a).cross(b-a).normalized())
	_outcrops.set_color(tint)
	_outcrops.add_vertex(a)
	_outcrops.add_vertex(b)
	_outcrops.add_vertex(c)

func _reeds(b: Batch, xz: Vector2):
	for j in 8:
		var q := xz + Vector2(_rng.randf_range(-.33,.33),_rng.randf_range(-.24,.24))
		var base := surface(q)
		var p := Vector3(q.x,base,q.y)
		var h := _rng.randf_range(.38,.86) + maxf(0.,-base)
		b.box(p+U*h*.5,Vector3(.043,h,.046),"#9eab58")
		if j%2 == 0: b.box(p+U*h,Vector3(.09,.24,.09),"#d18038")
		for k in [-1,1]:
			var rot := Vector3(.28,_rng.randf_range(0.,TAU),k*.37)
			b.box(p + (Basis.from_euler(rot)*U)*h*.36,Vector3(.077,h*.84,.08),"#639841",rot)

func tick(seconds: float, player: Vector3):
	paint.plane.material.set_shader_parameter("player",player)
	paint.grass.tick(seconds,player)
	paint.trees.tick(seconds,player)
	if old_water.visible: paint.water.tick(seconds,player)
	for lamp in _lights:
		var phase: float = seconds*4.8+lamp.position.x
		lamp.light_energy = 2.8+.45*sin(phase)
		lamp.get_child(0).position = Vector3(.08*sin(phase),fposmod(.23*phase,.8),.07*cos(phase))
