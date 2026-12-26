extends RefCounted
const Focus=preload("res://scripts/combat/actor_focus.gd")
var focus:Focus
## Mesh-only changes. All animation, events, colliders and the health bar stay on
## their original owner. Project the standing envelope, never an attack pose.
const BASE="res://assets/monsters/crimson/"
const PATH=BASE+"levels/%s/"
const FILES=["LOD0.glb","LOD1.glb","LOD3.glb","dye.png","surface.png","relief0.png","relief1.png","relief2.png"]
const EDGES=[Vector3(146,64,23),Vector3(212,99,36),Vector3(279,132,49)]
static var library:={}
# Count each on-screen actor once per sampling window in the active viewport.
static var visits:={}
static var sample_end:=-1
static var dense_until:=-1
static var viewport_id:=0
static var compact:=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var actor:Node3D
var coat:ShaderMaterial
var parts:Dictionary
var family:Dictionary
var directory:String
var tier:=2
var height:float
var gates:Vector3
var next:=0
var swaps:=0
var last_gesture:=-1.

# Only check the manifest here. The other meshes stream in on demand.
static func available(model:String)->bool:
	if not ResourceLoader.exists(BASE+model+".glb"):return false
	var folder:=PATH%model
	for file in FILES:
		if not ResourceLoader.exists(folder+file):return false
	return true

static func shade(p:ShaderMaterial,n:String):
	var folder:=PATH%n
	p.set_shader_parameter("dye",load(folder+"dye.png"))
	p.set_shader_parameter("surface_map",load(folder+"surface.png"))

func fit(body:Node3D,components:Dictionary,mat:ShaderMaterial,row:Dictionary,scale_by:float):
	actor=body
	parts=components
	coat=mat
	directory=PATH%row.model
	height=maxf(row.h,1.05)*scale_by
	gates=EDGES[row.rank]*(1.39 if compact else 1.)
	if not library.has(row.model):
		var meshes:={}
		for name in parts:meshes[name]=parts[name].mesh
		library[row.model]={2:meshes}
	family=library[row.model]
	shade(coat,row.model)
	next=actor.get_instance_id()%6
	surface(2)

func surface(level:int):
	var relief=load(directory+"relief%d.png"%level) if level<3 and (level!=2 or not compact) else null
	coat.set_shader_parameter("relief",relief)
	coat.set_shader_parameter("bump",relief!=null)

func change(level:int):
	if tier==level:return
	if not family.has(level):
		var target:Node=(load(directory+"LOD%d.glb"%level) as PackedScene).instantiate()
		var meshes:={}
		for part in target.find_children("*","MeshInstance3D",true,false):
			meshes[String(part.name)]=part.mesh
			var original=parts.get(String(part.name))
			assert(original!=null and original.skin.get_bind_count()==part.skin.get_bind_count())
			if OS.is_debug_build():
				for j in part.skin.get_bind_count():
					assert(original.skin.get_bind_name(j)==part.skin.get_bind_name(j))
		target.free()
		assert(meshes.size()==parts.size())
		family[level]=meshes
	for name in parts:parts[name].mesh=family[level][name]
	surface(level)
	tier=level
	swaps+=1

func select(px:float,dense:=false,live:=false):
	var to:=tier
	var edge:=gates
	if dense:
		edge.x*=1.38
		edge.y*=1.39 if compact else 1.81
	while to>0 and px>edge[to-1]*1.10:to-=1
	while to<3 and px<edge[to]*.90:to+=1
	change(focus.project(to) if live and focus else to)

func refresh(clock:float,wind:float):
	coat.set_shader_parameter("silk_clock",clock)
	if wind!=last_gesture:
		coat.set_shader_parameter("gesture",wind)
		last_gesture=wind
	next-=1
	if next>0 or not actor.is_inside_tree():return
	next=6
	var vp:=actor.get_viewport()
	var cam:=vp.get_camera_3d()
	if not cam:return
	var at:=actor.global_position
	if cam.is_position_behind(at):return
	var q:=cam.unproject_position(at)
	var p:=cam.unproject_position(at+cam.global_basis.y*height)
	# Standardize view coverage to 720p. A larger display does not alter combat.
	var frame:=Engine.get_process_frames()
	if viewport_id!=vp.get_instance_id():
		viewport_id=vp.get_instance_id()
		dense_until=-1
		sample_end=-1
	if frame>=sample_end:
		sample_end=frame+12
		visits.clear()
	var rect:=vp.get_visible_rect()
	if rect.has_point(q):
		visits[actor.get_instance_id()]=true
		if visits.size()>=9:dense_until=frame+48
	select(p.distance_to(q)*720./maxf(1.,rect.size.y),frame<dense_until,true)
