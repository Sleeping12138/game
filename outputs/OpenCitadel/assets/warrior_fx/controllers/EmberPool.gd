extends Node3D
## The V2 crescent is authored along a 177 degree sweep from -X through +Z to +X.
## A basis selects the sweep plane. Only the straight, pointed stroke needs a new mesh.
const Y=Vector3.UP
const X=Vector3.RIGHT
const MATERIALS={
	"cut":preload("../materials/ember_slash.tres"),
	"halo":preload("../materials/ember_halo.tres"),
	"fire":preload("../materials/ember_plume.tres"),
	"wind":preload("../materials/ember_wind.tres"),
	"shock":preload("../materials/shockwave.tres"),
	"line":preload("../materials/ember_lance.tres"),
	"steel":preload("../materials/weapon.tres")
}
const PRIORITY={"cut":3,"halo":5,"wind":-2,"fire":1,"shock":0,"line":4,"steel":6}
const LIMIT={"cut":14,"halo":7,"wind":3,"fire":3,"shock":5,"line":14,"steel":1}
var assets={}
var parts={}
var used={}
var visible_parts=[]
var q=2
var clock=0.

func setup(storm):
	var arc=storm.models.PrimarySlash
	assets={"cut":arc,"halo":arc,"fire":arc,"wind":storm.models.SpiralLift,
		"shock":storm.models.FinalShockwave,"line":_knife(),"steel":storm.models.Glow}
	for kind in MATERIALS:
		parts[kind]=[]
		used[kind]=0
		for i in mini(3,LIMIT[kind]):_allocate(kind)

func _knife():
	var mesh=ArrayMesh.new()
	var verts=PackedVector3Array()
	var uv=PackedVector2Array()
	for i in 25:
		var u=i/24.
		var w=pow(maxf(0.,sin(PI*u)),.62)*(.29+.36*u)
		for signum in [-1,1]:
			verts.append(Vector3(u,signum*w,0.))
			uv.append(Vector2(u,0. if signum<0 else 1.))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP,arrays)
	return mesh

func _allocate(kind):
	var piece=MeshInstance3D.new()
	piece.mesh=assets[kind]
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin=2.
	piece.material_override=MATERIALS[kind].duplicate()
	piece.material_override.render_priority=PRIORITY[kind]
	piece.hide()
	add_child(piece)
	parts[kind].append(piece)

func prime(holder):
	for kind in MATERIALS:
		var sample=MeshInstance3D.new()
		sample.mesh=assets[kind]
		sample.material_override=MATERIALS[kind]
		sample.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(sample)

func clear():
	for part in visible_parts:part.hide()
	visible_parts.clear()
	for k in used:used[k]=0

func show_part(kind,xf,params):
	var n=used[kind]
	if n>=LIMIT[kind]:return
	if parts[kind].size()<=n:_allocate(kind)
	var node=parts[kind][n]
	used[kind]+=1
	node.transform=xf
	for key in params:node.material_override.set_shader_parameter(key,params[key])
	node.show()
	visible_parts.append(node)

func sweep(at,basis,u,width,gain,seed,echo=false):
	if u<0. or u>=1. or gain<.01:return
	var xf=Transform3D(basis,at)
	show_part("cut",xf,{"clock":clock,"progress":u,"gain":gain,"width":width,
		"length_scale":1.,"intensity":1.,"distortion":1.,"seed":seed,"low":q==0,"finish":.14 if width>1.35 else 0.,"fade":0.})
	if q and not echo:
		show_part("halo",xf,{"life":u,"heat":.79*gain,"width":width,"clock":clock})

func plume(at,basis,u,signum,seed,k=1.):
	if q and u>0. and u<1.:
		show_part("fire",Transform3D(basis,at),{"age":u,"seed":seed,"tilt":signum,"gain":k})

func wind(at,rise,radius,a,k):
	var sz=radius/6.94
	var xf=Transform3D(Basis(Y,a).scaled(Vector3(sz,rise,sz)),at)
	show_part("wind",xf,{"clock":clock,"seed":.23,"speed":1.14,"low":q==0,"gain":k,"fade":.07})

func shock(at,r,u,k):
	var size=r/7.
	var scale3=Vector3(size,minf(.97,size+.22),size)
	show_part("shock",Transform3D(Basis.IDENTITY.scaled(scale3),at+Y*.035),{"progress":u,"gain":k,"warm":.94,"seed":r})

func stroke(a,b,wide,w,u,k,bend:=0.,red:=0.):
	var ray=b-a
	if ray.length_squared()<.0004 or k<=.01:return
	var dir=ray.normalized()
	var up=wide.slide(dir)
	if up.length_squared()<.0001:up=(Y if absf(dir.y)<.8 else X).slide(dir)
	up=up.normalized()
	var basis=Basis(ray,up*w,dir.cross(up)*w)
	show_part("line",Transform3D(basis,a),{"age":u,"clock":clock,"seed":a.x*1.27+a.z,"gain":k,"curve":bend,"scarlet":red})

func steel(frame,reach,k):
	var xf=frame.scaled_local(Vector3(.78,reach,.78))
	show_part("steel",xf,{"reach":1.,"gain":k,"clock":clock})
