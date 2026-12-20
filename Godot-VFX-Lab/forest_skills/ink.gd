extends Node3D
## All ribbons and analytical particles share a single transient surface.
## Palette entries are authored in sRGB. Local space: +Z forward, +Y up.
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const O=Vector3.ZERO
const EDGE=Color("301824")
const UV_INK=Vector2(-2,-2)
var quality:=2
var vertices:=0
var _brush:=ImmediateMesh.new()
var _right:=X
var _up:=UP
var _view:=Z
var surface_sampler:=Callable()

func _ready():
	var obj:=MeshInstance3D.new()
	obj.name="Strokes"
	obj.mesh=_brush
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://forest_skills/ink.gdshader")
	mat.render_priority=3
	obj.material_override=mat
	add_child(obj)

func erase():
	_brush.clear_surfaces()
	vertices=0

func begin_frame():
	erase()
	var cam:=get_viewport().get_camera_3d()
	if cam:
		var b:=global_basis.inverse()*cam.global_basis
		_right=b.x.normalized()
		_up=b.y.normalized()
		_view=b.z.normalized()

func finish_frame():
	if vertices>0: _brush.surface_end()

func _color(c:Color,n:int):
	if vertices==0:
		_brush.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_brush.surface_set_uv(UV_INK)
	vertices+=n
	_brush.surface_set_color(c)

func count(n:int)->int:
	return maxi(1,roundi(n*(.5+.25*quality)))

func alpha(c:Color,a:float)->Color:
	return Color(c,clampf(a,0,1))

func dir(a:float)->Vector3:
	return Vector3(sin(a),0,cos(a))

func floor_at(p:Vector3)->Vector3:
	if surface_sampler.is_valid():
		p.y+=float(surface_sampler.call(p.x,p.z))
	return p

func tri(a:Vector3,b:Vector3,c:Vector3,col:Color):
	_color(col,3)
	_brush.surface_add_vertex(a)
	_brush.surface_add_vertex(b)
	_brush.surface_add_vertex(c)

func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	_color(col,6)
	_brush.surface_add_vertex(a)
	_brush.surface_add_vertex(b)
	_brush.surface_add_vertex(c)
	_brush.surface_add_vertex(a)
	_brush.surface_add_vertex(c)
	_brush.surface_add_vertex(d)

func taper(a:Vector3,b:Vector3,w0:float,w1:float,col:Color):
	var norm:=(b-a).cross(_view).normalized()*.5
	quad(a+norm*w0,b+norm*w1,b-norm*w1,a-norm*w0,col)

func line(a:Vector3,b:Vector3,width:float,col:Color):
	taper(a,b,width,width,col)

func orb(p:Vector3,r:float,col:Color):
	var a:=p+X*r
	for i in range(1,9):
		var b:=p+dir(i*PI/4.+PI*.5)*r
		tri(a,b,p+UP*r,col.lightened(.07*(i%3)))
		tri(a,b,p-UP*r,col.darkened(.17+.07*(i%3)))
		a=b

func shard(a:Vector3,b:Vector3,r:float,col:Color):
	var d:=(b-a).normalized()
	var side:=d.cross(X if absf(d.x)<.8 else Z).normalized()*r
	var other:=d.cross(side)
	var p:=a.lerp(b,.31)
	var l:=p+side
	for offset in [other,-side,-other,side]:
		var v:Vector3=p+offset
		tri(a,l,v,col.darkened(.35))
		tri(l,b,v,col.darkened(.20 if offset==side or offset==-other else 0.))
		l=v

func leaf(p:Vector3,axis:Vector3,length_m:float,col:Color):
	var d:=axis.normalized()
	var lateral:=d.cross(_view).normalized()*.196*length_m
	var stem:=p-d*length_m*.51
	var tip:=p+d*length_m*.49
	var vein:=p+_view*length_m*.05
	quad(stem,p+lateral,tip,vein,col)
	quad(stem,vein,tip,p-lateral,col.darkened(.26))

func star(p:Vector3,r:float,col:Color):
	for axis in [_up,_right*.77]:
		var side:Vector3=axis.cross(_view)*r*.148
		quad(p+side,p+axis*r,p-side,p-axis*r,col)

func glow(p:Vector3,r:float,col:Color):
	if r<=0. or col.a<.002: return
	_color(col,6)
	for uv in [Vector2(0,0),Vector2(2,0),Vector2(0,2),Vector2(2,0),Vector2(2,2),Vector2(0,2)]:
		_brush.surface_set_uv(uv)
		_brush.surface_add_vertex(p+(_right*(uv.x-1.)+_up*(uv.y-1.))*r)
	_brush.surface_set_uv(UV_INK)

func arc(p:Vector3,r:float,width:float,a:float,b:float,col:Color):
	if r<=0. or width<=0. or col.a<=0.: return
	var n:=clampi(ceili(absf(b-a)*(5.+r*1.2)),4,96)
	var inner:=maxf(0.,r-width)
	var v:=dir(a)
	var l:=floor_at(p+v*inner)
	var h:=floor_at(p+v*r)
	for i in range(1,n+1):
		v=dir(lerpf(a,b,float(i)/n))
		var x:=floor_at(p+v*inner)
		var y:=floor_at(p+v*r)
		if inner<=0.: tri(l,h,y,col)
		else: quad(l,h,y,x,col)
		l=x
		h=y

func ring(p:Vector3,r:float,width:float,col:Color):
	arc(p,r,width,0.,TAU,col)

func burst(p:Vector3,age:float,life:float,r:float,col:Color,n:int=12):
	if age<0. or age>=life: return
	var k:=age/life
	for i in count(n):
		var a:=i*2.39996
		var d:=dir(a)*(.77+.23*sin(i*1.345))
		var step:=1.-pow(1.-k,2.)
		var b:Vector3=p+r*(d*step+UP*k*(1.-k)*(1.+sin(2.7*i)*.81))
		var v:=d+UP*(.5-k)
		taper(b-v*r*(.14+.11*sin(a))*(1.-k),b,.005,r*.044*(1.-k),alpha(col,1.-k*k))
		if i%4==0: star(b,r*.073*(1.-k),col.lightened(.46))

# Keep all teeth on the inside of danger. All layers use the same base outline at every LOD.
func warn(p:Vector3,r:float,progress:float,col:Color,angle_deg:float=360.,yaw_deg:float=0.,inner:float=0.):
	var a:=deg_to_rad(yaw_deg-angle_deg*.5)
	var b:=deg_to_rad(yaw_deg+angle_deg*.5)
	var q:=clampf(progress,0.,1.)
	var hub:=p+UP*.035
	var rim:=col.lerp(Color("fff6cf"),.22+.42*q)
	arc(hub,r,r-inner,a,b,alpha(col,.085+.1*q))
	arc(hub,lerpf(inner,r,q),minf(.16,(r-inner)*q),a,b,alpha(col,.49))
	arc(hub,r,.114,a,b,alpha(EDGE,.82))
	arc(hub,r-.014,.058,a,b,rim)
	if inner>0.:
		arc(hub,inner+.114,.114,a,b,EDGE)
		arc(hub,inner+.073,.058,a,b,rim)
	var n:=maxi(4,roundi((b-a)*r/.39))
	var d:=(b-a)/n
	for i in n:
		var m:=a+d*(i+.5)
		tri(floor_at(hub+dir(m-d*.35)*(r-.06)),floor_at(hub+dir(m+d*.35)*(r-.06)),floor_at(hub+dir(m)*(r-.19-.04*q)),col)
	if angle_deg<359.99:
		for ang in [a,b]:
			var v:=dir(ang)
			line(floor_at(hub+v*inner),floor_at(hub+v*r),.066,rim)

func lane(p:Vector3,width:float,length_m:float,progress:float,col:Color):
	var q:=clampf(progress,0.,1.)
	var h:=width*.5
	var start:=p+UP*.034-Z*length_m*.5
	var n:=maxi(2,ceili(length_m/.44))
	for i in n:
		var a:=start+Z*length_m*i/n
		var b:=start+Z*length_m*(i+1)/n
		quad(floor_at(a-X*h),floor_at(b-X*h),floor_at(b+X*h),floor_at(a+X*h),alpha(col,.083+(.12 if i<q*n else 0.)))
		for s in [-1.,1.]:
			var v:Vector3=X*s
			var l:=floor_at(a+v*h)
			var e:=floor_at(b+v*h)
			quad(l,e,e-v*.13,l-v*.13,alpha(EDGE,.86))
			quad(l-v*.012,e-v*.012,e-v*.082,l-v*.082,col.lightened(.28+.35*q))
			tri(l.lerp(e,.12)-v*.08,l.lerp(e,.88)-v*.08,l.lerp(e,.5)-v*.24,col)
	for a in [start,start+Z*length_m]:
		line(floor_at(a-X*h),floor_at(a+X*h),.052,col)
