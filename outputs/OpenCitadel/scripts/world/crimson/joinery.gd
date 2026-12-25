extends RefCounted
## Local +Z looks out of a shelter. Bake flat facets and small gilded details
## into one surface, leaving only the fabric and flames to the shader.
const X=Vector3.RIGHT
const U=Vector3.UP
const Z=Vector3.BACK
const WOOD=1
const METAL=2
const CLOTH=3
const LIT=4
const FLAME=5
const OAK="70403a"
const BEAM="4c2830"
const RED="aa3530"
const LACQUER="78242b"
const INK="241e34"
const BRONZE="a96438"
const GOLD="e7ab57"
const MOSS="747c55"
const IRON="4a475a"
const SLATE="56536b"
const IVORY="ecd8aa"
const SIDES=[-1.,1.]
var v:=PackedVector3Array()
var c:=PackedColorArray()
var uv:=PackedVector2Array()
var lamps:=[]
var bounds:=Transform3D.IDENTITY

func mesh(material:Material)->ArrayMesh:
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=v
	a[Mesh.ARRAY_COLOR]=c
	a[Mesh.ARRAY_TEX_UV]=uv
	var out:=ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	out.surface_set_material(0,material)
	return out

func tri(a:Vector3,b:Vector3,d:Vector3,tone:Color,style:=0,w:=Vector3.ZERO):
	v.append(bounds*a)
	v.append(bounds*b)
	v.append(bounds*d)
	for t in [w.x,w.y,w.z]:
		c.append(tone)
		uv.append(Vector2(style,t))

func quad(a:Vector3,b:Vector3,d:Vector3,e:Vector3,tone:Color,style:=0,wa:=0.,wb:=0.):
	tri(a,b,d,tone,style,Vector3(wa,wa,wb))
	tri(d,e,a,tone,style,Vector3(wb,wb,wa))

func box(p:Vector3,size:Vector3,ink,style:=0,rotation:=Vector3.ZERO,taper:=1.):
	var frame:=Basis.from_euler(rotation)
	var x:=frame.x*size.x*.5
	var y:=frame.y*size.y*.5
	var z:=frame.z*size.z*.5
	var swatch:=Color(ink)
	var edges:=[-x-z,x-z,x+z,-x+z]
	var side:=[.52,.68,.89,.73]
	for k in 4:
		var a:Vector3=edges[k]
		var b:Vector3=edges[(k+1)%4]
		quad(p+a-y,p+b-y,p+b*taper+y,p+a*taper+y,swatch*(1. if style>=LIT else side[k]),style)
	x*=taper
	z*=taper
	quad(p+y-x-z,p+y+x-z,p+y+x+z,p+y-x+z,swatch*(1. if style>=LIT else 1.23),style)
	quad(p-y-edges[0],p-y-edges[1],p-y-edges[2],p-y-edges[3],swatch*.39,style)

func spar(a:Vector3,b:Vector3,w:float,ink,style:=WOOD,depth:=0.):
	var n:=(b-a).normalized()
	var x:=n.cross(Z if absf(n.z)<.96 else U).normalized()
	var frame:=Basis(x,n,x.cross(n))
	box((a+b)*.5,Vector3(w,a.distance_to(b),depth if depth>0. else w),ink,style,frame.get_euler())

func radial(angle:float)->Vector3:
	return X*cos(angle)+Z*sin(angle)

func drum(p:Vector3,r:float,top:float,h:float,ink,style:=0,n:=10,squash:=1.,cap:=true):
	var tone:=Color(ink)
	for j in n:
		var a:=radial(TAU*(j-.5)/n)*Vector3(1.,1.,squash)
		var b:=radial(TAU*(j+.5)/n)*Vector3(1.,1.,squash)
		var tilt:=radial(TAU*j/n)
		var f:=.73-.21*tilt.x+.16*tilt.z+clampf((r-top)/maxf(.01,h),-.2,.35)
		var left:=p+U*h+a*top
		var right:=p+U*h+b*top
		quad(p+a*r,p+b*r,right,left,tone*(f if style<LIT else 1.),style)
		if cap:
			if top>0.:tri(left,right,p+U*h,tone*1.19,style)
			if r>0.:tri(p+a*r,p+b*r,p,tone*.44,style)

func relief(p:Vector3,r:float,ink,style:=METAL):
	box(p,Vector3(r,r,.046),ink,style,Z*PI*.25)

func curve(a:Vector3,b:Vector3,sag:float,width:float,ink,style:=WOOD):
	var last:=a
	for i in range(1,9):
		var f:=i*.125
		var p:=a.lerp(b,f)-U*(4.*f*(1.-f)*sag)
		spar(last,p,width,ink,style)
		last=p

func string_of_prayers(a:Vector3,b:Vector3,sag:float,n:int,copper:=false):
	curve(a,b,sag,.059,"cb8645" if copper else "9e3032")
	for j in n:
		var t:=(j+.5)/n
		var p:=a.lerp(b,t)-U*4.*t*(1.-t)*sag
		var d:=Vector3(.04*sin(j*11.),-.3-.18*absf(sin(j*4.1)),.04)
		var tone:=Color("e7b86a" if copper else "f7deae")
		if j%3==1:tone=Color("bd3135")
		var w:=X*.082
		quad(p-w,p+w,p+d+w,p+d-w,tone,CLOTH,0.,.82)
		var k:=p+d*.43+Z*.012
		quad(k-X*.021,k+X*.021,k+d*.37+X*.021,k+d*.37-X*.021,Color("863833"),CLOTH,.35,.69)

func flame(p:Vector3,s:float,cold:=false):
	var bright:=Color("78f9ed" if cold else "ff9026")
	var cream:=Color("f7ffff" if cold else "fff594")
	for j in 5:
		var r:=radial(j*TAU/5.)*s*.13
		var q:=radial((j+1)*TAU/5.)*s*.13
		tri(p+r,p+q,p+U*s*.4,bright,FLAME,Vector3(0,0,1))
		tri(p+r*1.14,p+q*1.14,p+U*s*.224,cream,LIT)

func lantern(p:Vector3,s:=1.,cold:=false):
	var last:=bounds
	bounds=last*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),p)
	drum(-U*.37,.232,.345,.161,"8ae0db" if cold else "ff7226",LIT)
	drum(-U*.21,.346,.35,.42,"befff4" if cold else "ffd267",LIT)
	drum(U*.21,.35,.22,.16,"68cfc9" if cold else "ff8226",LIT)
	for side:float in SIDES:
		drum(U*(side*.37-.05),.24,.237,.105,BRONZE,METAL,10,1.,false)
		drum(U*(side*.225-.015),.358,.356,.03,"3c6c77" if cold else RED,0,10,1.,false)
	for k in 6:
		var d:=radial(TAU*k/6.)
		spar(d*.329-U*.206,d*.329+U*.206,.027,"6e4c41")
	drum(-U*.735,.062,.04,.315,"397e8a" if cold else RED,0,6)
	drum(-U*.535,.062,.075,.09,GOLD,METAL,6)
	lamps.append([bounds.origin,s*2.2,cold])
	bounds=last

func stone_lamp(p:Vector3,s:=1.,cold:=false):
	var prev:=bounds
	bounds=prev*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),p)
	box(U*.018,Vector3(.73,.38,.73),"484256",0,Vector3.ZERO,.75)
	box(U*.58,Vector3(.34,.84,.34),SLATE,0,Vector3.ZERO,.79)
	box(U*.923,Vector3(.55,.157,.55),BRONZE,0,Vector3.ZERO,1.24)
	box(U*1.23,Vector3(.411,.51,.411),"affaf4" if cold else "ffcb68",LIT)
	for x:float in SIDES:
		for z:float in SIDES:
			box(Vector3(x*.225,1.23,z*.224),Vector3(.089,.57,.088),IRON)
	box(U*1.52,Vector3(.801,.105,.801),IRON)
	box(U*1.64,Vector3(.81,.21,.81),SLATE,0,Vector3.ZERO,.28)
	drum(U*1.735,.094,.064,.17,BRONZE,2,6)
	lamps.append([bounds*(U*1.23),2.18*s,cold])
	bounds=prev

func post(p:Vector3,height:float,w:=.31,tone:=LACQUER):
	box(p+U*height*.5,Vector3(w,height,w),tone,WOOD)
	box(p+U*.082,Vector3(w*1.82,.59,w*1.82),IRON,0,Vector3.ZERO,.89)
	for y in [.39,height-.48]:
		box(p+U*y,Vector3(w*1.16,.109,w*1.16),BRONZE,METAL)
		relief(p+U*(y+.121)+Z*(w*.5),.103,GOLD)

func bell(p:Vector3,r:float):
	var last:=bounds
	bounds=last*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),p)
	drum(Vector3.ZERO,1.,.798,.313,"895134",METAL,12,1.,false)
	drum(U*.32,.8,.705,.833,"ae6c43",METAL,12,1.,false)
	drum(U*1.15,.704,.459,.244,"a96737",METAL,12)
	drum(U*1.39,.273,.145,.17,"694138",METAL,8)
	for y:float in [.07,.346,1.094]:
		var rim:=1.009 if y<.2 else (.825 if y<1. else .74)
		drum(U*y,rim,rim,.069,"e5a64e",METAL,12,1.,false)
	for k in 8:
		var rot:=Basis(U,k*.25*PI)
		bounds=last*Transform3D(rot.scaled(Vector3.ONE*r),p)
		relief(Vector3(0,.729,.734),.35,"713d2d")
		relief(Vector3(0,.729,.773),.234,"dd9643")
	bounds=last
