extends RefCounted
## Azure growths, built once per seed variant then combined into two surfaces
## per parcel. Models are in metres, with the root a little below the bank.
const ShaderInk := preload("res://scripts/world/azure/flora.gdshader")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const PLAIN := Vector2(0, -1)
const FORM := ["crystal", "mushroom", "coral", "tube", "fern", "star", "stone", "canopy", "amethyst", "spire"]

var _cache := {}
var _ink := ShaderMaterial.new()
var _shade := StandardMaterial3D.new()
var _rng := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _uv := PackedVector2Array()

func _init():
	_ink.shader = ShaderInk
	_shade.vertex_color_use_as_albedo = true
	_shade.vertex_color_is_srgb = true
	_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

func _triangle(a:Vector3, b:Vector3, c:Vector3, ca:Color, cb:Color, cc:Color,
		u:=PLAIN, v:=PLAIN, w:=PLAIN):
	_v.append(a); _v.append(b); _v.append(c)
	_c.append(ca); _c.append(cb); _c.append(cc)
	_uv.append(u); _uv.append(v); _uv.append(w)

func _arc(i:int, n:int, phase:=0.) -> Vector3:
	var a := phase + TAU*i/n
	return Vector3(cos(a),0,sin(a))

# A sheared ring maintains the chunky silhouette even at a few pixels across.
func _tube(a:Vector3, b:Vector3, ra:float, rb:float, ca:Color, cb:Color,
		n:=4, phase:=0., crystal:=false):
	for i in n:
		var left := _arc(i,n,phase)
		var right := _arc(i+1,n,phase)
		var light := .77 + .18*left.x - .12*left.z
		if crystal: light = [.89,1.19,.68,.98,.77,.86][i]
		elif cb.g>.93: light=.78+.32*light
		var low := ca*light
		var high := cb*light
		var p := a + left*ra
		var q := a + right*ra
		var r := b + right*rb
		var s := b + left*rb
		if crystal:
			_triangle(p,q,r,low,low,high,Vector2.ZERO,Vector2.RIGHT,Vector2.ONE)
			_triangle(p,r,s,low,high,high,Vector2.ZERO,Vector2.ONE,Vector2.DOWN)
		else:
			_triangle(p,q,r,low,low,high)
			_triangle(p,r,s,low,high,high)

func _lid(base:Vector3, radius:float, center:Vector3, color:Color, n:=5, phase:=0.):
	for i in n:
		var p := _arc(i,n,phase)
		var c := color*(1.+p.x*.12)
		_triangle(base+p*radius,base+_arc(i+1,n,phase)*radius,center,c,c,color)

func _shard(at:Vector3, axis:Vector3, r:float):
	var tip := at+axis
	var cap := tip-UP*r*1.10-X*r*.19
	var phase := _rng.randf_range(-.5,.5)
	var pigment := Color("445cca").lerp(Color("668ef6"),_rng.randf())
	_tube(at*.78-UP*.24,cap,r*.96,r,Color("313f98"),pigment,6,phase,true)
	for i in 6:
		var side := _arc(i,6,phase)
		var crown:Color = [Color("4669c3"),Color("bcdffe"),Color("7da6f7")][i%3]
		_triangle(cap+side*r,cap+_arc(i+1,6,phase)*r,tip,crown,crown,crown.lightened(.27))

func _crystal():
	var tilt := _rng.randf_range(.29,.59)
	_shard(Vector3.ZERO,Vector3(tilt,3.6,-.16),.63)
	_shard(-X*.44+Z*.21,Vector3(-.73,_rng.randf_range(1.81,2.17),.12),.34)
	_shard(X*.39-Z*.15,Vector3(.95,1.75,-.11),.31)
	_shard(-X*.14+Z*.44,Vector3(-.21,1.27,.32),.27)
	_shard(X*.42+Z*.27,Vector3(.22,.83,.22),.2)
	_shard(-X*.63+Z*.27,Vector3(-.89,.88,.27),.207)
	_shard(X*.17+Z*.54,Vector3(.1,.65,.24),.147)

func _cap(at:Vector3, h:float, r:float):
	var neck := at+UP*h
	var elbow := at*.94+UP*h*.42+X*h*.1
	var shaft := Color("67c3cd")
	_tube(at*.52-UP*.13,elbow,r*.19,r*.11,Color("155268"),shaft,5)
	_tube(elbow,neck,r*.11,r*.15,shaft,Color("b7f3e7"),5)
	var lip := neck-UP*r*.19
	_tube(lip-UP*r*.085,lip,r*.95,r,Color("4bb1ce"),Color("cefffa"),12)
	_tube(lip,lip+UP*r*.09,r,r*.90,Color("bffffb"),Color("f0fffa"),12)
	_tube(lip+UP*r*.09,neck,r*.90,r*.51,Color("5cdadc"),Color("6ef6e2"),12)
	_lid(neck,r*.51,neck+UP*r*.025,Color("68dcd9"),12)

func _mushroom():
	_cap(Vector3.ZERO,1.4,.84)
	_cap(Vector3(-.61,0,.26),.77,.57)
	_cap(Vector3(.42,0,.36),.42,.35)
	_cap(Vector3(-.26,0,.42),.27,.21)

func _coral():
	var base := Color("963c68")
	var mid := Color("cf6689")
	var tips := Color("f28ea8")
	_tube(-UP*.13,UP*.84,.099,.052,base,mid)
	for side:float in [-1.,1.]:
		for j in 3:
			var start := UP*(.22+j*.19)
			var p := start + X*side*(.44-j*.105)+UP*_rng.randf_range(.23,.36)+Z*_rng.randf_range(-.17,.17)
			_tube(start,p,.078,.048,base.lerp(mid,.42),mid)
			for k in 3:
				var a := start.lerp(p,.42+.28*k)
				var b := a+Vector3(side*(k-1)*.064,_rng.randf_range(.13,.26),_rng.randf_range(-.062,.062))
				_tube(a,b,.048,.035,mid,tips,4)
				_lid(b,.045,b+UP*.051,tips,4)
			var fork := p+Vector3(side*.17,.077,.027)
			_tube(p-UP*.02,fork,.047,.03,mid,tips,3)
			_lid(fork,.033,fork+UP*.052,tips,3)
	_tube(UP*.79,UP*1.13,.061,.035,mid,tips)
	_lid(UP*1.13,.041,UP*1.16,tips)

func _sponge(at:Vector3, neck:Vector3, r:float):
	var angle := _rng.randf_range(0.,PI)
	_tube(at-UP*.06,neck,r*.77,r,Color("47337a"),Color("8f80d7"),5,angle)
	_tube(neck,neck+UP*.009,r,r*.65,Color("ad9bee"),Color("b4a9ff"),5,angle)
	_tube(neck+UP*.009,neck-UP*.074,r*.65,r*.61,Color("564785"),Color("2b1e53"),5,angle)
	_lid(neck-UP*.074,r*.65,neck-UP*.09,Color("271743"),5,angle)

func _tubes():
	_sponge(Vector3.ZERO,UP*.68,.153)
	_sponge(-X*.13,-X*.32+UP*.39,.105)
	_sponge(X*.13,X*.29+UP*.34,.119)
	_sponge(Z*.15,Z*.24+UP*.21,.091)

func _fern():
	var bloom := (_rng.seed & 7) in [0,3,6]
	var end := Color("b6faff") if bloom else Color("4de2da")
	for i in 11:
		var dir := _arc(i,11)
		var f := _rng.randf_range(.44,1.)
		var base := dir*_rng.randf_range(.091,.223)
		var tip := base+dir*.206*f+UP*_rng.randf_range(.22,.5)
		var sw := base.lerp(tip,.85 if bloom else .76)
		var tone := Color("46bebe") if bloom else Color("128c87")
		_tube(base-UP*.044,sw,.048,.056,Color("10415e"),tone,3)
		_lid(sw,.062 if bloom else .051,tip,end,3)

func _star():
	var top := UP*.078
	for i in 5:
		var a := _arc(i*2-1,10)*.171+UP*.03
		var b := _arc(i*2+1,10)*.171+UP*.03
		var arm := _arc(i,5)*_rng.randf_range(.31,.42)+UP*.025
		var g := Color("bf5f43")
		var pale := Color("ef925b")
		_triangle(a,arm,top,g,g,pale)
		_triangle(arm,b,top,pale,g,pale)
		_triangle(a,arm,a-UP*.055,g,g,g*.5)
		_triangle(arm,arm-UP*.055,a-UP*.055,g,g*.5,g*.5)
		_triangle(arm,b,b-UP*.055,g,g,g*.5)
		_triangle(arm,b-UP*.055,arm-UP*.055,g,g*.5,g*.5)
		_lid(top.lerp(arm,.39),.024,top.lerp(arm,.39)+UP*.025,Color("ffb36e"),3)

func _stone():
	for i in 5:
		var radius := _rng.randf_range(.117,.224)
		var at := _arc(i,5)*.159
		var center := at + UP*_rng.randf_range(.11,.198)
		_tube(at-UP*.08,center,radius,radius*.79,Color("2f2050"),Color("714794"),5,i*.53)
		_lid(center,radius*.79,center+UP*.041,Color("704993"),5,i*.53)

# The cap top carries planar UVs in [2,3] for bioluminescent freckles.
# Caps and their pleated undersides share the same polygonal rim.
func _bell(at:Vector3, h:float, r:float, pigment:Color, main:bool):
	var crown := at+UP*h
	var rim := crown-UP*r*.38
	var stalk := rim-UP*r*.13
	var joint := at*.56+UP*h*.41-X*.13*r
	var base := at*.34-UP*.31
	var phase := _rng.randf_range(-.28,.28)
	var stem := Color("4cb9bd")
	_tube(base,joint,r*.19,r*.084,Color("103552"),stem,6,phase)
	_tube(joint,stalk,r*.084,r*.124,stem,Color("dcffe2"),6,phase)
	_tube(stalk-UP*.10*r,stalk+UP*.12*r,r*.245,r*.11,Color("308b98"),Color("c2fff0"),6,phase)
	var spokes := 14 if main else 9
	var lip := Color("a0ffdc")
	var center_uv := Vector2(2.5,.5+_rng.randi_range(0,15))
	for i in spokes:
		var a := _arc(i,spokes,phase)
		var b := _arc(i+1,spokes,phase)
		var gloss := .85+.14*a.x-.11*a.z
		var edge_a := rim+r*(a+UP*(a.x*.068+.06*a.z*a.z))
		var edge_b := rim+r*(b+UP*(b.x*.068+.06*b.z*b.z))
		var p := edge_a-UP*.09*r
		var q := edge_b-UP*.09*r
		var fold := stalk+(a+b)*r*.075-UP*.032*r
		var ridge := p.lerp(q,.5)-UP*.036*r
		_triangle(fold,p,ridge,Color("77ffe8"),Color("30a39f"),Color("7df3d1"))
		_triangle(fold,ridge,q,Color("29bba1"),lip,Color("196479"))
		_triangle(fold,q,stalk+b*r*.15,Color("2594a4"),Color("308895"),Color("38b2ad"))
		_triangle(fold,stalk+a*r*.15,p,Color("2594a4"),Color("30a89e"),Color("38b2ad"))
		_triangle(p,q,edge_b,lip*.82,lip*.85,Color("effff3"))
		_triangle(p,edge_b,edge_a,lip*.82,Color("effff3"),lip)
		var inner_a := crown+a*r*.55-UP*r*.04
		var inner_b := crown+b*r*.55-UP*r*.04
		var av := Vector2(a.x,a.z)*.49
		var bv := Vector2(b.x,b.z)*.49
		var inner := pigment*gloss
		var outside := Color("58efd1")*gloss
		_triangle(edge_a,edge_b,inner_b,outside,outside,inner,center_uv+av,center_uv+bv,center_uv+bv*.55)
		_triangle(inner_b,inner_a,edge_a,inner,inner,outside,center_uv+bv*.55,center_uv+av*.55,center_uv+av)
		_triangle(inner_a,inner_b,crown,inner,inner,pigment.lightened(.16),center_uv+av*.55,center_uv+bv*.55,center_uv)
		if main and i%3==1:
			var drop := p-UP*r*_rng.randf_range(.21,.53)
			_tube(p,drop,.027,.015,Color("39beb2"),lip,3)
			_lid(drop,.054,drop-UP*.13,lip,4)

func _canopy():
	var hue := Color("126f9c").lerp(Color("1cc58f"),_rng.randf())
	var offset := _rng.randf_range(-.32,.16)
	_bell(Vector3(offset,0,-.08),_rng.randf_range(3.37,3.66),1.83,hue,true)
	_bell(Vector3(.96,0,.38),_rng.randf_range(1.55,2.05),.9,hue.lightened(.07),false)
	_bell(Vector3(-.8,0,.4),1.18,.65,Color("3ddaae"),false)
	_cap(Vector3(.42,0,.67),.69,.4)
	_cap(Vector3(-.29,0,.68),.42,.25)
	for i in 6:
		var d := _arc(i,6,.15)
		_tube(d*.13+UP*.45,d*.74-UP*.15,.075,.032,Color("3c99aa"),Color("0c374a"),4)

# UV x in [4,5] identifies a violet prism. The off-centre crown and
# alternating edges preserve facets when a long shaft is almost horizontal.
func _prism(base:Vector3, axis:Vector3, radius:float, tone:Color):
	var tilt := axis.normalized()
	var u := tilt.cross(Z).normalized()
	var v := tilt.cross(u)
	var phase := _rng.randf_range(.06,.44)
	var tip := base+axis
	var shoulder := tip-tilt*radius*1.39-u*radius*.28
	var end := Color("ec96fb").lerp(Color("9281ff"),_rng.randf())
	for i in 6:
		var a := u*cos(phase+TAU*i/6.)+v*sin(phase+TAU*i/6.)
		var b := u*cos(phase+TAU*(i+1)/6.)+v*sin(phase+TAU*(i+1)/6.)
		var p := base+a*radius*.83
		var q := base+b*radius*.83
		var r := shoulder+b*radius
		var s := shoulder+a*radius
		var light:float=[.62,1.13,.78,.45,1.12,.65][i]
		var low := tone*light
		var high := end*light
		_triangle(p,q,r,low,low,high,Vector2(4.,0.),Vector2(5.,0.),Vector2(5.,1.))
		_triangle(p,r,s,low,high,high,Vector2(4.,0.),Vector2(5.,1.),Vector2(4.,1.))
		var facet := end.lightened(.16)*light
		_triangle(s,r,tip,facet,facet,Color("ffebfd"))

func _amethyst():
	var purple := Color("421078").lerp(Color("6830b3"),_rng.randf())
	for i in 8:
		var base := _arc(i,8)*.74
		var top := base*.94+UP*_rng.randf_range(.33,.68)
		var r := _rng.randf_range(.42,.63)
		_tube(base-UP*.38,top,r,r*.81,Color("14162d"),Color("4e3766"),5,i*.6)
		_lid(top,r*.81,top*.79+UP*.21,Color("67518d"),5,i*.6)
	_prism(Vector3(-.36,.22,-.36),Vector3(_rng.randf_range(1.11,1.68),3.94,-.18),.7,purple)
	_prism(Vector3(-.31,.26,.1),Vector3(-1.48,_rng.randf_range(1.94,2.84),-.28),.52,purple)
	_prism(Vector3(.39,.34,.13),Vector3(1.64,1.52,.07),.44,purple)
	_prism(Vector3(.22,.24,.49),Vector3(.07,2.38,.28),.4,Color("7e26aa"))
	_prism(Vector3(-.33,.39,.51),Vector3(-.61,1.09,.39),.27,purple)
	for i in 11:
		var d := _arc(i,11,.1)
		_prism(d*.86+UP*.25,d*.49+UP*_rng.randf_range(.41,1.01),.18,purple)

func _basalt(at:Vector3, height:float, r:float, moss:bool):
	var mid := at*.95+UP*height*.62
	var crown := at*.97+UP*height
	var phase := _rng.randf_range(-.2,.36)
	var base := Color("091323")
	var dark := Color("204263")
	var edge := Color("4c8eae")
	_tube(at-UP*.36,mid,r,r*.92,base,dark,6,phase)
	_tube(mid,crown-UP*.13,r*.92,r*.72,Color("163753"),Color("2c5272"),6,phase)
	_tube(crown-UP*.13,crown,r*.72,r*.57,edge,Color("5899ad"),6,phase)
	_lid(crown,r*.57,crown+UP*.13,edge,6,phase)
	if not moss:return
	for k in _rng.randi_range(2,3):
		var d := _arc(k,6,phase)
		var p := crown+d*r*.51+UP*.04
		var q := crown+d*r*.87-UP*.16
		var end := mid.lerp(crown,_rng.randf_range(-.19,.48))+d*r*.96
		_tube(p,q,.098,.081,Color("439e98"),Color("1e7a75"),4)
		_tube(q,end,.078,.021,Color("0f6a73"),Color("54d9b7"),4)
		var across := d.cross(UP)
		for j in 5:
			var strand := q.lerp(end,j*.18)+d*.021
			var leaf := across*(.14 if j%2==0 else -.14)
			var highlight := Color("33aa93").lerp(Color("9efed7"),j*.15)
			_triangle(strand,strand-UP*.13,strand+leaf-UP*.12+d*.051,
					Color("127b72"),Color("1f6567"),highlight)
		_lid(end,.044,end-UP*.095,Color("8df5ce"),4)

func _spire():
	_basalt(Vector3(.04,0,-.32),_rng.randf_range(2.9,3.4),.73,true)
	_basalt(Vector3(-.75,0,-.11),_rng.randf_range(1.8,2.48),.46,true)
	_basalt(Vector3(.79,0,-.07),_rng.randf_range(1.25,2.1),.52,false)
	_basalt(Vector3(.37,0,.56),1.07,.55,false)
	_basalt(Vector3(-.42,0,.59),.59,.47,false)
	for i in 3:
		var at := Vector3(-.85+i*.17,.61,.75)
		var top := at+Vector3(-.33+i*.19,_rng.randf_range(.32,.82),.07)
		_tube(at-UP*.19,top,.1,.091,Color("13678d"),Color("95eefe"),5)
		_lid(top,.091,top+UP*.17,Color("c6ffff"),5)

func _model(id:int, rng_seed:int) -> Array:
	var key := id*8 + (rng_seed & 7)
	if _cache.has(key): return _cache[key]
	_rng.seed = 74669 + key
	_v = PackedVector3Array()
	_c = PackedColorArray()
	_uv = PackedVector2Array()
	match FORM[id]:
		"crystal": _crystal()
		"mushroom": _mushroom()
		"coral": _coral()
		"tube": _tubes()
		"fern": _fern()
		"star": _star()
		"stone": _stone()
		"canopy": _canopy()
		"amethyst": _amethyst()
		"spire": _spire()
	_cache[key] = [_v,_c,_uv]
	return _cache[key]

# Trim light and contact colour at the open side of a stepped ledge.
# Local samples include one cell of neighbouring terrain on every side.
func _bank_edge(ground:PackedFloat32Array, at:Vector3, dir:Vector3, r:float) -> Vector3:
	if r>.45 and not ground.is_empty():
		var dist := .08
		while dist<r:
			var p := at+dir*dist
			var x := clampi(floori(p.x)+5,0,9)
			var z := clampi(floori(p.z)+5,0,9)
			if ground[x+10*z]<at.y-.035: return at+dir*maxf(.025,dist-.16)
			dist += .16
	return at+dir*r

func _contact(v:PackedVector3Array, c:PackedColorArray, at:Vector3, r:float, col:Color,
		ground:PackedFloat32Array):
	var fade := Color(col,0.)
	var prev := _bank_edge(ground,at,X,r)
	for j in 8:
		var next := _bank_edge(ground,at,_arc(j+1,8),r)
		v.append(at)
		v.append(prev)
		v.append(next)
		c.append(col)
		c.append(fade)
		c.append(fade)
		prev=next

func _surface(mesh:ArrayMesh, vertices:PackedVector3Array, colors:PackedColorArray,
		coords:PackedVector2Array, mat:Material):
	var surface := []
	surface.resize(Mesh.ARRAY_MAX)
	surface[Mesh.ARRAY_VERTEX] = vertices
	surface[Mesh.ARRAY_COLOR] = colors
	if not coords.is_empty(): surface[Mesh.ARRAY_TEX_UV] = coords
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surface)
	mesh.surface_set_material(mesh.get_surface_count()-1,mat)

func tick(seconds:float, player:Vector3):
	_ink.set_shader_parameter("elapsed",seconds)
	_ink.set_shader_parameter("hero",player)

func build(root:Node3D, tile:Dictionary, batched:Array=[]):
	var verts := PackedVector3Array()
	var inks := PackedColorArray()
	var uv := PackedVector2Array()
	var foot := PackedVector3Array()
	var colors := PackedColorArray()
	var ground:PackedFloat32Array=tile.get("ground",PackedFloat32Array())
	for item in tile.get("decor",[]):
		var id := FORM.find(item.kind)
		if id<0: continue
		var p:Vector3 = item.pos-tile.pos
		var s:float = item.scale
		# Keep contact shadows for batched models. Other growths still
		# use the seeded parcel mesh, also used for standalone tile previews.
		if item.kind not in batched:
			var yaw := float(item.seed%127)/127.*TAU
			if id<3 or id>=7: yaw = deg_to_rad(116.) + sin(yaw)*.35
			var width := -s if ((id<3 and s<1.09) or id>=7) and (item.seed & 16) else s
			var xform := Transform3D(Basis(UP,yaw).scaled_local(Vector3(width,s,s)),p)
			var model := _model(id,item.seed)
			verts.append_array(xform * (model[0] as PackedVector3Array))
			inks.append_array(model[1])
			uv.append_array(model[2])
		# The projected field already includes these contact shadows.
		if item.kind in batched:continue
		var radius:float = [1.36,1.25,.34,.44,.32,.32,.53,1.37,1.61,1.46][id]*s
		var floor_tint := Color("00102bcc")
		if id==0: floor_tint=Color("7485ff9f")
		if id==1: floor_tint=Color("64c7ee71")
		_contact(foot,colors,p+UP*.014,radius,floor_tint,ground)
	if foot.is_empty(): return
	var mesh := ArrayMesh.new()
	if not verts.is_empty():_surface(mesh,verts,inks,uv,_ink)
	_surface(mesh,foot,colors,PackedVector2Array(),_shade)
	var node := MeshInstance3D.new()
	node.name = "AzureFlora"
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
