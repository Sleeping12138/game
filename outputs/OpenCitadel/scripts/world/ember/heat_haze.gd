extends RefCounted
## Only transfer nearby coals and wake cards. Keep the original random phases,
## paired gas bubbles and camera-relative ash volume across sector changes.
var clouds:=MultiMeshInstance3D.new()
var mat:=ShaderMaterial.new()
var refract:=ShaderMaterial.new()
var sharp:=false
var dust:MultiMeshInstance3D
var zones:={}
var ash:=[]
var last:=Vector3.INF
var mobile:=false
var tier:=-1
func store(at:Vector3,data:Color,haze:bool):
	var index=Vector2i(floori(at.x/12.),floori(at.z/12.))
	if not zones.has(index):zones[index]=[]
	zones[index].append([at,data,haze])
func _init(parent,source,cinders,budget):
	mobile=budget
	dust=cinders
	var mm=dust.multimesh
	for i in mm.instance_count:
		var color:Color=mm.get_instance_custom_data(i)
		if color.r>.85:ash.append(color)
		else:store(mm.get_instance_transform(i).origin,color,false)
	for a in source:
		var seed_phase=fposmod(a[0].x*.2567+a[0].z*.834,1.)
		store(a[0],Color(a[2]*.5,a[1]*.2,seed_phase,1.),true)
	mat.shader=preload("res://scripts/world/ember/heat_haze.gdshader")
	mat.set_shader_parameter("convection",preload("res://assets/environment/ember/v004/flow.png"))
	if not mobile:
		refract.render_priority=-13
		refract.shader=preload("heat_lens.gdshader")
		refract.set_shader_parameter("convection",mat.get_shader_parameter("convection"))
	mm=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	mm.mesh=QuadMesh.new()
	mm.instance_count=source.size()
	clouds.multimesh=mm
	clouds.material_override=mat
	clouds.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	clouds.custom_aabb=dust.custom_aabb
	parent.add_child(clouds)
func advance(time,hero,focus,quality):
	clouds.visible=quality>0
	if quality==0:
		tier=0
		return
	var high=quality==2 and not mobile and focus<.01
	if sharp!=high:
		sharp=high
		clouds.material_override=refract if high else mat
	var material=clouds.material_override
	material.set_shader_parameter("hero",hero)
	material.set_shader_parameter("clock",time)
	material.set_shader_parameter("focus",focus)
	if last.distance_squared_to(hero)<6.25 and quality==tier:return
	tier=quality
	last=hero
	var small=mobile or quality==1
	var i:=0
	var j:=0
	var mm=dust.multimesh
	var fog=clouds.multimesh
	for phase in ash:
		if small and phase.g>.43:continue
		mm.set_instance_transform(i,Transform3D.IDENTITY)
		mm.set_instance_custom_data(i,phase)
		i+=1
	for x in range(floori(hero.x/12.)-2,floori(hero.x/12.)+3):
		for y in range(floori(hero.z/12.)-2,floori(hero.z/12.)+3):
			for pt in zones.get(Vector2i(x,y),[]):
				if pt[0].distance_squared_to(hero)>(302. if small else 442.):continue
				if pt[2]:
					if small and pt[1].r<.2 and pt[1].b>.19:continue
					fog.set_instance_transform(j,Transform3D(Basis.IDENTITY,pt[0]))
					fog.set_instance_custom_data(j,pt[1])
					j+=1
				else:
					if small and pt[1].g>.65:continue
					mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,pt[0]))
					mm.set_instance_custom_data(i,pt[1])
					i+=1
	mm.visible_instance_count=i
	fog.visible_instance_count=j
