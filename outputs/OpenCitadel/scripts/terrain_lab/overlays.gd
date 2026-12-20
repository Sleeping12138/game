extends Node3D
## All overlays are derived on demand from a single generation. They never
## change the world or interact with gameplay physics.
const Navigation = preload("res://scripts/world/trail_nav.gd")
const Plan = preload("res://scripts/world/layout.gd")
const PALETTE := [Color("efc37c"),Color("68c8ff"), Color("56eac6")]
var field
var layers := {}
var edges := PackedVector3Array()
var colors := PackedColorArray()

func show_layer(index: int, enabled: bool):
	if enabled and not layers.has(index):
		match index:
			0: _chunks()
			1: _colliders()
			2: _routes()
		if edges.is_empty(): return
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = PALETTE[index] if colors.is_empty() else Color.WHITE
		mat.vertex_color_use_as_albedo = not colors.is_empty()
		mat.vertex_color_is_srgb = true
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = edges
		if not colors.is_empty(): arrays[Mesh.ARRAY_COLOR]=colors
		var geometry := ArrayMesh.new()
		geometry.add_surface_from_arrays(Mesh.PRIMITIVE_LINES,arrays)
		geometry.surface_set_material(0,mat)
		var view := MeshInstance3D.new()
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.mesh = geometry
		add_child(view)
		layers[index] = view
		edges.clear()
		colors.clear()
	if layers.has(index): layers[index].visible=enabled

func _chunks():
	var groups:={}
	for t in field.d.layout.tiles:
		if t.has("cell"): groups[t.cell]=field._groups[t.id]
	for t in field.d.layout.tiles:
		# Trace each side at the height of the actual boundary cells.
		for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			if t.has("cell"):
				var neighbour:Vector2i=t.cell+Vector2i(direction.x,direction.z)
				if groups.get(neighbour)==groups[t.cell]: continue
			var axis: Vector3 = direction.cross(Vector3.UP)
			var extent:float=t.size.x if direction.x else t.size.y
			var length:float=t.size.y if direction.x else t.size.x
			var side: Vector3 = t.pos + direction * (extent*.5-.035)
			var n := ceili(length)
			var last: Vector3
			for i in n:
				var a:Vector3 = side + axis * length * (float(i)/n-.5)
				var b:Vector3 = a + axis * (length/n)
				var y := Plan.height(t,(a+b)*.5)+.10
				a.y = y if t.has("surface") else Plan.height(t,a)+.10
				b.y = y if t.has("surface") else Plan.height(t,b)+.10
				if i>0 and absf(last.y-a.y)>.005:
					edges.append(last)
					edges.append(a)
				edges.append(a)
				edges.append(b)
				last=b

func _colliders():
	for shape: CollisionShape3D in field.find_children("*","CollisionShape3D",true,false):
		if shape.disabled or not shape.shape: continue
		var mesh := shape.shape.get_debug_mesh()
		for i in mesh.get_surface_count():
			var data := mesh.surface_get_arrays(i)
			var v: PackedVector3Array = shape.global_transform * data[Mesh.ARRAY_VERTEX]
			var indices = data[Mesh.ARRAY_INDEX]
			if indices==null: edges.append_array(v)
			else:
				for key in indices: edges.append(v[key])
	# The line must be just above a coincident solid face.
	edges=Transform3D(Basis.IDENTITY,Vector3.UP*.055)*edges

func _routes():
	var nav = Navigation.new(field,field.d)
	var cells := {}
	for t in field.d.layout.tiles:
		var start := Vector2i(floori(t.pos.x-t.size.x*.5),floori(t.pos.z-t.size.y*.5))
		for z in ceili(t.size.y):
			for x in ceili(t.size.x):
				var at := start+Vector2i(x,z)
				if nav.passable(at):
					cells[at]=Vector3(at.x+.5,nav.floor_y(at)+.13,at.y+.5)
	# Draw actual walkable transitions, including parcel crossings. A red tick
	# on a missing link marks a blocked direction without covering the terrain.
	for at: Vector2i in cells:
		var a: Vector3=cells[at]
		for d in [Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]:
			var q: Vector2i=at+d
			if cells.has(q) and nav.connected(at,q):
				if d.x+d.y<0: continue
				var b:Vector3=cells[q]
				var step:=(a+b)*.5
				step.y=maxf(a.y,b.y)
				edges.append(a)
				edges.append(step)
				edges.append(step)
				edges.append(b)
				for i in 4: colors.append(PALETTE[2])
			else:
				var delta:=Vector3(d.x,0,d.y)
				edges.append(a+delta*.16)
				edges.append(a+delta*.39)
				colors.append(Color("ff7062"))
				colors.append(Color("ff7062"))
