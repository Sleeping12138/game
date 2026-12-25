extends SceneTree
## godot --headless --fixed-fps 60 -s tests/prop_visibility.gd
## The isometric camera looks along -X,+Z. Cross its sightline behind each landmark.
const Run = preload("res://scripts/run/run.gd")
const World = preload("res://scripts/world/world.gd")
const Nav = preload("res://scripts/world/trail_nav.gd")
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

func check_old_map(run:Run):
	# Recorded pillar in the ruins on the old v7 map. Keep its biome and
	# restore the original obstruction to exercise the compressed save path.
	run.new_game(1436887809)
	var plan:=World.Plan.new()
	var expected:=plan.generate(1436887809)
	var point:=Vector3(6.435666,2.4,69.717987)
	# Expansion can insert parcels before this site. Match the original
	# eight-metre cell, then test that the ruin and its path are still open.
	var cell:=Vector2i(roundi(point.x / 8.),roundi(point.z / 8.))
	var site:int=expected.tiles.find_custom(func(tile): return tile.get("cell")==cell)
	check(site>=0,"recorded ruin site still exists")
	if site<0:return
	var parcel:Dictionary=expected.tiles[site]
	check(parcel.biome=="ruin" and not parcel.has("block"),"open ruin on fresh map")
	run.d.layout=expected.duplicate(true)
	run.d.objects=plan.objects
	var old:Dictionary=run.d.layout.tiles[site]
	old.prop="ruin"
	old.block=point-old.pos
	check(run.save() and run.restore() and run.save(),"load and cache old map")
	var cached:Dictionary=run.d.layout
	var restored:=World.new()
	root.add_child(restored)
	restored.setup(run)
	check(cached.tiles[site].has("block") and not is_same(cached,run.d.layout),"replace cached map without mutating it")
	check(run.d.layout==expected,"preserve map, biomes and roster without visual masks")
	var cover=restored._landscape.understory
	check(not cover.pavers.is_empty() and not cover.fallen.is_empty() and not cover.meadows.is_empty(),"ruins, ash and combat clearings")
	restored._refresh(point)
	await physics_frame
	var nav:=Nav.new(restored,run.d)
	check(not nav._solid.has(Nav.cell(point)),"no pillar in navigation")
	var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*3.,point+Vector3.UP*.35,1)
	check(restored.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"no invisible collision")
	restored.free()
	check(run.save() and run.restore() and run.d.layout==expected,"clean map persists")

func test():
	var saves:=DirAccess.create_temp("dusk_field_props")
	var run:=Run.new(saves.get_current_dir())
	run.new_game(1)
	root.add_child(world)
	world.setup(run)
	var pine_seen:=false
	for t in run.d.layout.tiles:
		if not t.has("block"):continue
		check(t.get("prop","")=="pine","only trees have landmark collisions")
		if not pine_seen and t.get("prop","")=="pine":
			await observe(t.prop,t.pos+t.block,t.id)
			pine_seen=true
	check(pine_seen,"single pine")
	var wall=run.d.objects.wall
	await observe("wall",wall.pos)
	check(not world.visible_at(run.d.objects.letter.pos),"fog beyond intact wall")
	wall.used=true
	world._refresh(world._last)
	world._animate(world._last)
	check(not world._props.has("wall"),"destroyed wall removed")
	check(world.visible_at(run.d.objects.letter.pos),"cache revealed")
	world.free()
	await check_old_map(run)
	print("Prop visibility checks=",checks," failures=",failures)
	quit(int(failures>0))
