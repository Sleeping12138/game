extends Node3D
## The training island is a small authored Azure plan. Surface, stepping,
## cliffs, vegetation, waterfalls, water and cutaway use the game's painters.
const Plan=preload("res://scripts/world/azure/plan.gd")
const Paint=preload("res://scripts/world/azure/paint.gd")
const Motion=preload("res://data/movement.gd")
const UP=Vector3.UP
const Sight=preload("sight.gdshader")
const SIGHT_UNIFORMS=[&"fighter_a",&"fighter_b",&"fighter_c"]
const SHOAL=-.22
const TRACK_END=7.05
const LIMIT=20.
var plan=Plan.new()
var paint=Paint.new(2)
var theme:String
var rocks=[]
var blocks=[]
var shoals:PackedVector3Array
var mesh_cache={}
var track_ready=false

func build(key:String):
	theme=key
	plan._reset(21371+theme.length()*63)
	if theme=="studio":
		_stand()
		return
	if theme in ["pass","grotto","mine"]:
		paint.stone.shader=Sight
		paint.stone.set_shader_parameter("quality",2)
	var tiles=[]
	for x in range(-27,28):
		for z in range(-27,28):
			_stamp(x,z)
	for x in range(-2,3):
		for z in range(-2,3):plan._parcel(Vector2i(x,z),tiles)
	if key=="heart":
		for z in [1.5,2.5,3.5]:_fall(Vector3(-12.93,0,z),6.2)
	elif key=="river":
		_fall(Vector3(-8.93,0,1.5),5.48)
		_fall(Vector3(-8.93,0,.5),5.16)
		_fall(Vector3(-8.93,0,3.5),6.2)
	else:
		_fall(Vector3(-11.93,0,2.5),6.4)
		_fall(Vector3(-11.93,0,3.5),6.15)
	_dress()
	for tile in tiles:
		var node=Node3D.new()
		add_child(node)
		node.position=tile.pos
		paint.build(node,tile,0)
	if theme=="rails":_tracks()
	if theme in ["mine","rails"]:_props()
	if theme=="heart":_veins()

func _stamp(x:int,z:int):
	var i=Plan.cell(x,z)
	var p=Vector2(x+.5,z+.5)
	var r=p.length()
	var noise=plan.noise.get_noise_2d(x*2,z*2)
	var reach=14.75+noise*1.5+.81*sin(p.y*.6)+maxf(0.,-p.dot(Plan.FRONT))*.18
	var waterfall=p.y>=-2. and p.y<6. and p.x<-7.
	var river=theme=="river"
	if waterfall:reach=40.
	var wall=r>reach or (waterfall and x<(-9 if river else -12))
	if theme=="pass":
		wall=wall or (x in [-1,0] and (z in [2,3] or z in [-5,-4]))
		wall=wall or (x in [-6,-5] and z in [-1,0,1]) or (x in [5,6] and z in [0,1])
	if theme in ["grotto","mine"] and x in [-6,-5] and z in [-4,-3]:wall=true
	if theme=="rails" and absf(p.x)<4. and absf(p.y)<10.3:wall=false
	var h=.26
	var pool_width=-1.25+roundf(1.1*sin(p.y*.66))
	var wet=pool_width-p.x if river else (-9.45-p.x if absf(p.y-2.)<6. else -12.-p.x)
	if theme=="heart":
		wet=r-11.45+noise*.33
		if r<11.17:wet=-3.
		if r<14.85+noise*.37:wall=false
		if x<=-14 and z in [0,1,2,3,4]:wall=true
	if wet>=0.:
		h=SHOAL if wet<1.96 else -.45
		if wet>(4.94 if river else 1.36):h=-1.53-.27*sin(p.y)
	elif wet> -1.02:
		h=.02
	elif r>7.15 and (theme!="rails" or absf(p.x)>=3.) and theme!="heart":
		h=.26*(1.+clampf(floorf((r-6.72+noise)*.94),0.,6.))
	# Grade the approach to the waterfall. A raised outer shelf directly
	# adjoining ankle-deep water would leave a legal but isolated channel.
	if theme!="heart" and wet<0. and not river:
		h=minf(h,.26*maxf(1.,floorf(-wet)))
	if wall:h=7.75+noise*1.45+plan.rng.randf_range(-.61,1.65)
	plan.solid[i]=int(wall)
	plan.distance[i]=minf(reach-r,absf(wet)+3.)
	plan.height[i]=h
	plan.water[i]=maxf(0.,-h)
	if h<0. and h>-.5 and not wall:
		shoals.append(Vector3(p.x,h,p.y))

func _fall(p:Vector3,h:float):
	var parcel=plan.parcels.get(Plan.parcel(p))
	if parcel!=null:parcel.falls.append({"at":p,"facing":Vector3.RIGHT,"rise":h})

func _dress():
	for x in range(-16,16):
		for z in range(-16,16):
			var i=Plan.cell(x,z)
			var p=Plan.point(i)
			var r=p.length()
			if plan.solid[i] or plan.water[i]>0.:continue
			if theme=="rails" and absf(p.x)<3.3:continue
			var rim=false
			for step in Plan.DIR:
				if plan.solid[i+step] or plan.water[i+step]>0.:rim=true
			if r<4.3:continue
			if theme=="heart" and (r<10.51 or r>13.5):continue
			if r>13.8 and p.dot(Plan.FRONT)<-1.:continue
			if plan.rng.randf()>(.53 if rim else (.28 if r>7. else .099)):continue
			var types=["stone","fern","mushroom","coral","star","fern","tube","crystal","stone","fern"]
			var kind=types[plan.rng.randi()%types.size()]
			var f=plan.rng.randf_range(.48,1.04)
			if r<6.1:
				f*=.53
				if kind=="crystal":kind="stone"
			if r>8.35 and plan.rng.randf()<(.4 if theme=="geode" else .18):
				kind="crystal"
				f*=1.4
			if kind=="crystal" and (r<8.05 or p.dot(Plan.FRONT)<-4.):f=minf(.44,f)
			plan._prop(kind,p,f)
	for item in [[-3,6,.45],[5,3,.38],[-3,-6,.45],[4,-5,.36],[-5,7,1.06],[-5,-7,.83],[-8,5,1.23],[2,9,.92]]:
		var p=Vector2(item[0]+.5,item[1]+.5)
		if theme=="heart" or theme=="river" and p.x<0.:continue
		if theme=="rails" and absf(p.x)<3.:continue
		plan._prop("crystal",p,item[2],true)
	for obj in plan.additions:
		var q=Plan.parcel(obj.pos)
		if not plan.parcels.has(q):continue
		plan.parcels[q].decor.append(obj)
		if obj.kind=="crystal" and obj.scale>.48:
			rocks.append([obj.pos,obj.scale*.69,obj.pos.y+2.48*obj.scale])
	for point in shoals:
		if point.length()>7. and plan.rng.randf()<.12:
			var q=Plan.parcel(point)
			if plan.parcels.has(q):
				plan.parcels[q].decor.append({"kind":"coral","pos":point,"scale":.95,"seed":plan.rng.randi()})

func _beam(at:Vector3,dimensions:Vector3,tint:String,yaw:=0.):
	var part=MeshInstance3D.new()
	var key=str(dimensions)+tint
	if not mesh_cache.has(key):
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color(tint)
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var mesh=BoxMesh.new()
		mesh.material=mat
		mesh.size=dimensions
		mesh_cache[key]=mesh
	part.mesh=mesh_cache[key]
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	part.position=at
	part.rotation.y=yaw

func _tracks():
	track_ready=true
	for z in range(-9,10):
		for x in [-2.,0.,2.]:
			if not open(Vector3(x,0,z),.39) or absf(ground(Vector3(x,0,z))-.26)>.02:track_ready=false
	if not track_ready:return
	for i in range(-12,13):
		var z=i*.71
		_beam(Vector3(0,.277,z),Vector3(2.14,.06,.29),"493839" if i%3 else "534340")
		_beam(Vector3(0,.311,z-.087),Vector3(2.09,.022,.05),"82604c")
		for s in [-1,1]:
			_beam(Vector3(s*.91,.334,z),Vector3(.11,.06,.11),"a99172")
	for s in [-1,1]:
		_beam(Vector3(.688*s,.351,0),Vector3(.147,.08,17.56),"35414d")
		_beam(Vector3(.688*s,.41,0),Vector3(.103,.05,17.52),"8ea7ac")
		_beam(Vector3(.658*s,.438,0),Vector3(.027,.045,17.52),"c7d6c4")
		var p=Vector3(0,.26,8.7*s)
		for k in [-1,1]:
			_beam(p+Vector3(k*.7,.46,0),Vector3(.18,.92,.28),"2d3444")
		_beam(p+UP*.59,Vector3(2.22,.35,.27),"784331")
		_beam(p+UP*.78,Vector3(2.21,.04,.26),"e5a450")

func _props():
	for k in [-1,1]:
		var foot=snap(Vector3(-7.5,0,k*1.8))
		for m in [-1,1]:
			var post=foot+Vector3(m*.43,0,0)
			_beam(post+UP*.76,Vector3(.18,1.55,.22),"51393a")
			_beam(post+UP*1.29,Vector3(.2,.26,.25),"aa845a")
		_beam(foot+UP*1.48,Vector3(1.44,.21,.26),"80624e")
		_beam(foot+UP*1.05,Vector3(.27,.37,.27),"ef9b41")
		_beam(foot+UP*1.13,Vector3(.29,.16,.29),"ffdd82")

func _veins():
	for i in 3:
		var ang=i*TAU/3.+.43
		var v=Vector3(sin(ang),0,cos(ang))
		var w=UP.cross(v)
		for j in 21:
			var a=.11*sin(i*3.24+j*1.44)
			var p=v*(1.73+j*.403)+w*a+UP*.27
			_beam(p,Vector3(.18,.018,.52),"293055",ang+a)
			_beam(p+UP*.014,Vector3(.066,.019,.5),"a588e2" if j%3 else "debbff",ang+a)
			if j%4==1:
				_beam(p+w*.24+UP*.003,Vector3(.061,.026,.66),"9872cd",ang+.82)

func ground(p:Vector3)->float:
	if absf(p.x)>LIMIT or absf(p.z)>LIMIT:return 12.
	return plan.height[Plan.cell(floori(p.x),floori(p.z))]

func rail_target(u)->Vector3:
	return Vector3(0.,.26,TRACK_END if u.p.z<=0. else -TRACK_END)
func wet(p:Vector3)->bool:return ground(p)<0.
func is_safe(_p:Vector3)->bool:return false
func snap(p:Vector3)->Vector3:
	p.y=ground(p)
	return p
func surface(p:Vector3)->Vector3:
	p.y=maxf(.056,ground(p))+.058
	return p
func solid(p:Vector3)->bool:
	var h=ground(p)
	return h>5.5 or h<-.62

static func flat(v:Vector3)->Vector3:return Vector3(v.x,0.,v.z)
static func length2(a:Vector3,b:Vector3)->float:return (a.x-b.x)*(a.x-b.x)+(a.z-b.z)*(a.z-b.z)

func _free(p:Vector3,r:float,include_blocks:=true)->bool:
	for a in rocks:
		if length2(p,a[0])<(a[1]+r)*(a[1]+r):return false
	if include_blocks:
		for a in blocks:
			if length2(p,a.p)<(a.r+r)*(a.r+r):return false
	return true

func open(p:Vector3,r:=.28)->bool:
	if solid(p) or not _free(p,r):return false
	var h=ground(p)
	for i in 8:
		var b=p+Vector3(sin(i*PI/4.),0,cos(i*PI/4.))*r
		if absf(ground(b)-h)>.551:return false
	return true

## Resolve the swept landing against every intermediate cell, not just its
## endpoints. Both the trajectory and preview stop at the same point.
func travel(origin:Vector3,dest:Vector3,r:=.28,dry:=false,level:=false)->Vector3:
	var a=snap(origin)
	var b=snap(dest)
	var n=maxi(1,ceili(flat(b-a).length()/.16))
	var stop=a
	for j in range(1,n+1):
		var p=snap(a.lerp(b,float(j)/n))
		if not open(p,r) or absf(p.y-stop.y)>.301:break
		if (dry and p.y<0.) or (level and absf(p.y-a.y)>.51):break
		stop=p
	return stop

func ray(a:Vector3,b:Vector3,elevation:=.65,bridge:=false)->Vector3:
	var n=maxi(1,ceili(flat(b-a).length()/.14))
	var h=ground(a)
	var result=snap(a)
	for i in range(1,n+1):
		var p=snap(a.lerp(b,float(i)/n))
		if p.y>h+elevation or p.y>5. or (not bridge and (p.y<-.62 or p.y<h-elevation)):break
		if not _free(p,0.):break
		result=p
	return result

func clear(a:Vector3,b:Vector3,elevation:=.65,bridge:=false)->bool:
	return length2(ray(a,b,elevation,bridge),b)<.0036

func nearest(p:Vector3,r:=.32,bank:=false)->Vector3:
	var base=snap(p)
	if open(base,r) and (not bank or base.y<0.):return base
	if bank:
		var pick=Vector3.INF
		var best=INF
		for q in shoals:
			var d=length2(q,p)
			if d<best and open(q,r):
				pick=q
				best=d
		if best<INF:return pick
	for j in range(1,29):
		for i in 16:
			var v=Vector3(sin(i*PI/8.),0,cos(i*PI/8.))
			var b=snap(base+v*(j*.41))
			if open(b,r):return b
	return snap(Vector3.ZERO)

func tick(seconds:float,hero:Vector3,cam:Vector3,actors:Array):
	if theme=="studio":
		get_node("ScaleStand").mesh.material.set_shader_parameter("hero",hero)
		return
	if paint.stone.shader==Sight:
		for j in SIGHT_UNIFORMS.size():
			var focus=Vector4.ZERO
			if j<actors.size():
				var u=actors[j]
				if not u.dead or u.age<u.until:
					focus=Vector4(u.p.x,u.p.y,u.p.z,maxf(1.56,u.radius+.93))
			paint.stone.set_shader_parameter(SIGHT_UNIFORMS[j],focus)
	paint.tick(seconds,hero)
	paint.follow_cutaway(hero,cam)

func _stand():
	plan.height.fill(.26)
	plan.solid.fill(0)
	var ground_node=MeshInstance3D.new()
	var mesh=PlaneMesh.new()
	mesh.size=Vector2(300,300)
	var mat=ShaderMaterial.new()
	mat.shader=preload("stand.gdshader")
	mesh.material=mat
	ground_node.mesh=mesh
	ground_node.position.y=.26
	ground_node.name="ScaleStand"
	add_child(ground_node)
	var body=StaticBody3D.new()
	var col=CollisionShape3D.new()
	var box=BoxShape3D.new()
	box.size=Vector3(40.,.26,40.)
	col.shape=box
	body.position.y=.13
	body.add_child(col)
	add_child(body)
