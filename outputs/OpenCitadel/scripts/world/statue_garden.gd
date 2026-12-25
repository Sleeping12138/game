extends RefCounted
## A saved statue owns just an ID, a pose and (when needed) its footing.
## These details are derived from the terrain at load time. They are all visual.
const U:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const Wash=preload("res://scripts/world/statue_garden.gdshader")
const Batch=preload("res://scripts/world/masonry.gd")
const Relic={
	"keeper":preload("res://assets/environment/statues/garden/bowl.glb"),
	"owl":preload("res://assets/environment/statues/garden/waystone.glb"),
	"stag":preload("res://assets/environment/statues/garden/sword.glb"),
	"toad":preload("res://assets/environment/statues/garden/lotus.glb"),
	"fox":preload("res://assets/environment/statues/garden/lamp.glb"),
}
const SPAN={"keeper":1.10,"owl":.69,"stag":1.22,"toad":1.25,"fox":.99}
const LEAVES=["#5d934c","#729d45","#94b752","#528b62"]
const AUTUMN=["#a66c32","#c78a36","#966433","#a0a142"]
const SHORE=["#49a285","#78ae56","#92c567","#60af67"]
const ROCK=["#566573","#65737c","#48555f","#596363"]
const PAVING=["#7a827a","#747e7d","#768280","#77776e"]
var center:Vector3
var facing:Basis
var kind:String
var span:float
var lift:float
var stepped:bool
var cells:={}
var ash:=false
var brush
var garden:Node3D
var leaves:Array

static func parcel(p:Vector3) -> Vector2i:
	return Vector2i(floori((p.x+4.)/8.),floori((p.z+4.)/8.))

func _init(o:Dictionary,parcels:Dictionary):
	center=o.pos
	# In these local drawing coordinates +X is screen-right, +Z the approach.
	facing=Basis(U,o.yaw+PI)
	kind=o.statue
	lift=o.get("lift",0.)
	stepped=o.has("footing")
	span=SPAN[kind]
	ash=parcels[parcel(center)].biome=="ash"
	leaves=SHORE if kind=="toad" else (AUTUMN if ash else LEAVES)
	for z in range(-4,5):
		for x in range(-4,5):
			if x*x+z*z>20:continue
			var p:=center+Vector3(x,0,z)
			var t:Dictionary=parcels.get(parcel(p),{})
			if not t or t.kind!="field":continue
			var i:=floori(p.x-t.pos.x)+5+10*(floori(p.z-t.pos.z)+5)
			if t.depth[i]>0. or t.trail[i]>0 or absf(t.surface[i]-center.y)>.68:continue
			if t.has("deck") and t.deck.grow(.55).has_point(Vector2(p.x,p.z)):continue
			cells[Vector2i(x,z)]=t.surface[i]-center.y

# Pull larger pieces back from a step instead of spanning a gap in the terrain.
func _at(x:float,z:float,pad:=.0) -> Vector3:
	var pos:=facing*Vector3(x,0,z)
	var cell:=Vector2i(roundi(pos.x),roundi(pos.z))
	if not cells.has(cell):return Vector3.INF
	pos.y=cells[cell]
	if pad>0.:
		for delta in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if cells.get(cell+delta,INF)==pos.y:continue
			var shift:=maxf(0.,(pos.x-cell.x)*delta.x+(pos.z-cell.y)*delta.y+pad-.50)
			pos-=Vector3(delta.x,0,delta.y)*shift
	return facing.transposed()*pos

func _ground():
	var xyz:=PackedVector3Array()
	var uv:=PackedVector2Array()
	var normals:=PackedVector3Array()
	for cell in cells:
		var p:=Vector3(cell.x,cells[cell]+.012,cell.y)
		for step in [X+Z,Z-X,-X-Z,-X-Z,X-Z,X+Z]:
			var v:Vector3=facing.transposed()*(p+step*.5)
			xyz.append(v)
			normals.append(U)
			uv.append(Vector2(v.x,v.z))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_NORMAL]=normals
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var mat:=ShaderMaterial.new()
	mat.shader=Wash
	mat.set_shader_parameter("spring",kind=="toad")
	mat.set_shader_parameter("lantern",kind=="fox")
	mat.set_shader_parameter("autumn",ash)
	mat.set_shader_parameter("width",span)
	var node:=MeshInstance3D.new()
	node.name="WornEarth"
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh=mesh
	node.layers=2
	garden.add_child(node)

func _pick(colors:Array) -> Color:
	return brush.tone(brush.choose(colors))

func _f(lo:float,hi:float) -> float:
	return brush.f(lo,hi)

# Uneven edges, bevelled tops, patches of moss rising over the weather side.
func _stone(p:Vector3,rx:float,rz:float,h:float,angle:float,color:Color,moss:=false):
	if not p.is_finite():return
	var side:=X.rotated(U,angle)*rx
	var front:=Z.rotated(U,angle)*rz
	var points:=[]
	for corner in [Vector2(-.76,-1),Vector2(.64,-1),Vector2(1,-.54),Vector2(1,.54),
			Vector2(.62,1),Vector2(-.82,1),Vector2(-1,.44),Vector2(-1,-.51)]:
		points.append((side*corner.x+front*corner.y)*_f(.84,1.04))
	var top:=p+U*h
	var cap:=_pick(leaves)*.86
	for j in points.size():
		var a:Vector3=points[j-1]
		var b:Vector3=points[j]
		var lo:=p-U*.045
		var u:=p+a+U*h*.63
		var v:=p+b+U*h*.63
		var c:=top+a*.86
		var d:=top+b*.86
		brush.tri(lo+a,lo+b,u,color*.55)
		brush.tri(u,lo+b,v,color*.61)
		var tint:=color*_f(.84,1.05)
		brush.tri(u,c,d,tint*.87)
		brush.tri(u,d,v,tint*.9)
		brush.tri(top,d,c,tint)
		if moss and j>=3:
			var tip:=U*.009
			var j0:=top+a*(.17+.18*sin(j*2.6))+tip
			var j1:=top+b*(.17+.18*sin((j+1)*2.6))+tip
			brush.tri(c+tip,d+tip,j0,cap*_f(.84,1.06))
			brush.tri(d+tip,j0,j1,cap*.96)
			brush.tri(c+tip,u+a*.04-U*_f(.0,h*.52),d+tip,cap*.83)

# Dress exposed edges of a footing with staggered courses, each descending
# to its own terrain sample. This also hides the seam under a raised GLB.
func _retaining_wall():
	if not stepped:return
	var extent:Vector2={"keeper":Vector2(1.04,.80),"owl":Vector2(.70,.59),
		"stag":Vector2(1.298,.981),"fox":Vector2(.965,.797),"toad":Vector2(1.269,.903)}[kind]
	for face in 4:
		var a:=face*PI*.5
		var side:=X.rotated(U,a)
		var outward:=Z.rotated(U,a)
		var width:=extent.x if face%2==0 else extent.y
		var depth:=extent.y if face%2==0 else extent.x
		var count:=ceili(3.6*width)
		var half:=width/count
		for j in count:
			var q:=side*(2*j-count+1)*half+outward*(depth-.086)
			if kind=="toad":q.z-=.19
			var p:=_at(q.x,q.z)
			if not p.is_finite() or p.y>=lift-.025:continue
			var h:=lift-p.y
			var rows:=ceili(h/.327)
			for row in rows:
				var base:=p+U*(row*h/rows)+side*((row-.5)*.068)
				_stone(base,half*1.19,_f(.18,.258),h/rows+.022,a,_pick(ROCK),j%3==1)
	if kind=="toad":
		var spill:=_at(0.,1.498)
		if spill.is_finite() and spill.y<lift:
			var start:=Vector3(0,lift+.05,1.49)
			brush.blade(start-X*.043,start+X*.043,spill+X*.069,spill-X*.038,Color("6ac6d4"),.17)

func _bank():
	# Back and shoulders grow from larger fallen blocks into small split stones.
	# Break the line in front so the player can step up to the carving.
	for sign_x in [-1.,1.]:
		var side:float=sign_x
		var k:float=1. if side<0 else .77
		for i in 5:
			var z:float=-1.33+.48*i
			var x:float=side*(span+_f(.04,.34)+.14*i)
			var p:=_at(x,z,.41)
			if not p.is_finite():continue
			var h:=k*_f(.32,.56)*(1.-.15*i)
			var c:=_pick(ROCK)
			_stone(p,_f(.33,.52),_f(.26,.44),h,_f(-.4,.4),c,true)
			if i==1 and kind in ["stag","owl"]:
				_stone(p+U*(h-.074),.32,.28,.27,.12,c*.89,true)
			if i%2==0:
				var bud:=_at(x+.36*side,z+.12)
				if bud.is_finite():brush.herbs(bud,_f(.51,.96),leaves)
		for j in 3:
			var p:=_at(side*(span+_f(.0,.53)),.64+j*.23,.19)
			if not p.is_finite():continue
			_stone(p,_f(.14,.31),.175,_f(.08,.21),_f(-.4,.4),_pick(ROCK),true)
			brush.herbs(p+U*.05,_f(.36,.62),leaves,6)
		var fern:=_at(side*(span+.81),-.68)
		if fern.is_finite():brush.fern(fern,_f(.91,1.26),leaves)
	# Loose flakes of the stone edging fade into the neighbouring ground.
	for j in 23:
		var angle:=_f(-2.53,2.53)
		var dist:=span+_f(.57,1.98)
		var p:=_at(sin(angle)*dist,-cos(angle)*dist,.113)
		if not p.is_finite():continue
		var size:=_f(.04,.159)
		brush.b.add("oct",p+U*size*.22,Vector3(1.8,.84,1.2)*size,brush.choose(ROCK),U*angle)

func _road():
	var count:=5 if kind=="owl" else 4
	for i in count:
		var z:=span+.18+.58*i
		var x:=sin(z*1.91)*(.52 if kind=="fox" else .26)
		for side in [-1.,1.]:
			if i==count-1 and side<0.:continue
			var p:=_at(x+side*_f(.27,.34),z+_f(-.072,.072),.33)
			if not p.is_finite():continue
			_stone(p,_f(.27,.41),_f(.208,.3),_f(.038,.093),_f(-.33,.33),_pick(PAVING),i%3==0)
			if i>0:
				var tuft:=_at(p.x+side*.303,p.z)
				if tuft.is_finite():brush.herbs(tuft,.17,leaves,4)

# The upper edge touches the actual front bevel of the model, even when
# the footing rises above a stepped hillside. Leave the centre glyph clear.
func _weather():
	var edge:Vector2={"keeper":Vector2(.80,.235),"owl":Vector2(.59,.26),
		"stag":Vector2(.981,.32),"fox":Vector2(.797,.287)}[kind]
	var green:=["#68914d","#809d44","#4b743e","#74954c"]
	var browns:=["#7a8440","#818945","#967f39","#97a046"]
	var moss:=browns if ash else green
	for side:float in [-1.,1.]:
		var size:float=.91 if side>0 else .64
		if kind=="owl":size*=.74
		var corner:=_at(span*.77*side,edge.x+.044)
		if not corner.is_finite():continue
		var top:=edge.y+lift
		var coat:=_pick(moss)
		# Low stones, a crest of lichen and several short drooping fronds.
		var h:=maxf(.12,top-corner.y)
		_stone(corner,.34*size,.231,h*.8,side*.21,_pick(ROCK),true)
		var crown:=Vector3(corner.x,top-.065,edge.x-.076)
		_stone(crown,.38*size,.22,.108,side*.156,coat)
		for j in 4:
			var q:=crown+X*side*(j-1.7)*.147*size
			q.y=top+.024
			var a:=q+Z*_f(.10,.18)+U*.015
			var end:=a-U*_f(.096,.244)+Z*.055+X*_f(-.05,.05)
			var w:=X*_f(.042,.085)
			var c:=_pick(moss)*_f(.78,1.12)
			brush.tri(q-w,q+w,a,c)
			brush.tri(q+w,a+w,a,c*.94)
			brush.blade(a-w,a+w,end+U*.072,end-X*.016,c*.93)
		brush.herbs(crown+U*.068,.345,moss,5)
		# Smaller fragments recede below the approach slabs.
		for i in 4:
			var x:float=side*(span*.77-.16*i)
			var q:=_at(x,edge.x+_f(.055,.30),.12)
			if not q.is_finite():continue
			_stone(q,_f(.12,.205),.153,_f(.051,.139),_f(-.48,.46),_pick(moss)*.74)
			if i<2:brush.herbs(q+U*.025,.325,leaves,5)

func _offering(x:float,z:float,k:float,turn:float,lean:=.0):
	var spot:=_at(x,z,.31*k)
	if not spot.is_finite():return
	var node:Node3D=Relic[kind].instantiate()
	node.rotation=Vector3(0,PI+turn,lean)
	node.scale=Vector3.ONE*k
	node.position=spot-U*.028
	if kind=="toad":
		node.position.y=spot.y+.019
	elif kind=="fox":
		if z<1.:
			var height:=.39 if z<0. else .213
			_stone(spot,.404,.382,height,turn,_pick(ROCK),true)
			node.position.y+=height
			spot.y+=height
		brush.wisp(spot+U*.55*k,Color("ffae47"),.54*k)
		brush.wisp(spot+U*.41*k,Color("ff702d"),.81*k)
	elif kind=="stag":
		_stone(spot,.31,.246,.137,turn,_pick(ROCK),true)
	garden.add_child(node)

func _blooms(x:float,z:float,tint:Color,n:int):
	for i in n:
		var p:=_at(x+_f(-.33,.33),z+_f(-.29,.29))
		if not p.is_finite():continue
		var h:=_f(.185,.46)
		var center:=p+U*h
		brush.herbs(p,.255,leaves,4)
		brush.b.box(p+U*h*.5,Vector3(.019,h,.019),"#738c53")
		for j in 5:
			var d:=X.rotated(U,j*TAU/5.+i)
			var q:=center+d*.088+U*.056
			var w:=d.cross(U)*.042
			brush.blade(center,q+w-d*.03,q,q-w-d*.03,tint*_f(.85,1.16),.31)

func _details():
	match kind:
		"keeper":
			_offering(-1.35,1.00,.97,.42)
			_offering(-1.84,.6,.72,-.27)
			_offering(1.03,1.18,.59,.16)
			_blooms(-1.93,1.14,Color("ffcf7b"),5)
			_blooms(1.29,.73,Color("fff3c0"),7)
		"owl":
			_offering(-1.24,.37,1.16,.28,-.27)
			_offering(1.33,-.88,.79,-.47,.32)
			_blooms(-1.35,.85,Color("c6b3ff"),5)
		"stag":
			_offering(-1.71,.29,1.29,.20,.27)
			_offering(-2.19,-.44,.93,-.3,-.22)
			_offering(1.76,-.73,1.02,-.35,-.35)
			_blooms(-1.66,.55,Color("ff8851"),6)
		"toad":
			for i in 10:
				var angle:=i*.41-1.89
				var p:=_at(sin(angle)*1.31,1.3+cos(angle)*.86,.166)
				if p.is_finite():_stone(p,.242,.148,_f(.042,.13),angle,_pick(ROCK),true)
			_offering(-.61,1.58,.91,.41)
			_offering(.642,1.291,.66,-.24)
			for side in [-1.,1.]:
				var q:=_at(side*1.57,.407)
				if q.is_finite():brush.reeds(q,.87)
		"fox":
			_offering(-1.65,.33,1.04,.16)
			_offering(1.52,-1.06,.76,-.18)
			_offering(-1.36,1.95,.61,-.24)
			_blooms(-1.22,.88,Color("ffc167"),5)
	# Soft motes fill only the shoulders. The face and the carving stay legible.
	var light:=Color("ffd777") if kind in ["fox","keeper","stag"] else Color("74ffde")
	for i in 6:
		var side:=1. if i%2 else -1.
		var p:=_at(side*(span+_f(.26,1.09)),_f(-1.79,.9))
		if p.is_finite():brush.wisp(p+U*_f(.51,1.67),light,_f(.119,.218))

func paint(root:Node3D,tile:Dictionary,cover):
	if cells.is_empty():return
	garden=Node3D.new()
	garden.name="StatueGarden_"+kind
	garden.transform=Transform3D(facing,center-tile.pos)
	root.add_child(garden)
	brush=cover
	brush.rr.seed=hash([kind,center])
	brush.b=Batch.new(garden,false)
	_ground()
	_retaining_wall()
	_bank()
	if kind!="toad":
		_road()
		_weather()
	_details()
	brush.b.finish()
	brush.flush(garden)
	brush=null
	garden=null
