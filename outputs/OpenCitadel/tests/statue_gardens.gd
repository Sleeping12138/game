extends SceneTree
## godot --headless -s tests/statue_gardens.gd
const Plan=preload("res://scripts/world/layout.gd")
const Cover=preload("res://scripts/world/understory.gd")
const Trees=preload("res://scripts/environment/trees.gd")
var checks:=0
var failures:=0

func check(ok:bool,label:String):
	checks+=1
	if not ok:
		failures+=1
		if failures<=10:printerr("FAIL ",label)

func render_patch(tile:Dictionary,cover:Cover) -> Array:
	var container:=Node3D.new()
	var garden=cover.gardens[tile.id]
	garden.paint(container,tile,cover)
	var site:=container.get_node("StatueGarden_"+garden.kind)
	check(site.position+tile.pos==garden.center,"root "+garden.kind)
	check(not site.find_children("*","CollisionObject3D",true,false).size(),"visual only")
	check(site.has_node("WornEarth") and site.has_node("ForestFloor"),"ground and leaves")
	var count:=0
	var signature:=[]
	var triangles:=0
	for obj in site.get_children():
		if obj is MeshInstance3D:
			var mesh:Mesh=obj.mesh
			for i in mesh.get_surface_count():
				var arrays:=mesh.surface_get_arrays(i)
				signature.append(hash(arrays[Mesh.ARRAY_VERTEX]))
			triangles+=mesh.get_faces().size()/3
		elif obj is MultiMeshInstance3D:
			triangles+=obj.multimesh.instance_count*obj.multimesh.mesh.get_faces().size()/3
		if obj.scene_file_path.is_empty():continue
		count+=1
		check(obj.scene_file_path==Cover.Garden.Relic[garden.kind].resource_path,"local prop "+garden.kind)
		var delta:Vector3=garden.facing*obj.position
		var cell:=Vector2i(roundi(delta.x),roundi(delta.z))
		check(garden.cells.has(cell),"prop on dry cell")
		var clearance:float=delta.y-garden.cells.get(cell,-100.)
		check(clearance>-.04 and clearance<=(.4 if garden.kind=="fox" else .03),"rest on surface "+garden.kind)
		signature.append(hash(obj.transform))
	check(count>0,"at least one story prop "+garden.kind)
	container.free()
	return [signature,triangles]

func inspect(key:int,small:bool):
	var cfg=Plan.Settings.preset(3 if small else 4)
	if small:
		cfg.map_width=240
		cfg.map_depth=240
	var plan:=Plan.new()
	var layout:=plan.generate(key,cfg)
	if layout.is_empty():
		check(false,"valid layout")
		return
	var objects:=plan.objects.duplicate(true)
	var tiles:Array=layout.tiles.duplicate(true)
	var cover:=Cover.new()
	cover.prepare(layout,plan.objects)
	check(cover.gardens.size()==5,"all gardens loaded")
	var order:=cover.gardens.keys()
	var baseline:={}
	var parcels:={}
	for t in layout.tiles:
		if t.has("surface"):parcels[t.cell]=t
	for id in order:
		var g=cover.gardens[id]
		for cell in g.cells:
			var p:Vector3=g.center+Vector3(cell.x,0,cell.y)
			var t:Dictionary=parcels[Cover.Garden.parcel(p)]
			var i:=floori(p.x-t.pos.x)+5+10*(floori(p.z-t.pos.z)+5)
			check(t.depth[i]<=0. and t.trail[i]==0,"no water or trail")
			check(absf(g.center.y+g.cells[cell]-Plan.height(t,p))<.001,"follows terrain")
		baseline[id]=render_patch(layout.tiles[id],cover)
		print("seed=",key," ",g.kind," triangles=",baseline[id][1]," stepped=",g.stepped)
	order.reverse()
	for id in order:
		check(render_patch(layout.tiles[id],cover)==baseline[id],"independent of stream order")
	check(plan.objects==objects and layout.tiles==tiles,"no changes to saved data")

func _initialize():
	inspect(354,false)
	inspect(32,true)
	inspect(1012,true)
	var trees:=Trees.new(1.)
	trees.landmarks.append(Vector3.ZERO)
	check(trees._height_scale(Vector3(19.,0,-9.),1.8)<1.2,"tall foreground spruce")
	check(is_equal_approx(trees._height_scale(Vector3(-19.,0,9.),1.8),1.8),"backdrop intact")
	check(is_equal_approx(trees._height_scale(Vector3(9.,0,19.),1.8),1.8),"lateral trees intact")
	print("Garden checks=",checks," failures=",failures)
	quit(int(failures>0))
