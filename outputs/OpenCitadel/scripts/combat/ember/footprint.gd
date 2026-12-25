extends MeshInstance3D
## A single per-frame mesh, draped over contiguous runs of one-metre treads.
## Separate from simulation. A cleared cast never leaves a persistent decal.
const Shape=preload("hit_shapes.gd")
enum Paint { LIGHT, DANGER, FIRE, CONTROL, SAFE }
var ink:=ShaderMaterial.new()
var surface:=ArrayMesh.new()
var xyz:=PackedVector3Array()
var local:=PackedVector2Array()
var style:=PackedVector2Array()
var dims:=PackedFloat32Array()
var indices:=PackedInt32Array()
var heights:={}
var raised:=false
var visible_line:Callable
var strips:={}
var shelters:=[]
var stamp:=0
var camera_center:Vector3
var world
var trace:=false
var records:=[]
func _init():
	name="EmberFootprints"
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh=surface
	ink.shader=preload("footprint.gdshader")
	material_override=ink
func begin(host,eye:Vector3):
	world=host
	stamp+=1
	if stamp%60==0 or strips.size()>384:strips.clear()
	if shelters!=host.safe_centers():
		shelters=host.safe_centers().duplicate()
		var spots:=PackedVector2Array()
		spots.resize(8)
		for i in mini(8,shelters.size()):
			spots[i]=Vector2(shelters[i].x,shelters[i].z)
		ink.set_shader_parameter("shelters",spots)
		ink.set_shader_parameter("shelter_count",mini(8,shelters.size()))
		ink.set_shader_parameter("protected_radius",host.SAFE_RADIUS)
	camera_center=eye
	var open:bool=world.d.get("ember_drawbridge",false)
	if open!=raised:
		heights.clear()
		strips.clear()
		raised=open
	records.clear()
	xyz.clear()
	local.clear()
	style.clear()
	dims.clear()
	indices.clear()

func flush():
	surface.clear_surfaces()
	if xyz.is_empty():return
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=xyz
	a[Mesh.ARRAY_TEX_UV]=local
	a[Mesh.ARRAY_TEX_UV2]=style
	a[Mesh.ARRAY_CUSTOM0]=dims
	a[Mesh.ARRAY_INDEX]=indices
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,[],{},Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)

func _height(x:int,z:int)->float:
	var key:=Vector2i(x,z)
	if not heights.has(key):
		heights[key]=world.ground(Vector3(x+.5,0.,z+.5))
	return heights[key]

# Only sample direct strikes. Missiles and rushes already trace their own
# swept paths. Keep each clear strip contiguous, splitting only around cover.
func _visible_patches(source:Vector3,x0:int,x1:int,y:float,z:int)->Array:
	var key:=[source,x0,x1,y,z]
	if strips.has(key):return strips[key]
	var patches:=[]
	var start:=x0
	for x in range(x0,x1):
		var flags:=_visibility(source,x,z,y,1.)
		if flags==5:continue
		if x>start:patches.append(Rect2(start,z,x-start,1.))
		if flags>0:_split(source,x,z,y,.5,patches)
		start=x+1
	if start<x1:patches.append(Rect2(start,z,x1-start,1.))
	strips[key]=patches
	return patches

func _visibility(from:Vector3,x:float,z:float,y:float,w:float)->int:
	var lit:=0
	for probe:Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE,Vector2(.5,.5)]:
		if visible_line.call(from,Vector3(x+probe.x*w,y,z+probe.y*w)):lit+=1
	return lit

func _split(from:Vector3,x:float,z:float,y:float,w:float,out:Array):
	for i in 2:
		for j in 2:
			var left:=x+i*w
			var top:=z+j*w
			if w<=.125:
				if visible_line.call(from,Vector3(left+w*.5,y,top+w*.5)):out.append(Rect2(left,top,w,w))
				continue
			var flags:=_visibility(from,left,top,y,w)
			if flags==5:out.append(Rect2(left,top,w,w))
			elif flags>0:_split(from,left,top,y,w*.5,out)

func draw_area(p:Vector3,f:Vector3,s:Vector4,role:int,k:float,source:=Vector3.INF):
	if f.length_squared()<.01:f=Vector3.BACK
	if trace:records.append([p,f,s,role,source])
	if world==null or (DisplayServer.get_name()=="headless" and not trace):return
	if source.is_finite() and world.is_safe(source):return
	var origin:=Vector2(p.x,p.z)
	var front:=Vector2(f.x,f.z)
	var right:=Vector2(-f.z,f.x)
	var span:=Vector2.ONE*s.y
	var mid:=origin
	if s.x==Shape.BOX:
		mid+=front*(s.y+s.w)*.5
		span=front.abs()*(s.y-s.w)*.5+right.abs()*s.z
	elif s.x==Shape.CAPSULE:
		mid+=front*s.y*.5
		span=front.abs()*s.y*.5+Vector2.ONE*s.z
	if mid.distance_squared_to(Vector2(camera_center.x,camera_center.z))>pow(26.+span.length(),2.):return
	var a:=(mid-span).floor()
	var b:=(mid+span).ceil()
	for z in range(int(a.y),int(b.y)):
		var x:=int(a.x)
		while x<b.x:
			var y:=_height(x,z)
			var x0:=x
			x+=1
			while x<b.x and _height(x,z)==y:x+=1
			if y<-.69 or (source.is_finite() and absf(source.y-y)>=1.82):continue
			if source.is_finite():
				for patch:Rect2 in _visible_patches(source,x0,x,y,z):
					_quad(patch,y,origin,right,front,s,role,k)
			else:
				_quad(Rect2(x0,z,x-x0,1),y,origin,right,front,s,role,k)

func _quad(rect:Rect2,y:float,origin:Vector2,right:Vector2,front:Vector2,s:Vector4,role:int,k:float):
	var i:=xyz.size()
	indices.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+3,i]))
	var a:=rect.position
	var b:=rect.end
	for point:Vector2 in [a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)]:
		var v:=point-origin
		xyz.append(Vector3(point.x,y+.088,point.y))
		local.append(Vector2(v.dot(right),v.dot(front)))
		style.append(Vector2(role,clampf(k,0.,1.)))
		dims.append(s.x)
		dims.append(s.y)
		dims.append(s.z)
		dims.append(s.w)
