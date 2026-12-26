extends RefCounted
## Presentation only. One state per live actor, never serialized into an encounter.
const Quality=preload("res://scripts/environment/quality.gd")
const Contact=preload("res://scripts/combat/ember/foot.gdshader")
static var plane:PlaneMesh
static var ink:ShaderMaterial
static var compact:=OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
var stamp:MeshInstance3D
var radius:float
var near_tier:=3
var min_tier:=0
var floor_at:=Vector3.INF
var ground_y:=0.
var casters:Array=[]
var casting:=false
var applied:=false

func attach(body:Node3D,figure:Node3D,r:float):
	radius=clampf(r,.29,2.8)
	casters=figure.find_children("*","MeshInstance3D",true,false)
	if not plane:
		plane=PlaneMesh.new()
		plane.size=Vector2.ONE
		ink=ShaderMaterial.new()
		ink.shader=Contact
	stamp=MeshInstance3D.new()
	stamp.name="GroundContact"
	stamp.mesh=plane
	stamp.material_override=ink
	stamp.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stamp.hide()
	body.add_child(stamp)

func reuse():
	near_tier=3
	floor_at=Vector3.INF
	stamp.hide()

func project(raw:int)->int:
	return maxi(min_tier,mini(near_tier,raw))

func update(c,e:Dictionary,body:Node3D):
	var rank:int=e.rank
	var dist:=body.global_position.distance_to(c.player.global_position)
	var high:=not compact and Quality.read(c.run.settings)==Quality.HIGH
	var boss:bool=rank==2 and (c.d.locked or dist<15.)
	var close:=4.1 if rank==0 else 5.6
	var medium:=8.4 if rank==0 else 11.
	# Reserve the best silhouette for direct melee and the boss during mass attacks.
	var dense:bool=c.dense_near and not boss
	if dense:
		close=2.48 if rank==0 else 2.86
		medium=4.35 if rank==0 else 5.25
	min_tier=0 if high else 1
	if boss or dist<close+(.82 if near_tier==0 else 0.):
		near_tier=0
	elif dist<medium+(1.2 if near_tier<=1 else 0.):
		near_tier=1
	else:
		near_tier=3
	# Keep shadow casters to the nearby ring. Shared draw meshes follow the same pose.
	var reach:float=(4.35 if casting else 3.65) if dense else (12. if casting else 10.5)
	var enabled:bool=high and (boss or dist<reach)
	if not applied or enabled!=casting:
		casting=enabled
		applied=true
		for part in casters:
			part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casting else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var at:Vector3=e.pos
	var unit=c.abyss.by_id.get(e.id) if c.abyss else null
	var concealed:bool=unit!=null and unit.last_clip in ["submerged","tunnel","roost"]
	if dist>15. or e.get("dead",false) or concealed or e.get("mode","") in ["submerged","swim","dive"]:
		stamp.hide()
		return
	if at.distance_squared_to(floor_at)>.004:
		floor_at=at
		ground_y=c.world.ground(at)
	var lift:float=unit.lift if unit!=null else e.get("lift",0.)
	var h:=maxf(0.,at.y-ground_y+lift)
	stamp.visible=ground_y-at.y<.16 and h<2.75
	if stamp.visible:
		var span:=radius*lerpf(2.65,1.48,clampf(h/2.7,0.,1.))
		stamp.position=Vector3(0,ground_y-at.y+.032,0)
		stamp.scale=Vector3(span,1.,span*.84)

