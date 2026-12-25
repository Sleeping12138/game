extends SceneTree
## godot --headless --path outputs/OpenCitadel -s tests/moonwood_lod_test.gd
## All tiers must be present even when a model is loaded by a dynamic name.
const Bank = preload("res://moon/bank.gd")
const Trees = preload("res://scripts/environment/trees.gd")
const Pine = Trees.Pine
const PROPS = ["awning","barrel","beacon","bookstone","boulder","bracken","bridge","causeway",
	"chapel","chest","crate","flycap","lantern","lily","pot","rampart","reed","shelf","snowbell","spruce"]
var failures := 0
var checks := 0

func check(ok: bool, label: String):
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func _initialize():
	exercise.call_deferred()

func exercise():
	var field := Node3D.new()
	root.add_child(field)
	var bank := Bank.new(.14, 2)
	for prop in PROPS:
		var previous := 10000
		for tier in 3:
			var mesh: Mesh = bank.asset(prop, tier)
			var triangles := mesh.get_faces().size() / 3
			var label := "%s %s" % [prop, Bank.LEVELS[tier]]
			check(mesh == bank.asset(prop,tier), label+" shared")
			check(triangles > 0 and triangles < previous, label+" reduced")
			previous = triangles
			check(mesh.get_surface_count() == 1, label+" single surface")
			var arrays := mesh.surface_get_arrays(0)
			for attrib in [Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_COLOR]:
				check(arrays[attrib] != null, label+" attribute "+str(attrib))
	var trees := Trees.new(.14, 2)
	var tree = trees.build(field, {"seed":63,"block":Vector3.ZERO,"pos":Vector3.ZERO}, 4.5)
	trees.build_grove(field, {"pos":Vector3.ZERO,"seed":1,"forest":PackedVector3Array([Vector3.ZERO,Vector3.RIGHT])})
	var grove := field.get_node("Pines") as MultiMeshInstance3D
	var rock = bank.one(field, Vector3.ZERO, "boulder")
	var bridge = bank.one(field, Vector3.ZERO, "bridge")
	bank.scatter("bracken", Vector3.ZERO)
	bank.finish(field, {"seed":77,"kind":"field","pos":Vector3.ZERO})
	var fern := field.get_node("Moon_bracken") as MultiMeshInstance3D
	var clock := 0.
	for lap in 3:
		for distance in [0., 6.9, 7.8, 10., 11.92, 12.6, 13.75, 15.8, 20., 29., 43., 31., 18., 11.1, 6., 1.]:
			var eye := Vector3.RIGHT * float(distance)
			clock += .1
			trees.tick(clock,eye)
			bank.tick(clock,eye)
			check(tree.visible and grove.visible and tree.position.is_zero_approx(), "trunk stays in place")
			check(is_equal_approx(tree.material_override.get_shader_parameter("elapsed"),clock), "shared wind clock")
			if distance == 0.:
				check(bridge.mesh == bank.asset("bridge",0) and rock.mesh == bank.asset("boulder",0), "near props")
				check(fern.multimesh.mesh == bank.asset("bracken",1 if bank.mobile else 0), "near fern")
			if distance == 7.8 and not bank.mobile:
				check(fern.multimesh.mesh == bank.asset("bracken",0), "fern exit band")
			if distance == 11.92 and not bank.mobile:
				check(tree.mesh == Pine.detailed, "tree exit band")
			if distance == 15.8 and not bank.mobile:
				check(bridge.mesh == bank.asset("bridge",1) and tree.mesh == Pine.middle and grove.multimesh.mesh == Pine.middle, "middle")
			if distance == 29.:
				check(bridge.mesh == bank.asset("bridge",2) and not fern.visible and tree.mesh == Pine.distant and grove.multimesh.mesh == Pine.distant, "far")
			if distance == 43.:
				check(not bridge.visible and not rock.visible, "distance cull")
			if distance == 6.:
				check(rock.visible and bridge.visible and fern.visible, "return")
	check(field.find_children("*","CollisionObject3D",true,false).is_empty(), "no extra collisions")
	print("Moonwood checks=",checks," failures=",failures," switches=",bank.switches)
	field.free()
	quit(int(failures>0))
