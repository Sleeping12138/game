extends SceneTree
## godot --headless --fixed-fps 60 -s tests/prop_visibility.gd
## The isometric camera looks along -X,+Z. Cross its sightline behind each landmark.
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const BACK = Vector3(-1,0,1)
var world := World.new()
var failures := 0
var checks := 0

func _initialize():
	test.call_deferred()

func check(ok:bool, label:String):
	checks+=1
	if not ok:
		printerr("FAIL ",label)
		failures+=1

func observe(kind:String, center:Vector3, tile:int=-1):
	for offset in [-BACK, BACK, BACK*2.0]:
		var feet:Vector3=center+offset*1.25
		feet.y=world.ground(feet)
		world._refresh(feet)
		world._animate(feet)
		var node:Node3D=world._props.get("wall") if tile<0 else world._tiles.get(tile)
		check(node!=null, kind+" loaded")
		if not node: return
		var meshes=node.find_children("*","MultiMeshInstance3D",true,false)
		check(not meshes.is_empty(),kind+" geometry")
		for mesh in meshes:
			check(mesh.is_visible_in_tree(),kind+" fully visible at "+str(feet))
	await physics_frame
	var ray:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*6.,center+Vector3.UP,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty(),kind+" collision")

func test():
	var run=Run.new("user://test_props_"+str(Time.get_ticks_usec()))
	run.new_game(1)
	root.add_child(world)
	world.setup(run)
	var found:={}
	for t in run.d.layout.tiles:
		if not t.has("block") or found.has(t.prop): continue
		await observe(t.prop,t.pos+t.block,t.id)
		found[t.prop]=true
	check(found.has_all(["pine","ruin"]),"pine and stone pillar")
	var wall=run.d.objects.wall
	await observe("wall",wall.pos)
	check(not world.visible_at(run.d.objects.letter.pos),"fog beyond intact wall")
	wall.used=true
	world._refresh(world._last)
	world._animate(world._last)
	check(not world._props.has("wall"),"destroyed wall removed")
	check(world.visible_at(run.d.objects.letter.pos),"cache revealed")
	world.free()
	print("Prop visibility checks=",checks," failures=",failures)
	quit(int(failures>0))
