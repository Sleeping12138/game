extends RefCounted
## Drifting lamps and their broken reflections use exactly the same world
## positions. Six lanes stay clear of the stone bridge and waterfall edge.
const LANES=[
	[Vector2(2.06,5.79),Vector2(4.92,5.22)],
	[Vector2(5.41,5.52),Vector2(7.86,2.53)],
	[Vector2(8.05,-2.46),Vector2(6.57,-4.44)],
	[Vector2(6.46,-4.36),Vector2(2.71,-7.04)],
	[Vector2(-3.42,-11.06),Vector2(-3.73,-14.31)],
	[Vector2(1.35,-14.49),Vector2(1.99,-11.67)]
]
const CHAMBERS={
	"veil":Vector4(.93,.18,.16,1.),"roots":Vector4(.99,.38,.06,1.),
	"spring":Vector4(.04,.67,.86,1.),"chime":Vector4(.98,.59,.18,1.)
}
const EMPTY=Vector3(0.,0.,-7.)
var lights:Array[Node3D]=[]
var glints:=PackedVector2Array()
var waves:=PackedVector3Array([EMPTY,EMPTY,EMPTY,EMPTY])
var cursor:=0
var feet:Dictionary={}
var next:=0.
var active:=true
var fog:Node3D
var state:Dictionary
var room:=""
var drift:MultiMeshInstance3D
var last_drift:=-1.
var drift_mode:=-1

func install(land,host):
	state=host.d
	drift=MultiMeshInstance3D.new()
	drift.name="MaplesOnWater"
	drift.multimesh=MultiMesh.new()
	drift.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	drift.multimesh.mesh=land.library.meshes.drift[1]
	drift.multimesh.instance_count=36
	drift.multimesh.visible_instance_count=0
	drift.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drift.material_override=land.library.material
	drift.custom_aabb=AABB(Vector3(-8.,-3.,-17.),Vector3(20.,5.,25.))
	host.add_child(drift)
	fog=Node3D.new()
	fog.name="ShoreMist"
	host.add_child(fog)
	for lane in LANES:
		var lamp:=Node3D.new()
		lamp.name="LotusLight"
		host.add_child(lamp)
		land.place(lamp,"lotus",Vector3.ZERO,.76+.093*(lights.size()%3))
		lights.append(lamp)
		glints.append(lane[0])
	for pos:Vector3 in [Vector3(4.,.068,5.),Vector3(6.,.055,-5.),Vector3(.5,-1.364,-10.4),Vector3(-2.33,-1.4,-15.5)]:
		land._sheet(fog,pos,land.RIGHT*7.3,Vector3.UP*1.72,6)

func _wakes(t:float,land):
	if t<next and t>=next-.121:return
	next=t+.12
	for id in state.get("enemies",{}):
		var e:Dictionary=state.enemies[id]
		var p:Vector3=e.pos
		var level:float=land.water.level_at(p)
		if e.dead or not is_finite(level) or p.y>level+.42 or e.get("lift",0.)>.9:
			feet.erase(id)
			continue
		var old:Vector3=feet.get(id,EMPTY)
		var gap:=Vector2(old.x,old.y).distance_squared_to(Vector2(p.x,p.z))
		if feet.has(id) and (t-old.z<.24 or (gap<.079 and t-old.z<1.24)):continue
		var wake:=Vector3(p.x,p.z,t)
		feet[id]=wake
		waves[cursor]=wake
		cursor=(cursor+1)%waves.size()
	land.water._surface.set_shader_parameter("crossings",waves)

func tick(t:float,player:Vector3,land):
	var here:String=state.get("choices",{}).get("court_room","")
	if here!=room:
		room=here
		land.stone.set_shader_parameter("chamber",CHAMBERS.get(room,Vector4.ZERO))
	var near:=Vector2(player.x,player.z).distance_squared_to(Vector2(2.,-5.))<39.*39.
	var detailed:bool=land.high_detail
	fog.visible=near and detailed
	if near!=active:
		active=near
		for lamp in lights:lamp.visible=active
	drift.visible=near
	if not near:
		last_drift=-1.
		return
	_float_leaves(t,land)
	for i in lights.size():
		var lane:Array=LANES[i]
		var f:=.5+.48*sin(t*(.324+i*.0081)+i*1.639)
		var p:Vector2=lane[0].lerp(lane[1],f)
		p+=Vector2(cos(t*.774+i*1.376),sin(t*.62+i))*.137
		var pos:=Vector3(p.x,0,p.y)
		var lamp:=lights[i]
		lamp.visible=(detailed or i%2==0) and is_finite(land.water.level_at(pos))
		if not lamp.visible:
			glints[i]=Vector2(400.,400.)
			continue
		pos.y=land.water.calc_water_height(pos)+.037
		lamp.position=pos
		lamp.rotation=Vector3(.057*sin(t*1.73+i),i+t*.119,.09*cos(t*1.73+i))
		glints[i]=p
	land.water._surface.set_shader_parameter("lotus",glints)
	_wakes(t,land)

# Tide and buoyancy share the exact wave interpolation used by swimming.
# Only the near river spends CPU time here. Fade at lane ends before wrapping.
func _float_leaves(t:float,land):
	var count:=36 if land.high_detail and not land.library.mobile else 12
	if drift_mode==count and t>=last_drift and t-last_drift<(.031 if count==36 else .061):return
	last_drift=t
	drift_mode=count
	var index:=0
	for k in count:
		var lane:Array=LANES[k%LANES.size()]
		var f:=fposmod(t*(.069+.021*(k%4))+k*.382,1.)
		var tangent:Vector2=(lane[1]-lane[0]).normalized()
		var p:Vector2=lane[0].lerp(lane[1],f)+tangent.orthogonal()*(sin(k*2.59)*.659+.084*sin(t*1.2+k))
		var pos:=Vector3(p.x,0,p.y)
		if not is_finite(land.water.level_at(pos)):continue
		pos.y=land.water.calc_water_height(pos)+.012
		var size:=(.584+.124*(k%5))*smoothstep(0.,.149,minf(f,1.-f))
		var angle:=k*1.723+t*.181+.267*sin(t*.955+k)
		var basis:=Basis(Vector3.UP,angle).scaled_local(Vector3.ONE*maxf(size,.001))
		drift.multimesh.set_instance_transform(index,Transform3D(basis,pos))
		index+=1
	drift.multimesh.visible_instance_count=index
