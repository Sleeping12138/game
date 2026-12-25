extends RefCounted
## Rigid, grip-centred exports. One mesh per scene, shared between field and portrait.
const SLOTS = {
	"Head":"head", "Chest":"chest", "Thigh.L":"legs", "Thigh.R":"legs",
	"Foot.L":"feet", "Foot.R":"feet"
}
const MODELS = {
	"bridal_robe":preload("res://assets/regalia/bridal_robe.glb"),
	"fate_brush":preload("res://assets/regalia/fate_brush.glb"),
	"moon_blade":preload("res://assets/regalia/moon_blade.glb"),
	"phoenix_crown":preload("res://assets/regalia/phoenix_crown.glb"),
	"shade_boots":preload("res://assets/regalia/shade_boots.glb"),
	"river_trident":preload("res://assets/regalia/river_trident.glb"),
	"chain_blade":preload("res://assets/ember_gear/chain_blade.glb"),
	"maw_helm":preload("res://assets/ember_gear/maw_helm.glb"),
	"phoenix_sword":preload("res://assets/ember_gear/phoenix_sword.glb"),
	"return_sword":preload("res://assets/ember_gear/return_sword.glb"),
	"whale_plate":preload("res://assets/ember_gear/whale_plate.glb"),
	"sting_lance": preload("res://assets/cave/sting_lance.glb"),
	"roll_plate": preload("res://assets/cave/roll_plate.glb"),
	"ember_maul": preload("res://assets/cave/ember_maul.glb"),
	"tide_axe": preload("res://assets/cave/tide_axe.glb"),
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

static func spine(white:bool)->ShaderMaterial:
	var ink:=ShaderMaterial.new()
	ink.shader=preload("res://shaders/phoenix_spine.gdshader")
	ink.set_shader_parameter("white_flame",white)
	return ink
