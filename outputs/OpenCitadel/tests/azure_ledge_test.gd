extends SceneTree
## Test the original diagonal separately from the smoother new entry ramp.
## Test high faces on the generated map before any camera rotation.
const Terrace=preload("res://scripts/world/terraces.gd")
const Stepper=preload("res://scripts/world/stepper.gd")
const Plan=preload("res://scripts/world/azure/plan.gd")
var errors:=0
var checks:=0

func _initialize(): _test.call_deferred()

func check(ok:bool, what:String):
	checks+=1
	if not ok:
		errors+=1
		if errors<8:printerr("FAIL ",what)

func _corner(dx:int, dz:int, rise:float, roof:bool, biome:String, limit:=.36):
	var fixture:=Node3D.new()
	root.add_child(fixture)
	var h:=PackedFloat32Array()
	for z in range(-5,5):
		for x in range(-5,5):
			h.append((int((x+.5)*dx>0.)+int((z+.5)*dz>0.))*rise)
	Terrace.collision(fixture,{"biome":biome,"ground":h,"pos":Vector3.ZERO})
	if roof:
		var ceiling:=StaticBody3D.new()
		var shape:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(7.,.2,7.)
		shape.shape=box
		ceiling.add_child(shape)
		ceiling.position.y=1.83
		fixture.add_child(ceiling)
	var knight:=CharacterBody3D.new()
	var collider:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.68
	collider.shape=capsule
	collider.position.y=.84
	knight.add_child(collider)
	fixture.add_child(knight)
	knight.position=Vector3(-.32*dx,.001,-.32*dz)
	await physics_frame
	knight.velocity=Vector3.DOWN
	knight.move_and_slide()
	var before:=knight.position
	var ok:=Stepper.try_step(knight,Vector3(.082*dx,0.,.008*dz) if limit>.36 else Vector3(.077*dx,0.,.032*dz),limit)
	var climb:=knight.position-before
	check(knight.is_on_floor(),"grounded fixture")
	check(climb.x==0. and climb.z==0.,"probe cannot displace sideways")
	if roof or rise>limit or biome!="azure":
		check(not ok and climb.y==0.,"no climbing tall walls, low ceilings or changed non-cave behaviour")
	else:
		check(ok and absf(climb.y-rise)<.01,"take exactly one riser")
	fixture.free()

func _seams():
	var caps:={}
	var tiles:Dictionary=Plan.new().generate(354+65537)
	_outer_rock(tiles)
	for t in tiles.tiles:
		var mesh:=Terrace.new()
		mesh._columns(t,true)
		for i in range(0,mesh.vertices.size(),4):
			var a:=mesh.vertices[i]+Vector3(t.pos)
			if a.y<=5.6: continue
			check(mesh.vertices[i].distance_to(mesh.vertices[i+1])<=1.001,"unit cliff edge")
			if mesh.normals[i]==Vector3.UP:
				check(mesh.vertices[i].distance_to(mesh.vertices[i+3])<=1.001,"unit roof edge")
			for j in range(i,i+4):
				var v:=mesh.vertices[j]+Vector3(t.pos)
				if v.y<=5.6:continue
				var key:=Vector2(v.x,v.z)
				var cap:=mesh.coords[j].x
				check(cap>0. and cap<v.y and caps.get(key,cap)==cap,"consistent corner cap")
				caps[key]=cap
	check(caps.size()>100,"cave walls present")

# Oblique views over the sink used to see crystals through an omitted
# rock-only parcel. The visual infill must have no holes or playable faces.
func _outer_rock(layout:Dictionary):
	var host:=Node3D.new()
	var shell:=preload("res://scripts/world/azure/mantle.gd").new()
	shell.mount(host,layout,ShaderMaterial.new())
	check(host.get_child_count()==1 and host.get_child(0) is MeshInstance3D,"single visual rock batch")
	var active:={}
	var coverage:={}
	for t in layout.tiles:active[t.cell]=true
	for j in range(0,shell.indices.size(),3):
		var i:=shell.indices[j]
		var p:=shell.vertices[i]
		var q:=shell.vertices[shell.indices[j+1]]
		var r:=shell.vertices[shell.indices[j+2]]
		var normal:=(r-p).cross(q-p)
		check(normal.dot(shell.normals[i])>0.,"outer rock winding")
		if normal.y<=0.:continue
		var cell:=Plan.parcel((p+q+r)/3.)
		coverage[cell]=coverage.get(cell,0.)+normal.y*.5
	for key in coverage:
		check(not active.has(key) and coverage[key]==64.,"cover only omitted parcels")
	for key:Vector2i in active:
		for x in range(-1,2):
			for z in range(-1,2):
				var here:=key+Vector2i(x,z)
				check(active.has(here) or coverage.has(here),"continuous outer ring")
	host.free()

func _test():
	for dx in [-1,1]:
		for dz in [-1,1]:
			await _corner(dx,dz,.26,false,"azure")
			await _corner(dx,dz,.47,false,"azure",1.)
	await _corner(1,1,.52,false,"azure")
	await _corner(1,1,.26,true,"azure")
	await _corner(1,1,.26,false,"crimson")
	_seams()
	print("Azure ledges and wall seams: checks=",checks," errors=",errors)
	quit(int(errors>0))
