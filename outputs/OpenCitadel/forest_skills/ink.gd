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
var stroke_layers := 1
var surface_sampler := Callable()
var vertices:=0
var _brush:=ImmediateMesh.new()
var _right:=X
var _up:=UP
var _view:=Z
const GLOW_UVS := [Vector2(0,0),Vector2(2,0),Vector2(0,2),Vector2(2,0),Vector2(2,2),Vector2(0,2)]
static var _ink_material:ShaderMaterial

func _ready():
	var obj:=MeshInstance3D.new()
	obj.name="Strokes"
	obj.layers = stroke_layers
	obj.mesh=_brush
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _ink_material:
		_ink_material = ShaderMaterial.new()
		_ink_material.shader = preload("res://forest_skills/ink.gdshader")
		_ink_material.render_priority = 3
	obj.material_override = _ink_material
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
		p.y += float(surface_sampler.call(p.x,p.z))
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

# The eight directions never change. Use the same angular samples across
# every projectile and submit colours directly to the shared surface.
static var _octagon:=PackedVector3Array()
func orb(p:Vector3,r:float,col:Color):
	if _octagon.is_empty():
		for i in range(1,9):_octagon.append(dir(i*PI/4.+PI*.5))
	var a:=p+X*r
	var top:=p+UP*r
	var bottom:=p-UP*r
	_color(col,48)
	for i in 8:
		var b:=p+_octagon[i]*r
		var shade:=.07*((i+1)%3)
		_brush.surface_set_color(col.lightened(shade))
		_brush.surface_add_vertex(a)
		_brush.surface_add_vertex(b)
		_brush.surface_add_vertex(top)
		_brush.surface_set_color(col.darkened(.17+shade))
		_brush.surface_add_vertex(a)
		_brush.surface_add_vertex(b)
		_brush.surface_add_vertex(bottom)
		a=b

func shard(a:Vector3,b:Vector3,r:float,col:Color):
	var d:=(b-a).normalized()
	var side:=d.cross(X if absf(d.x)<.8 else Z).normalized()*r
	var other:=d.cross(side)
	var p:=a.lerp(b,.31)
	var l:=p+side
	var dark:=col.darkened(.35)
	var mid:=col.darkened(.20)
	_color(dark,24)
	for offset:Vector3 in [other,-side,-other,side]:
		var v:=p+offset
		_brush.surface_set_color(dark)
		_brush.surface_add_vertex(a)
		_brush.surface_add_vertex(l)
		_brush.surface_add_vertex(v)
		_brush.surface_set_color(mid if offset==side or offset==-other else col)
		_brush.surface_add_vertex(l)
		_brush.surface_add_vertex(b)
		_brush.surface_add_vertex(v)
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
	for uv:Vector2 in GLOW_UVS:
		_brush.surface_set_uv(uv)
		_brush.surface_add_vertex(p+(_right*(uv.x-1.)+_up*(uv.y-1.))*r)
	_brush.surface_set_uv(UV_INK)

# A moving ribbon always samples the current frame. A stationary warning
# can reuse its projected strip on a fixed trail grid. Reuse just the five
# authored bands and tooth bases, independent of colour and attack time.
var _fixed_grid := false
var _bands := {}

func arc(p:Vector3,r:float,width:float,a:float,b:float,col:Color,band:int=-1):
	if r<=0. or width<=0. or col.a<=0.: return
	var n:=clampi(ceili(absf(b-a)*(5.+r*1.2)),4,96)
	var inner:=maxf(0.,r-width)
	var filled:=inner<=0.
	_color(col,n*(3 if filled else 6))
	var cache:=band>=0 and _fixed_grid
	var strip:=PackedVector3Array()
	if cache:
		var saved:Array=_bands.get(band,[])
		if saved and saved[0]==p and saved[1]==r and saved[2]==width and saved[3]==a and saved[4]==b:
			var points:PackedVector3Array=saved[5]
			for point:Vector3 in points:_brush.surface_add_vertex(point)
			return
	var v:=dir(a)
	var l:=floor_at(p+v*inner)
	var h:=floor_at(p+v*r)
	for i in range(1,n+1):
		v=dir(lerpf(a,b,float(i)/n))
		var x:=l if filled else floor_at(p+v*inner)
		var y:=floor_at(p+v*r)
		_brush.surface_add_vertex(l)
		_brush.surface_add_vertex(h)
		_brush.surface_add_vertex(y)
		if not filled:
			_brush.surface_add_vertex(l)
			_brush.surface_add_vertex(y)
			_brush.surface_add_vertex(x)
		if cache:
			strip.append(l)
			strip.append(h)
			strip.append(y)
			if not filled:
				strip.append(l)
				strip.append(y)
				strip.append(x)
		l=x
		h=y
	if cache:_bands[band]=[p,r,width,a,b,strip]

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
	arc(hub,r,r-inner,a,b,alpha(col,.085+.1*q),0)
	arc(hub,lerpf(inner,r,q),minf(.16,(r-inner)*q),a,b,alpha(col,.49))
	arc(hub,r,.114,a,b,alpha(EDGE,.82),1)
	arc(hub,r-.014,.058,a,b,rim,2)
	if inner>0.:
		arc(hub,inner+.114,.114,a,b,EDGE,3)
		arc(hub,inner+.073,.058,a,b,rim,4)
	var n:=maxi(4,roundi((b-a)*r/.39))
	var d:=(b-a)/n
	# Only the two feet of a tooth are stationary. Its tip still follows
	# attack time and must sample the correct step on every frame.
	_color(col,n*3)
	if _fixed_grid:
		var teeth:Array=_bands.get(5,[])
		if not teeth or teeth[0]!=hub or teeth[1]!=r or teeth[2]!=a or teeth[3]!=b:
			var bases:=PackedVector3Array()
			for i in n:
				var m:=a+d*(i+.5)
				bases.append(floor_at(hub+dir(m-d*.35)*(r-.06)))
				bases.append(floor_at(hub+dir(m+d*.35)*(r-.06)))
				bases.append(dir(m))
			teeth=[hub,r,a,b,bases]
			_bands[5]=teeth
		var pts:PackedVector3Array=teeth[4]
		for i in range(0,pts.size(),3):
			_brush.surface_add_vertex(pts[i])
			_brush.surface_add_vertex(pts[i+1])
			_brush.surface_add_vertex(floor_at(hub+pts[i+2]*(r-.19-.04*q)))
	else:
		for i in n:
			var m:=a+d*(i+.5)
			_brush.surface_add_vertex(floor_at(hub+dir(m-d*.35)*(r-.06)))
			_brush.surface_add_vertex(floor_at(hub+dir(m+d*.35)*(r-.06)))
			_brush.surface_add_vertex(floor_at(hub+dir(m)*(r-.19-.04*q)))
	if angle_deg<359.99:
		for ang in [a,b]:
			var v:=dir(ang)
			line(floor_at(hub+v*inner),floor_at(hub+v*r),.066,rim)

func lane(p:Vector3,width:float,length_m:float,progress:float,col:Color):
	var q:=clampf(progress,0.,1.)
	var h:=width*.5
	var start:=p+UP*.034-Z*length_m*.5
	var n:=maxi(2,ceili(length_m/.44))
	var left := floor_at(start-X*h)
	var right := floor_at(start+X*h)
	var first_left := left
	var first_right := right
	for i in n:
		var b:=start+Z*length_m*(i+1)/n
		var next_left := floor_at(b-X*h)
		var next_right := floor_at(b+X*h)
		quad(left,next_left,next_right,right,alpha(col,.083+(.12 if i<q*n else 0.)))
		for side in 2:
			var v := X if side else -X
			var l := right if side else left
			var e := next_right if side else next_left
			quad(l,e,e-v*.13,l-v*.13,alpha(EDGE,.86))
			quad(l-v*.012,e-v*.012,e-v*.082,l-v*.082,col.lightened(.28+.35*q))
			tri(l.lerp(e,.12)-v*.08,l.lerp(e,.88)-v*.08,l.lerp(e,.5)-v*.24,col)
		left = next_left
		right = next_right
	line(first_left,first_right,.052,col)
	line(left,right,.052,col)
