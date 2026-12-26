extends RefCounted
## One short, tapered incision on the surface facing the camera. Draw directly
## into the existing skill or sword batch, with no per-target nodes or lights.
const Response=preload("res://scripts/combat/strike_response.gd")
const WHITE:=Color("fffce4")

static func _sliver(mesh:ImmediateMesh,at:Vector3,ray:Vector3,width:Vector3,tint:Color):
	mesh.surface_set_color(tint)
	mesh.surface_add_vertex(at-ray*.78)
	mesh.surface_add_vertex(at-width)
	mesh.surface_add_vertex(at+width)
	mesh.surface_add_vertex(at+width)
	mesh.surface_add_vertex(at-width)
	mesh.surface_add_vertex(at+ray)

static func draw(mesh:ImmediateMesh,view:Basis,point:Vector3,face:Vector3,id:int,tone:Color,size:float,u:float,detail:bool):
	var xy:=Response.axis(view,face,id)
	var axis:=view.x*xy.x+view.y*xy.y
	var side:=view.z.cross(axis)
	var k:=1.-smoothstep(.18,1.,u)
	var ray:=axis*size*(.74+.31*smoothstep(0.,.40,u))
	var offset:=point+ray*(u*.53-.07)
	var width:=size*(.014+.057*k)
	_sliver(mesh,offset,ray*1.07,side*width*2.2,Color(tone,.52*k))
	_sliver(mesh,offset,ray,side*width,Color(WHITE,k))
	_sliver(mesh,point,(side+axis*.28)*size*.43,axis*width*.86,Color(WHITE,k*k))
	if detail:
		_sliver(mesh,offset+side*size*.14-ray*.19,ray*.67,side*width*.41,Color(WHITE,k))
		_sliver(mesh,offset-side*size*.18+ray*.29,ray*.53,side*width*.49,Color(tone,k))
