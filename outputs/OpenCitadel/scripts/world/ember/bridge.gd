extends "res://scripts/world/ember/kit.gd"
## West gap can be jumped. Stand on the copper plate on the island to
## unwind the far span. The visual leaf and deck support share one hinge.
const NEAR_END=4.45
const FAR_END=NEAR_END+5.12
const WIDTH=3.36
const WINCH_SIDE=2.25
const WINCH_Z=NEAR_END-.48
const WINCH_SIZE=Vector3(.64,3.94,1.09)
const PLATE_Z=2.59
var leaf
var deck
var lamp
var winches=[]
var stays=[]
var world
var lowered=false
var released=-1.
var phase=-1.
func construct(host,at,steel,w):
	start(host,at,steel,false)
	world=w
	var base=Z*NEAR_END
	# Broken planks and ties on the two opposing banks of the optional jump.
	for x in [-7.35,-4.01]:
		for t in [-1.,0.,1.]:
			box(X*x+Z*t*.63+Y*.068,1.16+.24*t,.12,.6,PLATE,.2,Basis(Y,.11*t))
		box(X*x+Y*.14,.12,.084,1.97,B)
	for s in [-1.,1.]:
		var o=X*WINCH_SIDE*s+Z*WINCH_Z
		stack(o,WINCH_SIZE.x,WINCH_SIZE.y,WINCH_SIZE.z,D)
		pipe(o+Z*.57+Y*.36,o+Z*.57+Y*3.88,.12)
		cyl(o+Y*4.16,.31,.37,FIRE,.99)
		cyl(o+Y*4.44,.43,.18,B)
		var k=load("res://scripts/world/ember/kit.gd").new()
		k.start(node,o-Z*.64+Y*3.04,mat,false)
		k.wheel(Vector3.ZERO,.72,10,B)
		k.bake()
		winches.append(k.node)
		k=load("res://scripts/world/ember/kit.gd").new()
		k.start(node,Vector3.ZERO,mat,false)
		# A single rigid link instanced along the span. Taking up chain
		# changes the link count, never the thickness or the hinge.
		k._ring(Vector3.ZERO,Y,X,.185,.094,.027,EDGE,12,6)
		k.bake()
		var template=k.node.get_child(0)
		var mesh=MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.mesh=template.mesh
		mesh.instance_count=23
		template.free()
		var line_mesh=MultiMeshInstance3D.new()
		line_mesh.multimesh=mesh
		line_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		k.node.add_child(line_mesh)
		stays.append(mesh)
		bar(X*s*1.81+Z*4.37+Y*.05,X*s*2.26+Z*4.08+Y*2.81,.121,LIP)
		var end=base+X*1.96*s+Z*5.72
		cyl(end+Y*.41,.49,1.19,SLATE)
		cyl(end+Y*.92,.56,.16,B)
		cyl(end+Y*1.06,.41,.18,FIRE,.99)
		# Fixed south approach, visible from the far bank.
		for j in 6:
			var a=Vector3(1.14*s,.039,-4.97-j*.92)
			box(a,.116,.076,.91,LIP)
			box(a+Y*.05,.163,.067,.15,B)
	cyl(Z*2.59+Y*.055,1.12,.11,D,.36,12)
	cyl(Z*2.59+Y*.111,1.01,.078,GOLD,.6,12)
	lamp=load("res://scripts/world/ember/kit.gd").new()
	lamp.start(node,Z*2.59+Y*.16,mat,false)
	lamp.cyl(Vector3.ZERO,.89,.056,TEAL,.2,12)
	for s in [-1.,1.]:
		lamp.bar(Vector3(s*.55,.059,-.25),Vector3(0,.059,.38),.12,FIRE,.094,.99)
	lamp.bake()
	bake()
	leaf=load("res://scripts/world/ember/kit.gd").new()
	leaf.start(node,base,mat,false)
	leaf.box(Z*2.56-Y*.15,3.31,.23,5.24,BLACK)
	for j in 10:
		var q=Z*(.26+.508*j)
		leaf.box(q,3.26,.114,.483,PLATE if j%2 else LIP,.21)
		for s in [-1.,1.]:
			leaf.box(q+X*1.39*s+Y*.043,.19,.084,.526,EDGE)
			leaf.cyl(q+X*1.39*s+Y*.104,.069,.041,GOLD)
	for s in [-1.,1.]:
		leaf.box(X*1.62*s+Z*2.54,.17,.31,5.19,B)
		for i in 5:
			var hinge=X*1.61*s+Z*(.24+i*1.138)
			leaf.box(hinge,.248,.335,.237,BLACK,.49)
			leaf.cyl(hinge+Y*.192,.081,.073,GOLD,.56,7)
			var shoe=hinge-X*s*.22
			leaf.box(shoe-Y*.311,.635,.145,.192,LIP)
		for i in range(3):
			var socket=Vector3(1.59*s,.182,.28+2.22*i)
			leaf.cyl(socket,.12,.252,PLATE,.38,8)
			leaf.cyl(socket+Y*.143,.138,.069,B,.53,8)
		leaf.chain(Vector3(1.59*s,.317,.28),Vector3(1.59*s,.317,2.5),.089,.161)
		leaf.chain(Vector3(1.59*s,.317,2.5),Vector3(1.59*s,.317,4.72),.089,.161)
		leaf.bar(X*s*1.46-Y*.29,X*(-1.46*s)+Z*5.-Y*.29,.21,EDGE)
	# The deck collides only once it rests on the far bank.
	leaf.body(Z*2.56-Y*.071,Vector3(WIDTH,.25,FAR_END-NEAR_END))
	deck=leaf.blocker.collider
	deck.collision_layer=0
	leaf.bake()
	lowered=world.d.get("ember_drawbridge",false)
	sync_pose(1. if lowered else 0.)
func sync_pose(t):
	if phase==t:return
	phase=t
	var ease=t*t*(3.-2.*t)
	leaf.node.rotation.x=-1.47*(1.-ease)
	lamp.node.position.y=.16-.088*ease
	for i in 2:
		var s=float(i*2-1)
		winches[i].rotation.z=s*ease*PI*2.
		var a=Vector3(2.24*s,3.71,4.25)
		var tip=leaf.node.transform*Vector3(1.58*s,.14,4.67)
		var dir=(tip-a).normalized()
		var b=dir.cross(X).normalized()
		var span=a.distance_to(tip)
		var links=clampi(ceili(span/.302),1,stays[i].instance_count)
		stays[i].visible_instance_count=links
		for j in links:
			var w=b.rotated(dir,.34+(j%2)*PI*.5)
			var center=tip-dir*((j+.5)*.302)
			stays[i].set_instance_transform(j,Transform3D(Basis(w,dir,w.cross(dir)),center))
	deck.collision_layer=1 if t>=1. else 0
func update(time,p):
	if lowered:return
	var local=p-node.position
	if released<0. and not world.d.get("locked",false) and absf(local.y)<.32 and Vector2(local.x,local.z-PLATE_Z).length()<1.08:
		released=time
	if released<0.:return
	var t=clampf((time-released)/1.45,0.,1.)
	sync_pose(t)
	if t>=1.:
		lowered=true
		world.d.ember_drawbridge=true
func supports(p):
	var q=p-node.position
	return lowered and absf(q.x)<=WIDTH*.5 and q.z>=NEAR_END and q.z<=FAR_END
func surface()->float:
	return node.position.y-.071+.125
