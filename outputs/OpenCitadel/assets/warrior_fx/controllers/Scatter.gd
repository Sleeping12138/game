extends Node3D
## World-space pools. Spin separately from the hero; one batch per rock shape and per sprite.
const Y=Vector3.UP
var parent_fx
var pools={}
var active=[]
var rng=RandomNumberGenerator.new()
var exhaust=GPUParticles3D.new()
var next_cloud=0.
var next_spark=0.
var next_rock=0.
var mask=[]
var max_count=0
var peak_ground_error=0.
var burst_points=[]
func register_pool(key,shape,capacity):
	var node=MultiMeshInstance3D.new()
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_colors=true
	m.mesh=shape
	m.instance_count=capacity
	m.visible_instance_count=0
	node.multimesh=m
	add_child(node)
	pools[key]=m
func plane(key,tex,additive,cap):
	var quad=QuadMesh.new()
	quad.size=Vector2.ONE
	var mat=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture=tex
	mat.disable_fog=true
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	mat.render_priority=6 if additive else -4
	quad.material=mat
	register_pool(key,quad,cap)
func setup(f):
	parent_fx=f
	for i in 5:
		var shape=f.models["Debris"+str(i)].duplicate()
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_is_srgb=true
		shape.surface_set_material(0,mat)
		register_pool(i,shape,12)
	plane(5,preload("../textures/dust.png"),false,94)
	plane(6,null,false,240)
	plane(7,preload("../textures/flare.png"),true,46)
	plane(8,preload("../textures/diverge.png"),true,28)
	plane(9,preload("../textures/grit.png"),false,32)
	exhaust.emitting=false
	exhaust.one_shot=true
	exhaust.local_coords=false
	exhaust.fixed_fps=60
	exhaust.use_fixed_seed=true
	exhaust.seed=380
	exhaust.lifetime=.42
	exhaust.explosiveness=.86
	exhaust.visibility_aabb=AABB(Vector3(-8,-4,-8),Vector3(16,10,16))
	var mat=ParticleProcessMaterial.new()
	mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING
	mat.emission_ring_axis=Y
	mat.emission_ring_height=.24
	mat.emission_ring_radius=2.4
	mat.emission_ring_inner_radius=.9
	mat.gravity=Y*1.8
	mat.direction=Y
	mat.spread=43
	mat.initial_velocity_min=1.4
	mat.initial_velocity_max=4.2
	mat.scale_min=.036
	mat.scale_max=.092
	mat.color_ramp=GradientTexture1D.new()
	var ramp=Gradient.new()
	ramp.colors=PackedColorArray([Color("ffe88f"),Color("fa8926"),Color("b1372200")])
	ramp.offsets=PackedFloat32Array([0.,.39,1.])
	mat.color_ramp.gradient=ramp
	exhaust.process_material=mat
	var spark=QuadMesh.new()
	spark.size=Vector2(.56,1.7)
	var gold=StandardMaterial3D.new()
	gold.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.vertex_color_use_as_albedo=true
	gold.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	gold.billboard_keep_scale=true
	gold.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	spark.material=gold
	exhaust.draw_pass_1=spark
	add_child(exhaust)
func clear_all():
	for m in pools.values():m.visible_instance_count=0
	active.clear()
	exhaust.emitting=false
	exhaust.hide()
	next_rock=0.
	next_cloud=0.
	next_spark=0.
	burst_points.clear()
	rng.seed=1549
func budget(value):
	return roundi(value*[.31,.66,1.][parent_fx.q]*parent_fx.par[9])
func flash(at,fin):
	if not parent_fx.on(10):return
	var count=budget(27 if fin else 12)
	if count<=0:return
	exhaust.amount=count
	exhaust.position=at+Y*.14
	exhaust.show()
	exhaust.restart()
func chip(k,layer,at,v,life,w,h,color,g=0.,turn=0.,angle=0.):
	if active.size()>=404:return
	active.append([k,layer,at,v,life,life,w,h,Color(color),g,turn,angle])
func rand(a,b):return rng.randf_range(a,b)
func ground(v):return parent_fx.stage.arena.ground(v)
func sand(at,a,fin):
	var f=parent_fx
	var d=Vector3.RIGHT.rotated(Y,a)
	var r=rand(2.1,5.9) if fin else rand(2.35,5.55)
	var pt=at+d*r
	pt.y=ground(pt)
	if absf(at.y-pt.y)>1.95:return
	var v=(Y.cross(d)*rand(1.6,3.5)+d*(rand(2.,4.5) if fin else rand(.62,1.6)))*f.par[5]
	var w=rand(1.46,2.46)*(1.42 if fin else 1.)
	var col=Color("f6cc92" if f.stage.s.d.floor!=1 else "bcb8b2")
	col.a=rand(.65,.98)
	chip(5,8,pt+Y*.19,v+Y*rand(.31,1.02),rand(.41,.64),w*1.21,w*.72,col,0.,rand(-1.,1.),rand(-.35,.35))
	if f.q and rng.randf()<.33:chip(9,8,pt+Y*.24,v+Y*2.,.33,1.,.75,"c99b6b",9.,1.)
func toss(at,a,kick):
	var d=Vector3.RIGHT.rotated(Y,a)
	var pt=at+d*rand(1.9,5.35)
	pt.y=ground(pt)+.046
	if absf(at.y-pt.y)>1.8:return
	var size=rand(.085,.217)*(1.28 if kick else 1.)
	var vel=Y.cross(d)*rand(3.9,6.3)+d*rand(.54,3.6 if kick else 1.52)+Y*rand(2.4,5.35)
	chip(rng.randi_range(0,4),9,pt,vel,.68,size,size,"ffffff",17.8,rand(5.,14.),a)
func shower(at,velocity,layer,n,metal=false):
	for i in budget(n):
		var v=velocity.rotated(Y,rand(-.81,.81))+Y*rand(-1.,5.5)
		var w=rand(.25,.84)
		chip(6,layer,at,v*rand(.59,1.41),rand(.14,.36),w,rand(.042,.112),("d6edff" if metal else ["fff2bb","ffab32","ffe488","ff7634"][i%4]),8.)
func contact(at,vel,metal):
	chip(7,11,at,Vector3.ZERO,.17,1.82,1.52,"bce4ff" if metal else "ffdb8b")
	chip(8,11,at,Vector3.ZERO,.195,2.22,2.22,"65ceff" if metal else "ff8c28")
	shower(at,vel,11,11,metal)
	if parent_fx.q>0:
		chip(5,11,at,vel*.19,.27,.81,.73,"b88761b0",2.)
func erupt(at,fin):
	var f=parent_fx
	flash(at,fin)
	if f.on(8):
		for i in budget(19 if fin else 8):sand(at,i*2.4,fin)
	if f.q and f.on(9):
		for i in roundi(budget(15 if fin else 7)*f.par[10]):toss(at,i*2.4,fin)
	if fin and f.on(12):
		for j in 21:
			var dv=Vector3.RIGHT.rotated(Y,j*2.4)
			cover(at,dv)
		chip(8,12,at+Y*.46,Y,.23,6.6,4.55,"ffb433")
		chip(7,12,at+Y*.44,Y,.185,7.,3.6,"fff0a6")
func cover(at,dv):
	var r=rand(1.75,4.4)
	chip(6,12,at+Y*.19+dv*r,dv*rand(6.,14.)+Y*rand(1.,5.),.23,rand(.65,1.55),rand(.027,.066),"ffde7d",7.)
func spawn(t,dt,at,ang,dir):
	var f=parent_fx
	var den=f.par[9]*[.34,.64,1.][f.q]
	if den<=0.:return
	if t<.62 and f.on(7) and t>=next_spark:
		next_spark=t+.025/den
		var v=Vector3.RIGHT.rotated(Y,rand(0,TAU))*rand(1.6,2.7)
		chip(6,7,at+v+Y*rand(.38,1.8),-v*2.9+Y*.6,.32,.27,.036,"ffc26c")
	if t<.48 or t>4.78:return
	if t>=next_cloud and f.on(8):
		next_cloud=t+.031/den
		sand(at,ang-1.6+rand(-.4,.4),false)
	if f.q and f.on(9) and t>=next_rock and f.par[10]>.01:
		next_rock=t+.057/(den*f.par[10])
		toss(at,rand(0.,TAU),false)
	if t>=next_spark:
		next_spark=t+.018/den
		if f.on(7):
			var dv=Vector3.RIGHT.rotated(Y,t*9.3)*rand(.51,1.03)
			chip(6,7,at+dv+Y*.26,(Y+Y.cross(dv)*.55)*rand(2.,4.6),rand(.19,.47),.18,.057,"ff592b",2.)
		if f.on(10) and t>.7:
			var dv=Vector3.RIGHT.rotated(Y,ang-dir*rand(.3,1.76))
			var pt=at+dv*rand(4.79,6.35)*f.par[0]+Y*rand(.45,1.48)
			var velocity=(Y.cross(dv)*dir*rand(5.4,10.)+dv*rand(-1.,3.2)+Y*rand(-1.,4.))
			chip(6,10,pt,velocity,rand(.115,.32),rand(.27,.76),rand(.043,.082),"ffd358" if rng.randf()<.65 else "ff7731",6.)
func tick(dt,at):
	var f=parent_fx
	var view=f.stage.cam.global_basis
	for m in pools.values():m.visible_instance_count=0
	if not f.on(10):exhaust.hide()
	max_count=maxi(max_count,active.size())
	for j in range(active.size()-1,-1,-1):
		var a=active[j]
		a[4]-=dt
		if a[4]<=0. or not f.on(a[1]):
			active.remove_at(j)
			continue
		var m=pools[a[0]]
		var k=m.visible_instance_count
		if k>=m.instance_count:continue
		var p=a[2]
		var v=a[3]
		if a[0]<5:
			v=v.rotated(Y,dt*.98)
		v.y-=dt*a[9]
		p+=v*dt
		if a[0]<=5 and a[1] in [8,9]:
			var y=ground(p)
			if y<-16. or (y-p.y>.54):
				active.remove_at(j)
				continue
			if p.y<y+.028:
				if a[0]<5:
					a[4]=minf(a[4],.135)
					v=Vector3(v.x*.31,absf(v.y)*.16,v.z*.31)
				p.y=y+.028
			if a[0]==5:
				p.y=clampf(p.y,y+.099,y+.58)
				peak_ground_error=maxf(peak_ground_error,absf(p.y-y))
		a[2]=p
		a[3]=v
		a[11]+=a[10]*dt
		var u=1.-a[4]/a[5]
		var hue=a[8]
		var b=view*Basis(Vector3.BACK,a[11])
		var s=1.-u*u
		if a[0]<5:
			hue=Color(1.37,1.24,1.11)
			b=Basis(Vector3(.45,.31,.84).normalized(),a[11])
			s=smoothstep(0.,.17,a[4])
		elif a[0] in [5,9]:
			hue.a*=smoothstep(0.,.115,u)*(1.-smoothstep(.18,1.,u))*(f.par[11] if a[1]==8 else 1.)
			s=.63+u*.96
		elif a[0]==6:
			b=view*Basis(Vector3.BACK,atan2(v.dot(view.y),v.dot(view.x)))
			hue.a*=s
		else:
			hue.a*=s
			s=.63+u
		m.visible_instance_count=k+1
		m.set_instance_transform(k,Transform3D(b.scaled_local(Vector3(a[6]*s,a[7]*s,maxf(.001,a[6]*s))),p))
		m.set_instance_color(k,hue)
func _exit_tree():parent_fx=null
