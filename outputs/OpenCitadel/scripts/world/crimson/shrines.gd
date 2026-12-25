extends RefCounted
## Static landmarks in metres, facing +Z. Each is a single reusable surface.
const Ink := preload("res://scripts/world/crimson/shrine_ink.gdshader")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const WOOD := Color("58343b")
const DARK := Color("2d1a2a")
const LIP := Vector3(1.70,1.33,2.44)
# One opaque surface per landmark. Alpha carries the finish to shrine_ink.
enum Finish { PLAIN, MASK, BARK, TEAR, BRONZE, TILE, LACQUER, EYE, DROP }
var _finish := Finish.PLAIN
var _meshes := {}
var _inks:Array[ShaderMaterial] = []
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _rng := RandomNumberGenerator.new()

var purity:=0.
var swing:=0.
func set_scene(clear:float,angle:float):
	purity=clear
	swing=angle
	for ink in _inks:
		ink.set_shader_parameter("purity",clear)
		ink.set_shader_parameter("swing",angle)

func tick(player:Vector3,t:=0.,urgency:=0.):
	for ink in _inks:
		ink.set_shader_parameter("player",player)
		ink.set_shader_parameter("elapsed",t)
		ink.set_shader_parameter("urgency",urgency)

func build(parent:Node3D, kind:String):
	if kind not in ["god_tree", "bell_gate", "belfry"]: return
	if not _meshes.has(kind):
		_rng.seed = 48271
		if kind == "god_tree":
			_tree()
		else:
			_gate(kind=="belfry")
		var buf := []
		buf.resize(Mesh.ARRAY_MAX)
		buf[Mesh.ARRAY_VERTEX] = _v
		buf[Mesh.ARRAY_COLOR] = _c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buf)
		var pigment := ShaderMaterial.new()
		pigment.shader = Ink
		pigment.set_shader_parameter("gate",kind!="god_tree")
		pigment.set_shader_parameter("tower",kind=="belfry")
		pigment.set_shader_parameter("swing",swing)
		pigment.set_shader_parameter("purity",purity)
		_inks.append(pigment)
		mesh.surface_set_material(0,pigment)
		_meshes[kind] = mesh
		_v = PackedVector3Array()
		_c = PackedColorArray()
	var instance := MeshInstance3D.new()
	instance.mesh = _meshes[kind]
	instance.name = "WeepingMaple" if kind=="god_tree" else "BellGate"
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)

func _tri(a:Vector3,b:Vector3,c:Vector3,ink:Color):
	ink.a = _finish/8.
	_v.append(a)
	_v.append(b)
	_v.append(c)
	for i in 3: _c.append(ink)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,ink:Color):
	_tri(a,b,c,ink)
	_tri(c,d,a,ink)

# A parallel-transport frame keeps the angular bark ridges continuous as a
# branch curls down, turns horizontally along the bank, then dives underground.
func _stem(points:Array,radii:Array,ink:Color,n:=7):
	var previous := PackedVector3Array()
	var side := X
	for i in points.size():
		var base:Vector3 = points[i]
		var axis:Vector3 = (points[mini(points.size()-1,i+1)]-points[maxi(i-1,0)]).normalized()
		if absf(axis.dot(side)) > .98: side = UP if absf(axis.y)<.98 else Z
		var normal := axis.cross(side).normalized()
		side = normal.cross(axis)
		var ring := PackedVector3Array()
		for j in n:
			var angle := j*TAU/n
			ring.append(base+(side*cos(angle)+normal*sin(angle))*radii[i])
		if i>0:
			for j in n:
				var k := (j+1)%n
				var outward := (ring[j]+ring[k]-base*2.).normalized()
				var light := .74 + .33*outward.y + .19*outward.x + .11*outward.z
				_quad(previous[j],previous[k],ring[k],ring[j],ink*light)
		previous = ring
	for i in n:
		_tri(previous[i],previous[(i+1)%n],points.back(),ink)

# Sections through a carved mask, from chin up. Each row is Y, half-width,
# then Z at the centre, bridge, nostril, cheek, outer orbit, temple and ear.
const PROFILE := [
	[-1.70,.37,.84,.85,.82,.76,.67,.52,.0],
	[-1.54,.61,1.14,1.13,1.10,1.03,.84,.62,.0],
	[-1.26,.88,1.23,1.22,1.16,1.05,.91,.74,.0],
	[-1.06,1.04,1.17,1.16,1.14,1.07,.93,.69,.0],
	[-.89,1.09,1.34,1.32,1.23,1.08,.98,.71,.0],
	[-.80,1.13,1.26,1.27,1.23,1.14,1.03,.74,.0],
	[-.69,1.16,1.37,1.38,1.27,1.17,1.05,.79,.0],
	[-.54,1.19,1.26,1.28,1.20,1.18,1.09,.85,.0],
	[-.39,1.24,1.39,1.26,1.29,1.19,1.12,.84,.0],
	[-.27,1.26,1.76,1.63,1.43,1.19,1.14,.86,.0],
	[-.13,1.26,1.78,1.58,1.27,1.23,1.16,.89,.0],
	[.14,1.23,1.56,1.32,1.14,1.20,1.12,.81,.0],
	[.29,1.24,1.47,1.23,1.10,1.13,1.03,.75,.0],
	[.45,1.25,1.39,1.20,1.13,1.20,1.11,.83,.0],
	[.61,1.27,1.34,1.24,1.19,1.17,1.02,.79,.0],
	[.80,1.30,1.36,1.40,1.43,1.38,1.23,.82,.0],
	[1.08,1.31,1.35,1.35,1.33,1.27,1.14,.78,.0],
	[1.44,1.24,1.19,1.17,1.14,1.07,.98,.67,.0],
	[1.76,1.08,.90,.89,.87,.82,.73,.54,.0],
	[1.99,.76,.43,.43,.41,.38,.32,.28,.0]
]
const SECTION := [0.,.14,.265,.46,.70,.88,1.]

func _mask(xf:Transform3D,stone:Color,weep:bool):
	_finish = Finish.MASK
	for side in [-1.,1.]:
		var prev := PackedVector3Array()
		for i in PROFILE.size():
			var row:Array = PROFILE[i]
			var line := PackedVector3Array()
			for j in SECTION.size():
				line.append(xf*Vector3(row[1]*side*SECTION[j],row[0],row[j+2]))
				if not i or not j: continue
				var a := prev[j-1]
				var b := prev[j]
				var c := line[j]
				var d := line[j-1]
				var n := (b-a).cross(d-a).normalized()*float(side)
				var relief := (.56+.35*n.y+.25*n.x+.08*n.z)*_rng.randf_range(.94,1.06)
				if i==15 and j in [2,3,4]: relief*=.58
				if i==13 and j in [2,3,4]: relief*=.83
				if i==9 and j==2: relief*=.4
				if i==5 and j<=3: relief*=.52
				if j==6: relief*=.93
				if j==5: relief*=.89
				_tri(a,b,d,stone*relief)
				_tri(b,c,d,stone*relief*_rng.randf_range(.92,1.08))
			prev=line
		var dark := Color("271624")
		var basis := xf.scaled_local(Vector3(side,1,1))
		if weep:
			_finish=Finish.EYE
			for i in 16:
				var a:=TAU*i/16.
				var b:=TAU*(i+1)/16.
				var p:=Vector3(.586,.389,1.314)
				var l:=Vector3(.346*cos(a),.136*sin(a),-.056*cos(a)-.046)
				var r:=Vector3(.346*cos(b),.136*sin(b),-.056*cos(b)-.046)
				_tri(basis*p,basis*(p+l),basis*(p+r),Color.WHITE)
			_finish=Finish.MASK
		# Closed eyelid, brow ridge, nostril and the line between the lips.
		_stem([basis*Vector3(.26,.38,1.185),basis*Vector3(.55,.32,1.225),
			basis*Vector3(.84,.36,1.16),basis*Vector3(1.09,.49,.895)],
			[.012,.063,.049,.005],dark,5)
		_stem([basis*Vector3(.23,.76,1.41),basis*Vector3(.56,.84,1.39),
			basis*Vector3(.88,.86,1.23),basis*Vector3(1.13,.74,.85)],
			[.013,.064,.053,.007],stone*.43,5)
		_stem([basis*Vector3(.08,-.36,1.48),basis*Vector3(.21,-.33,1.49),
			basis*Vector3(.34,-.34,1.37)],[.017,.065,.009],dark,5)
		_stem([basis*Vector3(0,-.8,1.32),basis*Vector3(.19,-.78,1.325),
			basis*Vector3(.47,-.84,1.21)],[.043,.037,.003],dark,4)
	_finish = Finish.PLAIN
	if not weep: return
	# A worn fracture splits the temple and fades into the chin.
	_stem([xf*Vector3(-.88,-.18,1.16),xf*Vector3(-.79,-.31,1.17),
		xf*Vector3(-.85,-.46,1.11),xf*Vector3(-.65,-.62,1.15),
		xf*Vector3(-.62,-.77,1.11)],[.002,.016,.023,.012,.002],Color("57414b"),4)
	var flow := [xf*Vector3(-.55,.32,1.25),xf*Vector3(-.58,.16,1.28),
		xf*Vector3(-.64,-.08,1.32),xf*Vector3(-.71,-.40,1.26),
		xf*Vector3(-.75,-.74,1.21)]
	var edge:Vector3 = flow.back()
	flow.append(Vector3(edge.x,1.37,edge.z+.08))
	_finish = Finish.DROP
	_stem([edge+Z*.069+UP*.127,edge+Z*.069,edge+Z*.069-UP*.091],[.009,.101,.01],Color("ff673d"),7)
	_finish = Finish.TEAR
	_stem([xf*Vector3(-.35,.36,1.246),flow[0]+Z*.036,xf*Vector3(-.82,.37,1.19)],
		[.006,.03,.005],Color("ff2136"),5)
	_stem(flow,[.051,.093,.061,.049,.068,.057],Color("f51834"),8)
	_stem([flow[0]+Z*.064,flow[1]+Z*.093,flow[2]+Z*.062],[.009,.024,.006],Color("ffd5bd"),4)
	_stem([flow[4]+Z*.064,flow[4]+Z*.081-UP*.16,flow[5]+Z*.055],
		[.013,.021,.004],Color("ffb288"),4)
	# Fan across the lip, letting the flat stream join the moving sheet.
	var last := PackedVector3Array()
	for i in 9:
		var u := (i-4)*.125
		var row := PackedVector3Array([flow[5]+X*u*.19,
			Vector3(1.78+.67*u,1.421+.02*cos(3.4*i),2.23),
			LIP+X*u*.94+UP*(.036+.021*sin(1.9*i)),
			LIP+X*u*.94-UP*(.06+.107*absf(sin(i)))-Z*.01])
		if i>0:
			var ink := Color("f62637") if i in [1,5] else Color("ad0d28")
			for j in 3:
				_quad(last[j],row[j],row[j+1],last[j+1],ink.lightened(.08) if j==1 else ink)
		last = row
	_finish = Finish.PLAIN

func _arc(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

# Deep finger cuts in the outlines keep the red maple distinct from a pine.
func _leaf(at:Vector3,axis:Vector3,r:float,dye:Color):
	var across := axis.cross(UP).normalized()
	var fold := at+UP*r*.11+axis*r*.23
	for side:float in [-1.,1.]:
		var edge := at-axis*.14*r
		for p:Vector2 in [Vector2(.83,-.07),Vector2(.46,.21),Vector2(.69,.67),
				Vector2(.21,.51),Vector2(0,1.07)]:
			var tip := at+(across*p.x*side + axis*p.y)*r
			_tri(edge,tip,fold,dye*(.81+.19*p.y+.08*side))
			edge = tip

func _spray(at:Vector3,r:float,dye:Color):
	var previous := _finish
	_finish = Finish.PLAIN
	var top := at+UP*r*.53
	for i in 11:
		var a := _arc(i*TAU/11.)*r
		var b := _arc((i+1)*TAU/11.)*r
		var color := dye*_rng.randf_range(.34,.58)
		_tri(top,at+a,at+b,color)
		_tri(at-UP*r*.36,at+a,at+b,color*.57)
		_leaf(at+a*.71+UP*r*.16,a.normalized()-UP*_rng.randf_range(.1,.44),r*.56,dye*_rng.randf_range(.45,1.12))
		_leaf(at+a*.28+UP*r*.48,a.normalized()-UP*.39,r*.59,dye*_rng.randf_range(.62,1.31))
	_finish = previous

func _lily(at:Vector3,s:float):
	var stem := at+UP*.97*s
	_stem([at-UP*.1,stem],[.038,.019],Color("74645d"),4)
	for i in 7:
		var dir := _arc(i*TAU/7.)
		var reach := stem+(dir*.42+UP*.13)*s
		var c := Color("ff2842")
		var edge := reach+UP*.18*s
		_stem([stem,stem+dir*.24*s,reach,edge,edge-dir*.092*s],
			[.028,.055,.044,.021,.004],c,4)
		_stem([stem,stem+dir*.15*s+UP*.17*s,stem+dir*.37*s+UP*.44*s],
			[.012,.011,.004],Color("ff7359"),3)
		_tri(at,at+dir*.19,at+dir*.43+UP*_rng.randf_range(.21,.56),Color("675260"))

# Small asymmetric fans of lichen break up the seam where the cheek meets bark.
func _moss(at:Vector3,tint:Color):
	for j in 8:
		var a := _arc(j*2.4)
		var leaf := at+a*.14+UP*.13*sin(j*3.7)
		var col := tint*_rng.randf_range(.71,1.17)
		_tri(leaf-a*.18,leaf+Z*.13+UP*.085,leaf+a*.18,col)
		_tri(leaf-a*.18,leaf+Z*.13+UP*.085,leaf-UP*.12,col*.65)

func _tree():
	var main := Basis(UP,deg_to_rad(64))*Basis(X,deg_to_rad(-31))
	_mask(Transform3D(main,Vector3(1.04,4.08,.80)),Color("b49b9f"),true)
	var left := Basis(UP,deg_to_rad(-66))*Basis(X,deg_to_rad(-3))
	_mask(Transform3D(left.scaled_local(Vector3.ONE*.81),Vector3(-1.54,3.32,.33)),Color("80687e"),false)
	_finish = Finish.BARK
	_stem([Vector3(0,-.62,0),Vector3(-.1,1,.0),Vector3(-.32,3.4,-.12),
		Vector3(0,5.5,-.37),Vector3(-.58,7.9,-.6)],[2.22,1.78,1.5,1.72,1.0],DARK,12)
	# On the reverse view the heavy carved cheeks blend into the trunk.
	for side:float in [-1.,1.]:
		_stem([Vector3(.57*side,.72,-.41),Vector3(1.69*side,1.87,-.32),
			Vector3(1.96*side,2.6,-.11),Vector3(1.65*side,3.74,-.49),
			Vector3(1.06*side,5.15,-.49),Vector3(2.57*side,6.82,-1.82)],
			[.81,.76,.74,.61,.64,.13],WOOD,8)
		_stem([Vector3(.71*side,.56,-1.76),Vector3(1.07*side,1.85,-1.37),
			Vector3(-.2*side,3.25,-1.36),Vector3(-.35*side,4.52,-1.62),
			Vector3(-1.36*side,5.28,-1.45),Vector3(-2.86*side,6.96,-2.31)],
			[.36,.51,.53,.37,.48,.09],WOOD*.84,7)
	# Gnarled ridges grow from the same buttress and separate around the faces.
	for i in 13:
		var phase := i*TAU/13.+.15*sin(i*2.33)
		var lean := _arc(phase)
		var bend := _arc(phase+.28*cos(i*1.45))
		var end := lean*_rng.randf_range(3.4,4.75)
		var root := WOOD*_rng.randf_range(.68,1.24)
		_stem([Vector3(0,2.,0),lean*1.73+UP*1.32,bend*2.32+UP*.72,
			lean*(3.04+.36*cos(i*1.64))+UP*(.32+.18*sin(i*1.22)),end-UP*.64],
			[.7,.65,.42,.23,.035],root,7)
		_stem([bend*2.32+UP*.7, bend*(2.83+.51*cos(i*3.14))+UP*.32,bend*(3.38+.62*sin(i*1.6))-UP*.51],
			[.24,.155,.043],root*.73,5)
		var bough := _arc(phase-.22)
		var crown := lean*_rng.randf_range(3.3,4.95)
		crown.y = _rng.randf_range(7.6,9.35)
		if lean.z>.32: crown.y += .85
		var limb := bough*2.66+UP*6.31
		if lean.z>.2: limb.y+=.73
		_stem([Vector3(0,3.52,-.15),bough*1.12+UP*5.23,limb,crown],
			[.77,.61,.35,.13],root,7)
		_spray(crown,_rng.randf_range(1.29,1.89),Color("a62947")*_rng.randf_range(.72,1.21))
		_spray(crown.lerp(limb,.6),1.19,Color("89213a"))
	# A low lip under the chin carries the tear to the animated waterfall.
	_stem([Vector3(.7,.6,.4),Vector3(1.44,.88,1.82),LIP-UP*.54],
		[.92,.46,.44],WOOD,9)
	for side:float in [-1.,1.]:
		_stem([Vector3(.6,1.1,1.65),Vector3(1.42+.33*side,1.16,2.14),LIP+X*.51*side-UP*.15,
			LIP+X*.6*side-UP*.38+Z*.18],[.22,.19,.14,.06],WOOD,6)
	for i in 6:
		var strip := Vector3((i-3)*.19,.14*cos(i*1.9),.24*sin(i*1.7))
		var tint := WOOD*_rng.randf_range(.74,1.23)
		_stem([Vector3(-1.82,.1,1.31)+strip,Vector3(-.44,.93,1.76)+strip,
			Vector3(.14,2.18,1.78)+strip,Vector3(-.49,3.08,1.83)-strip*.78,
			Vector3(-.54,4.18,1.52)+strip,Vector3(-1.26,5.31,1.33)+strip*.66,
			Vector3(-2.76,6.41,1.17)+strip],[.27,.34,.29,.22,.29,.22,.12],tint,6)
	_stem([Vector3(-.73,2.13,1.64),Vector3(.37,2.59,1.87),
		Vector3(1.16,3.01,1.85),Vector3(1.31,3.53,1.92)],
		[.34,.26,.16,.02],WOOD,7)
	_stem([Vector3(-1.03,1.12,1.75),Vector3(-.21,1.62,2.16),
		Vector3(.54,2.33,1.73),Vector3(.27,3.15,1.65),
		Vector3(.11,3.9,1.74),Vector3(-.13,4.7,1.52),
		Vector3(.1,5.43,1.35),Vector3(1.16,6.07,1.04)],
		[.17,.25,.19,.26,.25,.32,.21,.1],WOOD*1.12,6)
	_stem([Vector3(-1.03,1.22,1.66),Vector3(.14,1.62,2.13),
		Vector3(.35,2.53,1.87),Vector3(-.56,3.22,1.96),
		Vector3(-.43,3.88,1.82),Vector3(.17,4.38,1.71)],
		[.09,.156,.16,.134,.08,.017],WOOD*1.28,6)
	_stem([Vector3(-.1,1.72,1.65),Vector3(1.24,2.32,1.61),
		Vector3(1.22,2.84,1.59),Vector3(.78,3.44,1.61),
		Vector3(.34,3.92,1.79),Vector3(.12,4.54,1.69),
		Vector3(.35,5.02,1.48),Vector3(.94,5.54,1.31)],
		[.18,.33,.41,.30,.32,.26,.199,.046],WOOD*1.32,8)
	_stem([Vector3(-.28,4.85,1.43),Vector3(.08,4.45,1.88),
		Vector3(.28,3.92,2.05),Vector3(.76,3.42,1.84),Vector3(1.36,3.14,1.89)],
		[.094,.144,.16,.103,.012],WOOD*.84,6)
	# Trace the edge of the stone with raised, winding roots.
	_stem([Vector3(-.31,1.14,2.),Vector3(.53,1.68,2.19),Vector3(.95,2.3,2.04),
		Vector3(1.41,2.62,1.99),Vector3(1.73,2.83,1.87),Vector3(1.87,3.18,1.78)],
		[.11,.22,.15,.09,.059,.009],WOOD*1.41)
	_stem([Vector3(-1.9,5.96,1.29),Vector3(-.8,5.34,1.72),Vector3(-.41,4.74,1.95),
		Vector3(.12,4.36,2.02),Vector3(.79,4.19,1.91),Vector3(1.07,4.,1.92)],
		[.21,.17,.19,.14,.07,.008],WOOD*1.27)
	_finish = Finish.PLAIN
	for patch in [Vector3(.46,4.19,2.04),Vector3(.08,4.36,1.91),Vector3(-.8,3.67,1.89),
			Vector3(-.98,2.21,1.81),Vector3(-1.01,1.99,1.99),Vector3(1.17,2.84,1.97)]:
		_moss(patch,Color("919057"))
	_spray(Vector3(-3.44,5.74,.79),1.6,Color("c5273f"))
	_spray(Vector3(-2.62,6.4,1.2),1.55,Color("a22343"))
	_spray(Vector3(-1.02,6.4,1.69),1.56,Color("cd2846"))
	_spray(Vector3(1.68,6.78,-.07),1.68,Color("a82141"))
	_spray(Vector3(3.38,6.85,-.22),1.18,Color("d2394b"))
	for p in [Vector3(-2.82,0,1.9),Vector3(-2.1,.12,2.35),Vector3(-3.35,0,1.81),
			Vector3(2.84,.1,.47),Vector3(3.52,0,.29),Vector3(-.12,.14,2.73)]:
		_lily(p,_rng.randf_range(.71,1.02))
	for patch in [Vector3(.85,3.92,1.99),Vector3(1.02,3.76,1.96),Vector3(.28,4.35,2.03),
			Vector3(.65,2.16,2.12),Vector3(-1.34,1.16,2.03),Vector3(1.33,2.62,2.06)]:
		_moss(patch,Color("838344"))

func _box(p:Vector3,size:Vector3,ink:Color,top_scale:=1.):
	var a := X*size.x*.5
	var b := Z*size.z*.5
	var foot := p-UP*size.y*.5
	var top := p+UP*size.y*.5
	var ring := [a+b,b-a,-a-b,a-b]
	for i in 4:
		var u:Vector3 = ring[i]
		var v:Vector3 = ring[(i+1)%4]
		_quad(foot+u,foot+v,top+v*top_scale,top+u*top_scale,ink*[.85,.57,.67,.97][i])
	a *= top_scale
	b *= top_scale
	_quad(top-a-b,top+a-b,top+a+b,top-a+b,ink*1.17)
	_quad(foot-ring[0],foot-ring[1],foot-ring[2],foot-ring[3],ink*.43)

func _lantern(at:Vector3):
	var stone := Color("786278")
	_box(at+UP*.16,Vector3(.95,.51,.95),stone,.85)
	_box(at+UP*.61,Vector3(.57,.49,.57),stone*.66)
	_box(at+UP*.82,Vector3(.85,.17,.85),stone)
	_box(at+UP*1.11,Vector3(.53,.42,.53),Color("fff398"))
	for i in [-1.,1.]:
		for j in [-1.,1.]:
			_box(at+Vector3(.286*i,1.11,.286*j),Vector3(.093,.49,.093),DARK)
		_box(at+Vector3(.29*i,1.11,0),Vector3(.052,.49,.033),DARK)
		_box(at+Vector3(0,1.11,.29*i),Vector3(.033,.49,.052),DARK)
	_box(at+UP*1.38,Vector3(1.03,.15,1.03),stone*.78)
	_box(at+UP*1.57,Vector3(.97,.29,.97),stone,.26)
	_stem([at+UP*1.7,at+UP*1.86,at+UP*2.05],[.139,.19,.012],stone,6)

func _bell():
	_finish = Finish.BRONZE
	# Lathed bronze profile with a thick rolled rim and chased gold bands.
	var ring := [[2.23,.59],[2.31,.60],[2.35,.53],[2.51,.47],[2.54,.48],
			[2.58,.465],[2.99,.43],[3.05,.401],[3.19,.31],[3.24,.146],[3.37,.14]]
	var bronze := Color("b17133")
	for k in range(1,ring.size()):
		var gold := k in [1,4,7,9]
		var a:Array = ring[k-1]
		var b:Array = ring[k]
		for i in 20:
			var left := _arc(i*TAU/20.)
			var right := _arc((i+1)*TAU/20.)
			var glow := pow(maxf(0.,absf(left.x)*.23+absf(left.z)*.973),24.)
			var color := bronze*(.55+left.x*.16+glow*.67)
			if gold: color = color.lerp(Color("f9b752"),.45)
			_quad(UP*a[0]+left*a[1],UP*a[0]+right*a[1],
				UP*b[0]+right*b[1],UP*b[0]+left*b[1],color)
	_stem([UP*2.08,UP*2.22,UP*2.62],[.045,.113,.051],bronze,8)
	_stem([UP*3.32,UP*3.86],[.093,.076],bronze,7)
	# A cast boss and recessed surround on each face of the bronze bell.
	for i in 8:
		var direction := _arc(i*TAU/8.)
		var centre := direction*.444+UP*2.79
		_stem([centre-direction*.029,centre+direction*.026],
			[.133,.108],Color("6e3f20"),8)
		_stem([centre+direction*.024,centre+direction*.052,centre+direction*.054],
			[.078,.058,.035],Color("d19146"),8)
	_finish = Finish.PLAIN

# The hip tapers at the ridge. Front and rear eaves curl up at the corners.
func _roof(u:float,v:float)->Vector3:
	var f := absf(v)
	var curl := pow(absf(u),5.)
	return Vector3(u*(2.79+.79*f),5.06-1.39*f+.72*f*f+curl*(.32+.24*f),1.34*v)

func _gate(belfry:bool):
	var red := Color("9d322d")
	var gold := Color("d89659")
	var tile := Color("3d374e")
	for i in [-1.,1.]:
		var foot:Vector3 = X*2.4*i
		_box(foot+UP*.15,Vector3(.84,.63,.84),Color("836575"),.83)
		_box(foot+UP*.5,Vector3(.76,.16,.76),Color("aa8890"))
		_finish = Finish.LACQUER
		_box(foot+UP*2.05,Vector3(.47,3.14,.47),red)
		_finish = Finish.PLAIN
		_box(foot+UP*.72,Vector3(.52,.22,.52),DARK)
		_box(foot+UP*.86,Vector3(.52,.05,.52),gold)
		_box(foot+UP*3.19,Vector3(.76,.23,.74),red*.73)
		_box(foot+UP*3.41,Vector3(.93,.24,.96),red)
		_box(foot+UP*3.73,Vector3(.62,.36,2.1),red*.83)
		_box(foot+UP*3.94,Vector3(.77,.16,2.18),red)
		_box(foot+UP*4.08,Vector3(1.44,.12,1.71),red*.79)
		for j:float in [-1.,1.]:
			var brace := foot+UP*3.97+Z*j*.84
			_stem([brace,brace+Vector3(.39*i,.31,j*.22),brace+Vector3(.84*i,.51,j*.39)],
				[.14,.14,.09],red,5)
		_lantern(foot+Vector3(.20*i,0,1.45))
	_box(UP*3.67,Vector3(6.13,.32,.5),red)
	_box(UP*3.87,Vector3(6.27,.083,.59),gold*.81)
	_box(UP*4,Vector3(6.61,.23,.92),DARK)
	_box(UP*4.21,Vector3(6.19,.29,2.14),Color("472636"))
	_box(UP*4.39,Vector3(5.77,.21,1.49),Color("362134"))
	_box(UP*4.55,Vector3(5.21,.2,.78),Color("281827"))
	for i in range(-5,6):
		_box(Vector3(i*.515,3.99,0),Vector3(.18,.14,2.38),red*.8)
	var bell_start:=_v.size()
	_bell()
	if belfry:
		for i in range(bell_start,_v.size()):
			_v[i]*=Vector3(1.59,1.,1.59)
	var roof_start:=_v.size()
	for side:float in [-1.,1.]:
		_finish = Finish.TILE
		for x in 24:
			var u := x/12.-1.
			var line := []
			for j in 6:
				var v := side*j/5.
				var p := _roof(u,v)
				var q := _roof(u+1./12.,v)
				line.append(p+UP*.023)
				if j==0: continue
				var tone := tile*_rng.randf_range(.83,1.21)
				_quad(p,q,_roof(u+1./12.,v-side*.2),_roof(u,v-side*.2),tone)
				if j==5:
					_quad(p,q,q-UP*.155,p-UP*.155,tile*.58)
					_quad(p-UP*.155,q-UP*.155,q-UP*.205,p-UP*.205,red*.72)
			_stem(line,[.043,.047,.049,.052,.061,.074],tile*1.34,6)
			var endcap:Vector3 = line.back()
			_stem([endcap-Z*side*.07,endcap+Z*side*.034,endcap+Z*side*.055],
				[.081,.093,.058],tile*1.48,7)
		for j:float in [1.,-1.]:
			var tip := _roof(side,j)
			_stem([_roof(side,0.),_roof(side,j*.5),tip,tip+Vector3(.11*side,.22,.09*j)],
				[.13,.124,.14,.04],tile*1.33,6)
		var lip := Vector3(3.12*side,4.42,0.)
		for end:float in [-1.,1.]:
			for k in 5:
				var a := _roof(side,end*k/5.)
				var b := _roof(side,end*(k+1)/5.)
				_tri(a,b,lip,tile*.86)
				_stem([a,lip.lerp(Vector3(3.41*side,4.66,end*1.16),k/5.)],[.046,.061],tile,4)
			var corner := _roof(side,end)
			_quad(corner,lip,lip-UP*.17,corner-UP*.17,tile*.66)
		_finish = Finish.PLAIN
		# A few leaves caught at the front gutter.
		for j in 6:
			var u := (.48 if j<3 else -.68)+sin(j*2.8)*.133
			var v := (.86+.11*cos(j*4.))*side
			_leaf(_roof(u,v)+UP*.112,_arc(j*2.77)-UP*.09,.17+.06*sin(j*1.9),
				Color("cf2537") if j%2 else Color("951934"))
		for x in range(-2,3,4):
			var knot := Vector3(x,3.6,side*.42)
			_stem([knot,knot-UP*.34,knot-UP*.54],[.042,.065,.023],gold,5)
			var end := knot-UP*.57
			_quad(end-X*.075,end+X*.075,end+Vector3(.19,-.47,.13),
				end+Vector3(.031,-.61,.13),red)
		# Short lines of copper studs tie the lintel to the eaves.
		for x in range(-3,4):
			var pin := Vector3(.82*x,3.68,side*.27)
			_box(pin,Vector3(.085,.085,.045),gold)
	_stem([_roof(-1.,0.)+UP*.36,_roof(-1.,0.),_roof(-.75,0.),UP*5.06,
		_roof(.75,0.),_roof(1.,0.),_roof(1.,0.)+UP*.36],
		[.05,.21,.17,.15,.17,.21,.05],tile*1.31,7)

	if belfry:
		# At the far end of the pilgrimage the double eaves and gilt finial
		# distinguish the bell tower from the way-gate in the arrival court.
		var roof_end:=_v.size()
		_box(UP*5.22,Vector3(3.95,1.4,1.58),DARK)
		for j in range(-4,5):
			_box(Vector3(j*.44,5.49,0),Vector3(.13,.96,1.74),red)
		_box(UP*5.84,Vector3(4.47,.19,2.05),gold)
		for i in range(roof_start,roof_end):
			_v.append(_v[i]*Vector3(.78,.91,.86)+UP*2.12)
			_c.append(_c[i])
		_stem([UP*6.61,UP*6.84,UP*7.05,UP*7.33,UP*7.73],[.42,.24,.31,.12,.008],gold,10)
