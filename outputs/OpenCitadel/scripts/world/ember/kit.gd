extends "res://scripts/world/ember/gate.gd"
## Local x goes to screen right, +z toward the normal gameplay camera.
## All rigid props use the same batched surface, including castings and cut iron.
const Z=Vector3.BACK
const R=Vector3(-.70710678,0.,-.70710678)
const NEAR=Vector3(.70710678,0.,-.70710678)
const D=Color("382734")
const EDGE=Color("704650")
const BLACK=Color("211923")
const SLATE=Color("514354")
const LIP=Color("a36a4a")
const PLATE=Color("794337")
const B=Color("c17a43")
const GOLD=Color("edab59")
const ORE=Color("ff6819")
const TIN=Color("827581")
const RED=Color("913534")
const TEAL=Color("36777a")
const IVORY=Color("f0c68e")
var node:Node3D
var mould
var is_backdrop:=false
func cast_piece(key:String,local:Vector3,axes:=Basis.IDENTITY,rate:=0.):
	mould.put(key,node.transform*Transform3D(axes,local),rate,false,.86,is_backdrop)
var blocker
var mat
# Animated subassemblies share the site mesh. UV is a local axle position,
# UV2 the motion and its signed speed. The masonry never inherits motion.
enum Drive { STATIC, GEAR, RAM, HOIST, FLAG, HALO, EMBER }
var axles:=PackedVector2Array()
var drives:=PackedVector2Array()
func drive(start_index:int,mode:int,p:Vector3,rate:float):
	if not node:return
	axles.resize(_v.size())
	drives.resize(_v.size())
	for j in range(start_index,_v.size()):
		axles[j]=Vector2(p.x,p.y)
		drives[j]=Vector2(mode,rate)

var vents=[]
var fires=[]
var footprints=[]
func _face(p:PackedVector3Array,hint:Vector3,tone:Color,polish:float):
	if node:super(p,hint,tone,polish)
static func axes()->Basis:return Basis(R,Y,NEAR)
func start(host,p,tint,aligned=true):
	node=Node3D.new()
	node.position=p
	if aligned:node.basis=axes()
	host.add_child(node)
	mat=tint
	blocker=Masonry.new(node)
func bake():
	if _v.is_empty():return
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=_v
	a[Mesh.ARRAY_NORMAL]=_n
	a[Mesh.ARRAY_COLOR]=_c
	if not axles.is_empty():
		axles.resize(_v.size())
		drives.resize(_v.size())
		a[Mesh.ARRAY_TEX_UV]=axles
		a[Mesh.ARRAY_TEX_UV2]=drives
	a[Mesh.ARRAY_INDEX]=_i
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,mat)
	axles.clear()
	drives.clear()
	var vis=MeshInstance3D.new()
	vis.mesh=mesh
	vis.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(vis)
	_v.clear()
	_n.clear()
	_c.clear()
	_i.clear()
func body(p,size,yaw=0.):
	if node:blocker.solid(p,size,Y*yaw)
	else:footprints.append([p,size,yaw])
func vent(p,scale=1.):
	if node:vents.append([node.transform*p,scale])
func fire(p,scale=1.):
	fires.append([node.transform*p if node else p,scale])
func box(p,w,h,d,col,g=.18,rot=Basis.IDENTITY):
	var a=rot.x*w*.5
	var b=rot.y*h*.5
	var c=rot.z*d*.5
	var f=p+c
	var t=p-c
	_face([f-a-b,f+a-b,f+a+b,f-a+b],c,col,g)
	_face([t-a-b,t+a-b,t+a+b,t-a+b],-c,col*.87,g)
	_face([f-a+b,f+a+b,t+a+b,t-a+b],b,col*1.12,g)
	_face([f-a-b,f+a-b,t+a-b,t-a-b],-b,col*.69,g)
	_face([f+a+b,f+a-b,t+a-b,t+a+b],a,col*.89,g)
	_face([f-a+b,f-a-b,t-a-b,t-a+b],-a,col*.92,g)
func bar(a,b,w,col,depth=0.,g=.3):
	var y=(b-a).normalized()
	var x=y.cross(Z if absf(y.z)<.91 else X).normalized()
	box((a+b)*.5,w,a.distance_to(b),w if depth==0. else depth,col,g,Basis(x,y,x.cross(y)))
func line(p,q,r,col,g=.3,sides=8,end=-1.):
	var axis=(q-p).normalized()
	var a=axis.cross(Z if absf(axis.z)<.9 else Y).normalized()
	var b=axis.cross(a)
	var bottom=PackedVector3Array()
	var top=PackedVector3Array()
	var r2=r if end<0. else maxf(end,.002)
	for j in sides:
		var ang=(float(j)+.5)*TAU/sides
		var v=a*cos(ang)+b*sin(ang)
		bottom.append(p+v*r)
		top.append(q+v*r2)
	for j in sides:
		var k=(j+1)%sides
		_face([bottom[j],top[j],top[k],bottom[k]],bottom[j]-p,col*(.93+.07*cos(1.7*j)),g)
	_face(bottom,-axis,col*.76,g)
	_face(top,axis,col*1.055,g)
func cyl(p,r,h,col,g=.32,sides=10,top=-1.):
	line(p-Y*h*.5,p+Y*h*.5,r,col,g,sides,top)
func disc(p,r,d,col,g=.32,sides=16):
	line(p-Z*d*.5,p+Z*d*.5,r,col,g,sides)
func band(p,a,b,r,w,col,n=24,g=.5,begin=0.,arc=TAU):
	for j in n:
		var s=begin+arc*j/n
		var t=begin+arc*(j+1)/n
		var v=a*cos(s)+b*sin(s)
		var u=a*cos(t)+b*sin(t)
		_face([p+v*(r-w),p+u*(r-w),p+u*r,p+v*r],a.cross(b),col,g)
func torus(p,r,t,color,n=24):
	_ring(p,X,Y,r,r,t,color,n,6)
func chain(a,b,w=.24,sag=1.):
	var count=maxi(3,roundi(a.distance_to(b)/(w*1.46)))
	var axis=(b-a).normalized()
	var side=axis.cross(Y if absf(axis.y)<.96 else Z).normalized()
	for i in count+1:
		var t=float(i)/count
		var mid=a.lerp(b,t)-Y*sag*4.*t*(1.-t)
		var d=(b-a-Y*4.*sag*(1.-2.*t)).normalized()
		var h=side.rotated(d,.37+PI*.5*(i%2))
		if mould and w>=.17 and a.distance_to(b)>2.15:
			cast_piece("Link",mid,Basis(d,h,d.cross(h)).scaled(Vector3.ONE*w))
			continue
		_ring(mid,d,h,w,.59*w,.225*w,Color("705458") if i%3 else LIP,8,4)
func wheel(p,r,count=10,metal=B,rpm=0.):
	if mould and rpm!=0.:
		cast_piece("Wheel12" if count>=12 else "Wheel10",p,Basis.IDENTITY.scaled(Vector3.ONE*r),float(rpm))
		return
	var first=_v.size()
	# Cut spokes, shadowed lands and a bright machined rim.
	torus(p-Z*.08,r*.79,.125*r,D,24)
	torus(p,r*.79,r*.09,metal,32)
	for j in count:
		var t=TAU*j/count
		var b=Basis(Z,t)
		box(p+b.y*r*.94,r*.22,r*.25,r*.24,metal if j%2 else metal*.91,.54,b)
		if j%2==0:box(p+b.y*r*.43,r*.15,r*.74,r*.19,PLATE,.4,b)
		disc(p+b.y*r*.8+Z*.085*r,.034*r,.062*r,GOLD,.6,6)
	disc(p,r*.32,r*.35,D)
	disc(p+Z*r*.17,r*.25,r*.12,metal)
	disc(p+Z*r*.24,r*.115,r*.115,BLACK,.1,8)
	if rpm:drive(first,Drive.GEAR,p,rpm)
func pipe(p,q,r=.2,metal=LIP):
	if mould and p.distance_to(q)>.38:
		cast_piece("Duct",(p+q)*.5,Basis(Quaternion(Y,(q-p).normalized())).scaled_local(Vector3(r,p.distance_to(q),r)))
		return
	line(p,q,r,metal,.68,10)
	var d=(q-p).normalized()
	for t in [0.,.15,.85,1.]:
		var a=p.lerp(q,t)
		line(a-d*.055,a+d*.055,r*1.28,BRASS if t==.15 or t==.85 else EDGE,.64,10)
func plate(p,pts,col,depth=.17,g=.3):
	var front=PackedVector3Array()
	var back=PackedVector3Array()
	for pt in pts:
		front.append(p+Vector3(pt[0],pt[1],0))
		back.append(front[-1]-Z*depth)
	_face(front,Z,col,g)
	_face(back,-Z,col*.75,g)
	for i in pts.size():
		var k=(i+1)%pts.size()
		_face([front[i],front[k],back[k],back[i]],(front[k]-front[i]).cross(Z),col*.74,g*.8)
func rivets(a,b,count,r=.062,col=GOLD):
	for j in count:disc(a.lerp(b,float(j)/maxi(1,count-1)),r,r*.73,col,.68,6)
func stack(p,w,h,d,col=D):
	if mould and w>.76 and h>2. and w<2.3:
		cast_piece("Pier",p,Basis.IDENTITY.scaled(Vector3(w/1.06,h/3.56,d/1.19)))
		body(p+Y*h*.45,Vector3(w,h*1.1,d))
		return
	box(p+Y*h*.45,w,h*1.1,d,col)
	box(p+Y*.17,w+.23,.36,d+.21,EDGE)
	box(p+Y*.38,w+.29,.11,d+.29,LIP)
	box(p+Y*(h-.15),w+.1,.32,d+.11,PLATE)
	box(p+Y*h,w+.3,.11,d+.31,B,.58)
	body(p+Y*h*.45,Vector3(w,h*1.1,d))
func rock(p,r,h,skew=0.):
	# Three fractured courses and an oblique cap. The lower cracks stay
	# warm while freshly sheared glass on the upper course catches cold light.
	var seed=p.x*8.17+p.z*3.
	var peak=p+Vector3(skew*h,h,.16*r)
	var low=PackedVector3Array()
	var mid=PackedVector3Array()
	var high=PackedVector3Array()
	var top=PackedVector3Array()
	for j in 7:
		var q=seed+TAU*j/7.
		var v=(X*cos(q)+Z*sin(q))*r*(1.+sin(1.87*j)*.13)
		low.append(p+v)
		mid.append(p.lerp(peak,.55)+v*.89+Y*h*.097*cos(3.7*q))
		high.append(p.lerp(peak,.89)+v*(.58+.16*sin(3.87*q))+Y*h*.112*sin(q))
		top.append(high[j].lerp(peak,.45)+Y*.138*r)
	for j in 7:
		var k=(j+1)%7
		var n=(low[j]+low[k])*.5-p
		var shade=Color("232133") if j%2 else Color("353143")
		_face([low[j],mid[j],mid[k],low[k]],n,shade,.29)
		_face([mid[j],high[j],high[k],mid[k]],n+Y*r*.21,shade*1.12,.29)
		_face([high[j],top[j],top[k],high[k]],n+Y*r*.72,Color("49405b"),.29)
		_face([top[j],peak+Y*.09*r,top[k]],Y,Color("3a354b"),.29)
		if j%3==1:
			_face([mid[j]+n*.004,mid[j].lerp(mid[k],.042)+n*.004,high[j]+n*.004],n,Color("796676"),.38)
func spill(p,w,h):
	# Convex lip, falling sheet, stepped combs of slag and a flared impact fan.
	# UV2 identifies a fall. Its normalized height and cross-channel coordinates
	# are anchored to the chute, independent of the camera and yaw of the wall.
	if node:
		var slices=12
		var last=PackedVector3Array()
		for band_id in 10:
			var t=band_id/9.
			var drop=t*t
			var front=PackedVector3Array()
			for j in slices+1:
				var u=float(j)/slices-.5
				var roll=.052*cos(4.*j)+.032*sin(j*1.2)
				var dz=.76*t+.239*smoothstep(.81,1.,t)+roll
				var v=p+Vector3(u*w*(1.+.34*drop+.29*pow(t,8)),.063*cos(float(j)*.76)-h*drop,dz)
				front.append(v)
				if j==0 or band_id==0:continue
				var start_id=_v.size()
				_face([last[j-1],last[j],front[j],front[j-1]],Z,ORE,.86)
				drive(start_id,7,p,w)
				for k in range(4):
					axles[start_id+k]=Vector2(u+.5-(1./slices if k==0 or k==3 else 0.),(p.y-_v[start_id+k].y)/h)
			last=front
		for j in 5:
			var x=w*(j-2)*.236
			var v=p+Vector3(x,0.,.016)
			var mid=v+Vector3(.04*sin(j*4.),-h*.16,.28)
			var foot=v+Vector3(x*.392,-h,.878)
			line(v,mid,.109*w,ORE,.86,6)
			line(mid,foot,.106*w,ORE,.86,6,.181*w)
			cyl(foot+Y*.12,w*.217,.124,FIRE,.99,7)
	vent(p+Z*.78-Y*(h-.35),w*.93)

# Lamellar pennant with a free lower hem. All cloth vertices use the same
# continuous wave at a given position; the mount and pole stay fixed.
func standard(at:Vector3,wide:float,drop:float,cloth:Color):
	bar(at-X*wide*.69,at+X*wide*.69,.09,B)
	for u in [-1.,1.]:disc(at+X*u*wide*.67,.113,.14,GOLD,.64,6)
	var start_at:=_v.size()
	for j in 8:
		var x:float=(j-3.5)*wide/8.
		var len_y:float=drop*(.76+.24*(1.-absf(x)/(wide*.5))-.062*fmod(float(j*5),3.))
		var pin:=at+X*x+Z*(sin(j*1.94)*.043)
		var half_w:=X*wide/15.9
		for i in 4:
			var a:=pin-Y*float(i)*len_y*.25
			var b:=a-Y*len_y*.25
			_face([a-half_w,a+half_w,b+half_w,b-half_w],Z,(B if j in [0,7] else cloth)*(.84+.16*sin(j)),.075)
		var end:=pin-Y*len_y
		_face([end-half_w,end+half_w,end-Y*wide*.16],Z,cloth,.075)
	var mark:=at-Y*drop*.43+Z*.085
	var spike:=Y*drop*.219
	var tip:=X*wide*.254
	_face([mark-spike,mark-tip,mark+spike,mark+tip],Z,GOLD,.4)
	_face([mark-spike*.59+Z*.01,mark-tip*.7+Z*.01,mark+spike*.59+Z*.01,mark+tip*.7+Z*.01],Z,RED,.22)
	for s in [-1.,1.]:
		var feather:Vector3=mark+X*wide*s*.17+Z*.03
		var tail:Vector3=feather-Y*drop*.137
		var crown:Vector3=feather+X*s*.21*wide+Y*.17*drop
		_face([tail,feather-X*s*.058*wide,crown,feather+X*s*.074*wide],Z,B,.29)
	_face([mark+spike*.49+Z*.04,mark-tip*.24+Z*.04,mark-spike*.49+Z*.04,mark+tip*.24+Z*.04],Z,ORE,.99)
	drive(start_at,Drive.FLAG,at,1.)

func brazed_tile(at:Vector3,w:float,depth:float,metal:Color):
	var q:=at+Y*.027
	box(q,w,.04,depth,BLACK,.03)
	for x in [-1.,1.]:
		box(q+X*x*(w*.5-.04)+Y*.022,.062,.024,depth,metal,.44)
		for z in [-1.,1.]:
			cyl(q+X*x*(w*.5-.12)+Z*z*(depth*.5-.11)+Y*.035,.055,.028,GOLD,.51,6)
	for j in 6:
		box(q+Z*depth*(j-2.5)/7.+Y*.02,w*.68,.024,.083,metal if j%3!=0 else PLATE,.55)
