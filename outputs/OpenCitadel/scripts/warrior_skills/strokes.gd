extends Node3D
## One dynamic mesh for strokes, particles, floor fractures and blade extensions.
## Nothing rendered here can create a hit, alter the timeline or move a body.
const B=preload("book.gd")
const Contact=preload("res://scripts/warrior_v3/contact_stroke.gd")
var contact_count:=0
const Y=Vector3.UP
const X=Vector3.RIGHT
const W=Color("f4fffc")
var geo=ImmediateMesh.new()
var layer=MeshInstance3D.new()
var mat=StandardMaterial3D.new()
var rng=RandomNumberGenerator.new()
var events=[]
var history=[]
var mobile=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var silver=false
var red=false
var style=0
var last_pos
var time=0.
var clock=0.
var terrain
var forge=preload("forge.gd").new()
const Colors=preload("route_colors.gd")
var paths=preload("branch_ink.gd").new()
var path_id:=-1
var seams:={}
var renders=0
func _ready():
	rng.seed=36191
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test=false
	layer.mesh=geo
	layer.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(layer)
	add_child(forge)
	add_child(paths)
func begin(id,b:=-1):
	path_id=b
	style=id
	history.clear()
	last_pos=null
func finish():
	path_id=-1
	style=0
	last_pos=null
func clear_all():
	forge.reset()
	paths.reset()
	seams.clear()
	finish()
	history.clear()
	events.clear()
	contact_count=0
	geo.clear_surfaces()
func color(id):
	if id==style and path_id>=0:return Colors.pigment(id,path_id)
	if id==9 and not red:return Color("ffb03a")
	if red or id==2:return Color("ff2e4e")
	if silver and id==16:return Color("c3d0da")
	return Color(B.COLORS[id])
func dark(id):
	return Color("340f25") if red else (Color("23232f") if silver and id==16 else Color("28154b"))
func at(pt):
	if not is_instance_valid(terrain):return pt
	return Vector3(pt.x,terrain.ground(pt)+.034,pt.z)
func evt(kind,pos,dir,r,id,ttl,sub=0,branch:=-1):
	if not visible:return
	# Keep delayed and outliving strokes in their originating cast's palette.
	var b=branch if branch>=0 else (path_id if id==style else -1)
	events.append([kind,pos,dir,r,id,ttl,ttl,sub,Colors.pigment(id,b) if b>=0 else null])
func impact(pos,r,id,branch:=-1):
	evt("ring",pos,Vector3.BACK,r,id,.42,0,branch)
	for i in (9 if mobile else 17):
		var dir=X.rotated(Y,i*2.4)
		evt("rock",pos+dir*.36,dir*rng.randf_range(1.1,4.9)+Y*rng.randf_range(1.4,4.7),rng.randf_range(.04,.125),id,.55,0,branch)
	for k in (7 if mobile else 12):crack(pos,X.rotated(Y,k*2.4),r*rng.randf_range(.62,1.),id,.55,branch)
func crack(pos,dir,r,id,ttl,branch:=-1):
	var side=dir.cross(Y)
	var last=at(pos)
	for k in 6:
		var next=at(pos+dir*r*(k+1)/6.+side*rng.randf_range(-.073,.073)*r)
		if abs(last.y-next.y)>.42:break
		evt("split",last,next,(6.-k)*.023,id,ttl,0,branch)
		if k in [2,4]:
			evt("split",last,last+(dir+side*(1 if k==2 else -1))*r*.16,.058,id,ttl,0,branch)
		last=next
func burst(id,n,pos,axis,heavy):
	if id==9 or (path_id>=0 and id in [1,3,13,15]):return
	if not visible:return
	if heavy:
		impact(pos,7. if id==16 else (5. if id==5 else 3.),id)
		if id in [14,5,8]:return
	if id==11:
		var side=axis.cross(Y)*(1. if n%2 else -1.)
		var a=pos+axis*.61+side*1.65+Y*(1.86 if n%3 else .41)
		var b=pos+axis*4.9-side*2.39+Y*(.23 if n%3 else 2.26)
		if n==5:
			a=pos+Y*2.33
			b=pos+axis*5.43+Y*.09
		evt("cross",a,b,.19 if path_id>=0 else .46,id,.16 if path_id>=0 else .25)
	elif id==16:
		if heavy:
			evt("vertical",pos,axis,4.4,id,.24)
			return
		var full=n>=11 and clock>4.26
		evt("arc",pos+Y*.94,axis,6.94,id,.268 if n<=2 else .202,n if not full else 0)
		evt("ring",pos,axis,7.,id,.21)
		if not mobile or n%2==1:
			for k in 3:crack(pos,axis.rotated(Y,(n*1.705+k*2.08)),rng.randf_range(3.5,6.83),id,.45)
	elif id in [4,8] or (id==15 and n in [3,5]):evt("vertical",pos,axis,2.14,id,.221,n)
	else:
		var rad=3. if id in [1,7,15] else (3.8 if id==13 else 2.4)
		evt("arc",pos+Y*.87,axis,rad,id,.204 if id!=3 else .129,0 if id==1 or (id==7 and n==3) else n)
func shot(j):
	if not visible:return
	var side=j.dir.cross(Y)
	var b:int=j.instance.get("branch",-1)
	if j.ground:
		# Ground seams are emitted by distance, not by the display frame rate.
		if b>=0:
			var cell=floori(j.step/.54)
			var key=Vector2i(j.instance.serial,j.n)
			if seams.get(key)==cell:return
			if seams.size()>12:seams.clear()
			seams[key]=cell
		var a=at(j.at+side*rng.randf_range(-.32,.32))
		evt("split",a,at(j.at-j.dir*.52),.19,6,.49,0,b)
		crack(a,(side*signf(sin(j.step*8.))+j.dir*.48).normalized(),1.48,6,.4,b)
		evt("rock",a,side*rng.randf_range(-1.,1.)+Y*3.,.098,6,.34,0,b)
	elif b<0:
		evt("wave",j.at+Y*.82,j.dir,j.w,j.skill,.088,0 if j.get("moon",false) else j.n)
func hit(pos,id,branch:=-1,cut:=1,face:=Vector3.BACK,first:=true):
	# Limit only the decoration on crowds. Every target retains its own flash.
	if not visible or contact_count>=(4 if mobile else 8):return
	contact_count+=1
	evt("contact",pos,face,.86 if first else .59,id,.09,cut,branch)
	for i in (2 if mobile or not first else 4):
		var dir=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.32,1.28),rng.randf_range(-1.,1.)).normalized()
		evt("spark",pos,dir*rng.randf_range(2.,6.),rng.randf_range(.014,.036),id,.19,0,branch)
func ribbon(g,h):
	if style and visible and style!=9:history.append([g.origin+g.basis.y*.196,g.origin+g.basis.y*h,time,style,path_id])
func vertex(pt,col):
	geo.surface_set_color(col)
	geo.surface_add_vertex(pt)
	renders+=1
func quad(a,b,c,d,tint,tip):
	vertex(a,tint)
	vertex(b,tint)
	vertex(c,tip)
	vertex(c,tip)
	vertex(d,tip)
	vertex(a,tint)
func line(a,b,w,ca,cb,n=Y):
	var side=(b-a).cross(n).normalized()*w*.5
	if side.length_squared()<.00000001:side=X*w*.5
	quad(a-side,a+side,b+side,b-side,ca,cb)
func glow(a,b,r,col,k=1.,normal=Y):
	line(a,b,r*2.,Color(col,.12*k),Color(col,.03*k),normal)
	line(a,b,r,Color(col,.91*k),Color(col,.49*k),normal)
	line(a,b,r*.48,Color(W,k),Color(W,.88*k),normal)
func facet(a,b,side,w,c,k,id):
	var x=side*w
	var m=a.lerp(b,.79)
	quad(a-x*.145,a+x*.145,m+x,m-x,Color(c,.57*k),Color(c,.98*k))
	quad(m-x,m+x,b,b,Color(c,.98*k),Color(W,k))
	quad(a-x*.055,a+x*.055,m+x*.56,m-x*.56,Color(W,k*.8),Color(W,k))
	quad(m-x*.56,m+x*.56,b,b,Color(W,k),Color(W,k))
	line(a-x*.13,m-x,w*.28,Color(dark(id),.65*k),Color(dark(id),.77*k))
	line(m-x,b,w*.24,Color(dark(id),.65*k),Color(c,.38*k))
func magic(s):
	var g=s.p.blade_frame()
	var h=g.origin
	var up=g.basis.y.normalized()
	var col=color(s.id)
	var frac=smoothstep(.04,.57,s.t) if s.id==16 else 1.
	var len=1.2+frac*3.26 if s.id==16 else 1.23
	if s.id==16 and s.t>.58:len=lerpf(4.46,3.1,smoothstep(.60,.84,s.t))*(1.-smoothstep(5.028,5.20,s.t))
	if s.id==16 and s.t>4.6:len=minf(len,lerpf(3.1,1.38,smoothstep(4.85,5.02,s.t)))
	var tip=h+up*len
	var side=up.cross(get_viewport().get_camera_3d().global_basis.z).normalized()
	if side.length()<.8:side=g.basis.x
	var a=h+up*.132
	var w=.246*frac+.04 if s.id==16 else .071
	var k=1. if s.id else .81
	if s.id==15:
		w=.06+.04*s.mark
		if s.mark>0:
			col=Color("ffdc57") if s.mark==1 else Color("97ffff")
			for j in 4:
				var d=side.rotated(get_viewport().get_camera_3d().global_basis.z,j*PI*.5+time*5.)
				glow(h,h+d*(.22+.066*s.mark),.048,col,1.,get_viewport().get_camera_3d().global_basis.z)
	if s.id==16 or s.id==2 or red or s.id==15:
		if len>.4:
			facet(a,tip,side,w,col,k,s.id)
			facet(a,tip,side,w*2.,col,.20,s.id)
			if s.id==16:
				for direction in [-1,1]:
					var guard=a+side*direction*w*1.98
					glow(a,guard+up*.091,.079,col,.82,get_viewport().get_camera_3d().global_basis.z)
					glow(a+up*.38,guard-up*.068,.039,col,.91,get_viewport().get_camera_3d().global_basis.z)
					glow(a+up*.27+side*direction*.081,tip-up*.6+side*direction*(w*1.14),.051,col,.82,get_viewport().get_camera_3d().global_basis.z)
	if s.id==16 and s.t<.73:
		for j in (14 if mobile else 31):
			var phi=j*2.40+time*5.
			var u=fposmod(j*.193+time*1.49,1.)
			var pos=h+Vector3(cos(phi),.5,sin(phi))*pow(1.-u,2.)*3.6+Y*(j%7)*.26
			line(pos,pos.lerp(h,.174),.044,Color(W,.21+u*.79),Color(col,.1),get_viewport().get_camera_3d().global_basis.z)
func arc(e,u,k,col):
	var origin=e[1]
	var r=e[3]
	var id=e[4]
	var n=e[7]
	var dir=e[2]
	var side=Y.cross(dir)
	var up=Y
	var signum=1 if n%2 else -1
	var sweep=3.96
	var center=0.
	var band=.29
	var segments=22 if mobile else 38
	if e[0]=="vertical":
		side=Y
		up=dir.cross(Y)
		signum=1 if id==4 else -1
		sweep=3.24 if id==8 else 1.97
		center=.44*signum
		origin+=Y*.92
	elif e[0]=="wave":
		if n==3:
			side=Y
			up=dir.cross(Y)
		origin-=dir*r
		band=.205
		sweep=2.49
	elif n==0:sweep=TAU*1.12
	elif id==13:
		sweep=1.77
		center=.72*signum
	elif id==16:
		band=1.12
		sweep=4.11
		if n not in [7,8]:
			var tilt=.22 if n in [1,2,3,4,9] else -.22
			side=side.rotated(dir,tilt)
			up=up.rotated(dir,tilt)
		if n==2 or n==4:signum=-1
	var prev=[]
	var inner=[]
	for i in segments+1:
		var f=float(i)/segments
		var grow=1. if e[0]=="wave" else .70+.30*smoothstep(0.,.55,u)
		var phi=center+signum*sweep*(.5-f*grow-.22*u)
		var ray=dir*cos(phi)+side*sin(phi)
		var pt=origin+ray*r*(.87+.13*grow)
		var w=band*pow(maxf(.001,sin(f*PI)),.64)*(.31+.69*f)
		var v=[pt+ray*.06,pt,pt-ray*w*.29,pt-ray*w,pt-ray*w*1.67]
		if i:
			for j in 4:
				var tint=[Color(col,.61*k),Color(W,k),Color(col,.92*k),Color(dark(id),.63*k)][j]
				var tip=Color(tint,tint.a*(.1+.9*f))
				if j==3:tip=Color(col,.035*k)
				quad(prev[j],v[j],v[j+1],prev[j+1],tint,tip)
		if id==16 and e[0]=="arc":
			var echo=[origin+ray*r*.34,origin+ray*r*.62,pt-ray*w*.98]
			if i:
				var hot=pow(f,1.7)*k
				quad(inner[0],echo[0],echo[1],inner[1],Color(col,.026*hot),Color(col,.24*hot))
				quad(inner[1],echo[1],echo[2],inner[2],Color(col,.24*hot),Color(col,.08*hot))
				line(inner[1],echo[1],.042,Color(W,.61*hot),Color(col,.9*hot),up)
				line(prev[0]+ray*.27,v[0]+ray*.27,.047,Color(col,.53*hot),Color(col,.78*hot),up)
			inner=echo
		prev=v
func paint(e):
	var id=e[4]
	var col=e[8] if e[8]!=null else color(id)
	var u=1.-e[5]/e[6]
	var k=1.-smoothstep(.08,1.,u)
	var a=e[1]
	var d=e[2]
	var r=e[3]
	match e[0]:
		"contact":
			var view:Basis=get_viewport().get_camera_3d().global_basis
			Contact.draw(geo,view,a+view.z*.56,d,e[7],col,r,u,r>.65 and not mobile)
			renders+=30 if r>.65 and not mobile else 18
		"split":
			if id in [7,9,12]:
				glow(a,d,r,col,k,get_viewport().get_camera_3d().global_basis.z)
				return
			line(a,d,r*2.,Color(dark(id),k),Color(dark(id),k))
			line(a+Y*.008,d+Y*.008,r*.7,Color(col,k),Color(col,k))
			line(a+Y*.01,d+Y*.01,r*.25,Color(W,k),Color(col,k))
		"rock","spark":
			var t=e[6]*u
			var pt=a+d*t-Y*(9.*t*t)
			if e[0]=="spark":line(pt,pt+d*.044,r,Color(W,k),Color(col,.61*k),X)
			else:
				var v=Vector3(1,0,1).normalized()*r*k
				quad(pt-v,pt+v,pt+Y*r,pt+Y*r-v,Color("584250",k),Color(col,k))
				quad(pt-v,pt+v,pt-X*r,pt-Y*r*.55,Color("432e3e",k),Color("d6b999",k))
		"cross_mark":
			# Both halves must read at every orbit angle. World placement and
			# the delayed detonation are still the actual ground contact.
			var view=get_viewport().get_camera_3d().global_basis
			var ray=(view.y+view.x*(1. if e[7]==1 else -1.)).normalized()
			var side=ray.cross(view.z)
			var edge=ray*r*(.81+.19*smoothstep(0.,.08,u))
			facet(a-edge,a+edge,side,.14,col,k,id)
		"cross":
			facet(a,d,Y,r,col,k,id)
			if e[8]==null:facet(a,d,Y,r*1.7,col,k*.29,id)
		"ring":
			var last
			var count=32 if mobile else 62
			for j in count+1:
				var p=at(a+X.rotated(Y,TAU*j/count)*r*(.18+.82*(1.-pow(1.-u,4.))))
				if j and absf(p.y-last.y)<.53:
					line(last,p,.148,Color(col,.3*k),Color(col,.3*k))
					line(last,p,.033,Color(W,.98*k),Color(W,.97*k))
				last=p
		_:arc(e,u,k,col)
func tick(dt,s):
	contact_count=0
	forge.step(dt,s)
	paths.step(dt,s)
	if not visible or not get_viewport().get_camera_3d():return
	clock=s.t
	red=s.d.blood>0. and not s.c.run.disarmed()
	time+=dt
	var pos=s.p.position
	var dir=s.p.face
	if s.id in [7,12] and last_pos!=null and last_pos.distance_squared_to(pos)>.002:
		for i in [-1,1]:
			var offset=Y*.54+dir.cross(Y)*i*.23
			evt("split",last_pos+offset,pos+offset,.135,s.id,.136)
	if s.id==8 and s.land<0.:
		ribbon(s.p.blade_frame(),s.p.avatar.blade_reach)
	if red and int(time*40.)!=int((time-dt)*40.):
		evt("spark",pos+Vector3(rng.randf_range(-.53,.53),.14,rng.randf_range(-.42,.42)),Y*5.3,.063,2,.38)
	last_pos=pos
	while history and time-history[0][2]>.119:history.pop_front()
	if geo.get_surface_count():geo.clear_surfaces()
	if not events and not history and s.id not in [2,15,16] and not red:return
	geo.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	renders=0
	for i in range(events.size()-1,-1,-1):
		var e=events[i]
		paint(e)
		e[5]-=dt
		if e[5]<=0.:events.remove_at(i)
	for j in range(1,history.size()):
		var a=history[j-1]
		var b=history[j]
		var col=Colors.pigment(a[3],a[4]) if a[4]>=0 else color(a[3])
		var k=1.-(time-a[2])/.12
		quad(a[0],b[0],b[1],a[1],Color(col,.01),Color(col,.58*k))
		line(a[1],b[1],.047,Color(W,k),Color(col,k))
	if s.id in [2,15,16] or red:magic(s)
	if renders==0:vertex(pos,Color.TRANSPARENT);vertex(pos,Color.TRANSPARENT);vertex(pos,Color.TRANSPARENT)
	geo.surface_end()

