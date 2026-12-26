extends Node3D
## Three world-space batches. Opaque scene geometry still occludes every stroke.
const Y=Vector3.UP
const X=Vector3.RIGHT
const WHITE=Color("fffbea")
var hot=Color("ffe585")
var ember=Color("e14808")
var amber=Color("ff9314")
var dark=Color("662002")
var cam_z=Vector3.BACK
var cam_x=X
var cam_y=Y
var layers=[]
var g:ImmediateMesh
var counts:Array[int]=[]
var passes=[]
var group=0
func _ready():
	for idx in 3:
		var node=MeshInstance3D.new()
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.mesh=ImmediateMesh.new()
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD if idx!=1 else BaseMaterial3D.BLEND_MODE_MIX
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		mat.render_priority=idx+3
		add_child(node)
		layers.append(node.mesh)
		passes.append(mat)
		counts.append(0)
func start(camera,red):
	cam_x=camera.global_basis.x
	cam_y=camera.global_basis.y
	cam_z=camera.global_basis.z
	hot=Color("ffb091") if red else Color("ffe585")
	amber=Color("ff342c") if red else Color("ff9314")
	ember=Color("e20a32") if red else Color("e14808")
	dark=Color("880b34") if red else Color("662002")
	for i in 3:
		counts[i]=0
		layers[i].clear_surfaces()
		layers[i].surface_begin(Mesh.PRIMITIVE_TRIANGLES,passes[i])
	batch(0)
func finish():
	for i in 3:
		if counts[i]==0:
			batch(i)
			tri(Vector3.ZERO,Y,X,Color.TRANSPARENT)
		layers[i].surface_end()
func batch(layer):
	group=layer
	g=layers[layer]
# Uniform-colour rings and blade ribbons are the hot path when charging.
# ImmediateMesh keeps the last colour until it changes. Keep the original
# winding, vertex order and gradients without six script calls per quad.
func tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb=null,cc=null):
	counts[group]+=3
	g.surface_set_color(ca)
	g.surface_add_vertex(a)
	if cb!=null:g.surface_set_color(cb)
	g.surface_add_vertex(b)
	if cc!=null:g.surface_set_color(cc)
	elif cb!=null:g.surface_set_color(ca)
	g.surface_add_vertex(c)

func q(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ca:Color,cb=null,cc=null,cd=null):
	if cb!=null or cc!=null or cd!=null:
		tri(a,b,c,ca,cb,cc)
		tri(c,d,a,cc if cc!=null else ca,cd if cd!=null else ca,ca)
		return
	counts[group]+=6
	g.surface_set_color(ca)
	g.surface_add_vertex(a)
	g.surface_add_vertex(b)
	g.surface_add_vertex(c)
	g.surface_add_vertex(c)
	g.surface_add_vertex(d)
	g.surface_add_vertex(a)
func perp(axis:Vector3) -> Vector3:
	var u=axis.cross(cam_z)
	if u.length_squared()<.002:return cam_x
	return u.normalized()
func stroke(a:Vector3,b:Vector3,w:float,z:float,c:Color,cb=null):
	var u=perp(b-a)
	q(a-u*w,a+u*w,b+u*z,b-u*z,c,c,cb,cb)
func haze(a,b,w,z,col,k):
	var n=perp(b-a)
	var m=Color(col,k)
	var dim=Color(col,0.)
	for signum in [-1.,1.]:
		q(a,b,b+n*z*signum,a+n*w*signum,m,m,dim,dim)
		var dir=(a-b).normalized()
		tri(a,a+n*w*signum,a+dir*w*.81,m,dim,dim)
		tri(b,b+n*z*signum,b-dir*z*.81,m,dim,dim)
func orb(o,r,tint,k,ratio=1.,N=14):
	var end=o+cam_x*r
	var light=Color(tint,k)
	var fade=Color(tint,0.)
	for i in range(1,N+1):
		var t=TAU*i/N
		var next=o+(cam_x*cos(t)+cam_y*sin(t)*ratio)*r
		tri(o,end,next,light,fade,fade)
		end=next
func star(o,r,tint,k):
	orb(o,r*.81,tint,k*.46)
	orb(o,r*.30,tint,k*.8)
	for j in 3:
		var axis=cam_x.rotated(cam_z,.18+j*PI/3.)
		var across=cam_z.cross(axis)*r*.036
		var ray=axis*r*(1.19 if j==0 else (.8 if j==2 else .48))
		tri(o-across,o+across,o+ray,Color(WHITE,k),Color(hot,k),Color(tint,0.))
		tri(o+across,o-across,o-ray,Color(WHITE,k),Color(hot,k),Color(tint,0.))
func hash01(i):
	return fposmod(sin(float(i)*127.134+92.7)*43758.345,1.)
func fleck(o,vect,w,col,k):
	var n=perp(vect)*w
	tri(o+n,o-n,o+vect,Color(col,k),Color(hot,k),Color(WHITE,.94*k))
	tri(o+n,o-n,o-vect*.62,Color(col,k),Color(hot,k),Color(amber,.18*k))
func ring(o:Vector3,r:float,h:float,w:float,col:Color,k:float,start_angle:float=0.,span:float=TAU,b:float=1.,axis:Vector3=Vector3.BACK):
	var u:=axis.cross(Y)
	var last:=Vector3.ZERO
	var side:=Vector3.ZERO
	counts[group]+=56*6
	g.surface_set_color(Color(col,k))
	for i in 57:
		var t:=i/56.
		var angle:=start_angle+t*span
		var delta:=axis*cos(angle)+u*sin(angle)*b
		var p:=o+delta*r+Y*h
		var thick:=delta*w*(1. if span>=TAU else sin(t*PI))
		if i:
			var a:=last-side
			var c:=p+thick
			g.surface_add_vertex(a)
			g.surface_add_vertex(last+side)
			g.surface_add_vertex(c)
			g.surface_add_vertex(c)
			g.surface_add_vertex(p-thick)
			g.surface_add_vertex(a)
		last=p
		side=thick
func blade(h,end,w,k,thrust=false):
	# Beveled edges and central fuller with an open diamond at the guard.
	var axis=(end-h).normalized()
	var edge=perp(axis)
	var len=h.distance_to(end)
	var face=axis.cross(edge)
	if face.dot(cam_z)<0.:face=-face
	face*=w*.14
	var root=h+axis*.17
	var shoulder=h+axis*minf(.62,len*.24)
	var neck=shoulder-axis*.17
	var corner=end-axis*minf(len*.20,w*(3.78 if thrust else 1.63))
	var inset=shoulder.lerp(corner,.16)
	var ridge=shoulder+face
	batch(0)
	haze(root,end,w*2.4,w*1.17,ember,.19*k)
	haze(shoulder,corner,w*2.1,w*1.97,amber,.14*k)
	batch(1)
	for i in [-1.,1.]:
		var tint=amber if i<0. else dark
		var d=edge*i*w
		var r=root+d*.108
		var y=neck+d*.34
		var a=shoulder+d
		var b=corner+d*.74
		var inner=shoulder+d*.83
		var inner2=corner+d*.59
		var tip=end-axis*.105
		q(root,r,y,neck,Color(WHITE,k))
		q(neck,y,a,ridge,Color(hot,k),Color(WHITE,k),Color(amber,k),Color(dark,.85*k))
		q(ridge,inner,inner2,corner+face,Color(dark,.86*k),Color(tint,.94*k),Color(tint,.65*k),Color(tint,.80*k))
		tri(corner+face,inner2,end,Color(amber,.93*k),Color(tint,.91*k),Color(WHITE,k))
		q(inner,a,b,inner2,Color(hot,k),Color(WHITE,k),Color(WHITE,k),Color(hot,k))
		tri(inner2,b,end,Color(hot,k),Color(WHITE,k),Color(WHITE,k))
		q(a,a-axis*w*.24-d*.026,neck,ridge,Color(WHITE,k),Color(hot,.82*k),Color(amber,k),Color(dark,.82*k))
		tri(a,neck+d*.48,neck+d*.13,Color(hot,k))
		if not thrust:
			var guard=shoulder-axis*w*.4+d*1.22
			var base=shoulder-axis*w*.63+d*.95
			tri(guard,base,neck,Color(WHITE,k),Color(amber,k),Color(hot,k))
			tri(guard,neck,a,Color(WHITE,k),Color(amber,k),Color(dark,.78*k))
		batch(2)
		haze(a,b,.072,.043,hot,.55*k)
		stroke(a,b,.016,.011,Color(WHITE,k))
		stroke(b,end,.015,.004,Color(WHITE,k))
		stroke(neck+d*.22,a,.012,.015,Color(WHITE,k))
		stroke(inset+face+d*.21,tip,.017,.001,Color(hot,.55*k))
		var center=shoulder.lerp(corner,.25)+face
		stroke(center-axis*w*.61,center+d*.185,.015,.014,Color(WHITE,k))
		stroke(center+d*.185,center+axis*w*.66,.014,.008,Color(WHITE,k))
		if not thrust:
			for j in range(1,4):
				var mark=shoulder.lerp(corner,.37+j*.09)+face
				stroke(mark+d*.34-axis*w*.12,mark+d*.13,.007,.014,Color(hot,k*.96))
		batch(1)
	batch(2)
	stroke(inset+face,corner+face,w*.05,.011,Color(hot,k*.79))
	orb(shoulder,w*1.52,amber,.47*k)
	star(shoulder+face,w*.7,WHITE,k)
	orb(end,w*1.25,hot,.59*k)

