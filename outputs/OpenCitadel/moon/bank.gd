extends RefCounted
## Render-only parcel cohorts. The owner supplies the world coordinates even before
## its node enters the scene. Never stores a mesh, a transform or a flag in the save.
const WOOD=preload("res://moon/wood.tres")
const RAYS=preload("res://ford/haze.gdshader")
const FORD=["traverse","sanctum","skerry","sedge","moss","hartleaf","hanging","drift"]
const FILE_FORD="res://ford/%s_%s.glb"
const FILE="res://moon/%s_%s.glb"
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const TINY=["bracken","reed","snowbell","flycap","lily","causeway","sedge","moss","hartleaf","litter","bilberry"]
const STONE=["boulder","shelf","skerry","outcrop","windfall"]
const LEVELS=["near","mid","far"]
const VFX=["rays","dust","halo"]
# Only cells entered by the current detail window need a LOD pass.
var bins:Dictionary={}
var active_bins:Dictionary={}
var shore:Dictionary={}
var deck:=Rect2()
var stream
var posts:=PackedVector3Array()
var cliff:ShaderMaterial
var carvings=ShaderMaterial.new()
var halo=ShaderMaterial.new()
var deck_finish
var _last_water:=Vector3.INF
var _last_count:=-1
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
	cliff=pigment.duplicate()
	cliff.set_shader_parameter("cut_terrain",true)
	carvings.shader=preload("res://ford/carved.gdshader")
	carvings.set_shader_parameter("pigment",preload("res://ford/MoonColour.png"))
	carvings.set_shader_parameter("surface",preload("res://ford/MoonORM.png"))
	carvings.set_shader_parameter("relief",preload("res://ford/MoonTangent.png"))
	deck_finish=carvings.duplicate()
	deck_finish.set_shader_parameter("timber",true)
	halo.shader=RAYS
	halo.set_shader_parameter("kind",1)
	streak.shader=RAYS
	dust.shader=RAYS
	dust.set_shader_parameter("kind",2)
	for mat in [dust,streak,halo]:mat.render_priority=4
	set_quality(tier)
	# Read all small tier meshes once, avoiding stream-time file reads at thresholds.
	for kind in TINY+STONE+["traverse","sanctum","drift","hanging","rampart","lantern","beacon"]:
		for j in 3:
			if mobile and j==0 and kind in TINY+STONE+["hanging","traverse","sanctum"]:continue
			asset(kind,j)

func set_quality(q):
	quality=mini(1,q) if mobile else q
	pigment.set_shader_parameter("reduced",mobile or quality==0)
	pigment.set_shader_parameter("cloud_enabled",quality>0)
	cliff.set_shader_parameter("reduced",mobile or quality==0)
	cliff.set_shader_parameter("cloud_enabled",quality>0)
	for mat in [carvings,deck_finish]:mat.set_shader_parameter("reduced",mobile or quality==0)
	dirty=true

func asset(label,level):
	if not cache.has(label):cache[label]=[null,null,null]
	if cache[label][level]==null:
		var pack:PackedScene=load((FILE_FORD if label in FORD else FILE)%[label,LEVELS[level]])
		var scene=pack.instantiate()
		var part=scene if scene is MeshInstance3D else scene.find_children("*","MeshInstance3D",true,false)[0]
		cache[label][level]=part.mesh
		scene.free()
	return cache[label][level]

func select_lod(dist,kind,prev):
	if kind=="hanging":
		if dist<8.+(1. if prev==0 else 0.):return 0
		if dist<14.+(1.5 if prev<=1 else 0.):return 1
		return 2 if dist<23.+(1.7 if prev==2 else 0.) else 3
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
	if r.label in ["shelf","outcrop"] and (mobile or dist>5.6):level=maxi(level,1)
	if r.label=="moss" and dist>3.8:level=maxi(level,1)
	if r.label=="viaduct":level=mini(level,2) # distant mountain views still need a deck
	if mobile and r.label in ["moss","litter","bilberry","outcrop","hartleaf","sedge","bracken","snowbell"] and dist>4.8:
		level=maxi(level,2)
	if mobile and r.label in ["litter","moss"] and dist>8.5:level=3
	if mobile and r.label in ["bracken","flycap","snowbell","bilberry","hartleaf"] and dist>10.5+(1. if r.level<3 else 0.):level=3
	if mobile and r.label in ["shelf","outcrop","skerry","boulder"] and dist>8.:
		level=maxi(level,2)
	if mobile and (r.label in TINY or r.label in STONE or r.label in ["traverse","sanctum","viaduct","market","hanging","hearth","gatehouse"]):
		level=maxi(level,1)
	if mobile and r.label=="hanging":level=maxi(level,2)
	if r.label=="hanging" and quality==0:level=3
	if mobile and r.label in ["flycap","lily"] and dist>10.:level=3
	if level==r.level and not dirty:return true
	# Buoyancy has its own active list, quality limit and float reset.
	if r.label!="drift":node.visible=level<3
	if level<3:
		var m=asset(r.label,level)
		if r.multi:node.multimesh.mesh=m
		else:node.mesh=m
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if (not r.multi and quality==2 and level<2 and r.label!="drift") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if level!=r.level:switches+=1
	r.level=level
	return true

static func parcel(p:Vector3)->Vector2i:
	return Vector2i(floori((p.x+4.)*.125),floori((p.z+4.)*.125))

func _refresh_group(key:Vector2i):
	var group:Array=bins[key]
	for j in range(group.size()-1,-1,-1):
		if not update(group[j]):
			records.erase(group[j])
			group.remove_at(j)
	if group.is_empty():bins.erase(key)

func tick(seconds,player):
	for mat in [pigment,cliff,carvings,deck_finish]:
		mat.set_shader_parameter("elapsed",seconds)
	deck_finish.set_shader_parameter("traveler",player)
	cliff.set_shader_parameter("subject",player)
	if quality>0:
		for mat in [dust,streak,halo]:mat.set_shader_parameter("elapsed",seconds)
	focus=player
	if not dirty and last.distance_squared_to(focus)<.36:return
	last=focus
	var cell:=parcel(focus)
	var next:={}
	for z in range(cell.y-6,cell.y+7):
		for x in range(cell.x-6,cell.x+7):
			var k:=Vector2i(x,z)
			if not bins.has(k):continue
			_refresh_group(k)
			next[k]=true
	for k in active_bins:
		if not next.has(k) and bins.has(k):_refresh_group(k)
	active_bins=next
	_water_edges(cell)
	dirty=false

func _water_edges(cell:Vector2i):
	if not stream:return
	if not dirty and _last_count==shore.size() and _last_water.distance_squared_to(focus)<1.:return
	_last_count=shore.size()
	_last_water=focus
	var nearest:=[]
	var eye:=Vector2(focus.x,focus.z)
	for z in range(cell.y-2,cell.y+3):
		for x in range(cell.x-2,cell.x+3):
			var k:=Vector2i(x,z)
			if not shore.has(k):continue
			for v:Vector3 in shore[k]:
				var delta:=eye.distance_squared_to(Vector2(v.x,v.y))
				if delta<289.:nearest.append([delta,v])
	nearest.sort_custom(func(a,b):return a[0]<b[0])
	var collars:=PackedVector3Array()
	if deck.has_area() and eye.distance_to(deck.get_center())<20.:collars.append_array(posts)
	var limit:=18 if quality==2 and not mobile else 10
	for i in mini(nearest.size(),limit-collars.size()):collars.append(nearest[i][1])
	stream.surface.set_shader_parameter("stones",collars.size())
	collars.resize(18)
	stream.surface.set_shader_parameter("collars",collars)

func shoal(tile,p:Vector3,k:float,angle:float):
	# The submerged part reaches the bed. Register the same footprint for foam.
	scatter("skerry",p,k,angle,Vector3(1.,.74,.91))
	var at:Vector3=tile.pos+p
	var key=parcel(at)
	if not shore.has(key):shore[key]=PackedVector3Array()
	shore[key].append(Vector3(at.x,at.z,k*.399))
	if stream:stream.register_rock(at,k*.399)
	_last_count=-1

func track(node,kind,world,multi):
	var info={"id":node.get_instance_id(),"label":kind,"pos":world,"multi":multi,"level":-1}
	node.name="Moon_"+kind
	node.material_override=deck_finish if kind=="traverse" else (carvings if kind in FORD else pigment)
	if kind in ["shelf","outcrop","boulder"]:node.material_override=cliff
	node.extra_cull_margin=.14
	records.append(info)
	var key=parcel(world)
	if not bins.has(key):bins[key]=[]
	bins[key].append(info)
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
	if r.randf()<(.19 if mobile else .32) or t.has("deck") or t.kind in ["boss","shop","forge"]:
		var p=Vector3(r.randf_range(-3,3),.14,r.randf_range(-3,3))
		if t.has("surface"):
			var i=(floori(p.z)+5)*10+floori(p.x)+5
			p.y=maxf(t.surface[i],t.levels[i])-t.pos.y-.91
		if t.has("deck"):
			var q:Vector2=t.deck.get_center()
			p=Vector3(q.x-t.pos.x-4.6,-1.06-t.pos.y,q.y-t.pos.z+1.39)
			if not Rect2(-4,-4,8,8).has_point(Vector2(p.x,p.z)):
				if r.randf()<.64:return
				p=Vector3(r.randf_range(-3,3),-.84,r.randf_range(-3,3))
			else:scatter("rays",p+X*1.1,1.,0.,Vector3(5.17,13.7,1.))
		scatter("rays",p,1.,0.,Vector3(r.randf_range(1.75,3.63),r.randf_range(9.,13.),1.))
	if t.kind in ["field","entry"]:
		for j in range(3 if mobile else 6):
			var p=Vector3(r.randf_range(-4.,4.),r.randf_range(.21,2.36),r.randf_range(-4.,4.))
			if t.has("surface"):
				var i=(floori(p.z)+5)*10+floori(p.x)+5
				p.y+=maxf(t.surface[i],t.levels[i])-t.pos.y
			scatter("dust",p,r.randf_range(.19,.48))

func finish(root,t,air=true):
	if air:mist(t)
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
			n.material_override=dust if label=="dust" else (halo if label=="halo" else streak)
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif label in TINY or label in STONE or label=="hanging":n.layers=2
		root.add_child(n)
	cluster.clear()

func span(root,t):
	if not t.has("deck"):return
	var center=t.deck.get_center()
	if Rect2(t.pos.x-4,t.pos.z-4,8,8).has_point(center):
		deck=t.deck
		posts.clear()
		_last_count=-1
		var pos:=Vector3(center.x,0,center.y)
		one(root,t.pos,"traverse",pos-t.pos)
		if stream:
			stream.surface.set_shader_parameter("ford",center)
			for z in [-4.69,-1.565,1.565,4.69]:
				for x in [-1.459,1.459]:posts.append(Vector3(center.x+x,center.y+z,.193))

func lamp(root,origin,p,torch=true):
	one(root,origin,"beacon" if torch else "lantern",p)
	var light=OmniLight3D.new()
	light.position=p+Y*1.364+(Vector3.ZERO if torch else X*.44)
	light.light_color=Color("ff9938")
	light.omni_range=4.53 if torch else 3.71
	light.light_energy=2.5 if torch else 1.48
	light.shadow_enabled=false
	root.add_child(light)
	# The flame animator offsets the light’s first child each tick.
	var sparks=Node3D.new()
	light.add_child(sparks)
	scatter("halo",light.position,3.6 if torch else 2.31)
	for j in 5:scatter("dust",p+Y*(1.4+j*.165)+X*sin(j*9.+p.x)*.204,.165)
	var lamps=root.get_meta("flames",[])
	lamps.append(light)
	root.set_meta("flames",lamps)

func ruins(root,t):
	for j in [0,3]:
		var p:Vector3=t.remnants[j]
		var v:Vector3=(t.remnants[j+1]-p).normalized()
		# The three old solids remain the footprint. Fit the arch between their outer faces.
		if j==0:
			one(root,t.pos,"sanctum",t.remnants[j+1]-Y*.019,atan2(-v.z,v.x),Vector3(.731,.972,.634))
		else:
			var n=one(root,t.pos,"rampart",p,atan2(-v.z,v.x))
		# Both walls face the ford. Mirror only the local decoration axis.
			n.transform=Transform3D(n.basis.scaled_local(Vector3(1,1,-1)),p)
		var torch:=p+Vector3(.75,0,-.68)
		lamp(root,t.pos,torch)
		if not mobile:_warm(root,torch+Y*1.16+X*.36,Color("ffa146"),1.25 if j==3 else .91)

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
	match o.kind:
		"portal":one(node,o.pos,"moonarch")
		"forge":
			var center=Vector3(-1.301,0,1.301)
			one(node,o.pos,"awning",center+Basis(Y,PI*.75)*Z*(-.24),PI*.75,Vector3(1.,1.235,.843))
			one(node,o.pos,"hearth",center,PI*.75)
			_warm(node,center+Basis(Y,PI*.75)*Vector3(1.06,1.62,.93),Color("ff984e"),2.16)
			_warm(node,center+Basis(Y,PI*.75)*Vector3(-.81,2.36,1.42),Color("ffb060"),1.29)
		"shop":
			one(node,o.pos,"market",Vector3.ZERO,PI*.75)
			_warm(node,Vector3(-.57,2.01,.65),Color("ffc36d"),1.73)
		"statue":_warm(node,Y*2.63+Basis(Y,o.yaw)*Z*.88,Color("77eddb"),1.17)
		"master":one(node,o.pos,"dais")
		"wall":one(node,o.pos,"gatehouse")
		"angel","altar","letter":
			one(node,o.pos,"reliquary")
			if o.kind!="letter":_warm(node,Y*1.26,Color("6af5df" if o.kind=="angel" else "ff4563"),1.41)
	return false

func _warm(node,at:Vector3,shade:Color,power:float):
	var light:=OmniLight3D.new()
	light.position=at
	light.light_color=shade
	light.omni_range=4.28
	light.light_energy=power
	light.light_specular=.24
	light.shadow_enabled=false
	node.add_child(light)

func boughs(planted:Transform3D):
	var k:float=planted.basis.y.length()
	if k<1.04 or (mobile and k<1.31):return
	for i in (3 if mobile else 5):
		var local:=Basis(Y,2.4*i).scaled(Vector3.ONE*(.62+.042*i))
		var tip:=Vector3(0,4.97+i*.263,0)
		if not cluster.has("hanging"):cluster.hanging=[]
		cluster.hanging.append(planted*Transform3D(local,tip))

func courtyard(t,shrine:Vector3):
	var r:=RandomNumberGenerator.new()
	r.seed=t.seed^0x392cb
	var at:Vector3=t.pos-shrine
	var rim:=preload("res://scripts/world/boss_arena.gd").FOREST+.78
	var arena:=maxf(absf(at.x),absf(at.z))<rim+4.
	for j in (54 if arena else 19):
		var p:=Vector3(r.randf_range(-3.62,3.62),0,r.randf_range(-3.62,3.62))
		var q:=at+p
		if arena:
			if maxf(absf(q.x),absf(q.z))<rim:continue
			if absf(absf(q.x)-rim)<1.2 and absf(absf(q.z)-rim)<1.2:continue
		elif p.length()<3.13 or minf(absf(p.x),absf(p.z))<1.28:continue
		var kind=["moss","hartleaf","snowbell","bilberry","litter","skerry"][j%6]
		scatter(kind,p,r.randf_range(.53,.91),r.randf_range(-PI,PI))
		if j%5==0:scatter("dust",p+Y*r.randf_range(.38,1.6),.42)
	if t.kind=="high":
		for i in 4:
			for j in 6:
				var p:=Vector3(j-2.5,.005,3.44).rotated(Y,PI*.5*i)
				scatter("trailstone",p,.967,PI*.5*i)
