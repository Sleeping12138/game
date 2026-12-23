extends "res://scripts/world/world.gd"
## Test-scene variant of the actual world. The only load window is the whole
## generated map, including the optional hidden shelf. No Run, save or actor.
var low_point := Vector3(0, INF, 0)
var high_point := Vector3(0, -INF, 0)
var bounds: AABB
var triangles := 0

func assemble(layout: Dictionary, objects: Dictionary):
	var data := {"layout":layout, "objects":objects, "seen":{}, "pos":layout.spawn,
		"seed":layout.terrain.world_seed, "angel":false, "elapsed":0.,
		"boss_dead":false, "locked":false, "enemies":{}}
	setup({"d":data, "settings":{"environment_quality":2}})
	_measure()
	# Keep the real renderer, but there is no character to reveal.
	_landscape.plane.material.set_shader_parameter("reveal_hero",false)
	_landscape.grass.material.set_shader_parameter("reveal_hero",false)

func _refresh(_p: Vector3):
	for t in d.layout.tiles:
		d.seen[t.id] = true
		var tile := Node3D.new()
		tile.position = t.pos
		_build(tile, t, Castle.Build.FULL)
		add_child(tile)
		_tiles[t.id] = tile
	for id in d.objects:
		var o: Dictionary = d.objects[id]
		if not active(o): continue
		if o.kind in ["shop", "forge"]: _safe.append(o.pos)
		var prop := Node3D.new()
		prop.position = o.pos
		Props.build(prop,o)
		add_child(prop)
		_props[id] = prop

func _measure():
	bounds = AABB(d.layout.spawn, Vector3.ZERO)
	for t in d.layout.tiles:
		var p: Vector3 = t.pos
		var half_tile := Vector3(t.size.x,0,t.size.y)*.5
		bounds = bounds.expand(p-half_tile).expand(p+half_tile)
		if t.has("surface"):
			for z in 8:
				for x in 8:
					var sample := Vector3(p.x+x-3.5,t.surface[(z+1)*10+x+1],p.z+z-3.5)
					if sample.y>high_point.y: high_point=sample
					if sample.y<low_point.y: low_point=sample
		else:
			for q in [p-half_tile, p+half_tile]:
				q.y=Plan.height(t,q)
				if q.y>high_point.y: high_point=q
				if q.y<low_point.y: low_point=q
	bounds = bounds.expand(high_point).expand(low_point)
	# Count exposed soil triangles, not water, rocks, trees or editor overlays.
	for node: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		var mesh := node.mesh
		if not mesh or not node.is_in_group("terrain_surface"): continue
		for i in mesh.get_surface_count():
			if mesh is ArrayMesh:
				var n:int = mesh.surface_get_array_index_len(i)
				triangles += (n if n>0 else mesh.surface_get_array_len(i)) / 3
			else:
				triangles += mesh.get_faces().size()/3
