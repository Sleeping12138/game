extends RefCounted
const Kit=preload("res://scripts/world/ember/kit.gd")
const Sun=preload("res://scripts/world/ember/heart.gd")
const Bridge=preload("res://scripts/world/ember/bridge.gd")
const R=Kit.R
const N=Kit.NEAR
const Y=Vector3.UP
const Village=preload("res://scripts/world/ember/quarter.gd")
const Smith=preload("res://scripts/world/ember/industry.gd")
var iron=ShaderMaterial.new()
var plumes=ShaderMaterial.new()
var host
var hubs
var fires=[]
var steam=[]
var focus:=0.
var furnace:=0.
var strike:=0.
var last_tick:=-1.
var span=Bridge.new()
var gas_node:Node3D
var root:Node3D
const SITES={"foundry":"heart","forge":"smith","master":"railway","shaft":"storage","cache_a":"vault",
	"altar":"temple","shop":"market","depot":"ruins","quay":"ruins","cache_c":"ravine","viaduct":"basalt"}
static func builder(id):
	if not SITES.has(id):return preload("res://scripts/world/ember/workyards.gd").new()
	if id=="foundry":return Sun.new()
	if id in ["forge","master","shaft","cache_a"]:return Smith.new()
	return Village.new()

# Build once without meshes or physics nodes. These are the same rotated boxes
# and flame anchors used by the visible props, translated to each seed's hubs.
static var profiles:={}
static func survey(plan,outer:=false):
	for id in plan.hubs:
		if id=="cache_b" or SITES.has(id)==outer:continue
		if not profiles.has(id):
			var part=builder(id)
			part.call(SITES.get(id,id))
			profiles[id]=[part.footprints,part.fires]
		var axes=Kit.axes()
		for box in profiles[id][0]:
			var at=axes*box[0]
			plan.block_box(plan.hubs[id]+Vector2(at.x,at.z),box[1],axes*Basis(Y,box[2]))
		for fire in profiles[id][1]:
			if id=="foundry" or fire[0].y>2.:continue
			var at=axes*fire[0]
			var center=plan.hubs[id]+Vector2(at.x,at.z)
			plan.sources.append(Vector3(center.x,plan._xyz(plan.hubs[id]).y,center.y))
	if outer:return
	for side in [-1.,1.]:
		plan.block_box(plan.hubs.cache_b+Vector2(side*Bridge.WINCH_SIDE,Bridge.WINCH_Z),Bridge.WINCH_SIZE,Basis.IDENTITY)

func _init(owner,layout,relics,castings):
	host=owner
	hubs=layout.districts
	iron.shader=preload("res://scripts/world/ember/iron.gdshader")
	root=Node3D.new()
	root.name="CastingDistrict"
	host.add_child(root)
	span.mould=castings
	span.construct(root,pos("cache_b"),iron,host)
	for id in hubs:
		if id=="cache_b":continue
		var part=builder(id)
		part.mould=castings
		part.start(root,pos(id),iron)
		part.call(SITES.get(id,id))
		finish(part)
	for at in layout.get("ember_grates",[]):
		var grate=Kit.new()
		grate.mould=castings
		grate.start(root,at,iron)
		grate.cyl(Y*.036,.57,.078,Kit.EDGE,.21,8)
		grate.cyl(Y*.09,.45,.056,Kit.ORE,.99,8)
		for x in [-.27,-.09,.09,.27]:
			grate.box(Vector3(x,.14,0),.073,.076,.82,Kit.BLACK)
		grate.fire(Y*.11,1.18)
		finish(grate)
	var t=PackedVector3Array()
	var uv=PackedVector2Array()
	for f in fires:relics._flare(t,uv,f[0]+Y*(.53*f[1]),f[1])
	relics._emit(root,t,PackedColorArray(),uv,relics._flame)
	plumes.shader=preload("res://scripts/world/ember/vents.gdshader")
	t.clear()
	uv.clear()
	for v in steam:
		for j in 6:
			var mid=v[0]+Vector3(sin(j*2.4)*.27,.14*j,.17*cos(j*2.1))
			for coord in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(-1,-1),Vector2(1,-1),Vector2(1,1)]:
				t.append(mid)
				uv.append(coord*v[1]*.64)
	gas_node=Node3D.new()
	root.add_child(gas_node)
	relics._emit(gas_node,t,PackedColorArray(),uv,plumes)
func finish(k):
	k.bake()
	steam.append_array(k.vents)
	fires.append_array(k.fires)
func tick(time,player):
	span.update(time,player)
	var target:=1. if host.d.locked else 0.
	focus=target if last_tick<0. else move_toward(focus,target,maxf(time-last_tick,0.)*2.)
	# Boss state and hammer strokes use the saveable game clock only.
	var boss:Dictionary=host.d.get("enemies",{}).get("ember_boss",{})
	furnace=-1. if host.d.get("boss_dead",false) else (float(boss.get("phase",1)-1)*.5 if host.d.locked else 0.)
	var age:=fposmod(float(time)+.28,3.14)
	if age>3.14-1.e-7:age=0.
	iron.set_shader_parameter("impact_time",age)
	var lift:=smoothstep(.15,1.83,age)
	var fall:=clampf((age-2.62)/.52,0.,1.)
	var press:=lerpf(-.455,1.32,lift*(1.-fall*fall))
	strike=1.-smoothstep(.0,.33,age)
	iron.set_shader_parameter("press",press)
	iron.set_shader_parameter("strike",strike)
	iron.set_shader_parameter("furnace",furnace)
	last_tick=time
	iron.set_shader_parameter("focus",focus)
	iron.set_shader_parameter("clock",time)
	plumes.set_shader_parameter("clock",time)
	iron.set_shader_parameter("observer",player)
func atlas():
	iron.set_shader_parameter("plan_view",true)
	gas_node.visible=false

func pos(id):
	var v:Vector2=hubs[id]
	var level:float={"cache_c":2.34,"altar":1.82,"foundry":1.82}.get(id,1.04)
	return Vector3(v.x,level,v.y)
