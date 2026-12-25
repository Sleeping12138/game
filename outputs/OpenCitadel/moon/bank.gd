extends RefCounted
## Render-only parcel cohorts. The owner supplies the world coordinates even before
## its node enters the scene. Never stores a mesh, a transform or a flag in the save.
const WOOD=preload("res://moon/wood.tres")
const RAYS=preload("res://moon/rays.gdshader")
const FILE="res://moon/%s_%s.glb"
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const TINY=["bracken","reed","snowbell","flycap","lily","causeway"]
const STONE=["boulder","shelf"]
const LEVELS=["near","mid","far"]
const VFX=["rays","dust"]
var cache={}
var records:Array=[]
var quality:int
var pigment:ShaderMaterial=WOOD.duplicate()
var streak=ShaderMaterial.new()
var dust=ShaderMaterial.new()
var cluster:Dictionary={}
var focus=Vector3.ZERO
var dirty=true
var mobile=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var billboard:=QuadMesh.new()
var last=Vector3.INF
var switches=0

func _init(phase=0.,tier=1):
	pigment.set_shader_parameter("evergreen",false)
	pigment.set_shader_parameter("phase",phase)
	streak.shader=RAYS
	dust.shader=RAYS
	dust.set_shader_parameter("motes",true)
	set_quality(tier)
	# Read all small tier meshes once, avoiding stream-time file reads at thresholds.
	for kind in TINY+STONE+["bridge","rampart","lantern","beacon"]:
		for j in 3:asset(kind,j)

func set_quality(q):
	quality=mini(1,q) if mobile else q
	pigment.set_shader_parameter("reduced",mobile or quality==0)
	pigment.set_shader_parameter("cloud_enabled",quality>0)
	dirty=true

func asset(label,level):
	if not cache.has(label):cache[label]=[null,null,null]
	if cache[label][level]==null:
		var pack:PackedScene=load(FILE%[label,LEVELS[level]])
		var scene=pack.instantiate()
		var part=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
		cache[label][level]=part.mesh
		scene.free()
	return cache[label][level]

func select_lod(dist,kind,prev):
	var minor=kind in TINY
	var terrain=kind in STONE
	var a=[3.5,4.75,6.8][quality] if minor or terrain else [7.,10.,13.][quality]
	var b=[7.,9.,12.6][quality] if minor or terrain else [15.,19.,23.][quality]
	var far_limit=[10.,13.8,17.6][quality] if minor else ([14.,16.8,20.8][quality] if terrain else 40.)
	if dist<a+(1.2 if prev==0 else 0.):return 0
	if dist<b+(1.5 if prev in [0,1] else 0.):return 1
	if dist<far_limit+(1.6 if prev in [0,1,2] else 0.):return 2
	return 3

func update(r):
	var node=instance_from_id(r.id)
	if not node:return false
	var dx:float=r.pos.x-focus.x
	var dz:float=r.pos.z-focus.z
	var dist=sqrt(dx*dx+dz*dz)
	if r.level==3 and not dirty and dist>43.:return true
	if r.label in VFX:
		node.visible=quality>0 and dist<([0.,16.,23.][quality]+(1.2 if node.visible else 0.))
		return true
	var level=select_lod(dist,r.label,r.level)
	# A wet shelf has plenty of surface area, little height on screen. Prefer the
	# broad middle profile over an extra row of ivy on phone and the far shore.
	if r.label=="shelf" and (mobile or dist>6.6):level=maxi(level,1)
	if mobile and r.label in ["snowbell","flycap","bracken","reed"]:level=maxi(level,1)
	if mobile and r.label in ["flycap","lily"] and dist>10.:level=3
	if level==r.level and not dirty:return true
	node.visible=level<3
	if level<3:
		var m=asset(r.label,level)
		if r.multi:node.multimesh.mesh=m
		else:node.mesh=m
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (not r.multi and quality==2 and level<2) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if level!=r.level:switches+=1
	r.level=level
	return true

func tick(seconds,player):
	pigment.set_shader_parameter("elapsed",seconds)
	if quality>0:
		dust.set_shader_parameter("clock",seconds)
		streak.set_shader_parameter("clock",seconds)
	focus=player
	if not dirty and last.distance_squared_to(focus)<.36:return
	last=focus
	for j in range(records.size()-1,-1,-1):
		if not update(records[j]):records.remove_at(j)
	dirty=false

func track(node,kind,world,multi):
	var info={"id":node.get_instance_id(),"label":kind,"pos":world,"multi":multi,"level":-1}
	node.name="Moon_"+kind
	node.material_override=pigment
	node.extra_cull_margin=.14
	records.append(info)
	update(info)

func one(root,origin,label,local=Vector3.ZERO,yaw=0.,size=Vector3.ONE):
	var n=MeshInstance3D.new()
	n.transform=Transform3D(Basis(Y,yaw).scaled_local(size),local)
	track(n,label,origin+local,false)
	root.add_child(n)
	return n

func scatter(label,p,k=1.,yaw=0.,scale=Vector3.ONE):
	if not cluster.has(label):cluster[label]=[]
	cluster[label].append(Transform3D(Basis(Y,yaw).scaled_local(scale*k),p))

func mist(t):
	var r=RandomNumberGenerator.new()
	r.seed=t.seed^0x45eca
	if r.randf()<.20 or (t.has("deck") and t.cell==Vector2i(0,1)):
		var p=Vector3(r.randf_range(-3,3),.14,r.randf_range(-3,3))
		if t.has("deck"):p=Vector3(-2.,.56,-1.)
		scatter("rays",p,1.,0.,Vector3(r.randf_range(1.75,3.63),r.randf_range(9.,13.),1.))
	if t.kind in ["field","entry"]:
		for j in range(3 if mobile else 7):
			var p=Vector3(r.randf_range(-4.,4.),r.randf_range(.21,2.36),r.randf_range(-4.,4.))
			scatter("dust",p,r.randf_range(.09,.235))

func finish(root,t):
	mist(t)
	for label in cluster:
		var points=cluster[label]
		var n=MultiMeshInstance3D.new()
		var mm=MultiMesh.new()
		n.multimesh=mm
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.instance_count=points.size()
		for i in points.size():mm.set_instance_transform(i,points[i])
		track(n,label,t.pos,true)
		if label in VFX:
			mm.mesh=billboard
			n.layers=2
			n.extra_cull_margin=1.2 if label=="dust" else 14.
			n.material_override=dust if label=="dust" else streak
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif label in TINY or label in STONE:n.layers=2
		root.add_child(n)
	cluster.clear()

func span(root,t):
	if not t.has("deck"):return
	var center=t.deck.get_center()
	if Rect2(t.pos.x-4,t.pos.z-4,8,8).has_point(center):
		one(root,t.pos,"bridge",Vector3(center.x,0,center.y)-t.pos)

func lamp(root,origin,p,torch=true):
	one(root,origin,"beacon" if torch else "lantern",p)
	var light=OmniLight3D.new()
	light.position=p+Y*1.364+(Vector3.ZERO if torch else X*.44)
	light.light_color=Color("ffad54")
	light.omni_range=4.95 if torch else 3.68
	light.light_energy=2.5 if torch else 1.48
	light.shadow_enabled=false
	root.add_child(light)
	# The flame animator offsets the light’s first child each tick.
	var sparks=Node3D.new()
	light.add_child(sparks)
	for j in 5:scatter("dust",p+Y*(1.4+j*.165)+X*sin(j*9.+p.x)*.204,.165)
	var lamps=root.get_meta("flames",[])
	lamps.append(light)
	root.set_meta("flames",lamps)

func ruins(root,t):
	for j in [0,3]:
		var p:Vector3=t.remnants[j]
		var v:Vector3=(t.remnants[j+1]-p).normalized()
		var n=one(root,t.pos,"rampart",p,atan2(-v.z,v.x))
		# Both walls face the ford. Mirror only the local decoration axis.
		if j==3:n.transform=Transform3D(n.basis.scaled_local(Vector3(1,1,-1)),p)
		lamp(root,t.pos,p+Vector3(.75,0,-.68))

func props(node,o,b):
	if o.kind in ["pot","crate","barrel","chest"]:
		if o.kind!="chest":b.solid(Y*.53,Vector3(1,1.06,1))
		else:node.rotation.y=-.7854
		one(node,o.pos,o.kind)
		b.finish()
		return true
	if o.kind=="tablet":
		node.rotation.y=-.7854
		one(node,o.pos,"bookstone")
		b.finish()
		return true
	if o.kind=="forge":
		one(node,o.pos,"awning",Vector3(-1.42,0,1.42),PI*.75)
	return false
