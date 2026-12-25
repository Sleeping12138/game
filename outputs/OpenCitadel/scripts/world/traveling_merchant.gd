extends Node3D
## Only the visual follows the visitor. The shop position and its services stay in the world.
const Visitors = preload("res://scripts/world/floor_visitors.gd")
const ACTOR = preload("res://assets/npc/traveling_merchant/traveling_merchant.glb")
const IDLE_YAW := deg_to_rad(121.)
var player: AnimationPlayer
var model: Node3D
var _traded := false
var _visiting := false
var _last_tick := 0.

func _init(biome: String = ""):
	name = "TravelingMerchant"
	rotation.y = IDLE_YAW
	model = Visitors.scene(Visitors.SHOP, biome, ACTOR).instantiate()
	add_child(model)
	var pigment := ShaderMaterial.new()
	pigment.shader = preload("res://scripts/world/warrior_master.gdshader")
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.material_override = pigment
	player = model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# Shop sites are flat. Ground the boots even when forest shadows are disabled.
	var shadow := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.radial_segments = 12
	disk.height = .01
	disk.bottom_radius = .51
	disk.top_radius = .51
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_color = Color(.025,.04,.09,.47)
	disk.material = shade
	shadow.mesh = disk
	shadow.position.y = .012
	shadow.scale.z = .75
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func _ready():
	player.animation_set_next(&"idle", &"idle")
	player.animation_set_next(&"greet", &"idle")
	if player.has_animation(&"trade"): player.animation_set_next(&"trade", &"idle")
	player.play(&"idle")
	player.advance(0.)

# Queue one receipt gesture while the transaction menu has frozen the field.
func traded():
	_traded = player.has_animation(&"trade")

func pose(clock: float, offset: Vector3):
	var dt := clampf(clock - _last_tick, 0., .1)
	_last_tick = clock
	# Re-arm the greeting after the visitor has left the sanctuary.
	var distance := offset.length_squared()
	if not _visiting and distance < 3.6 * 3.6 and absf(offset.y) < 1.7:
		_visiting = true
		player.play(&"greet", .14)
	elif distance > 4.2 * 4.2:
		_visiting = false
	if _traded:
		_traded = false
		if _visiting: player.play(&"trade", .12)
	var target := IDLE_YAW
	if _visiting:
		# Ignore jitter directly under the NPC. The visual has no collision body.
		target = atan2(offset.x, offset.z) if offset.x*offset.x + offset.z*offset.z > .16 else rotation.y
	rotation.y = rotate_toward(rotation.y, target, dt*4.6)
	player.advance(dt)
