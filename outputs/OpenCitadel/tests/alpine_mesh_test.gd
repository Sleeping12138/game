extends SceneTree
## Exercise the same renderer and static physics used by a streamed field.
## The high parcel owns all four cliff faces, including both chunk boundaries.
const Field=preload("res://scripts/world/field_paint.gd")
const Castle=preload("res://scripts/world/castle.gd")
const UP=Vector3.UP
var paint:=Field.new(1.5)
var stage:=Node3D.new()
var count:=0
var failed:=0

func _initialize(): run.call_deferred()

func check(ok:bool,label:String):
	count+=1
	if not ok:
		failed+=1
		push_error(label)

func sample(cx:int) -> Dictionary:
	var y:=2. if cx==0 else 0.
	var t:={"kind":"field","biome":"moss","pos":Vector3(8*cx,y,0),
		"cell":Vector2i(cx,0),"water":-.52,"seed":51+cx,"exits":[],
		"forest":PackedVector3Array(),"surface":PackedFloat32Array(),
		"depth":PackedFloat32Array(),"levels":PackedFloat32Array(),
		"trail":PackedByteArray(),"rock":PackedByteArray(),"shade":PackedByteArray()}
	for z in range(-5,5):
		for x in range(cx*8-5,cx*8+5):
			var high:bool=x>=-4 and x<4 and z>=-4 and z<4
			var top:=12. if high else -1.
			var level:=-.52 if x<8 else -.58
			t.surface.append(top)
			t.depth.append(level-top)
			t.levels.append(level)
			for key in ["trail","rock","shade"]: t[key].append(0)
	t.ground=t.surface.duplicate()
	if cx==0:
		t.forest.append(Vector3(-1.25,12.-y,1.3))
		t.forest.append(Vector3(2.31,12.-y,2.34))
	return t

func ray(point:Vector3,dir:Vector3,height:float,normal:Vector3):
	var space:=stage.get_world_3d().direct_space_state
	var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point,point+dir,1))
	check(not hit.is_empty() and hit.position.distance_to(point+dir.normalized()*height)<.002 and
		hit.normal.is_equal_approx(normal),"ray %s -> %s, hit %s" % [point,dir,hit])

func run():
	root.add_child(stage)
	var plateau:Dictionary
	var chunks:Array[Node3D]=[]
	for x in range(-1,2):
		var t:=sample(x)
		var node:=Node3D.new()
		node.position=t.pos
		stage.add_child(node)
		chunks.append(node)
		paint.build(node,t,Castle.Build.COLLISION)
		paint.build(node,t,Castle.Build.VISUAL)
		var shape:ConcavePolygonShape3D=node.get_child(0).get_child(0).shape
		var geo:MeshInstance3D=node.get_node("TerrainSurface")
		var expected:=30 if x==0 else 6 # 2 triangles per exposed rectangle
		check(shape.get_faces().size()==expected,"physics merge at %s"%x)
		check(geo.mesh.get_faces().size()==expected,"surface merge at %s"%x)
		check(geo.mesh.get_faces()==shape.get_faces(),"matching winding at %s"%x)
		if x==0: plateau=t
	paint.tick(.1,Vector3.ZERO)
	await physics_frame
	await physics_frame
	# Observe the bare terrain even below the forest cylinders.
	for z in range(-4,4):
		for x in range(-12,12):
			var high:bool=x>=-4 and x<4
			var y:=12. if high else -1.
			ray(Vector3(x+.5,y+.02,z+.5),Vector3.DOWN*2.,.02,UP)
	for d in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		ray(d*6+UP*5.,-d*3.,2.,d)
	ray(Vector3(8,1,2),Vector3.DOWN*4,2.,UP)
	ray(Vector3(-2,13,1.3),Vector3.RIGHT,.40,Vector3.LEFT)
	check(chunks[1].get_node("Pines").multimesh.instance_count==2,"forest batching")
	check(paint.water.level_at(Vector3(-9.2,0,0))<0.,"negative parcel coordinate")
	check(is_equal_approx(paint.water.level_at(Vector3(7.9,0,0)),-.52),"upper waterline")
	check(is_equal_approx(paint.water.level_at(Vector3(8.1,0,0)),-.58),"lower waterline")
	check(not is_finite(paint.water.level_at(Vector3.ZERO)),"dry summit")
	check(chunks[2].get_node("Water").mesh.get_faces().size()==(64+8)*6,"continuous cascade faces")
	check(paint.water.active_buoys().size()>0,"floating timber")
	var roots:PackedFloat32Array=paint.grass._scatter(plateau)
	check(not roots.is_empty() and roots==paint.grass._scatter(plateau),"seeded grass")
	for i in range(7,roots.size(),16):
		check(absf(roots[i]+plateau.pos.y-12.)<.01,"grass root above ground")
	plateau.rock.fill(255)
	check(paint.grass._scatter(plateau).is_empty(),"solid rock")
	plateau.rock.fill(0)
	plateau.trail.fill(255)
	check(paint.grass._scatter(plateau).is_empty(),"path")
	check(paint.grass._scatter(sample(-1)).is_empty(),"underwater")
	for q in 3:
		paint.set_quality(q)
		paint.tick(1.+q,Vector3(0,12.,0))
		ray(Vector3.UP*13.,Vector3.DOWN*2.,1.,UP)
	stage.free()
	print("alpine_mesh_test checks=%d failed=%d"%[count,failed])
	quit(int(failed>0))
