extends Node3D
## Visual only. The world owns the position and the existing interaction.
const Visitors = preload("res://scripts/world/floor_visitors.gd")
const ACTOR = preload("res://assets/npc/warrior_master/warrior_master.glb")
const IDLE_YAW := deg_to_rad(121.) # +Z faces the default camera, slightly toward the seal.
var model: Node3D
var player: AnimationPlayer
var _visiting := false
var _known := -1
var _last_tick := 0.

func _init(biome: String = ""):
	name = "WarriorMaster"
	rotation.y = IDLE_YAW
	model = Visitors.scene(Visitors.MASTER, biome, ACTOR).instantiate()
	add_child(model)
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://scripts/world/warrior_master.gdshader")
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.material_override = cloth
	player = model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func _ready():
	for clip in [&"idle", &"greet", &"teach"]: player.animation_set_next(clip, &"idle")
	player.play(&"idle")
	player.advance(0.)

# Follow simulation time. Menus freeze both the gesture and the game.
# Learning adds a slot, while levelling a skill leaves the count unchanged.
func pose(clock: float, offset: Vector3, known: int):
	var dt := clampf(clock - _last_tick, 0., .1)
	_last_tick = clock
	var distance := offset.length_squared()
	var entered := distance < 5.75 and absf(offset.y) < 1.7
	if entered and _known >= 0 and known > _known:
		player.play(&"teach", .12)
	elif entered and not _visiting:
		player.play(&"greet", .12)
	_known = known
	# Give the interaction boundary some room so a single step won't replay the bow.
	if entered: _visiting = true
	elif distance > 8.41: _visiting = false
	var target := IDLE_YAW
	if _visiting:
		target = atan2(offset.x,offset.z) if offset.x*offset.x+offset.z*offset.z>.16 else rotation.y
	rotation.y = rotate_toward(rotation.y,target,dt*3.8)
	player.advance(dt)
