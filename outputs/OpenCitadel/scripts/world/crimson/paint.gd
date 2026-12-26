extends "res://scripts/world/terraced_paint.gd"
## Shared stone, tree and water materials for the entire playable floor.
const Plan=preload("res://scripts/world/crimson/plan.gd")
const SceneKit=preload("res://scripts/world/crimson/court_lod.gd")
const Banks=preload("res://scripts/world/crimson/banks.gd")
const Districts=preload("res://scripts/world/crimson/districts.gd")
const Courts=preload("res://scripts/world/crimson/courts.gd")
const Secrets=preload("res://scripts/world/crimson/secrets.gd")
const Tableau=preload("res://scripts/world/crimson/tableaux.gd")
var rooms:=Secrets.room_tiles()
var tide:=preload("res://scripts/world/crimson/tide.gd").new()
const Visitors=preload("res://scripts/world/crimson/visitors.gd")
const RIGHT=Vector3(-.70710678,0,-.70710678)
const UP=Vector3.UP
var districts:Districts
var relics:=ShaderMaterial.new()
var bindings:=ShaderMaterial.new()
var enamel:=ShaderMaterial.new()
var cache:={}
var library:=SceneKit.new()
var banks:=ShaderMaterial.new()
var dust:MultiMeshInstance3D
var high_detail:=true
var streams:=[]
var purity:=-1.
var bell_angle:=0.

func afterglow(seconds:float,swing:float):
	var value:=smoothstep(.42,3.,seconds)
	if purity!=value:
		purity=value
		for mat in [stone,water._surface,enamel,bindings,banks,relics]+veils:
			mat.set_shader_parameter("purity",value)
		for ref in streams:
			var stream=ref.get_ref()
			if stream:stream.visible=value<.35
	bell_angle=swing


func _init(quality:int,host:Node3D,layout:Dictionary,objects:Dictionary):
	_configure(quality,preload("res://scripts/world/crimson/slate.gdshader"),
		preload("res://scripts/world/crimson/veil.gdshader"),preload("res://scripts/world/crimson/river.gdshader"))
	# Ripples and spray sit on top of the translucent river, even when the
	# centre of a water parcel is nearer to the camera than the impact.
	veils[1].render_priority=1
	var spray:=ShaderMaterial.new()
	spray.shader=veils[1].shader
	spray.set_shader_parameter("style",4)
	spray.render_priority=2
	veils.append(spray)
	var frost:=ShaderMaterial.new()
	frost.shader=veils[3].shader
	frost.set_shader_parameter("style",5)
	veils.append(frost)
	var mist:=ShaderMaterial.new()
	mist.shader=frost.shader
	mist.set_shader_parameter("style",6)
	mist.set_shader_parameter("detailed",high_detail)
	mist.render_priority=1
	veils.append(mist)
	spray.set_shader_parameter("detailed",high_detail)
	stone.set_shader_parameter("gate",Plan.GATE)
	stone.set_shader_parameter("arena_radius",preload("res://scripts/world/boss_arena.gd").CRIMSON)
	stone.set_shader_parameter("belfry",Vector2(layout.boss.x,layout.boss.z)+Plan.NORTH*3.5)
	banks.shader=preload("res://scripts/world/crimson/banks.gdshader")
	districts=Districts.new(layout,objects)
	enamel.shader=preload("res://scripts/world/crimson/lacquer.gdshader")
	relics.shader=enamel.shader
	relics.set_shader_parameter("relic",true)
	bindings.shader=enamel.shader
	bindings.set_shader_parameter("tied_to_tree",true)
	_bake_surface({"tiles":districts.tiles.values()})
	districts.bake(stone,library.material)
	library.setup(host)
	library.ornaments(self,layout)
	library.set_quality(quality)
	preload("res://scripts/world/crimson/regions.gd").new(districts,layout).bake(stone)
	tide.install(self,host)
	_fireflies(host)
	# Behind a cutaway the outermost parcels have no back faces. Cover
	# the void with a single dark floor below even the lowest river bed.
	var abyss:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(245.,245.)
	var color:=StandardMaterial3D.new()
	color.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	color.disable_fog=true
	color.albedo_color=Color("0f0915")
	plane.material=color
	abyss.mesh=plane
	abyss.position.y=-4.9
	abyss.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(abyss)
	_warm_cloth(host)

# Compile the shared visitor material with the actual skinned vertex format
# while the floor loads. Keep it below one pixel, beyond the hero lamp.
func _warm_cloth(host:Node3D):
	if DisplayServer.get_name()=="headless":return
	var sample_actor:=Visitors.Master.new("crimson")
	sample_actor.name="WarmCourtCloth"
	sample_actor.scale=Vector3.ONE*.00001
	sample_actor.position=host.d.pos+Vector3.RIGHT*8.
	for part:MeshInstance3D in sample_actor.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin=2.
	host.add_child(sample_actor)
	RenderingServer.frame_post_draw.connect(sample_actor.queue_free,CONNECT_ONE_SHOT)

# One texel per metre across the entire floor. The interpolated height
# difference gives contact shade at steps and a lit lip over each drop.
# Other channels carry water, plant shadows and the worn path across seams.
func _bake_surface(layout:Dictionary):
	var atlas:=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGBA8)
	for t in layout.tiles:
		var origin:=Vector2i(int(t.pos.x),int(t.pos.z))+Vector2i.ONE*(Plan.HALF-4)
		for z in 8:
			for x in 8:
				var j:=(z+1)*10+x+1
				var height:float=(t.ground[j]-.14)/Plan.STEP
				atlas.set_pixel(origin.x+x,origin.y+z,Color((96.+6.*height)/255.,
					float(t.depth[j]>0.),0.,float(t.trail[j]>0)))
		for a in t.decor:
			var weight:=0.
			match a.kind:
				"maple","god_tree","veins": weight=1.
				"fern","stone","lily": weight=.51
				_: continue
			var x:=floori(a.pos.x)+Plan.HALF
			var z:=floori(a.pos.z)+Plan.HALF
			var ink:=atlas.get_pixel(x,z)
			ink.b=maxf(ink.b,weight)
			atlas.set_pixel(x,z,ink)
	atlas.generate_mipmaps()
	var guide:=ImageTexture.create_from_image(atlas)
	stone.set_shader_parameter("terrain",guide)
	water._surface.set_shader_parameter("riverbanks",guide)
	# A shadow / reflection atlas indexed by the same metre cells as physics.
	# Mips are the distant canopy. No planar camera or extra model passes.
	var sky:=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGBA8)
	for tile in layout.tiles:
		for dec in tile.decor:
			if not dec.kind in ["god_tree","maple","bell_gate","veins"]:continue
			var x:=floori(dec.pos.x)+Plan.HALF
			var z:=floori(dec.pos.z)+Plan.HALF
			var reach:=5 if dec.kind=="god_tree" else (4 if dec.kind=="bell_gate" else 3)
			if dec.kind=="veins":reach=2
			for dz in range(-reach,reach+1):
				for dx in range(-reach,reach+1):
					if x+dx>=Plan.N or x+dx<0 or z+dz<0 or z+dz>=Plan.N:continue
					var extent:=Vector2(dx,dz).length()/reach
					var fall:=1.-smoothstep(.28,1.15,extent)
					var col:=sky.get_pixel(x+dx,z+dz)
					if dec.kind=="bell_gate":col.b=maxf(col.b,fall)
					else:col.r=maxf(col.r,fall)
					col.g=maxf(col.g,maxf(0.,1.-extent*2.8))
					sky.set_pixel(x+dx,z+dz,col)
	sky.generate_mipmaps()
	var silhouettes:=ImageTexture.create_from_image(sky)
	stone.set_shader_parameter("canopy",silhouettes)
	water._surface.set_shader_parameter("canopy",silhouettes)
	stone.set_shader_parameter("relief",library.relief)
	stone.set_shader_parameter("oxide",library.pigment)
	banks.set_shader_parameter("relief",library.relief)
	for surface in [enamel,bindings,relics]:
		surface.set_shader_parameter("trim",library.pigment)

func set_quality(tier:int):
	super(tier)
	high_detail=tier>0
	library.set_quality(tier)
	if dust: dust.visible=high_detail
	for effect in veils:effect.set_shader_parameter("detailed",high_detail)

# World-space sparks drift through the canopy. One draw call and the
# game's simulation clock, so a pause also freezes the debris.
func _fireflies(host:Node3D):
	dust=MultiMeshInstance3D.new()
	dust.visible=high_detail
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=QuadMesh.new()
	var pollen:=ShaderMaterial.new()
	pollen.shader=veils[3].shader
	pollen.set_shader_parameter("style",7)
	pollen.set_shader_parameter("wash",stone.get_shader_parameter("wash"))
	veils.append(pollen)
	mm.mesh.material=pollen
	mm.instance_count=52
	for i in mm.instance_count:mm.set_instance_transform(i,Transform3D(Basis(UP,PI*.75),Vector3.ZERO))
	dust.multimesh=mm
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.custom_aabb=AABB(Vector3(-22,-2,-22),Vector3(44,12,44))
	host.add_child(dust)

func tick(seconds:float,player:Vector3):
	super(seconds,player)
	for surface in [enamel,bindings,relics]:
		surface.set_shader_parameter("elapsed",seconds)
		surface.set_shader_parameter("player",player)
	banks.set_shader_parameter("elapsed",seconds)
	var urgency:=clampf((float(tide.state.get("enemies",{}).get("crimson_boss",{}).get("phase",1))-1.)*.5,0.,1.)
	enamel.set_shader_parameter("urgency",urgency)
	stone.set_shader_parameter("urgency",urgency)
	var locked:=bool(tide.state.get("locked",false))
	stone.set_shader_parameter("arena",locked)
	library.material.set_shader_parameter("arena",locked)
	library.update(seconds,player,purity,urgency,bell_angle)
	tide.tick(seconds,player,self)
	if high_detail and is_instance_valid(dust) and dust.is_inside_tree():
		dust.position=player
		veils[7].set_shader_parameter("center",player)

func echo(at:Vector3,time:float,cold:bool):
	stone.set_shader_parameter("relic",Vector4(at.x,at.z,time,1. if cold else 0.))

func _trunk(body:StaticBody3D,pos:Vector3,radius:float,h:float):
	var col:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.height=h+.48
	shape.radius=radius
	col.position=pos+UP*(h*.5-.24)
	col.shape=shape
	body.add_child(col)

func _bodies(node:Node3D,t:Dictionary):
	Terraces.collision(node,t)
	var body:StaticBody3D
	if t.has("site"):
		body=StaticBody3D.new()
		body.name="SiteFixtures"
		body.collision_mask=0
		node.add_child(body)
		for piece in Districts.obstacles(t.site,t.anchor):
			_trunk(body,piece[0]-t.pos,piece[1],piece[2])
		body=null
	for a in t.decor:
		if a.kind not in ["god_tree","bell_gate","maple","veins"]:continue
		if not body:
			body=StaticBody3D.new()
			body.collision_mask=0
			node.add_child(body)
		var at:Vector3=a.pos-t.pos
		match a.kind:
			"god_tree":_trunk(body,at,1.9,6.)
			"maple":_trunk(body,at,.55*a.scale,6.)
			"veins":_trunk(body,at,1.13*a.scale,2.1*a.scale)
			"bell_gate":
				for side in [-1.,1.]:
					_trunk(body,at+Vector3(Plan.POST_X*side,0,0).rotated(UP,a.yaw),.32,4.)
					_trunk(body,at+Vector3(Plan.LAMP_X*side,0,1.45).rotated(UP,a.yaw),.44,1.55)

# Reuse the run clock for every drop. Only the splash origins and phases
# are uploaded here. The arcs run in the vertex shader and freeze on pause.
func _spray(node:Node3D,at:Vector3):
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=QuadMesh.new()
	mm.mesh.material=veils[4]
	mm.instance_count=27
	for i in mm.instance_count:
		var x:=fposmod(17.126*i,.86)-.43
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,0.,.093*sin(i*7.23))))
	var mist:=MultiMeshInstance3D.new()
	mist.multimesh=mm
	mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.position=at
	mist.custom_aabb=AABB(Vector3(-1.,-.15,-.9),Vector3(2.,.92,1.8))
	node.add_child(mist)

func _shrine(node:Node3D,t:Dictionary,a:Dictionary):
	var root:=Node3D.new()
	root.position=a.pos-t.pos
	root.rotation.y=a.yaw
	node.add_child(root)
	var tower:bool=a.kind=="bell_gate" and a.pos.length()>30.
	var key:String="belfry" if tower else a.kind
	library.plant(root,key,[Transform3D.IDENTITY],a.pos)
	if key!="god_tree":
		library.plant(root,"toll" if tower else "bell",[Transform3D(Basis.IDENTITY,UP*3.48)],a.pos)
	if tower:
		var wings:=[]
		for signum:float in [-1.,1.]:
			var wing:=Vector3(4.47*signum,-.07,-3.63)
			wings.append(Transform3D(Basis(UP,-signum*.32),wing))
			_sheet(root,wing+Vector3.BACK*.4,Vector3.RIGHT*3.79,UP*9.+Vector3.RIGHT*4.24,2)
		library.plant(root,"gallery",wings,a.pos)
	if a.kind=="god_tree":
		var stream:=Node3D.new()
		root.add_child(stream)
		stream.visible=purity<.35
		streams=streams.filter(func(ref):return ref.get_ref()!=null)
		streams.append(weakref(stream))
		var lip:=Vector3(1.7,1.346,3.373)
		var foot:=Vector3(lip.x,.04-a.pos.y,lip.z+.35)
		_sheet(stream,foot,Vector3.RIGHT*1.03,lip-foot+UP*.04,0)
		_sheet(stream,foot+UP*.03-Vector3.BACK,Vector3.RIGHT*2.4,Vector3.BACK*2.15,1)
		_spray(stream,foot+Vector3.FORWARD*.06)
	else:
		for side in [-1.,1.]:
			var lamp:=Vector3(Plan.LAMP_X*side,1.12,1.45)
			_sheet(root,lamp-UP*.78+Vector3.BACK*.29,Vector3.RIGHT*1.65,UP*1.6,3)

func place(node:Node3D,key:String,p:Vector3,s:=1.,yaw:=Districts.YAW,depth:=-1.):
	if not cache.has(key):
		var craft:=Tableau.new()
		craft.build(key)
		if craft.v.is_empty():
			cache[key]=[]
		else:
			var attached:=key in ["mask","founder","chain","jetty","paper","pilgrim","ruin"]
			var ink:=bindings if attached else enamel
			if key.begins_with("note_") or key in ["pale","ribbon","knot","tablet","gate","wick","lit","spool","boat_sign","return"]:
				ink=relics
			cache[key]=[craft.mesh(ink),craft.lamps]
	if cache[key].is_empty():return
	var obj:=MeshInstance3D.new()
	obj.name=key.capitalize().replace(" ","")
	obj.transform=Transform3D(Basis(UP,yaw).scaled(Vector3(s,depth if depth>0. else s,s)),p)
	obj.mesh=cache[key][0]
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(obj)
	for light in cache[key][1]:
		var span:float=light[1]*s*(.76 if key in ["jetty","pilgrim"] else .9)
		var base:Vector3=obj.transform*light[0]-UP*span*.5+Vector3(.707,0,-.707)*.32*s
		_sheet(node,base,RIGHT*span,UP*span,5 if light[2] else 3)

func build(node:Node3D,t:Dictionary,mode:int):
	if t.has("vault"):
		if mode!=Castle.Build.VISUAL:Terraces.collision(node,t)
		if mode!=Castle.Build.COLLISION:
			Terraces.new().paint(node,t,stone,true)
			place(node,"hall_"+t.vault,UP*.14)
			library.details(node,t)
		return
	t=districts.tiles[t.id]
	if mode!=Castle.Build.VISUAL:_bodies(node,t)
	if mode==Castle.Build.COLLISION:return
	Terraces.new().paint(node,t,stone,true)
	water.build(node,t,null)
	if not t.falls.is_empty() or t.pos.length()>58.:
		for slot in range(11,89):
			if slot%10 in [0,9] or t.depth[slot]<.62:continue
			var foot:=Vector3(slot%10-4.5,t.levels[slot]+.04,floori(slot/10.)-4.5)
			_sheet(node,foot,RIGHT*6.1,UP*1.74,6)
			break
	Banks.new().build(node,t,banks)
	library.register_tile(node,t)
	library.details(node,t)
	if t.cell==Vector2i.ZERO:
		library.plant(node,"dais",[Transform3D(Basis.IDENTITY,UP*.14)],t.pos)
	for landmark in t.decor:
		if landmark.kind=="bridge":
			# The ribbed deck already includes the rise above the river.
			var at:=Vector3(landmark.pos.x,0.,landmark.pos.z)
			library.plant(node,"bridge",[Transform3D(Basis.IDENTITY,at-t.pos)],landmark.pos)
	if t.has("site"):
		place(node,t.site,t.anchor-t.pos)
		for foot in t.footings:
			if foot[2]<=0.:continue
			place(node,"base",foot[0]-t.pos-UP*.006,foot[1],Districts.YAW,foot[2])
	for entry in t.ornaments:place(node,entry[0],entry[1]-t.pos,entry[2],entry[3])
	for a in t.decor:
		if a.kind in ["god_tree","bell_gate"]:_shrine(node,t,a)
	for f in t.falls:
		var foot:Vector3=f.at-t.pos
		_sheet(node,foot+Vector3.FORWARD*.12,Vector3.RIGHT*1.18,UP*(f.rise+.03)+Vector3.BACK*.15,0)
		var splash:float=1.49+sin(f.at.x*3.15)*.31
		_sheet(node,foot+UP*.078+Vector3.FORWARD*splash*.71,Vector3.RIGHT*2.27,Vector3.BACK*splash,1)
		_spray(node,foot+UP*.074+Vector3.FORWARD*.24)
	if t.cell==Vector2i.ZERO or (t.seed%19==1 and t.pos.length()>29. and t.ground[55]<4.):
		var base:Vector3=UP*(t.ground[55]-.95)
		_sheet(node,base,RIGHT*4.65,UP*14.+RIGHT*7.79,2)
		if t.cell==Vector2i.ZERO:
			_sheet(node,Vector3(1.86,.06,6.91),RIGHT*2.04,UP*9.4+RIGHT*5.27,2)
		_sheet(node,base+RIGHT*.94,RIGHT*1.54,UP*13.8+RIGHT*7.68,2)
