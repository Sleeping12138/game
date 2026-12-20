extends SceneTree
## Check real generated parcels. Optional seed list after --, e.g. -- 354 112403.
const Plan=preload("res://scripts/world/layout.gd")
const Field=preload("res://scripts/world/field_paint.gd")
const Terrace=preload("res://scripts/world/terraces.gd")
const Castle=preload("res://scripts/world/castle.gd")
const DIR=[-10,1,10,-1]
const DATA=["ground","surface","depth","levels","shade","trail","rock"]
var checks:=0
var failed:=0
var edge_checks:=0
var merged:=0
var raw:=0
var springs:=0
var groves:=0

func _initialize(): run.call_deferred()

func check(ok:bool,what:String):
	checks+=1
	if not ok:
		if failed<10: push_error(what)
		failed+=1

func boundary(a:Dictionary,b:Dictionary,stride:int):
	for key in DATA:
		var lhs=a[key]
		var rhs=b[key]
		for i in 10:
			var k:=(10*i if stride==1 else i)
			for j in 2:
				var n:=k+j*stride
				edge_checks+=1
				check(lhs[n+8*stride]==rhs[n],"%s seam at %s"%[key,a.cell])

func coverage(t:Dictionary):
	# Sum top and exposed sides independently on the one-metre lattice.
	# The result must be preserved after both greedy passes.
	var expected:=64.
	raw+=64
	var h:PackedFloat32Array=t.surface
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			for d:int in DIR:
				var below:=maxf(h[i+d],-10.)
				if h[i]>below+.001:
					expected+=h[i]-below
					raw+=1
			if t.depth[i]>0:
				springs+=1
				check(h[i]<t.levels[i],"unsupported water cell")
			if h[i]!=t.ground[i]:
				var p:Vector3=t.pos+Vector3(x-3.5,0,z-3.5)
				check(t.has("deck") and t.deck.has_point(Vector2(p.x,p.z)) and t.ground[i]==0.,"only decks may cover stream beds")
	var builder:=Terrace.new()
	builder._columns(t,true)
	var measured:=0.
	var v:=builder.vertices
	for k in range(0,v.size(),4):
		var normal:Vector3=(v[k+3]-v[k]).cross(v[k+1]-v[k])
		var area:=normal.dot(builder.normals[k])
		check(area>0.,"zero-area or inverted face")
		measured+=area
		merged+=1
	check(absf(expected-measured)<.002,"exposed area mismatch at %s"%t.cell)
	for p:Vector3 in t.forest:
		groves+=1
		var i:=(floori(p.z)+5)*10+floori(p.x)+5
		check(absf(h[i]-p.y-t.pos.y)<.001 and t.depth[i]<=0. and not t.trail[i],"pine anchor")

func verify(seed_value:int,preset:int):
	var layer:=Plan.new().generate(seed_value,Plan.Settings.preset(preset))
	check(layer.get("version",0)==7,"generation failed")
	if not layer.has("terrain"): return
	var field:=Field.new(layer.tiles[0].phase)
	var parcels:={}
	var stream:=Node3D.new()
	root.add_child(stream)
	for t in layer.tiles:
		if not t.has("surface"): continue
		parcels[t.cell]=t
		coverage(t)
		if t.has("deck"):
			var node:=Node3D.new()
			node.position=t.pos
			stream.add_child(node)
			field.build(node,t,Castle.Build.FULL)
	for c:Vector2i in parcels:
		if parcels.has(c+Vector2i.RIGHT):boundary(parcels[c],parcels[c+Vector2i.RIGHT],1)
		if parcels.has(c+Vector2i.DOWN):boundary(parcels[c],parcels[c+Vector2i.DOWN],10)
	await physics_frame
	await physics_frame
	var space:=stream.get_world_3d().direct_space_state
	for z in range(6,12):
		for x in range(-1,4):
			var p:=Vector3(x+.5,.11,z+.5)
			var head:float=field.water.level_at(p)
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p+Vector3.DOWN*4.,1))
			var deck:=x in [0,1,2]
			check(is_finite(head) and head<0.,"river must connect under the bridge")
			check(not hit.is_empty() and (absf(hit.position.y)<.001 if deck else hit.position.y<head),"bridge bank collision %s"%p)
	stream.free()
	print("seed=%d preset=%d parcels=%d failures=%d"%[seed_value,preset,parcels.size(),failed])

func run():
	var args:=OS.get_cmdline_user_args()
	if args.is_empty(): args.append("354")
	for value in args:
		for preset in [1,2,3,4]:
			await verify(int(value),preset)
	check(merged>0 and merged<raw and groves>0 and springs>0,"empty or unmerged test fixture")
	print("alpine_chunk_test checks=%d edges=%d quads=%d/%d wet=%d pines=%d failed=%d"%[checks,edge_checks,merged,raw,springs,groves,failed])
	quit(int(failed>0))
