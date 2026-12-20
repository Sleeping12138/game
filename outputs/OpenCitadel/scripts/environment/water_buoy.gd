extends MeshInstance3D
## Moored timber. Adapts the fast and multi-probe buoyancy modes of
## Taillight Games' buoyancy.gd to the run clock. No physics layers or bodies.
const WaveField = preload("res://scripts/environment/water_waves.gd")
const PROBES := [Vector3(-.37,0.,-.15), Vector3(-.37,0.,.15), Vector3(.37,0.,-.15), Vector3(.37,0.,.15)]
const THICKNESS := .19
const GRAVITY := 9.8
const MASS := 4.
const DAMPING := 7.0
const FULL_DISPLACEMENT := 1.9 * MASS * GRAVITY
static var _timber: ArrayMesh
var anchor: Vector3
var velocity := 0.
var spin := Vector2.ZERO
var _local_y: float

func _init(local_position: Vector3, world_position: Vector3, yaw: float):
	name = "Driftwood"
	position = local_position
	_local_y = position.y
	anchor = world_position
	rotation.y = yaw
	if not _timber: _timber = _build_timber()
	mesh = _timber
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _build_timber() -> ArrayMesh:
	# Three salvaged boards, two bands and brass pins in one opaque draw.
	var batch := SurfaceTool.new()
	batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := BoxMesh.new()
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for part in [
		[Vector3(-.07,0,-.18),Vector3(1.02,.17,.157),"#a96643"],
		[Vector3(.06,0,0),Vector3(.99,.19,.17),"#d29254"],
		[Vector3(.0,0,.18),Vector3(.92,.15,.16),"#ad7042"],
		[Vector3(-.27,0,0),Vector3(.088,.205,.54),"#47353a"],
		[Vector3(.27,0,0),Vector3(.088,.205,.54),"#47353a"],
		[Vector3(-.27,.106,0),Vector3(.08,.018,.08),"#e9ba6e"],
		[Vector3(.27,.106,0),Vector3(.08,.018,.08),"#e9ba6e"],
	]:
		for i in indices:
			batch.set_color(Color(part[2]))
			batch.set_normal(normals[i])
			batch.add_vertex(part[0] + vertices[i]*part[1])
	batch.index()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = .94
	batch.set_material(mat)
	return batch.commit()

func reset_float(waves: WaveField):
	position.y = _local_y + waves.calc_water_height(anchor, anchor.y) - anchor.y
	rotation = Vector3(0.,rotation.y,0.)
	velocity = 0.
	spin = Vector2.ZERO
	visible = true

func advance(dt: float, waves: WaveField, fast: bool):
	# Fixed mooring in XZ. Integrate heave plus roll and pitch, including
	# restoring torque and damping. A single probe suffices at low detail.
	if fast and (spin != Vector2.ZERO or rotation.x != 0. or rotation.z != 0.):
		# A live quality switch must not freeze the previous wave slope.
		spin = Vector2.ZERO
		rotation = Vector3(0.,rotation.y,0.)
	var centre := anchor + Vector3.UP*(position.y-_local_y)
	var force := -MASS*GRAVITY
	var torque := Vector2.ZERO
	for probe in ([Vector3.ZERO] if fast else PROBES):
		var p: Vector3 = centre + basis*probe
		var water_y := waves.calc_water_height(p, anchor.y)
		var submerged := clampf(.5+(water_y-p.y)/THICKNESS, 0., 1.)
		if submerged <= 0.: continue
		var arm := Vector2(-probe.z, probe.x)
		var speed := velocity + spin.dot(arm)
		var lift := FULL_DISPLACEMENT*submerged - speed*DAMPING*MASS
		if not fast: lift /= PROBES.size()
		force += lift
		torque += lift*arm
	velocity += (force/MASS)*dt
	position.y += velocity*dt
	if not fast:
		# Diagonal inertia of a 1.04 x 0.19 x 0.54 m rectangular bundle.
		spin += torque * dt / Vector2(.109, .373)
		rotation.x = clampf(rotation.x + spin.x*dt, -.23, .23)
		rotation.z = clampf(rotation.z + spin.y*dt, -.23, .23)
