extends RefCounted
## The gate retains all original solids. The mask and suspension chains
## use the same anchors in the four shared castings libraries.
const Ink := preload("res://scripts/world/ember/gate.gdshader")
const Masonry := preload("res://scripts/world/masonry.gd")
const STONE := Color("695249")
const DARK := Color("2a2024")
const BRASS := Color("996945")
const IRON := Color("493739")
const VERDIGRIS := Color("716451")
const CORE := Color("ff6b09")
const FIRE := Color("ffcc41")
const X := Vector3.RIGHT
const Y := Vector3.UP
const F := Vector3.FORWARD
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()

func build(parent:Node3D, tier:int) -> ShaderMaterial:
	var physics := Masonry.new(parent)
	physics.solid(Vector3(0,3.10,9.02),Vector3(4.5,6.44,.92))
	_deck()
	_arch()
	for side in [-1.,1.]:
		physics.solid(Vector3(side*2.8,2.45,8.95),Vector3(1.2,5.1,1.56))
		physics.solid(Vector3(side*2.2,.24,2.8),Vector3(.86,.60,.89))
		_pier(side)
	_votive_wall()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _c
	arrays[Mesh.ARRAY_INDEX] = _i
	var ink := ShaderMaterial.new()
	ink.shader = Ink
	ink.set_shader_parameter("fine",tier>0)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,ink)
	var gate := MeshInstance3D.new()
	gate.mesh = mesh
	gate.name = "EmberDrawbridge"
	gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gate)
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	return ink

# Polygons are convex. The normal hint points outwards regardless of mirroring.
func _face(p:PackedVector3Array, hint:Vector3, tone:Color, polish:float):
	var n := (p[1]-p[0]).cross(p[2]-p[0]).normalized()
	if n.dot(hint)<0.: n = -n
	var first := _v.size()
	tone.a = polish
	_v.append_array(p)
	for j in p.size():
		_n.append(n)
		_c.append(tone)
		if j>=2:
			_i.append(first)
			_i.append(first+j-1)
			_i.append(first+j)

func _map(p:Vector2,z:float,deck:bool)->Vector3:
	return Vector3(p.x,-z,p.y) if deck else Vector3(p.x,p.y,z)

# A shaped prism with a chamfer on the exposed face. For deck pieces the
# same drawing plane lies flat and its negative depth becomes height.
func _cut(poly:PackedVector2Array,z:float,depth:float,tone:Color,rim:=.04,polish:=0.,deck:=false):
	var mid := Vector2.ZERO
	var span := Rect2(poly[0],Vector2.ZERO)
	for p in poly:
		mid += p
		span = span.expand(p)
	mid /= poly.size()
	var inner := PackedVector3Array()
	var outer := PackedVector3Array()
	var base := PackedVector3Array()
	var shrink := Vector2.ONE - (Vector2.ONE*rim*2./span.size).min(Vector2(.67,.67))
	var dir := Y if deck else F
	for p in poly:
		inner.append(_map(mid+(p-mid)*shrink,z,deck))
		outer.append(_map(p,z+rim*.78,deck))
		base.append(_map(p,z+depth,deck))
	_face(inner,dir,tone,polish)
	for j in poly.size():
		var k := (j+1)%poly.size()
		var out := (outer[j]+outer[k])*.5-_map(mid,z+rim*.78,deck)
		if rim>0.:
			_face([inner[j],inner[k],outer[k],outer[j]],out.normalized()+dir,tone*1.22,polish)
		_face([outer[j],outer[k],base[k],base[j]],out,tone*.8,polish)
	_face(base,-dir,tone*.74,polish)

func _block(x:float,y:float,w:float,h:float,z:float,d:float,color:Color,r:=.04,spec:=0.,deck:=false):
	var p := Vector2(x-w*.5,y-h*.5)
	var wv := Vector2(w,0)
	var hv := Vector2(0,h)
	_cut([p,p+wv,p+wv+hv,p+hv],z,d,color,r,spec,deck)

func _pin(x:float,y:float,z:float,r:float,mat:=BRASS,deck:=false):
	var points := PackedVector2Array()
	for k in 6:
		points.append(Vector2(x,y)+Vector2.from_angle(k*TAU/6.)*r)
	_cut(points,z,r,mat,r*.42,.54,deck)

func _deck():
	_block(0,5.90,5.,5.82,-.033,.41,DARK,.05,.05,true)
	for row in 6:
		var strips := 3+row%2
		var w := 4.36/strips
		for k in strips:
			var tone := STONE*(1.+.13*sin(float(row*5+k)*7.7))
			_block(-2.18+w*(k+.5),3.48+.96*row,w-.018,.938,-.055,.12,tone,.037,.03,true)
	for side in [-1.,1.]:
		for k in 3:
			_block(side*2.33,3.97+1.92*k,.35,1.91,-.066,.2,IRON,.045,.37,true)
			_pin(side*2.32,3.34+1.92*k,-.079,.067,BRASS,true)
		_block(side*2.2,2.8,.95,.98,-.17,.19,IRON,.07,.31,true)
		_block(side*2.2,2.8,.84,.85,-.38,.24,BRASS,.08,.43,true)
		_block(side*2.2,2.8,.58,.58,-.411,.09,DARK,.033,.29,true)
		_pin(side*2.2,2.8,-.476,.24,IRON,true)

# Different spring lines and crown heights give the three masonry courses
# their characteristic pointed silhouette. Recesses between stones stay dark.
func _arc(side:float,t:float,r:float)->Vector2:
	return Vector2(side*(2.065+r)*(1.-t*(.18+.82*t)),3.2+(2.23+r)*t*(1.29-.29*t))

func _arch():
	_block(0,2.11,4.7,4.36,8.74,.64,DARK)
	for k in 10:
		var x := (k-5)*.431+.008
		var h0 := 5.6-1.98*pow(absf(x)/2.28,1.85)
		var h1 := 5.6-1.98*pow(absf(x+.42)/2.28,1.85)
		_cut([Vector2(x,0),Vector2(x+.414,0),Vector2(x+.414,h1),Vector2(x,h0)],
			8.603,.52,Color("58362a")*(.90+.19*sin(k*4.77)),.026,.05)
	for side:float in [-1.,1.]:
		for k in 7:
			var t := k/7.
			var u := (k+1.)/7.
			_cut([_arc(side,t,-.08),_arc(side,u,-.08),_arc(side,u,1.08),_arc(side,t,1.08)],8.48,1.14,DARK,.013)
			for course in [[-.065,.17,8.295,BRASS],[.21,.53,8.39,IRON],[.54,1.17,8.19,STONE]]:
				var a:float = course[0]
				var b:float = course[1]
				var ink:Color = course[3]*(.93+.18*cos(3.16*k+.8*side))
				_cut([_arc(side,t+.002,a),_arc(side,u-.002,a),_arc(side,u-.002,b),_arc(side,t+.002,b)],
					course[2],1.39,ink,.048,.36 if a<.1 else .064)
		_block(side*2.135,1.65,.29,3.47,8.34,.7,IRON,.04,.34)
		_block(side*1.06,.47,2.10,.33,8.47,.21,IRON,.041,.53)
		_block(side*1.61,2.87,.94,.23,8.49,.21,IRON,.03,.49)
		for k in 4: _pin(side*(.29+.494*k),.47,8.42,.074)
		_pin(side*1.72,2.87,8.43,.058)
	_cut([Vector2(-.32,5.80),Vector2(0,6.03),Vector2(.32,5.8),Vector2(.22,5.39),
		Vector2(-.22,5.39)],8.08,.43,IRON,.051,.28)
	_pin(0,5.68,8.01,.095)

func _pier(s:float):
	var x := 2.8*s
	_block(x,2.20,1.085,4.48,8.25,1.37,STONE,.097)
	_block(x,.28,1.21,.69,8.13,1.56,IRON,.07,.17)
	_block(x,.63,1.16,.17,8.10,1.59,STONE,.04)
	_block(x,1.92,.61,2.37,8.186,.21,DARK,.053,.25)
	_block(x,1.92,.361,2.08,8.16,.12,CORE,.024,1.)
	_block(x,1.93,.16,1.92,8.15,.05,FIRE,.012,1.)
	_block(x,1.93,.45,.15,8.103,.155,IRON,.023,.28)
	_block(x,3.59,1.16,.72,8.12,1.54,IRON,.064,.38)
	_block(x,4.11,1.20,.34,8.04,1.65,STONE,.062)
	_cut([Vector2(x-.60*s,4.23),Vector2(x+.60*s,4.23),Vector2(x+.55*s,4.94),
		Vector2(x-.52*s,5.37)],8.064,1.6,STONE,.078,.06)
	var a := Vector2(x-.39*s,4.38)
	_cut([a,a+Vector2(.79*s,0),a+Vector2(0,.70)],8.018,.14,DARK,.04,.24)
	a += Vector2(.069*s,.062)
	_cut([a,a+Vector2(.58*s,0),a+Vector2(0,.5)],7.997,.106,CORE,.022,1.)
	_cut([a,a+Vector2(.42*s,0),a+Vector2(0,.30)],7.975,.095,FIRE,.02,1.)
	_pin(x,3.59,7.996,.31,BRASS)
	_pin(x,3.59,7.92,.24,DARK)

# Build the eagle in shallow layers. The brow overlaps the luminous socket
# and the two creases of the beak sit in front of the heavy knocker.
func _ring(p:Vector3,a:Vector3,b:Vector3,rx:float,ry:float,wire:float,color:Color,m:int,n:int):
	var side := a.cross(b)
	var prev := PackedVector3Array()
	var prev_centre := Vector3.ZERO
	for i in m+1:
		var t := TAU*i/m
		var centre := p + a*(rx*cos(t))+b*(ry*sin(t))
		var out := (a*(ry*cos(t))+b*(rx*sin(t))).normalized()
		var loop := PackedVector3Array()
		for j in n:
			var u := TAU*j/n
			loop.append(centre+wire*(out*cos(u)+side*sin(u)))
		if i:
			for j in n:
				var k := (j+1)%n
				var normal := prev[j]+loop[k]-centre-prev_centre
				_face([prev[j],prev[k],loop[k],loop[j]],normal,color,.67)
		prev = loop
		prev_centre = centre

func _votive_wall():
	for s:float in [-1.,1.]:
		# Recessed retaining courses leave the projecting mask and two
		# suspension anchors as the only large gold forms on the portal.
		for j in 5:
			if s>0. and j==0:continue
			var x:=s*(4.41+1.86*j)
			if x< -9.6:continue
			var h:=3.98+.63*cos(j*2.+s)
			for row in range(5):
				_block(x,h*(row+.5)/5.,1.84,h/5.-.021,9.77,.67,STONE*(.41+.18*cos(j+row*1.9)),.058,.08)
			_block(x,h,1.93,.23,9.58,.82,IRON,.064,.21)
			_block(x,h*.55,.32,h*.88,9.57,.54,DARK,.042,.1)
			_block(x,h*.55,.109,h*.77,9.531,.18,Color("ae451b"),.018,.95)
			for y in [.22,.81]:_block(x,h*y,.43,.156,9.494,.49,IRON,.038,.38)
		if s>0.:
			# Recessed iron windows below the first chimneys.
			for j in 4:
				var x:=7.57+.793*j
				_block(x,2.33,.58,4.68,8.997,.48,DARK,.035,.15)
				_block(x,2.39,.179,3.73,8.953,.128,Color("fa4308"),.027,.98)
				for y in [.55,1.77,3.89]:
					_block(x,y,.57,.12,8.864,.35,IRON,.021,.31)
			_block(8.76,4.66,3.56,.31,8.894,.61,STONE*.74,.04,.39)
		# Fitted stone hood, projecting crown and iron clevis sockets.
		_cut([Vector2(2.02*s,4.48),Vector2(2.8*s,5.79),Vector2(3.72*s,4.74),
			Vector2(3.73*s,4.25),Vector2(2.18*s,4.08)],7.984,1.58,STONE,.095,.24)
		_cut([Vector2(2.39*s,4.41),Vector2(2.805*s,5.436),Vector2(3.473*s,4.63),
			Vector2(3.39*s,4.43)],7.912,.18,IRON,.068,.31)
		_cut([Vector2(2.653*s,4.607),Vector2(2.861*s,5.102),Vector2(3.229*s,4.656)],
			7.876,.12,CORE,.037,1.)
		_pin(2.8*s,3.59,7.888,.368,IRON)
		_ring(Vector3(2.8*s,3.59,7.832),X,Y,.317,.323,.057,BRASS,14,5)
		# Worn brass straps and a broken length of chain under the gate.
		for y in [1.24,2.36]:
			_block(s*1.13,y,1.77,.147,8.44,.11,IRON,.026,.45)
			for n in 4:_pin(s*(.41+n*.46),y,8.37,.048)
		for j in 5:
			var pos:=Vector3(s*(2.42+j*.183),.07+.02*(j%2),2.54-.139*j)
			_ring(pos,Vector3(s*.8,0.,-.6),Y if j%2 else Vector3(.6,0,s*.8),.174,.092,.038,BRASS,8,4)
