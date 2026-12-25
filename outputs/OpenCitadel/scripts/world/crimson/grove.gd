extends RefCounted
## Painted woodland for the fourth floor. Trunks and tangled walls share full
## meshes. The smaller ground plants are combined into one draw per parcel.
const Pigment := preload("res://scripts/world/crimson/grove.gdshader")
const FORMS := ["maple","veins","lily","fern","stone","leaves","slag","reed","blossom"]
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const BARK := -1.
const WOOD := 0.
const CROWN := 1.
const LITTER := 2.
const VEIN := 3.
const GRASS := 4.

var _material := ShaderMaterial.new()
var _rng := RandomNumberGenerator.new()
var _cache := {}
var _shared := {}
var _vertices := PackedVector3Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _brush := WOOD

func _init():
	_material.shader = Pigment

func tick(seconds:float, player:Vector3):
	_material.set_shader_parameter("elapsed",seconds)
	_material.set_shader_parameter("player",player)

func _rand(a:float,b:float) -> float:
	return _rng.randf_range(a,b)

func _rad(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func _tri(a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,wa:=0.,wb:=0.,wc:=0.):
	_vertices.append(a)
	_vertices.append(b)
	_vertices.append(c)
	_colors.append(ca)
	_colors.append(cb)
	_colors.append(cc)
	_uv.append(Vector2(_brush,wa))
	_uv.append(Vector2(_brush,wb))
	_uv.append(Vector2(_brush,wc))

# Parallel transport of a polygonal section along the branch. Adjacent
# segments share the exact same rim, including on the root's tight bends.
func _wood(line:Array,radii:Array,bark:Color,n:=6):
	var frame := X
	var prev := PackedVector3Array()
	var light := PackedColorArray()
	for k in line.size():
		var tangent:Vector3 = (line[mini(k+1,line.size()-1)] - line[maxi(k-1,0)]).normalized()
		if absf(tangent.dot(frame))>.97: frame = UP if absf(tangent.y)<.9 else Z
		var side := tangent.cross(frame).normalized()
		frame = side.cross(tangent)
		var rim := PackedVector3Array()
		var dyes := PackedColorArray()
		for i in n:
			var a := i*TAU/n
			var dir := frame*cos(a)+side*sin(a)
			rim.append(line[k]+dir*radii[k])
			var face := .77 + .26*dir.x + .41*dir.y - .16*dir.z
			var c := bark * (face * _rand(.82,1.24))
			if k==0: c *= .65
			dyes.append(c)
		if k>0:
			for i in n:
				var j := (i+1)%n
				# Unwrap a single turn across the seam, so grain follows a twisting root.
				var u := float(i)/n if _brush==BARK else 0.
				var v := float(i+1)/n if _brush==BARK else 0.
				_tri(prev[i],prev[j],rim[i],light[i],light[j],dyes[i],u,v,u)
				_tri(rim[i],prev[j],rim[j],dyes[i],light[j],dyes[j],u,v,v)
		prev = rim
		light = dyes

# A folded fan with pointed lobes. Shorter side lobes define the maple
# silhouette even on the ground, where each leaf is only a few pixels wide.
func _leaf(p:Vector3,d:Vector3,w:Vector3,tone:Color,fold:float,wind:float):
	var spine := p+UP*fold+d*.28
	var left := p-d*.15
	var edge := tone*.49
	for v:Vector2 in [Vector2(-.84,-.05),Vector2(-.42,.25),Vector2(-.72,.75),Vector2(-.22,.51),
			Vector2(.02,1.08),Vector2(.21,.49),Vector2(.76,.72),Vector2(.4,.2),
			Vector2(.84,-.08),Vector2(0,-.15)]:
		var pt:Vector3 = p + w*v.x + d*v.y
		var ink := tone * (.77 + .46*v.y + .13*v.x)
		_tri(spine,left,pt,tone*(1.03 if v.x>0. else .82),edge,ink,wind*.6,wind,wind)
		left = pt
		edge = ink

func _bough(center:Vector3,radius:float,tone:Color):
	_brush = CROWN
	# Dark overlapping planes back the brighter individual sprays at the rim.
	var rim := PackedVector3Array()
	for i in 9:
		var ray := _rad(i*TAU/9.)
		rim.append(center + (ray*_rand(.61,.85)+UP*_rand(-.1,.12))*radius)
	for i in 9:
		var edge := rim[i]
		var next := rim[(i+1)%9]
		var top := center + UP*.42*radius
		var c := tone*_rand(.68,1.07)
		_tri(top,edge,next,tone*.86,c*.49,c*.49,.35,.46,.46)
		_tri(center-UP*.27*radius,next,edge,tone*.21,c*.47,c*.47,.12,.46,.46)
		var ray := (edge-center).normalized()
		var width := UP.cross(ray).normalized()
		var step := radius*_rand(.49,.73)
		var sweep := (ray+width*(.31*sin(i*4.6)) - UP*_rand(.16,.62)).normalized()
		_leaf(center.lerp(edge,.72)+UP*.13*radius,sweep*step,
				UP.cross(sweep).normalized()*step*.86,c*_rand(.84,1.39),.048*radius,1.)
		if i%2==0:
			_leaf(center+UP*.43*radius+ray*radius*.18,(ray+width*.43-UP*.32)*radius*.62,
					width*radius*.58,tone*_rand(.91,1.47),.05*radius,.7)
	_brush = BARK

func _maple():
	# Large meshes carry an extra two in UV.y for the camera cutaway.
	_brush = BARK
	var bark := Color("402739")
	var lean := _rad(_rand(0.,TAU))
	var butt := UP*1.37
	var waist := UP*3.46+lean*_rand(.23,.57)
	var fork := UP*5.43 - lean*_rand(.13,.64)
	var peak := UP*_rand(8.3,9.74)+lean*.83
	_wood([-UP*.87,butt,waist,fork,fork.lerp(peak,.49)-lean*.32,peak],
			[1.09,.69,.54,.46,.31,.11],bark,9)
	for k in 7:
		var dir := _rad((k+_rand(-.22,.22))*TAU/7.)
		var tip := dir*_rand(1.48,2.3)
		var bend := UP.cross(dir)*_rand(-.41,.41)
		_wood([waist*.61+dir*.25,dir*.69+UP*.87,tip*.66+bend+UP*.3,tip-UP*.14,tip*1.17-UP*.91],
				[.17,.32,.25,.12,.026],Color("563440"),5)
	var sun := Color("b92a3a")
	var shade := Color("42112a")
	for b in 7:
		var dir := _rad(b*2.4+_rand(-.23,.23))
		var lateral := UP.cross(dir)*_rand(.68,1.24)
		var y := (b+.26)/7.
		var start := waist.lerp(fork,y*1.42)
		var elbow := start+dir*_rand(.92,1.43)+UP*1.21
		var knuckle := elbow+dir*_rand(.83,1.36)+UP*.24-lateral*.33
		var end := knuckle+dir*.78+UP*_rand(.43,1.19)
		var twig := knuckle+lateral*1.39+UP*_rand(.87,1.71)
		_wood([start,elbow,knuckle,end],[.29,.21,.14,.042],bark,5)
		_wood([elbow,knuckle.lerp(twig,.48),twig],[.113,.077,.026],bark,4)
		var tone := shade.lerp(sun,clampf(y*.76+.17*dir.x+_rand(-.08,.21),0.,1.))
		_bough(end,_rand(1.38,2.05),tone)
		_bough(twig,_rand(1.47,2.04),tone*1.08)
	_bough(peak,2.48,sun)
	_bough(peak-lean*1.52-UP*.43,2.15,Color("8c1c38"))
	for i in _uv.size():
		_uv[i].y += 2.

# An asymmetric pocket is stitched between broad bands of root. Its inner
# walls catch light near the opening while the vein below glows from within.
func _pocket(at:Vector3,width:float,h:float,lip:Color):
	var skin := PackedVector3Array()
	var well := PackedVector3Array()
	var axis := X*width
	var upright := UP*h+X*h*.49-Z*h*.5
	var back := at-Z*.19-UP*.125
	for i in 9:
		var angle := i*TAU/9.
		var ray := (axis*cos(angle)+upright*sin(angle))*_rand(.85,1.05)
		skin.append(at+ray+Z*_rand(.015,.14))
		well.append(at+ray*.72-Z*.045)
	for i in 9:
		var j := (i+1)%9
		var a := skin[i]
		var b := skin[j]
		var c := well[i]
		var d := well[j]
		var col := lip*(.82+sin(i*TAU/9.)*.32)
		var dark := Color("260b21")
		var mid := Color("72152b")
		_tri(a,b,c,col,col,dark)
		_tri(c,b,d,dark,col,dark)
		_tri(c,d,back,dark,dark,mid*1.38,.08,.08,1.)
		var outside := at+(a-at)*1.34-Z*.26
		var flank := at+(b-at)*1.34-Z*.26
		_tri(a,outside,flank,col,lip*.58,lip*.66)
		_tri(a,flank,b,col,lip*.64,col)
	var phase := _rng.randi_range(0,2)
	for i in _rng.randi_range(2,3):
		var to := well[i*3+phase]
		var mid := back.lerp(to,.5)+Z*.07+X*_rand(-.1,.1)
		_wood([back+Z*.05,mid,to],[.031,.016,.004],Color("a02737"),3)

func _veins():
	_brush = BARK
	var start := _vertices.size()
	var deep := Color("38152a")
	_wood([-UP*.59-Z*.39,X*.35+UP*.68-Z*.32,X*.55+UP*1.86-Z*.36,X*1.22+UP*2.68-Z*.34],
			[1.58,1.43,.94,.43],deep,8)
	for k in 7:
		var base := X*(k*.7-2.37)
		var knuckle := base*.9+UP*.88+Z*.16
		var top := X*(.52+k*.19)+UP*(2.13+k*.15)-Z*.18
		_wood([base-UP*.47+Z*.67,base+UP*.11+Z*.42,knuckle,knuckle.lerp(top,.52)+Z*.31,top,top+X*.49],
				[.32,.46,.46,.52,.25,.02],Color("562033"),6)
	for i in range(start,_vertices.size()): _vertices[i] -= Z*.53
	_brush = VEIN
	for j in 3:
		for k in 4-j:
			var x := -1.68+j*.87+k*1.12+_rand(-.16,.16)
			var y := .41+j*.88+_rand(-.14,.12)
			var z := 1.12-j*.39-.076*absf(x)
			_pocket(Vector3(x,y,z),_rand(.36,.76),_rand(.25,.68),Color("652039")*_rand(.82,1.12))
	_brush = BARK
	for k in 4:
		var low := X*(-2.1+1.15*k)+Z*.8
		var high := low*.48+X*1.49+UP*2.86
		_wood([low-UP*.36,low+UP*.46+X*.17,low.lerp(high,.48)+Z*.18,high],
				[.19,.14,.096,.024],Color("632339"),5)

func _fern():
	_brush = GRASS
	var red := _rng.randf()>.43
	var bottom := Color("251629") if red else Color("1e2233")
	var tip := Color("ad3859") if red else Color("677955")
	for i in 12:
		var dir := _rad(i*2.4)
		var len := _rand(.39,.87)
		var root := dir*_rand(.025,.11)-UP*.07
		var reach := _rand(.22,.99)
		var bend := root+UP*len*.77+dir*len*reach*.48
		var end := root+UP*len*(1.35-.81*reach)+dir*len*reach
		var wing := UP.cross(dir)*len*_rand(.12,.21)
		var shade := tip*_rand(.69,1.03)
		var ridge := bend+UP*.034
		var mid := bottom.lerp(shade,.63)
		_tri(root,bend-wing,ridge,bottom,mid,shade,.0,.48,.48)
		_tri(root,ridge,bend+wing,bottom,mid,mid*.74,.0,.48,.48)
		_tri(ridge,bend-wing,end,shade,mid,shade,.48,.48,1.)
		_tri(bend+wing,ridge,end,mid*.6,mid,shade*.79,.48,.48,1.)

func _lily():
	_fern()
	# Recurved petals and bright outward curling stamens of Lycoris.
	for k in 3:
		var root := _rad(k*TAU/3.)*_rand(.19,.28)
		var head := root*1.48+UP*(1.04-k*.17)
		_brush = WOOD
		_wood([root*.41-UP*.06,head],[.03,.017],Color("83834a"),3)
		for i in 6:
			var dir := _rad(i*TAU/6.+k)
			var h := _rand(.19,.265)*(1.-.1*k)
			var side := UP.cross(dir)
			var end := head+dir*h*1.56+UP*.036
			var knee := head+dir*h+UP*h*.79
			var wing := (side*.26+UP*.13)*h
			var red := Color("bb1031")
			var lit := Color("fe4839")
			_tri(head,knee-wing,knee+wing,red,lit,red)
			_tri(knee-wing,end,knee+wing,lit,red,red)
			# The stamens dip, then curl back towards the light.
			var hook := head+dir*h*1.69-UP*h*.44
			var spike := hook+dir*h*.55+UP*h*1.18
			var edge := side*.014+UP*.015
			_tri(head,hook-edge,hook+edge,red,lit,lit)
			_tri(hook-edge,spike-side*.012,hook+edge,lit,lit,lit)
			_tri(hook+edge,spike-side*.012,spike+side*.012,lit,lit,lit)
			_tri(spike-X*.033,spike+X*.035,spike+UP*.062,lit,lit,Color("ffd077"))

func _stone():
	for i in 4:
		var at := _rad(i*1.57)*(.1 if i==0 else .32)
		var r := .365 if i==0 else _rand(.135,.235)
		var top := at+UP*r*_rand(.61,.99)+_rad(i+1.)*r*.23
		var moss := Color("676544") if i==2 else Color("615671")
		var edge := PackedVector3Array()
		for k in 5:
			edge.append(_rad((k+_rand(-.14,.14))*TAU/5.+i)*r*_rand(.84,1.18))
		for k in 5:
			var a := edge[k]
			var b := edge[(k+1)%5]
			var face := Color("433550")*_rand(.68,1.13)
			var base := at-UP*.13
			var left := top+a*.68+UP*a.x*.37
			var right := top+b*.68+UP*b.x*.37
			_tri(base+a,base+b,left,face*.29,face*.28,face)
			_tri(base+b,right,left,face*.29,face,face)
			_tri(left,right,top+UP*.037,moss*.85,moss,moss*1.19)

func _leaves():
	_brush = LITTER
	var count := _rng.randi_range(2,4)
	for i in count:
		var dir := _rad(_rand(0.,TAU))
		var p := _rad(i*2.4)*_rand(.23,.34)+UP*(.013+i*.007)
		var r := _rand(.19,.29) if i else _rand(.33,.39)
		var red := Color("e6383e") if i==0 else Color("bb213a")*_rand(.6,1.07)
		_leaf(p-dir*r*.34,dir*r,UP.cross(dir)*r,red,.019,0.)

func _sedge():
	_brush=GRASS
	for i in 10:
		var dir:=_rad(i*2.4)
		var low:=dir*_rand(.03,.31)
		var width:=UP.cross(dir)*.069
		var h:=_rand(.46,1.18)
		var knot:=low+UP*h*.64+dir*.14
		var dusk:=Color("173444")
		var cold:=Color("529895")
		var tip:=knot+UP*h*.36+dir*.26
		_tri(low-width,knot-width*.46,low+width,dusk,cold,dusk,0.,.37,0.)
		_tri(low+width,knot-width*.46,knot+width*.46,dusk,cold,cold,0.,.37,.37)
		_tri(knot-width*.46,tip,knot+width*.46,cold,Color("a1cab0"),cold,.37,1.,.37)
		if i%4==1:
			var seed:=tip+UP*.22
			_tri(tip-width,seed,tip+width,Color("a68765"),Color("fee3ac"),Color("dfb887"),1.,1.,1.)

func _slag():
	_stone()
	for j in _colors.size():
		_colors[j]=_colors[j]*Color(.81,.71,.74)
	for j in 4:
		var p:=_rad(j*2.2)*.32+UP*_rand(.085,.24)
		_tri(p-X*.116,p+UP*.047+X*.11,p+Z*.15,Color("dc3520"),Color("ffad44"),Color("ab301d"))

func _flowers():
	# Smaller heads and finer, lighter stamens than the court lilies.
	_brush=GRASS
	for k in 5:
		var base:=_rad(k*2.4)*_rand(.13,.51)
		var p:=base*1.08+UP*_rand(.43,.93)
		var red:=Color("d0183e") if k!=2 else Color("fc543b")
		var tip:=Color("ff7860") if k!=3 else Color("ffbd7a")
		var root:=Color("304438")
		_tri(base-X*.021,p,base+X*.021,root,Color("a48242"),root,0.,1.,0.)
		for j in 6:
			var dir:=_rad(j*PI/3.+k)
			var side:=UP.cross(dir)
			var bud:=p+dir*.149+UP*.152
			var edge:=bud+dir*.088-UP*.11
			_tri(p,bud-side*.071,bud+side*.071,red,tip,red,1.,1.,1.)
			_tri(bud-side*.071,edge,bud+side*.071,tip,red,red,1.,1.,1.)
			_tri(p-side*.016,p+dir*.32+UP*.22,p+side*.016,red,tip,tip,1.,1.,1.)

func _form(key:int) -> Array:
	if _cache.has(key): return _cache[key]
	_rng.seed = 47713+key
	_vertices = PackedVector3Array()
	_colors = PackedColorArray()
	_uv = PackedVector2Array()
	_brush = WOOD
	match key>>2:
		0: _maple()
		1: _veins()
		2: _lily()
		3: _fern()
		4: _stone()
		5: _leaves()
		6: _slag()
		7: _sedge()
		8: _flowers()
	_cache[key] = [_vertices,_colors,_uv]
	return _cache[key]

func _mesh(data:Array) -> ArrayMesh:
	var buffers := []
	buffers.resize(Mesh.ARRAY_MAX)
	buffers[Mesh.ARRAY_VERTEX] = data[0]
	buffers[Mesh.ARRAY_COLOR] = data[1]
	buffers[Mesh.ARRAY_TEX_UV] = data[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buffers)
	mesh.surface_set_material(0,_material)
	return mesh

func build(node:Node3D,t:Dictionary):
	var verts := PackedVector3Array()
	var inks := PackedColorArray()
	var uv := PackedVector2Array()
	# A few windswept leaves framing the court and bridge. They are purely
	# visual and share the other plants' single draw call.
	var litter := []
	if t.cell==Vector2i.ZERO:
		litter = [Vector2(3.1,.35),Vector2(-3.09,.2),Vector2(-.6,-3.51)]
	elif t.cell==Vector2i.RIGHT:
		litter = [Vector2(-1.5,-1.1),Vector2(1.5,1.09)]
	for at:Vector2 in litter:
		var slot := (floori(at.y)+5)*10+floori(at.x)+5
		if t.depth[slot]>0.: continue
		var leaves := _form(FORMS.find("leaves")*4+(slot&3))
		var wind := Transform3D(Basis(UP,slot*.81),Vector3(at.x,t.ground[slot],at.y))
		verts.append_array(wind*(leaves[0] as PackedVector3Array))
		inks.append_array(leaves[1])
		uv.append_array(leaves[2])
	for a in t.decor:
		var id := FORMS.find(a.kind)
		if id<0: continue
		var key:int = id*4+(a.seed&3)
		var at:Vector3 = a.pos-t.pos
		var yaw:float = a.get("yaw",0.) if id<=1 else (a.seed%4093)*TAU/4093.
		var pose := Transform3D(Basis(UP,yaw).scaled_local(Vector3.ONE*a.scale),at)
		var form := _form(key)
		if id<=1:
			if not _shared.has(key): _shared[key] = _mesh(form)
			var tree := MeshInstance3D.new()
			tree.name = "RedMaple" if id==0 else "RootWall"
			tree.mesh = _shared[key]
			tree.transform = pose
			tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(tree)
		else:
			verts.append_array(pose*(form[0] as PackedVector3Array))
			inks.append_array(form[1])
			uv.append_array(form[2])
	if verts.is_empty(): return
	var plants := MeshInstance3D.new()
	plants.name = "GrovePlants"
	plants.mesh = _mesh([verts,inks,uv])
	plants.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(plants)
