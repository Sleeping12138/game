extends SceneTree
const Run=preload("res://scripts/run/run.gd")
const World=preload("res://scripts/world/world.gd")
func _initialize(): exercise.call_deferred()
func exercise():
	var run=Run.new("user://world_perfdiff")
	for seed_value in [101,1,14,354,2,3,4,123,456,789]:
		run.new_game(seed_value)
		var d=run.d
		d.run_id="perf"
		var w=World.new()
		root.add_child(w)
		var h=CharacterBody3D.new()
		root.add_child(h)
		w.setup(run)
		record(w,d,seed_value,-1)
		var last=d.pos
		for tile in d.layout.tiles:
			if tile.kind=="secret" or tile.kind=="hidden":d.objects.wall.used=true
			for i in 3:
				h.position=last.lerp(tile.pos,(i+1)/3.)
				d.elapsed+=.17
				w.tick(.17,h)
				for sub in ((tile.id+i)%5):
					d.elapsed+=.016
					w.tick(.016,h)
				if tile.id%9 == 0:
					run.drop(run.potion("hp" if i==0 else "mp"),h.position)
			last=tile.pos
			record(w,d,seed_value,tile.id)
		w.free()
		h.free()
		await process_frame
	quit()
var collision={}
var mesh={}
func record(w,d,n,i):
	var shapes=[]
	var shown=[]
	for key in w._tiles:
		var tile=w._tiles[key]
		if not collision.has(tile.get_instance_id()):
			var all=[]
			for sh in tile.find_children("*","CollisionShape3D",true,false):
				var geometry
				if sh.shape is ConcavePolygonShape3D: geometry=sh.shape.get_faces()
				elif sh.shape is ConvexPolygonShape3D: geometry=sh.shape.points
				else: geometry=sh.shape.size
				all.append([sh.global_transform,geometry,sh.get_parent().collision_layer])
			collision[tile.get_instance_id()]=hash(all)
		shapes.append(collision[tile.get_instance_id()])
		if tile.visible:
			shown.append([key,visible_geometry(tile)])
	for key in w._props:
		var p=w._props[key]
		if p.visible:shown.append([key,visible_geometry(p)])
	print(n," ",i," ",hash(d.seen)," ",hash(shapes)," ",hash(shown)," ",hash(w.spikes())," ",hash(w._safe))
func visible_geometry(node):
	var visible=[]
	for m in node.find_children("*","MultiMeshInstance3D",true,false):
		if not m.is_visible_in_tree():continue
		var mm=m.multimesh
		var key=mm.get_instance_id()
		if not mesh.has(key):
			var data=[]
			for i in mm.instance_count:
				var color=mm.get_instance_color(i) if mm.use_colors else Color.WHITE
				var custom=mm.get_instance_custom_data(i) if mm.use_custom_data else Color.BLACK
				data.append([mm.get_instance_transform(i),color,custom])
			mesh[key]=hash(data)
		visible.append([m.global_transform,mm.mesh.get_class(),mm.visible_instance_count,mesh[key]])
	for m in node.find_children("*","OmniLight3D",true,false):
		visible.append([m.global_transform,m.light_energy,m.light_color])
	var ordered=visible.map(func(e):return hash(e))
	ordered.sort()
	return hash(ordered)
