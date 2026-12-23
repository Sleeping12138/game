extends RefCounted
## Rigid, grip-centred exports. One mesh per scene, shared between field and portrait.
const SLOTS = {
	"Head":"head", "Chest":"chest", "Thigh.L":"legs", "Thigh.R":"legs",
	"Foot.L":"feet", "Foot.R":"feet"
}
const MODELS = {
	"tusk_lance": preload("res://assets/gear/tusk_lance.glb"),
	"spider_sword": preload("res://assets/gear/spider_sword.glb"),
	"mountain_maul": preload("res://assets/gear/mountain_maul.glb"),
	"blood_greatsword": preload("res://assets/gear/blood_greatsword.glb"),
	"bear_axe": preload("res://assets/gear/bear_axe.glb"),
	"bell_scythe": preload("res://assets/gear/bell_scythe.glb"),
	"helm": preload("res://assets/gear/helm.glb"),
	"plate": preload("res://assets/gear/plate.glb"),
	"legs": preload("res://assets/gear/legs.glb"),
	"boots": preload("res://assets/gear/boots.glb"),
	"wings": preload("res://assets/gear/wings.glb"),
}

static func attach(parent: Node3D, id: String) -> MeshInstance3D:
	var scene: Node = MODELS[id].instantiate()
	var part: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	part.get_parent().remove_child(part)
	scene.free()
	part.name = "Paint"
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
