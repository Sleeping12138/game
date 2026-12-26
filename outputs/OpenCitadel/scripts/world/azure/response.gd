extends RefCounted
## Simulation time drives both the river and the boss. Transient particles
## never enter the save, advance the game RNG, or run while paused.
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const CAP:=180
const EXTENT:=preload("plan.gd").HALF+3
const Masonry=preload("../masonry.gd")
var d:Dictionary
var tier:=1
var slate:ShaderMaterial
var sparks:=MultiMeshInstance3D.new()
var particles:=[]
var previous:=Vector3.INF
var velocity:=Vector2.ZERO
var last_time:=-1.
var was_wet:=false
var last_spray:=-1.
var crest:=Vector4(0,0,-8,0)
var boss:=Vector3.INF
var stage:=-1
var start:=-5.
var shards:MultiMeshInstance3D
var roof:=ShaderMaterial.new()
var lobbies:=[]
var caps:Array[Node3D]=[]
var lens:=Vector3(.898794,0.,-.438371)
var pulse:=Vector4(0.,0.,-10.,0.)
var washed:=0

func mount(host:Node3D,layout:Dictionary,paint,quality:int):
	tier=quality
	slate=paint.stone
	if "d" in host:d=host.d
	sparks.name="CavernFragments"
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_colors=true
	var cube:=BoxMesh.new()
	cube.material=Masonry._material(true)
	mm.mesh=cube
	mm.instance_count=CAP
	mm.visible_instance_count=0
	sparks.multimesh=mm
	sparks.custom_aabb=AABB(Vector3(-EXTENT,-5,-EXTENT),Vector3(2*EXTENT,25,2*EXTENT))
	sparks.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(sparks)
	roof.shader=preload("overhang.gdshader")
	for room in layout.get("hollows",[]):_room(host,paint,room)
	if layout.get("abyss",false):
		boss=layout.boss
		slate.set_shader_parameter("arena",Vector3(boss.x,boss.z,layout.arena_radius))
		shards=MultiMeshInstance3D.new()
		shards.name="AurisShards"
		shards.position=boss
		shards.multimesh=MultiMesh.new()
		shards.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		shards.multimesh.use_colors=true
		shards.multimesh.mesh=_crystal()
		shards.multimesh.instance_count=30
		shards.multimesh.visible_instance_count=0
		shards.custom_aabb=AABB(Vector3(-15,-1,-15),Vector3(30,12,30))
		shards.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		host.add_child(shards)

# Cut two unequal hexagonal tips on one shared prism. Per-instance tint
# animates the facets without introducing any extra lights or draw calls.
func _crystal()->ArrayMesh:
	var build:=SurfaceTool.new()
	build.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crown:=U*.55+X*.058
	var base:=-U*.5
	for i in 6:
		var a:=Z.rotated(U,i*TAU/6.)*.5
		var b:=Z.rotated(U,(i+1)*TAU/6.)*.5
		var u:=a+U*.18
		var v:=b+U*.18
		var w:=a*.68-U*.24
		var q:=b*.68-U*.24
		var shade:Color=[Color("ffcafa"),Color("926dce"),Color("ac97e9"),Color("6e50aa"),Color("d6aefe"),Color("ffe5ff")][i]
		for group in [[u,crown,v],[w,u,v,q],[q,base,w]]:
			for index in ([0,1,2,0,2,3] if group.size()==4 else [0,1,2]):
				var point:Vector3=group[index]
				build.set_color(shade.lerp(Color.WHITE,.63) if point==crown else shade.darkened(.38) if point.y<0. else shade)
				build.add_vertex(point)
	var mesh:=build.commit()
	var prism_material:=Masonry._material(true)
	prism_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,prism_material)
	return mesh

func _room(host,paint,room:Dictionary):
	var shell:=Node3D.new()
	shell.position=room.mouth
	shell.rotation.y=atan2(room.axis.x,room.axis.z)
	host.add_child(shell)
	lobbies.append(shell)
	var b:=Masonry.new(shell,false)
	var veil:bool=room.kind=="veil"
	var tint:="78fdf7" if veil else "ffbd63"
	# One opening spans the three excavated cells. The lintel retracts
	# when seen from behind. Never lower the passable clearance.
	var canopy:=Node3D.new()
	shell.add_child(canopy)
	caps.append(canopy)
	var roof_batch:=Masonry.new(canopy,false)
	for j in 7:
		var p:=X*(j-3)*.589+U*(3.54+.2*sin(3.7*j))-Z*.95
		var depth:=.21*cos(j*4.1)
		roof_batch.add("*oct",p+Z*(1.16+depth)+U*.71,Vector3(1.22,1.85+.54*sin(j*9.3),3.5),"213955",U*(.119*cos(j*4.5)))
		roof_batch.add("*oct",p+Z*depth,Vector3(1.07,.63+.34*cos(j),1.28),"314f70",Z*.23*sin(j))
		roof_batch.add("*cone",p-U*.42-Z*.32,Vector3(.32,.6+.38*cos(j),.35),"669fbc",X*PI)
		if j in [0,1,6]:
			for k in (6+j%3):
				var v:=p+X*(.09*sin(j+k))-Z*.69-U*.21*k
				roof_batch.add("*oct",v,Vector3(.064,.37,.052),"398474")
				roof_batch.add("*cone",v+X*(.067 if k%2 else -.067),Vector3(.172,.324,.13),"479582",Z*(2.62 if k%2 else -2.62))
	roof_batch.finish()
	for mesh in canopy.get_children():mesh.material_override=roof
	for s:float in [-1.,1.]:
		for t:float in [0.,3.55,7.]:
			var pos:=Z*t+X*s*(1.52 if t==0. else 2.86)
			if not veil:
				b.add("*box",pos+U*1.4,Vector3(.238,2.89,.31),"764731")
				for h in [.32,1.86,2.53]:
					b.add("*box",pos+U*h,Vector3(.272,.137,.36),"483e4c")
			for i in 4:
				var q:=pos-X*s*(.43+sin(i*4.9)*.24)+Z*.276*(i-2)
				var h:=.54+.33*sin(i*1.71+s)
				b.add("*oct",q+U*h*.39,Vector3(.218,h*.84,.22),"278e97" if veil else "884a92")
				b.add("*cone",q+U*h,Vector3(.23,h*.44,.23),tint if i%2==1 else "bc85fe")
		if not veil:
			var p:=X*s*1.39-Z*.47+U*1.81
			b.add("*oct",p,Vector3(.27,.43,.27),tint)
			for j in [-1,1]:b.add("*oct",p+U*j*.24,Vector3(.36,.092,.36),"472e32")
		for i in 6:
			b.add("*box",X*s*.79+Z*(.55+i*.674)+U*.028,Vector3(.065,.042,.54),tint)
	# Use the same animated sheets and impact foam as the river outlets.
	if veil:
		paint._sheet(canopy,U*.065-Z*1.22,X*4.18,U*3.38+Z*.12,0)
		paint._sheet(canopy,U*.081-Z*1.32,X*2.25,U*3.28+Z*.23,0)
		paint._sheet(shell,U*.071-Z*2.07,X*4.1,Z*1.84,1)
	else:
		for k in 5:b.add("*box",Z*(2.77+k*.814)+U*.014,Vector3(2.17,.054,.267),"735043")
	for i in 16:
		var turn:=U*(TAU*i/16.)
		var p:=Z.rotated(U,turn.y)*1.58+Z*7.
		b.add("*box",p+U*.018,Vector3(.61,.032,.259),"364163",turn)
		b.add("*box",p+U*.044,Vector3(.5,.021,.045),tint,turn)
	b.finish()

func scatter(seconds:float,point:Vector3,tint:Color,kind:String):
	var strength:=1.
	var count:=20
	var loft:=false
	match kind:
		"shutter":count=38
		"dew_cap":loft=true
		"ore_bloom":
			pulse=Vector4(point.x,point.z,seconds,1.)
			strength=1.36
			count=34
		"splash":
			count=25
			strength=crest.w
			washed+=1
		"spray":
			count=5
			strength=.39
		"burst":
			count=96
			strength=2.
		"fall":count=5
	if tier==0:count=ceili(count*.42)
	for i in count:
		if particles.size()>=CAP:particles.pop_front()
		var angle:=2.39996*i+seconds
		var r:=fposmod(i*.618+.1,1.)
		var speed:=Vector3(cos(angle),0,sin(angle))*(.84+r*3.)*strength
		speed.y=(2.34+sin(i*1.71)*1.9)*strength
		var gravity:=12.
		var scale:=.04+r*.094
		if kind in ["splash","spray"]:scale*=.63
		if loft:
			speed.y=1.74+r*1.1
			speed*=.71
			gravity=.66
			scale*=.54
		elif kind=="fall":
			speed*=.21
			scale*=1.31
		elif kind=="burst":scale*=1.75
		var time:=1.37 if loft else (.76 if kind=="splash" else 1.12)
		particles.append([point,speed,seconds,gravity,scale,time,tint.lerp(Color.WHITE,r*.41)])

func _advance(t:float,player:Vector3):
	var n:=0
	for k in range(particles.size()-1,-1,-1):
		var piece:Array=particles[k]
		var age:float=t-piece[2]
		if age>=piece[5] or age<0.:
			particles.remove_at(k)
			continue
		var at:Vector3=piece[0]+piece[1]*age-U*(.5*piece[3]*age*age)
		if at.distance_squared_to(player)>680.:continue
		var size:float=piece[4]*(1.-smoothstep(piece[5]*.36,piece[5],age))
		var basis:=Basis.from_euler(Vector3(age*4.,k*.77,t*2.15)).scaled_local(Vector3(.77,1.71,.7)*size)
		sparks.multimesh.set_instance_transform(n,Transform3D(basis,at))
		sparks.multimesh.set_instance_color(n,piece[6])
		n+=1
	if sparks.multimesh.visible_instance_count!=n:sparks.multimesh.visible_instance_count=n

func _water(t:float,player:Vector3,water):
	var dt:=t-last_time
	var level:float=water.level_at(player)
	var wet:bool=player.y<level+.02
	var delta:=player-previous
	if dt>0. and dt<=.15 and delta.length_squared()<3.:
		var v:=Vector2(delta.x,delta.z)/dt
		velocity=velocity.lerp(v if wet else Vector2.ZERO,1.-exp(-dt*12.))
		if was_wet!=wet:
			var at:=player if wet else previous
			at.y=(level if wet else water.level_at(previous))+.103
			if is_finite(at.y):
				var weight:float=clampf(.83-delta.y/dt*.079,.72,1.68) if wet else .58
				crest=Vector4(at.x,at.z,t,weight)
				scatter(t,at,Color("92f5ff"),"splash")
		elif wet and velocity.length_squared()>1.8 and t-last_spray>.123:
			last_spray=t
			var heading:=Vector3(velocity.x,0,velocity.y).normalized()
			scatter(t,Vector3(player.x,level+.06,player.z)-heading*.34,Color("97e5f4"),"spray")
	elif dt!=0. or delta.length_squared()>=3.:
		velocity=Vector2.ZERO
		crest.z=t-4.
	was_wet=wet
	previous=player
	last_time=t
	water._surface.set_shader_parameter("swimmer",Vector4(player.x,player.z,velocity.x,velocity.y))
	water._surface.set_shader_parameter("splash",crest)

func _auris(t:float,player:Vector3):
	var phase:int=4 if d.get("boss_dead",false) else (d.get("enemies",{}).get("abyss_boss",{}).get("phase",1) if d.get("locked",false) else 0)
	if phase!=stage:
		start=t if stage!=-1 else t-8.
		stage=phase
		if phase==4 and t==start:
			scatter(t,boss+U*2.23,Color("da9eff"),"burst")
		if phase==3 and t==start:
			for j in 11:
				var wall:Vector3=Z.rotated(U,TAU*j/11.)*(d.layout.arena_radius+1.37)
				scatter(t,boss+wall+U*(4.9+2.53*sin(j*2.)),Color("796296"),"fall")
		slate.set_shader_parameter("seal",Vector2(stage,start))
	var age:=t-start
	var visible:=stage>0 and (stage<4 or age<1.82) and player.distance_squared_to(boss)<710.
	shards.visible=visible
	if not visible:return
	var count:=12 if tier==0 else 24
	shards.multimesh.visible_instance_count=count
	for i in count:
		var angle:=i*TAU/count+.43
		var glow:=.5+.5*sin(t*(2.3+stage)+angle*3.)
		var awaken:=smoothstep(.0,.5,age+.92*float(stage>1)-float(i%6)*.076)
		var h:float=(.65+.29*(i%3)+glow*.46)*awaken
		var rad:float=d.layout.arena_radius+.98+.19*sin(i*4.13)
		var y:=0.
		if stage>=2 and i%2==1:
			y=(.83+glow*1.12)*smoothstep(0.,.74,age+float(stage>2))
			angle+=.088*sin(t*1.52+i)
		if stage==3:
			rad+=.23*cos(t*3.5+i)
			h*=1.+.21*glow
		if stage==4:
			rad=lerpf(rad,1.3,smoothstep(.0,1.56,age))
			y=sin(age*PI/1.82)*2.92
			h*=1.-smoothstep(.84,1.74,age)
		var pos:=Z.rotated(U,angle)*rad
		# Retract the foreground prisms rather than covering the player.
		if pos.dot(lens)>6.:
			h*=.45
			y*=.21
		var basis:=Basis.from_euler(Vector3(.4*sin(i+t),angle,-.34)).scaled_local(Vector3(.45,1.,.45)*h)
		shards.multimesh.set_instance_transform(i,Transform3D(basis,pos+U*(y+h*.51)))
		var color:=Color("9da8ff") if stage==1 else Color("df92ff") if stage==2 else Color("ff6beb") if stage==3 else Color("85fff5")
		shards.multimesh.set_instance_color(i,color.lerp(Color("ffeadf"),glow*.56))

func follow(player:Vector3,offset:Vector3):
	lens=Vector3(offset.x,0,offset.z).normalized()
	for k in caps.size():
		var room:Node3D=lobbies[k]
		var delta:=room.position-player
		var front:=delta.dot(lens)
		var headroom:=maxf(-front*.88,front*.28)+.43-delta.y
		var ratio:=clampf(headroom/4.08,.025,1.)
		ratio*=1.-.84*smoothstep(-2.2,-.4,front)
		caps[k].scale.y=maxf(.02,ratio)
		caps[k].visible=ratio>.11

func tick(t:float,player:Vector3,water):
	for room in lobbies:room.visible=room.position.distance_squared_to(player)<1296.
	_water(t,player,water)
	if shards:_auris(t,player)
	slate.set_shader_parameter("impact",pulse)
	_advance(t,player)
