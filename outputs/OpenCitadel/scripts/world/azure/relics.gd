extends RefCounted
## Both halls use a flat local floor. Positive local Z points toward the
## entrance. Convert the same footprint and light anchors to world XZ for
## the generator, light atlas and runtime bodies, independent of chunk origin.
const Castle := preload("res://scripts/world/castle.gd")
const R := Vector3(-.438371,0,-.898794)
const U := Vector3.UP
const NEAR := Vector3(.898794,0,-.438371)
const ROOM := Basis(R,U,NEAR)
const X := Vector3.RIGHT
const Z := Vector3.BACK
const AXIS := Vector3(.838671,0,-.544639)
const LATERAL := Vector3(.544639,0,.838671)
const TRACK := Basis(AXIS,U,LATERAL)
const GATES := [3.48,6.61]
const GAUGE := .596
const CART := -4.18
const WINCH := Vector3(-5.7,0,-3.27)
const BRAKE := Vector3(-5.65,0,4.43)
const HEART := Vector3(0,0,-4.6)

static func _rail(along:float,across:=0.) -> Vector3:
	return AXIS*along + LATERAL*across - Z*1.99

static func _xz(local:Vector3) -> Vector2:
	var pos := ROOM*local
	return Vector2(pos.x,pos.z)

static func lights(kind:String) -> Array:
	match kind:
		"mine":
			return [
				[_xz(_rail(GATES[0],.23)),Color("ff9439"),4.65],
				[_xz(_rail(GATES[1],-1.14)),Color("ffb450"),4.25],
				[_xz(WINCH+X*.35),Color("ff9b3e"),4.35],
				[_xz(BRAKE+X*.55),Color("ffa53d"),3.67],
				[_xz(_rail(CART)),Color("8464ff"),2.38]]
		"heart":
			return [[_xz(HEART),Color("9567ff"),7.52],
				[_xz(HEART+X*2.4),Color("5460e7"),3.88],
				[_xz(HEART-X*2.4),Color("5460e7"),3.88]]
	return []

# A height is needed only by the real collision mesh. No overhead collider
# spans the passage between props. Tracks, veins and the floor inlay are flush.
static func _bodies(kind:String) -> Array:
	if kind=="heart": return [[HEART,1.78,4.3]]
	if kind!="mine": return []
	var out := [[WINCH,.55,3.15],[WINCH+X*1.2+Z*.2,.75,1.14],
		[WINCH-X*1.12+Z*.71,.58,1.36],[BRAKE,.39,2.23]]
	for k in [-1.,1.]:
		out.append([_rail(CART+k*.61),.78,1.6])
		for gate in GATES: out.append([_rail(gate,1.73*k),.36,3.92])
	return out

static func obstacles(kind:String) -> Array:
	var out := []
	for row in _bodies(kind): out.append([_xz(row[0]),row[1],row[2]])
	return out

func _collision(parent:Node3D,center:Vector3,kind:String):
	var body := StaticBody3D.new()
	body.name="MineTimbers" if kind=="mine" else "HeartStone"
	body.collision_mask=0
	body.position=center
	for entry in _bodies(kind):
		var cylinder := CylinderShape3D.new()
		cylinder.radius=entry[1]
		cylinder.height=entry[2]
		var shape:=CollisionShape3D.new()
		shape.position=ROOM*entry[0]+U*cylinder.height*.5
		shape.shape=cylinder
		body.add_child(shape)
	parent.add_child(body)

const ROCK := 0.
const TIMBER := 1.
const GEM := 2.
const RUNE := 3.
const VEIN := 4.
const CORE := 5.
const CHIP := 6.
const LAMP := 7.
const WOOD := ["70483c","85543f","694039","995d40","704638"]
const IRON := "414156"
const BRASS := "c3814a"
var _solid:=ShaderMaterial.new()
var _mist:=ShaderMaterial.new()
var _verts:=PackedVector3Array()
var _colors:=PackedColorArray()
var _uv:=PackedVector2Array()
var _puffs:=PackedVector3Array()
var _tone:=PackedColorArray()
var _corners:=PackedVector2Array()
var _kinds:=PackedVector2Array()
var _rng:=RandomNumberGenerator.new()
var _amber:=PackedVector3Array()

func _init():
	_solid.shader=preload("res://scripts/world/azure/relics.gdshader")
	_mist.shader=preload("res://scripts/world/azure/relics_haze.gdshader")

func tick(seconds:float,player:Vector3):
	_solid.set_shader_parameter("elapsed",seconds)
	_solid.set_shader_parameter("player",player)
	_mist.set_shader_parameter("elapsed",seconds)

func _surface(node:Node3D,center:Vector3,points:PackedVector3Array,colors:PackedColorArray,
		uv:PackedVector2Array,material:Material,uv2:=PackedVector2Array()):
	if points.is_empty(): return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_COLOR]=colors
	data[Mesh.ARRAY_TEX_UV]=uv
	if not uv2.is_empty(): data[Mesh.ARRAY_TEX_UV2]=uv2
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.surface_set_material(0,material)
	var inst:=MeshInstance3D.new()
	inst.mesh=mesh
	inst.transform=Transform3D(ROOM,center)
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin=2.
	node.add_child(inst)

func build(node:Node3D,center:Vector3,kind:String,mode:int):
	if kind not in ["mine","heart"]: return
	if mode!=Castle.Build.VISUAL: _collision(node,center,kind)
	if mode==Castle.Build.COLLISION: return
	_rng.seed=7683
	_verts.clear(); _colors.clear(); _uv.clear()
	_puffs.clear(); _tone.clear(); _corners.clear(); _kinds.clear()
	_amber.clear()
	if kind=="mine": _mine()
	else: _heart()
	_surface(node,center,_verts,_colors,_uv,_solid)
	_surface(node,center,_puffs,_tone,_corners,_mist,_kinds)

func _tri(a:Vector3,b:Vector3,c:Vector3,dye:Color,m:=ROCK,param:=0.):
	_verts.append(a); _verts.append(b); _verts.append(c)
	_colors.append(dye); _colors.append(dye); _colors.append(dye)
	for i in 3: _uv.append(Vector2(m,param))

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,dye:Color,m:=ROCK,param:=0.):
	_tri(a,b,c,dye,m,param)
	_tri(a,c,d,dye,m,param)

func _shade(p:Vector3,n:Vector3,dye:Color)->Color:
	var ink:=dye*(.69+.29*n.y-.13*n.x+.08*n.z)
	for light in _amber:
		var ray:=light-p
		var energy:=maxf(.0,1.-ray.length_squared()*.065)
		ink+=Color(.56,.23,.04)*energy*energy*(.2+.8*maxf(0.,ray.normalized().dot(n)))
	return ink

# Cuboids, struts and banded drums share a single opaque mesh.
func _box(p:Vector3,size:Vector3,ink:String,frame:=Basis.IDENTITY,m:=ROCK,param:=0.):
	var half:=frame.scaled_local(size*.5)
	var dye:=Color(ink)
	for i in 3:
		var a:=half[(i+1)%3]
		var b:=half[(i+2)%3]
		for s:float in [-1.,1.]:
			var o:=p+half[i]*s
			var c:=_shade(o,frame[i]*s,dye) if m<=TIMBER else dye
			_quad(o+a+b,o+a-b,o-a-b,o-a+b,c,m,param)

func _beam(a:Vector3,b:Vector3,w:float,h:float,ink:String,m:=ROCK,param:=0.):
	var ray:=a.direction_to(b)
	var side:=ray.cross(U if absf(ray.y)<.95 else Z).normalized()
	_box((a+b)*.5,Vector3(a.distance_to(b),h,w),ink,Basis(ray,side.cross(ray),side),m,param)

func _pipe(a:Vector3,b:Vector3,r:float,ink:String,ratio:=1.,n:=8,m:=ROCK):
	var dir:=a.direction_to(b)
	var tangent:=dir.cross(U if absf(dir.y)<.95 else Z).normalized()
	var dye:=Color(ink)
	for i in n:
		var left:=tangent.rotated(dir,TAU*(i+.5)/n)
		var right:=tangent.rotated(dir,TAU*(i+1.5)/n)
		var lo:=a+left*r
		var ro:=a+right*r
		var hi:=b+left*r*ratio
		var ri:=b+right*r*ratio
		var c:=_shade((lo+ri)*.5,(left+right).normalized(),dye) if m<=TIMBER else dye
		_quad(lo,ro,ri,hi,c,m)
		_tri(hi,ri,b,_shade(b,dir,dye) if m<=TIMBER else dye,m)
		_tri(ro,lo,a,_shade(a,-dir,dye) if m<=TIMBER else dye,m)

func _spot(p:Vector3,r:float,col:=Color("030915cb"),type:=0.,ratio:=1.):
	for q in [Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(1.,1.),Vector2(-1.,1.),Vector2(-1.,-1.)]:
		_puffs.append(p+Vector3(q.x*r,.012,q.y*r*ratio) if type==0. else p)
		_corners.append(q)
		_kinds.append(Vector2(type,r))
		_tone.append(col)

func _lantern(p:Vector3,support:Vector3):
	_pipe(support,p+U*.306,.026,"292536",1.,5)
	_pipe(p+U*.31,p+U*.19,.105,"744337",2.,6)
	_pipe(p-U*.24,p-U*.18,.206,"614536",.85,6)
	_pipe(p-U*.18,p+U*.18,.162,"ffba48",1.,6,LAMP)
	for i in 4:
		var side:=X.rotated(U,i*PI*.5+.15)
		var edge:=p+side*.163
		_pipe(edge-U*.192,edge+U*.21,.023,"542e24",1.,4)
		_box(p+side*.15,Vector3(.13,.21,.13),"ffec99",Basis.IDENTITY,LAMP,p.x)
	_spot(p,.98,Color("ff8e31bc"),1.)

func _tracks():
	for i in 26:
		var t:=-7.97+i*.638
		if i in [2,3,5,20]: continue
		var w:=.98+_rng.randf_range(-.069,.069)
		var shift:=.28 if i==1 else _rng.randf_range(-.075,.075)
		var base:=_rail(t)+U*.028
		_beam(base-LATERAL*w,base+LATERAL*w+AXIS*shift,.225,.072,WOOD[i%5],TIMBER)
		for k:float in [-1.,1.]:
			var plate:=base+LATERAL*GAUGE*k+U*.042
			_box(plate,Vector3(.158,.021,.25),IRON,TRACK)
			_box(plate+LATERAL*.097*k+U*.017,Vector3(.057,.037,.052),"b27842",TRACK)
	for s:float in [-1.,1.]:
		for rail in [[-8.16,-7.25,-.19],[-6.78,-.77,.0],[-.72,3.21,0.],[3.25,6.8,0.],[6.89,8.15,.0]]:
			var a:=_rail(rail[0],s*(GAUGE+rail[2]))+U*.09
			var b:=_rail(rail[1],s*GAUGE)+U*.09
			_beam(a,b,.087,.054,"625059")
			_beam(a+U*.034,b+U*.034,.096,.019,"7f8390")
	for i in 85:
		var p:=_rail(_rng.randf_range(-8.,8.),_rng.randf_range(-1.31,1.31))
		if absf(p.dot(LATERAL)+1.99*LATERAL.z)<.72: continue
		var f:=_rng.randf_range(.061,.23)
		_box(p,Vector3(f,f*.56,f*.88),"3f3a56",Basis(U,i*.88))

func _timbers():
	for j in GATES.size():
		var t:float=GATES[j]
		for s:float in [-1.,1.]:
			var foot:=_rail(t,s*1.73)
			_spot(foot,1.15)
			_box(foot+U*.163,Vector3(.63,.36,.58),"444058",TRACK)
			_box(foot+U*2.1,Vector3(.38,3.58,.43),"955538",TRACK,TIMBER)
			for h in [.47,.79,3.12,3.74]:
				_box(foot+U*h,Vector3(.424,.139,.47),IRON,TRACK)
				_box(foot+U*h+LATERAL*.25,Vector3(.067,.065,.042),BRASS,TRACK)
			_beam(foot+U*2.55,foot+U*3.72-LATERAL*s*1.16,.29,.28,"bd7544",TIMBER)
			if j==0:
				var end:=_rail(GATES[1],s*1.73)
				_beam(foot+U*3.7,end+U*3.7,.285,.273,"6b4340",TIMBER)
				_beam(foot+U*2.74,end+U*3.78,.22,.22,"694238",TIMBER)
		var apex:=_rail(t)+U*3.94
		_box(apex,Vector3(.54,.4,4.37),"af6c43",TRACK,TIMBER)
		for s:float in [-1.,1.]:
			_box(apex+LATERAL*1.73*s,Vector3(.562,.43,.257),"503e42",TRACK)
			_box(apex+LATERAL*1.73*s-AXIS*.302,Vector3(.085,.088,.091),BRASS,TRACK)
		var cable:=_rail(t-.145,.23 if j==0 else -1.14)
		_lantern(cable+U*2.8,cable+U*3.87)
	# The roof is only partly planked so the approach remains visible.
	for k in [0,1,2,4,5,6]:
		var base:=_rail(3.3+.55*k)+U*4.191
		var length:float=[2.14,2.19,.23,0.,-.86,1.95,2.25][k]
		_beam(base-LATERAL*2.1,base+LATERAL*length,.5,.114,WOOD[k%5],TIMBER)
		for s:float in [-1.,1.]:
			if length>s*1.72:_box(base+LATERAL*s*1.74+U*.064,Vector3(.062,.022,.062),"4b4247",TRACK)
	for end in [[2.08,1.91,.69],[2.27,1.85,1.27],[4.13,1.94,.98],[4.35,2.18,.57]]:
		var base:=_rail(3.3+.55*end[0])+U*4.195
		_beam(base+LATERAL*end[1],base+LATERAL*end[2]-.12*U,.16,.11,"915844",TIMBER)
	# Broken siding has fallen flush with the floor behind the last columns.
	for k in [-1.,1.]:
		var p:=_rail(6.95,k*1.73)
		for j in 3:
			var start:Vector3=p+U*.046-LATERAL*(.22*j*k)
			var end:Vector3=start+AXIS*(1.08-.16*j)+LATERAL*(.19-.14*j)
			_beam(start,end,.18,.08,WOOD[j],TIMBER)

func _ore(base:Vector3,tip:Vector3,r:float,m:=GEM,f:=0.):
	var shoulder:=tip.lerp(base,.31)
	var shades:=["5045aa","8264ec","a381ff","493ba1","6859da"]
	for i in 5:
		var a:=X.rotated(U,i*TAU/5.+.31)*r
		var b:=X.rotated(U,(i+1)*TAU/5.+.31)*r
		var dye:=Color(shades[i])
		_quad(base+a*.74,base+b*.74,shoulder+b,shoulder+a,dye,m,f)
		_tri(shoulder+a,shoulder+b,tip,dye.lerp(Color("ddedff"),.73 if i%2 else .35),m,f)

func _cart():
	var p:=_rail(CART)
	_spot(p,2.01)
	for side:float in [-1.,1.]:
		var axle:=p+AXIS*side*.64+U*.4
		_pipe(axle-LATERAL*.79,axle+LATERAL*.79,.079,"2b2534")
		for k:float in [-1.,1.]:
			var q:=axle+LATERAL*GAUGE*k
			var v:=LATERAL*k
			_pipe(q-v*.073,q+v*.061,.29,"2c2734",1.,10)
			_pipe(q+v*.061,q+v*.08,.224,"81533d",1.,10)
			_pipe(q+v*.08,q+v*.088,.181,"352732",1.,10)
			_pipe(q+v*.081,q+v*.14,.09,BRASS)
	_box(p+U*.655,Vector3(2.07,.174,1.26),"70483d",TRACK,TIMBER)
	for row in 4:
		var f:=row/3.
		_box(p+U*(.826+.177*row),Vector3(1.85+.36*f,.168,1.16+.20*f),["54404a","5c4651","655363","736573"][row],TRACK)
	for y in [.78,1.48]:
		var size:=Vector3(2.02,.12,1.24) if y<1. else Vector3(2.33,.125,1.48)
		_box(p+U*y,size,"353348",TRACK)
		_box(p+U*(y+.055),size*Vector3(1.012,.2,1.01),"bd9270",TRACK)
	for s:float in [-1.,1.]:
		for k:float in [-1.,1.]:
			var corner:=p+AXIS*.84*k+LATERAL*.58*s
			var top:=p+AXIS*.93*k+LATERAL*.695*s
			_beam(corner+U*.79,top+U*1.46,.11,.097,"aa6e4b")
			for t in [.23,.77]:
				_box(corner.lerp(top,t)+U*(.79+.67*t)+LATERAL*s*.059,Vector3.ONE*.079,"edba72",TRACK)
	_box(p+U*1.554,Vector3(2.12,.02,1.29),"251f33",TRACK)
	for j in 24:
		var point:=p+U*1.5+AXIS*_rng.randf_range(-.9,.9)+LATERAL*_rng.randf_range(-.41,.41)
		_box(point,Vector3(.46,.49,.34),"494461",Basis.from_euler(Vector3(j*.15,j*.62,.3)))
	for j in 14:
		var a:=j/13.-.5
		var point:=p+U*1.5+AXIS*(a*1.63)+LATERAL*.33*cos(j*3.)
		var top:=point+U*(.74+.42*sin(j*1.62))+AXIS*(a*.67)
		_ore(point,top,.163+.068*cos(j*2.))
	_spot(p+U*1.99,1.34,Color("7951ff87"),2.)

func _crate(p:Vector3):
	_spot(p,1.32)
	for i in 5:
		_box(p+U*(.11+i*.206),Vector3(1.,.195,1.),WOOD[4-i],Basis.IDENTITY,TIMBER)
	for s:float in [-1.,1.]:
		for t:float in [-1.,1.]:
			_box(p+Z*.47*s+X*.47*t+U*.52,Vector3(.132,1.04,.134),"bb7147",Basis.IDENTITY,TIMBER)
		_beam(p-X*.49+Z*.51*s+U*.1,p+X*.49+Z*.51*s+U*.94,.089,.134,"cc8957",TIMBER)
	for h in [.087,.97]:
		_box(p+U*h,Vector3(1.088,.127,1.08),"494253")
		for s:float in [-1.,1.]:
			_box(p+Z*.553+U*h+X*.476*s,Vector3.ONE*.059,BRASS)

func _stockpile():
	var p:=WINCH
	_spot(p,1.45)
	_box(p+U*1.57,Vector3(.305,3.21,.31),"824b35",Basis.IDENTITY,TIMBER)
	_box(p+U*3.09,Vector3(1.65,.24,.32),"895438",Basis.IDENTITY,TIMBER)
	_beam(p+U*2.24,p+U*3.05-X*.68,.15,.18,"7b443f",TIMBER)
	_lantern(p+U*2.27+X*.44,p+U*3.02+X*.44)
	_crate(p+X*1.2+Z*.2)
	var barrel:=p-X*1.12+Z*.71
	_spot(barrel,1.22)
	_pipe(barrel,barrel+U*.64,.45,"905331",1.13,10,TIMBER)
	_pipe(barrel+U*.64,barrel+U*1.34,.51,"8c5436",.88,10,TIMBER)
	for h in [.12,.43,1.03,1.27]:
		_pipe(barrel+U*h,barrel+U*(h+.075),.52-absf(h-.67)*.087,IRON,1.,10)
	# A pick rests against the crate, with a forged tip and blunt poll.
	var grip:=p+X*1.63+Z*.91
	var head:=grip-X*.69+U*1.52-Z*.16
	_beam(grip,head,.087,.095,"d39861",TIMBER)
	_beam(head-X*.38-U*.15,head+X*.35+U*.18,.15,.15,"8891a4")
	_beam(head-X*.38-U*.15,head-X*.67-U*.42,.081,.086,"c7ced3")
	_beam(head+X*.35+U*.18,head+X*.54+U*.19,.15,.13,"b5b3b7")
	_box(head,Vector3(.21,.26,.19),"60443b",Basis(Z,.36))
	_spot(BRAKE,1.13)
	_box(BRAKE+U*1.07,Vector3(.22,2.22,.22),"77483a",Basis.IDENTITY,TIMBER)
	_box(BRAKE+U*2.11+X*.27,Vector3(1.06,.16,.22),"b77948",Basis.IDENTITY,TIMBER)
	_lantern(BRAKE+U*1.53+X*.55,BRAKE+U*2.05+X*.55)
	for i in 12:
		var q:=p-X*.48+Z*(.31+.6*sin(i*1.5))+X*(.47*cos(i*2.5))
		_ore(q,q+U*(.23+absf(sin(i*.825))*.63)+X*.26*cos(i),.15)

func _mine():
	_amber=PackedVector3Array([_rail(GATES[0],.23)+U*2.8,_rail(GATES[1],-1.14)+U*2.8,
		WINCH+U*2.27+X*.44,BRAKE+U*1.53+X*.55])
	_tracks()
	_timbers()
	_cart()
	_stockpile()

func _unit(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func _sector(p:Vector3,angle:float,arc:float,r0:float,r1:float,h:float,ink:String,m:=ROCK):
	var a:=_unit(angle-arc*.5)
	var b:=_unit(angle+arc*.5)
	var top:=p+U*h
	var c:=Color(ink)
	_quad(top+a*r0,top+a*r1,top+b*r1,top+b*r0,c,m)
	if h>.035:
		_quad(top+a*r1,top+b*r1,p+b*r1,p+a*r1,c*.49)
		_quad(top+a*r0,top+a*r1,p+a*r1,p+a*r0,c*.69)
		_quad(top+b*r0,top+b*r1,p+b*r1,p+b*r0,c*.42)

func _plinth():
	var p:=HEART
	_spot(p,3.61)
	_pipe(p,p+U*.11,2.82,"272645",1.,24)
	for i in 24:
		var angle:=i*TAU/24.
		var n:=_unit(angle)
		var tangent:=n.cross(U)
		var half:=i%3==0
		_sector(p+U*.09,angle,.252,1.69,2.74,.061,"45497a" if half else "373962")
		_sector(p+U*.15,angle,.253,2.56,2.66,.008,"9a7ebd")
		_sector(p+U*.15,angle,.236,1.97,2.,.011,"8886fa",RUNE)
		var w:=p+n*2.29+U*.167
		if half:
			for s:float in [-1.,1.]:
				_beam(w+n*.21,w+tangent*.163*s,.049,.018,"9cceff",RUNE)
				_beam(w-n*.21,w+tangent*.163*s,.049,.018,"9cceff",RUNE)
		else:
			_beam(w-n*.12,w+n*.12,.064,.023,"9880b0")
	for row in [[.08,.32,1.92,"292341"],[.32,.41,1.88,"796b98"],[.41,.46,1.72,"6d5ee3"],
			[.46,.78,1.67,"443663"],[.78,.93,1.73,"625687"],[.93,1.,1.69,"9f92cd"],
			[1.,1.04,1.59,"292350"],[1.04,1.056,1.14,"726dff"],[1.056,1.08,.73,"becbff"]]:
		_pipe(p+U*row[0],p+U*row[1],row[2],row[3],1.,12,RUNE if row[0]>.99 or row[0]==.41 else ROCK)
	for i in 12:
		var angle:=TAU*i/12.
		var a:=_unit(angle)
		var t:=a.cross(U)
		var w:=p+a*1.614+U*.62
		for side:float in [-1.,1.]:
			_beam(w+U*.135,w+t*.14*side,.049,.044,"cfb2ff",RUNE)
			_beam(w-U*.135,w+t*.14*side,.049,.044,"8d6bde",RUNE)

# Split the low-poly shell into dark outer faces and thin inner facets.
func _petal(angle:float,h:float,w:float,flare:float):
	var dir:=_unit(angle)
	var t:=dir.cross(U)
	var root:=HEART+dir*1.22+U*.87
	var shoulder:=HEART+dir*(1.42+flare*.71)+U*(.96+h*.55)
	var peak:=HEART+dir*(1.5+flare)+U*(.96+h)
	var collar:=root-dir*.46
	for s:float in [-1.,1.]:
		var toe:=root+t*w*.62*s
		var wing:=shoulder+t*w*s
		var ridge:=shoulder+dir*.37
		var edge:=shoulder-dir*.37
		var tint:=Color("3c3795") if s>0 else Color("5a4aca")
		_tri(toe,root,ridge,tint*.64,GEM)
		_tri(toe,ridge,wing,tint,GEM)
		_tri(ridge,peak,wing,tint.lightened(.23),GEM)
		_tri(toe,wing,edge,Color("9783fa") if s>0 else Color("735be0"),GEM)
		_tri(toe,edge,collar,Color("594eb8"),GEM)
		_tri(wing,peak,edge,Color("dac5ff") if s>0 else Color("aaa2ff"),GEM)
		_beam(wing,peak,.036,.036,"afa4fc",RUNE)
		_beam(wing,wing.lerp(toe,.79),.042,.036,"9583eb",RUNE)

func _geode():
	var base:=HEART+U*1.68
	var tip:=HEART+U*5.51
	var center:=HEART+U*3.83
	# Different crown and pavilion cuts let the seams turn through the glow.
	for i in 8:
		var a:=_unit(i*TAU/8.)
		var b:=_unit((i+1)*TAU/8.)
		var c:=_unit((i+.5)*TAU/8.)
		var peak:=center+U*.36+c*1.025
		var p:=center+a*1.117-U*.09
		var q:=center+b*1.117-U*.09
		var n:=center+U*.36+_unit((i+1.5)*TAU/8.)*1.025
		var r:=center-U*1.04+c*.68
		var s:=center-U*1.04+_unit((i+1.5)*TAU/8.)*.68
		_tri(peak,n,tip,Color(["eadfff","a99cff","bfeaff","a68afd"][i%4]),CORE)
		_tri(peak,n,q,Color("8576ff") if i%2 else Color("bdb4ff"),CORE)
		_tri(p,q,peak,Color("c5dbfe") if i%2 else Color("abfaff"),CORE)
		_tri(p,q,r,Color("505cfa") if i%2 else Color("8661ff"),CORE)
		_tri(r,q,s,Color("8a92ff") if i%2 else Color("554ada"),CORE)
		_tri(r,s,base,Color("5c44db") if i%2 else Color("8a69fb"),CORE)
		_beam(peak,tip,.03,.035,"e6fbff",CORE)
		_beam(p,q,.031,.041,"f6faff",CORE)
		_beam(r,base,.03,.033,"c0abff",CORE)
		if i%2==0: _beam(r,q,.041,.038,"e6eaff",CORE)
	for i in 22:
		var dir:=_unit(i*2.394)
		var p:=HEART+dir*(1.62+.72*sin(i*2.1)*sin(i*2.1))+U*(3.19+.97*sin(i*1.67))
		var h:=.075+.188*absf(sin(i*.81))
		var a:=p+U*h+dir*.057
		var b:=p-U*h-dir*.057
		for j in 4:
			var c:=p+_unit(j*PI*.5)*h*.46
			var d:=p+_unit((j+1)*PI*.5)*h*.46
			_tri(a,c,d,Color("d9edff") if j%2 else Color("a791fa"),CHIP,i)
			_tri(b,c,d,Color("9268ed") if j%2 else Color("7657c5"),CHIP,i)
	_spot(center+Z*.97,2.46,Color("8466ff9c"),2.)
	_spot(HEART+U*1.47,1.6,Color("8f94ffab"),2.)

func _line(a:Vector3,b:Vector3,w:float,phase:float):
	var side:=a.direction_to(b).cross(U)
	for row in [[.009,1.94,"141534",ROCK],[.014,1.12,"534497",ROCK],[.021,.46,"9d96fb",VEIN]]:
		var l:Vector3=a+U*row[0]
		var r:Vector3=b+U*row[0]
		var v:Vector3=side*(w*row[1])
		_quad(l+v,l-v,r-v,r+v,Color(row[2]),row[3],phase)

func _veins():
	for j in 3:
		var n:=_unit([.42,1.845,2.67][j])
		var t:=n.cross(U)
		var length:=12.45 if j==1 else 9.28
		var steps:=13 if j==1 else 9
		var a:=HEART+n*2.72
		for k in steps:
			var f:=float(k+1)/steps
			var b:=HEART+n*lerpf(2.72,length,f)+t*_rng.randf_range(-.28,.28)
			var w:=lerpf(.131,.042,f)
			var delay:=f*6.+j*4.
			_line(a,b,w,delay)
			if k%3==1:
				var dir:=n*.38+t*(1. if ((k+j)%2) else -1.)
				var end:=b+dir*.76
				_line(b,end,w*.62,delay+.1)
				_line(end,end+dir*.42+n*.36,w*.4,delay+.32)
			if k%4==2:
				_box(b+U*.036,Vector3(.27,.042,.27),"59429c",Basis(U,.71))
				_box(b+U*.065,Vector3(.142,.028,.142),"bdb5fa",Basis(U,.71),VEIN,delay)
			a=b.lerp(a,-.024 if k%3 else -.12)

func _heart():
	_plinth()
	_veins()
	for i in 10:
		var angle:=i*TAU/10.-.14
		var h:=1.81-1.19*sin(angle)+.58*cos(3.*angle+.81)
		_petal(angle,h,.47,.57+.24*cos(i*2.1))
	_geode()
