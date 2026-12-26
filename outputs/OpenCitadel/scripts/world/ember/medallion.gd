extends RefCounted
## The cast phoenix, the raised basalt plinth and the two rail heads share
## one opaque surface. A thin raised collision lip matches the disc above the terrain.
const Ink := preload("res://scripts/world/ember/medallion.gdshader")
const ASH := Color("201517")
const IRON := Color("332529")
const COPPER := Color("9b6142")
const LIGHT := Color("f9b16c")
const COAL := Color("553739")
const PLUME := Color("a16843")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const RIGHT := Vector3(-.70710678,0.,-.70710678)
const NEAR := Vector3(.70710678,0.,-.70710678)
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _rng := RandomNumberGenerator.new()
var _detail := true

func build(parent:Node3D,tier:int) -> ShaderMaterial:
	# Match the curved outer lip between terrain samples. Lift the
	# warrior and the real ground shadow just above the inlaid stone.
	var body:=StaticBody3D.new()
	var disc:=CylinderShape3D.new()
	disc.radius=4.99
	disc.height=1.4
	var ground:=CollisionShape3D.new()
	ground.shape=disc
	ground.position.y=-.644
	body.collision_mask=0
	body.add_child(ground)
	parent.add_child(body)
	_rng.seed = 49163
	_detail = tier>0
	_dais()
	_rails()
	_bird()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _v
	data[Mesh.ARRAY_COLOR] = _c
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var mat := ShaderMaterial.new()
	mat.shader = Ink
	mat.set_shader_parameter("fine",_detail)
	surface.surface_set_material(0,mat)
	var node := MeshInstance3D.new()
	node.mesh = surface
	node.name = "PhoenixSeal"
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(node)
	_v.clear()
	_c.clear()
	return mat

func _tri(a:Vector3,b:Vector3,c:Vector3,color:Color):
	_v.append(a)
	_v.append(b)
	_v.append(c)
	_c.append(color)
	_c.append(color)
	_c.append(color)

func _quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	# Tapered feather tips and the centre of the disc meet at one point.
	if a!=b and b!=c: _tri(a,b,c,color)
	if c!=d and d!=a: _tri(c,d,a,color)

func _rad(angle:float,r:float,y:float)->Vector3:
	return Vector3(cos(angle)*r,y,sin(angle)*r)

# Two annular surfaces, one for deep mortar and another for the copper inlay.
func _band(r1:float,y1:float,r2:float,y2:float,color:Color):
	for i in 48:
		var a := i*TAU/48.
		var b := (i+1)*TAU/48.
		_quad(_rad(a,r1,y1),_rad(b,r1,y1),_rad(b,r2,y2),_rad(a,r2,y2),color)

func _dais():
	_band(0.,.011,4.99,.011,ASH)
	_band(4.99,.011,4.99,-1.4,ASH)
	_band(4.03,.027,4.09,.027,Color("603128"))
	_band(4.09,.031,4.13,.031,LIGHT.darkened(.48))
	# Alternate the joints across courses. Small differences in facet colour
	# make individual slabs legible even on the mobile renderer.
	var radii := [0.,1.21,2.65,3.89,4.01,4.16,4.37,5.]
	var counts := [6,12,16,24,0,24,24]
	var palette := [Color("75564a"),Color("654b44"),Color("52403d"),IRON,ASH,IRON,Color("644b46")]
	for row in counts.size():
		var n:int = counts[row]
		if n==0: continue
		@warning_ignore("integer_division")
		var segments := 48/n
		for k in n:
			var step := TAU/n
			var a := step*(k+.5*(row%2))
			var bevel := .026 if row!=6 else .049
			var top := .041 if row==6 else .025
			var shade:Color = palette[row]*_rng.randf_range(.88,1.12)
			for j in segments:
				var start := a+j*TAU/48.
				var end := start+TAU/48.
				if j==0: start+=.012/radii[row+1]
				if j==segments-1: end-=.012/radii[row+1]
				var r:float = radii[row]
				var outer:float = radii[row+1]
				var p := _rad(start,r+.012,top)
				var q := _rad(end,r+.012,top)
				var u := _rad(start,outer-bevel,top)
				var v := _rad(end,outer-bevel,top)
				_quad(p,q,v,u,shade)
				var t := _rad(start,outer,.014)
				var w := _rad(end,outer,.014)
				_quad(u,v,w,t,shade*clampf(1.1+.62*cos(start),.65,1.9))
				if row==6:
					var base := t-UP*1.414
					var bottom := w-UP*1.414
					_quad(t-UP*.085,w-UP*.085,bottom,base,shade*.61)
					_quad(t,w,w-UP*.085,t-UP*.085,Color("b46739"))
	# Straps fastened to the outer course. The gap along +Z receives the bridge.
	for deg in [0.,43.,137.,180.,221.,245.,295.,319.]:
		var axis := _rad(deg_to_rad(deg),1.,0.)
		var side := UP.cross(axis)
		_plate(axis*4.69,side*.205,axis*.43,.067,IRON.lightened(.074))
		_bolt(axis*4.7,.068,.083)
		_quad(axis*5.06-side*.18,axis*5.06+side*.18,
			axis*5.06+side*.18-UP*.93,axis*5.06-side*.18-UP*.93,IRON)

func _plate(p:Vector3,u:Vector3,v:Vector3,y:float,ink:Color):
	var a := p-u-v
	var b := p+u-v
	var c := p+u+v
	var d := p-u+v
	var s := u.normalized()*.035
	var t := v.normalized()*.035
	var h := UP*y
	var e := a+s+t+h
	var f := b-s+t+h
	var g := c-s-t+h
	var k := d+s-t+h
	_quad(e,f,g,k,ink)
	_quad(a,b,f,e,COPPER)
	_quad(b,c,g,f,LIGHT.darkened(.27))
	_quad(c,d,k,g,COAL)
	_quad(d,a,e,k,ASH)

func _bolt(p:Vector3,y:float,r:float):
	var ctr := p + UP*(y+.028)
	for i in 6:
		var a := i*TAU/6.
		var b := (i+1)*TAU/6.
		var u := _rad(a,r,y)
		var v := _rad(b,r,y)
		var s := _rad(a,r*.7,y+.028)
		var t := _rad(b,r*.7,y+.028)
		_quad(p+u,p+v,p+t,p+s,LIGHT if i<2 else ASH)
		_tri(ctr,p+s,p+t,COPPER)

func _rails():
	for sign_x in [-1.,1.]:
		var rail:Vector3 = X*(1.55*sign_x)
		_plate(rail-Z*10.35,X*.221,Z*5.65,.028,ASH)
		_plate(rail-Z*10.35,X*.102,Z*5.65,.061,IRON.lightened(.07))
		for i in 5:
			var p := rail-Z*(5.25+i*2.38)
			_plate(p,X*.32,Z*.116,.079,IRON)
			for sign_side in [-1.,1.]:
				_bolt(p+X*(.22*sign_side),.079,.05)
	# A curved iron stop ties the rails back into the disc.
	for i in 16:
		var a := PI*1.5+(i-8)*.046
		var b := a+.046
		_quad(_rad(a,5.,.056),_rad(b,5.,.056),_rad(b,5.28,.056),_rad(a,5.28,.056),IRON)
		_quad(_rad(a,5.28,.056),_rad(b,5.28,.056),_rad(b,5.31,0.),_rad(a,5.31,0.),COPPER)

# Coordinates of the original hand-drawn motif on a 2-D design grid. The
# sprite-like silhouette is actually extruded into the horizontal stone.
func _at(p:Vector2,y:float)->Vector3:
	return RIGHT*((p.x-854.)/57.6)+NEAR*((p.y-486.)/35.6)+UP*y

func _curve(c:Array,t:float)->Vector2:
	return Vector2(c[0],c[1]).bezier_interpolate(Vector2(c[2],c[3]),Vector2(c[4],c[5]),Vector2(c[6],c[7]),t)

func _plume(a:Array,b:Array,tint:Color,y:float):
	# Each vane has a dark recess, a bright broken bevel and two sloping
	# faces either side of the shaft. Curves share their base and tip.
	var n := 21 if _detail else 12
	var prev := PackedVector3Array()
	for i in n+1:
		var t := float(i)/n
		var left := _curve(a,t)
		var right := _curve(b,t)
		var wave:=sin(t*PI)
		var feather:=wave*(.043+.027*sin(t*PI*3.))
		var rib := left.lerp(right,.38+.065*sin(6.*t))
		var inner:=left.lerp(right,.72)
		var tooth:=wave*(.056+.078*cos(24.*t))
		right=right.lerp(rib,tooth)
		var line := PackedVector3Array([
			_at(left+Vector2(0,4),.031),_at(left,y-.025),
			_at(left.lerp(right,.08),y+feather*.38),_at(rib,y+.026+feather),
			_at(rib.lerp(inner,.092),y+.021+feather),_at(inner,y+.005+feather*.42),
			_at(left.lerp(right,.92),y-.009),_at(right,y-.025),
			_at(right+Vector2(0,5),.033)])
		if i>0:
			var value := _rng.randf_range(.94,1.06)
			var bright := clampf(1.18-.5*t,.64,1.22)
			var colors := [ASH,LIGHT*bright,tint*(value*bright),LIGHT*(.87*bright),tint*(value*.78),tint*(value*.58),COAL,ASH]
			for j in 8:
				_quad(prev[j],line[j],line[j+1],prev[j+1],colors[j])
		prev = line

func _crest(points:Array,y:float,ink:Color):
	var polygon := PackedVector2Array()
	for i in range(0,points.size(),2):
		polygon.append(Vector2(points[i],points[i+1]))
	var ids := Geometry2D.triangulate_polygon(polygon)
	for i in range(0,ids.size(),3):
		_tri(_at(polygon[ids[i]],y),_at(polygon[ids[i+1]],y),_at(polygon[ids[i+2]],y),ink)
	for i in polygon.size():
		var a := polygon[i-1]
		var b := polygon[i]
		_quad(_at(a,y),_at(b,y),_at(b,.028),_at(a,.028),COAL)

func _bird():
	# Outer flight feathers, then the inner flight and the short throat fan.
	_plume([664,541,743,610,893,526,973,546],[664,541,710,645,856,522,973,546],PLUME,.072)
	_plume([696,515,757,563,860,548,928,558],[696,515,741,582,828,565,928,558],PLUME,.076)
	_plume([757,578,861,594,982,483,1042,478],[757,578,862,653,992,517,1042,478],PLUME,.078)
	_plume([852,614,958,573,980,486,1042,474],[852,614,966,607,1033,564,1042,474],PLUME,.078)
	_plume([1003,591,1057,516,1034,469,1008,450],[1003,591,1087,544,1066,485,1008,450],COPPER,.078)
	_plume([1040,578,1108,492,1034,454,1008,450],[1040,578,1109,537,1071,459,1008,450],PLUME,.083)
	_plume([1088,502,1056,467,1038,456,1008,450],[1088,502,1077,465,1040,447,1008,450],PLUME,.082)
	_plume([782,521,896,582,1075,480,1006,450],[782,521,881,635,1108,474,1006,450],Color("ba8051"),.092)
	_plume([957,508,982,518,1042,479,1007,451],[957,508,1004,542,1049,469,1007,451],PLUME,.077)
	_plume([1080,461,1054,447,1037,442,1007,451],[1080,461,1051,456,1033,452,1007,451],COPPER,.086)
	# Hooked bill, cheek, brow and amber eye in individual planes.
	_crest([965,433,967,423,972,418,987,416,1008,419,1028,427,1045,429,
		1034,433,1069,444,1037,444,1021,458,1009,460,993,455,982,456,976,462,
		978,451,993,443,984,434,973,430],.075,ASH)
	_crest([965,431,967,422,974,417,987,416,1013,420,1038,431,1013,427,
		1002,431,1000,441,989,431,976,426],.088,LIGHT)
	_crest([968,426,983,417,995,423,1002,439,998,445,991,434,979,426],.099,Color("ab6040"))
	_crest([989,417,1010,419,1031,428,1023,427,1009,425,1002,429],.1,PLUME)
	_crest([998,426,1007,436,1016,437,1029,433,1067,443,1031,441,1010,455,
		1000,446,1003,440],.093,PLUME)
	_crest([976,458,978,450,996,441,989,449],.098,LIGHT)
	_crest([1006,430,1011,428,1018,432,1012,434,1008,433],.109,Color("ffcd63"))
