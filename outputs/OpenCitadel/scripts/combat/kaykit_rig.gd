extends Node3D
## 只管理怪物外观。角色和装备共用导入资源，各自独立采样战斗时钟。
const Stats = preload("res://data/enemies.gd")
# 删除某一行即可让该类型回到原来的程序模型。
const LOADOUT = {
	"guard": ["blade", "buckler"],
	"archer": ["crossbow"],
	"knight": ["longsword"],
	"mage": ["staff"],
	"boss": ["greatsword", "shield", "crown"],
	"slime": [],
	"bat": [],
	"mushroom": [],
}
static var _scenes := {}
static var paint: StandardMaterial3D
var player: AnimationPlayer
var skeleton: Skeleton3D
var head: BoneAttachment3D
var weapon: Node3D
var crown: MeshInstance3D

static func warm(id: String) -> void:
	for item in [id] + LOADOUT[id]:
		if not _scenes.has(item):
			_scenes[item] = load("res://assets/monsters/%s.glb" % item)

func _attach(label: String, bone: String) -> BoneAttachment3D:
	# Keep Body/Head and Body/RightHand available to visual effects.
	var joint := BoneAttachment3D.new()
	joint.name = label
	add_child(joint)
	joint.use_external_skeleton = true
	joint.external_skeleton = joint.get_path_to(skeleton)
	joint.bone_name = bone
	return joint

func build(id: String) -> void:
	name = "Body"
	warm(id)
	var figure: Node3D = _scenes[id].instantiate()
	add_child(figure)
	skeleton = figure.find_children("*", "Skeleton3D", true, false)[0]
	player = figure.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	head = _attach("Head", "head")
	var items: Array = LOADOUT[id]
	if items.is_empty():
		weapon = Node3D.new()
		weapon.name = "RightHand"
		add_child(weapon)
	else:
		weapon = _attach("RightHand", "weapon_socket")
		weapon.add_child(_scenes[items[0]].instantiate())
	if items.size() > 1:
		_attach("LeftHand", "shield_socket").add_child(_scenes[items[1]].instantiate())
	if items.size() > 2:
		head.add_child(_scenes[items[2]].instantiate())
		crown = head.find_children("*", "MeshInstance3D", true, false)[0]
	if not paint:
		paint = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.roughness = .78
		paint.emission_enabled = true
		paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		paint.emission = Color.WHITE
		paint.emission_energy_multiplier = .21
	for mesh in find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = paint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready() -> void:
	sample(0., 0., -1.)

# The action clock distinguishes the two sides of a swing, even on the first
# frame after waking a pooled enemy. The visual never advances the state machine.
static func attack_time(state: Dictionary, wind: float, strike: float) -> float:
	if state.is_empty():
		if wind > 0.: return .4 * wind
		return .4 + .25 * absf(strike) if strike != 0. else -1.
	if state.stun > 0. or state.mode == "idle" or state.action.is_empty(): return -1.
	var move: Dictionary = Stats.ATTACKS[state.action]
	# In the clip, 40% is full wind-up and 65% is extension. Melee and
	# spell hits can happen on the first active tick. Start the forward
	# swing in the last 90 ms of the warning so the pose matches contact.
	var early: bool = state.action in ["sword", "sweep", "combo", "quake", "shock", "orb", "call"]
	match state.mode:
		"wind":
			if early:
				if state.time <= .09: return lerpf(.63, .4, state.time / .09)
				return .4 * (move.wind - state.time) / (move.wind - .09)
			return .4 * wind
		"act":
			var progress := clampf(1. - state.time / move.duration, 0., 1.)
			if state.action == "combo":
				# Two cuts, matching the two contact windows in Brain._contact.
				if progress < .2: return lerpf(.63, .72, progress / .2)
				if progress < .43: return lerpf(.72, .4, (progress - .2) / .23)
				return lerpf(.4, .72, smoothstep(.43, .65, progress))
			if state.action in ["rush", "charge"]:
				return lerpf(.4, .72, smoothstep(0., .32, progress))
			return lerpf(.63 if early else .4, .72, progress)
		"rest":
			var recovery: float = (move.rest - state.time) / .24
			if recovery < 1.: return lerpf(.72, 1., recovery)
	return -1.

func sample(clock: float, stride: float, attack: float) -> void:
	var clip := &"walk" if stride > 0. else &"idle"
	if attack >= 0.: clip = &"attack"
	if player.current_animation != clip:
		player.play(clip)
	var length := player.current_animation_length
	player.seek(attack * length if attack >= 0. else fposmod(clock, length), true)
