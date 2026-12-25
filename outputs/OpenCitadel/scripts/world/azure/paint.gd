extends "res://scripts/world/terraced_paint.gd"
const Workings=preload("res://scripts/world/azure/workings.gd")
const Flora=preload("res://scripts/world/azure/flora.gd")
const Slate=preload("res://scripts/world/azure/slate.gdshader")
const Veil=preload("res://scripts/world/azure/veil.gdshader")
const Plan=preload("res://scripts/world/azure/plan.gd")

const Scenery=preload("atelier.gd")
var scenery:=Scenery.new()
var strata:=ShaderMaterial.new()
var feedback
var mine_center:=Vector2.INF
var plants:=Flora.new()
var relics:=Plan.Relics.new()
var drift
var motes:Array[MultiMeshInstance3D]=[]
var sources:Array[Vector3]=[]
var outlets:Array[Node3D]=[]
var heights:=PackedFloat32Array()

func _init(quality:int,layout:Dictionary={},host:Node3D=null):
	strata.shader=preload("strata.gdshader")
	_configure(quality,Slate,Veil,preload("res://scripts/world/azure/lagoon.gdshader"))
	veils[0].render_priority=1
	veils[1].render_priority=2
	veils[3].render_priority=2
	if host and not layout.is_empty():
		preload("mantle.gd").new().mount(host,layout,stone)
		feedback=preload("response.gd").new()
		feedback.mount(host,layout,self,quality)
		drift=preload("dust.gd").new()
		drift.mount(host,layout)
		drift.set_quality(quality)
	if not layout.is_empty():
		if layout.has("regions"):mine_center=layout.regions.mine.center
		preload("radiance.gd").new().bake(layout,stone,water._surface)
		preload("projection.gd").new().bake(layout,stone,water._surface)
		if host:scenery.mount(host,layout,stone,quality)

# Match the visible water column to the rock cutaway when orbiting.
# Its foot, foam, splash and collision never move.
func follow_cutaway(player:Vector3,offset:Vector3):
	if feedback:feedback.follow(player,offset)
	var eye:=Vector2(offset.x,offset.z).normalized()
	for i in outlets.size():
		var spout:=outlets[i]
		if not spout.is_visible_in_tree(): continue
		var delta:=sources[i]-player
		var front:=Vector2(delta.x,delta.z).dot(eye)
		var cap:=maxf(1.15,maxf(front*.28,-front*.88)+maxf(player.y,-.6)+.43)
		var y:=clampf((cap-sources[i].y-.18)/heights[i],.01,1.)
		if absf(spout.scale.y-y)>.001:spout.scale.y=y

func set_quality(tier:int):
	super(tier)
	scenery.set_quality(tier)
	strata.set_shader_parameter("quality",tier)
	if drift:drift.set_quality(tier)
	if feedback:feedback.tier=tier

func scatter(seconds:float,point:Vector3,tint:Color,kind:String):
	if feedback:feedback.scatter(seconds,point,tint,kind)

func tick(seconds:float,player:Vector3):
	super(seconds,player)
	scenery.tick(seconds,player)
	strata.set_shader_parameter("player",Vector3(player.x,maxf(-.6,player.y),player.z))
	plants.tick(seconds,Vector3(player.x,maxf(-.6,player.y),player.z))
	relics.tick(seconds,player)
	if drift:drift.tick(seconds,player)
	if feedback:feedback.tick(seconds,player,water)
	for k in motes.size():
		var dust:=motes[k]
		if not dust.is_visible_in_tree() or sources[k].distance_squared_to(player)>580.:continue
		for i in dust.multimesh.instance_count:
			var phase:=fposmod(seconds*.43+i*.618,1.)
			var bearing:=i*2.4
			var scale:=.024+sin(PI*phase)*.15
			var radius:=.11+phase*.92
			var pos:=Vector3(cos(bearing)*radius,phase*(1.-phase)*2.65+.025,sin(bearing)*radius)
			dust.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*scale),pos))

func _drop(node:Node3D,t:Dictionary,f:Dictionary):
	var facing:Vector3=f.facing
	var span:=facing.cross(Vector3.UP)
	var source:Vector3=f.at
	source.y=f.get("surface",source.y)
	var foot:Vector3=source-t.pos+facing*.44
	var top:Vector3=Vector3.UP*f.rise-facing*.31
	# A small overhanging sill marks where the water emerges from a fissure.
	var spout:=Node3D.new()
	spout.position=foot
	node.add_child(spout)
	outlets.append(spout)
	heights.append(f.rise)
	var lip:=MeshInstance3D.new()
	var box:=BoxMesh.new()
	box.size=span.abs()*2.0+facing.abs()*.77+Vector3.UP*.18
	lip.mesh=box
	lip.position=top-facing*.06+Vector3.UP*.04
	lip.material_override=stone
	spout.add_child(lip)
	_sheet(spout,Vector3.ZERO,span*1.88,top,0)
	_sheet(spout,facing*.15,span*.96,top-facing*.09,0)
	_sheet(node,foot+Vector3.UP*.081-facing*1.30,span*3.5,facing*3.18,1)
	var cloud:=MultiMeshInstance3D.new()
	cloud.position=foot+facing*.17
	cloud.multimesh=MultiMesh.new()
	cloud.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	var dot_mesh:=BoxMesh.new()
	dot_mesh.material=veils[3]
	cloud.multimesh.mesh=dot_mesh
	cloud.multimesh.instance_count=16
	cloud.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cloud.custom_aabb=AABB(Vector3(-2,-1,-2),Vector3(4,3,4))
	node.add_child(cloud)
	motes.append(cloud)
	sources.append(source)

func _shaft(node:Node3D,base:Vector3):
	var right:=Vector3(Plan.RIGHT.x,0,Plan.RIGHT.y)
	_sheet(node,base-Vector3.UP*1.3,right*4.8,Vector3.UP*13.+right*6.,2)
	_sheet(node,base+right*1.3-Vector3.UP*1.3,right*.9,Vector3.UP*11.+right*5.,2)

func build(node:Node3D,t:Dictionary,mode:int):
	var body:StaticBody3D
	if mode!=Castle.Build.VISUAL:Terraces.collision(node,t)
	for a in t.decor:
		if a.kind in ["mine","heart"]:
			relics.build(node,a.pos-t.pos,a.kind,mode)
		elif mode!=Castle.Build.VISUAL:
			for form in Plan.shapes(a):
				if not body:
					body=StaticBody3D.new()
					node.add_child(body)
				var hit:=CollisionShape3D.new()
				var volume:=CylinderShape3D.new()
				volume.radius=form[1]
				volume.height=form[2]
				hit.shape=volume
				hit.position=form[0]-t.pos+Vector3.UP*(volume.height*.5-.04)
				body.add_child(hit)
	if mode==Castle.Build.COLLISION:return
	Terraces.new().paint(node,t,stone,true)
	preload("strata.gd").new().build(node,t,strata)
	water.build(node,t,null)
	plants.build(node,t,Scenery.BATCHED if scenery.root else [])
	Workings.build(node,t)
	for f in t.falls:_drop(node,t,f)
	if t.cell==Vector2i.ZERO:_shaft(node,Vector3(-1.8,.15,1.25))
	elif t.seed%12==2 and t.pos.length()>24. and t.ground[55]<4.:
		# Keep the lanterns as the dominant light in the abandoned workings.
		if Vector2(t.pos.x,t.pos.z).distance_squared_to(mine_center)>144.:
			_shaft(node,Vector3.UP*t.ground[55])
