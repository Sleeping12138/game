extends RefCounted
## A single non-colliding skin for river banks and the bridge in each parcel.
## The bank follows the saved wet cells, including their one-cell border.
const Plan=preload("res://scripts/world/crimson/plan.gd")
const Rim=preload("res://scripts/world/terraces.gd")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const ROCK=Color("524962")
const COPING=Color("87717b")
var verts:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var rng:=RandomNumberGenerator.new()
var waterline:=0.

func _face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	var n:=verts.size()
	verts.append(a)
	verts.append(b)
	verts.append(c)
	verts.append(d)
	# Store the local water level in the unused alpha channel. The basin
	# and the main river can meet on opposite faces of the same rock.
	color.a=.5+.25*waterline
	for j in 4:colors.append(color)
	for j in [0,1,2,0,2,3]:indices.append(n+j)

# Two courses of chipped facets around a flatter top. The different cuts
# at each corner leave small triangular gaps between stones.
func _block(top:Vector3,along:Vector3,across:Vector3,height:float,ink:Color,rough:float):
	var lip:=PackedVector3Array()
	var crown:=PackedVector3Array()
	var foot:=PackedVector3Array()
	var a:=along
	var b:=across
	for i in 4:
		var chip:=rng.randf_range(.18,.36)+rough*rng.randf_range(.02,.42)
		for offset:Vector3 in [a+b*(1.-chip),a*(1.-chip*.54)+b]:
			var v:=offset*rng.randf_range(1.-.21*rough,1.+.13*rough)
			var tilt:=rng.randf_range(-.019,.028)*rough
			lip.append(top+v-UP*(rng.randf_range(.038,.081)-tilt))
			crown.append(top+v*rng.randf_range(.72,.91)+UP*tilt)
			foot.append(top+v*rng.randf_range(.85,1.1)-UP*height)
		var temp:=a
		a=b
		b=-temp
	for i in 8:
		var j:=(i+1)%8
		var normal:=(lip[i]+lip[j]-2.*top).normalized()
		var light:=clampf(.45+normal.dot(Vector3(-.32,0,-.35)),.14,.99)
		_face(foot[i],foot[j],lip[j],lip[i],ink*(.27+.39*light))
		_face(lip[i],lip[j],crown[j],crown[i],ink*(.55+.94*light))
	for k in range(0,8,2):
		_face(crown[k],crown[k+1],crown[(k+2)%8],top+UP*.012,ink*rng.randf_range(.89,1.09))

func _bridge(origin:Vector3):
	for x in range(4,12):
		var dx:=x+.5-8.
		var h:=.14+Plan.STEP*minf(3.,floorf(4.5-absf(dx)))
		var slope:=-Plan.STEP*signf(dx) if absf(dx)>1. else 0.
		for side:float in [-1.,1.]:
			var center:=Vector3(x+.5,h,side*1.84)-origin
			var rail:=center+UP*(.34-.5*absf(slope))
			var span:=(X+UP*slope)*.5
			_block(rail-UP*.17,span*1.05,Z*.204,.54,Color("594959"),.1)
			_block(rail,span,Z*.232,.24,COPING*rng.randf_range(.87,1.09),.12)
			if absf(dx)>3.:
				_block(center+UP*.415,X*.26,Z*.272,.57,ROCK,.08)
				_block(center+UP*.486,X*.318,Z*.326,.153,COPING,.1)
			else:
				var arch:=Vector3(x+.5,.55-.075*dx*dx,side*2.01)-origin
				_block(arch,(X-UP*.15*dx)*.51,Z*.13,.258,Color("77606f"),.1)

func _shore(t:Dictionary):
	for z in 8:
		for x in 8:
			var i:=(z+1)*10+x+1
			if t.depth[i]>0. or t.rock[i] or t.trail[i]==255:continue
			var center:=Vector3(x-3.5,t.ground[i],z-3.5)
			for k in 4:
				var j:int=i+Rim.NEIGHBOR[k]
				if t.depth[j]<=0.:continue
				var axis:Vector3=Rim.NORMAL[k]
				var side:=axis.cross(UP)
				var edge:=center+axis*rng.randf_range(.38,.52)
				waterline=t.levels[j]
				var rise:=rng.randf_range(.035,.178)
				var height:=maxf(.31,center.y+rise-waterline+.08)
				var width:=rng.randf_range(.26,.42)
				var span:=side*rng.randf_range(.45,.65)+axis*rng.randf_range(-.145,.145)
				_block(edge+UP*rise,span,axis*width,height,ROCK*rng.randf_range(.76,1.15),1.)
				if rng.randf()<.34:
					var toe:=edge+axis*(width+.076)+side*rng.randf_range(-.42,.42)
					toe.y=waterline+rng.randf_range(.04,.145)
					_block(toe,side*.27,axis*.21,.264,ROCK*.8,1.)

func build(node:Node3D,t:Dictionary,ink:Material):
	rng.seed=t.seed
	for a in t.decor:
		if a.kind=="bridge":_bridge(t.pos)
	_shore(t)
	if verts.is_empty():return
	var buf:=[]
	buf.resize(Mesh.ARRAY_MAX)
	buf[Mesh.ARRAY_VERTEX]=verts
	buf[Mesh.ARRAY_COLOR]=colors
	buf[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,buf)
	mesh.surface_set_material(0,ink)
	var bank:=MeshInstance3D.new()
	bank.name="RiverStones"
	bank.mesh=mesh
	bank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(bank)
