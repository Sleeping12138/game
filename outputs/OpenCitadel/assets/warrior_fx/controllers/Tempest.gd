extends "EmberStorm.gd"
## V3. One edge tracks sword angle. Air keeps the momentum released at each cut.
## There is no damage loop here. Contact and landing events are supplied by the warrior.
var group=[]
var shade=MeshInstance3D.new()
var bodies=PackedVector4Array()
var body_count=0
var focus=Vector3.ZERO
var fold_angle=0.
var fold_side=-1.
var last_swap=-1.
var moment=0.
var fly=[]
var impact_axis=0.

var sparks_3d=preload("Slipstream.gd").new()

func init(st):
	super.init(st)
	for path in ["RazorTide","UpdraftFang","SkyCleave","Sunbreak"]:
		var glb=load("res://assets/warrior_fx/meshes/"+path+".glb").instantiate()
		models[path]=glb.find_children("*","MeshInstance3D",true,false)[0].mesh
		glb.free()
	for i in 2:brand("tide"+str(i),"RazorTide",0,2-i)
	for i in 4:brand("rake"+str(i),"UpdraftFang",1,0)
	brand("over","SkyCleave",2,5)
	brand("burst","Sunbreak",3,1)
	bodies.resize(10)
	add_child(sparks_3d)
	var mat=ShaderMaterial.new()
	mat.shader=preload("../shaders/pressure.gdshader")
	mat.render_priority=-10
	shade.mesh=QuadMesh.new()
	shade.mesh.size=Vector2(2,2)
	shade.extra_cull_margin=100.
	shade.material_override=mat
	shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.hide()
	add_child(shade)
	bounce.omni_range=8.6
	bounce.light_color=Color("ff7a22")

func brand(key,model,kind,priority):
	make(key,model,"tempered",priority)
	make(key+"Glow",model,"incandescence",priority+2)
	for suffix in ["","Glow"]:
		var piece=layers[key+suffix]
		group.append(piece)
		piece.extra_cull_margin=4.
		piece.material_override.set_shader_parameter("blade_type",float(kind))
func warmup():
	super.warmup()
	man.preheat("shatter")
func begin(id,branch=-1):
	super.begin(id,branch)
	fold_angle=tip_ang
	fold_side=-1.
	last_swap=-1.
	moment=stamp
	impact_axis=tip_ang
func clear_all():
	super.clear_all()
	fly.clear()
	shade.hide()
	sparks_3d.reset()
func instances():
	if cast or fading:return super.instances()
	var n=super.instances()+int(shade.visible)+sparks_3d.multimesh.visible_instance_count
	for x in group:n+=int(x.visible)
	return n
func burst(id,n,pos,axis,strong):
	super.burst(id,n,pos,axis,strong)
	if strong:
		impact_axis=atan2(-axis.z,axis.x)
		if on(12) and q>0 and par[12]>.01:
			cue(man,"shatter",Transform3D(Basis(Y,impact_axis).scaled(Vector3.ONE*par[0]*minf(1.12,par[12])),pos+Y*.09),12)
	else:
		var d=1. if n%2==0 or n>=11 else -1.
		fly.push_front([stamp,tip_ang,d,phase,n])
		if fly.size()>4:fly.pop_back()
func project_bodies(at):
	focus=at+Y*.94
	body_count=0
	var view=stage.cam.global_basis.transposed()
	# The stage may have hundreds of sleeping actors. Only mask nearby visible bodies.
	for e in stage.s.c.near:
		if body_count>=10:break
		if e.dead or e.pos.distance_squared_to(at)>100.:continue
		var h=clampf(stage.s.c.Stats.stats(e.kind).h*.5,.48,1.95)
		var p=view*(e.pos+Y*(h+e.lift)-focus)
		bodies[body_count]=Vector4(p.x,p.y,p.z,.92/(h*h))
		body_count+=1
func edge(name_id,xf,amount,seed,front,decay,light,bright=1.):
	if amount<.01 or decay>=1. or front<.001:return
	var node=layers[name_id]
	var args={"moment":moment,"salt":seed,"reveal":front,"erosion":decay,"width":par[1],"rough":par[6],"origin":focus}
	if q>0 and light>.0:
		args.shine=light*amount*par[3]
		bind(layers[name_id+"Glow"],xf,args)
		args.erase("shine")
	args.power=amount
	args.lightness=par[3]*bright
	args.burn=sin(9.*stamp+seed)*.47+.53
	args.bodies=bodies
	args.body_count=body_count
	bind(node,xf,args)
func backdrop(pos,charge,full,now):
	if not on(7) or q==0:
		shade.hide()
		return
	var w=charge*.88+full*.81+smoothstep(beats.back()-.41,beats.back()-.093,now)*(1.-smoothstep(beats.back()+.023,beats.back()+.52,now))*.87
	var surge=1.-smoothstep(0.,.246,absf(now-beats[0]))
	surge+=1.-smoothstep(0.,.34,absf(now-beats.back()))
	var dim=stage.get_viewport().get_visible_rect().size
	if w<=.003:shade.hide()
	else:bind(shade,Transform3D(Basis.IDENTITY,pos),{"weight":w,"surge":surge,"clock":moment,"ratio":float(dim.x)/maxf(1.,dim.y)})
func charge_up(at,progress,amp):
	if not on(7):return
	var k=par[0]
	for i in (2 if q==0 else 3):
		var theta=fold_angle*.33+progress*progress*4.46+i*2.094
		var size=(1.-progress*progress*.63)*(.94+.06*sin(i+4.*progress))
		var b=turn(theta,.04*sin(i+progress*5.),1.,k*size,.61*size+.13)
		edge("rake"+str(i),Transform3D(b,at+Y*(.06+.72*progress)),amp*(.84+.08*i),.4+2.4*i,.29+.84*smoothstep(.01,.48,progress),.13,.89,.99)
	if q:
		bounce.light_energy=maxf(bounce.light_energy,amp*2.8)
func sweep(at,volume,crescendo,beat):
	if not on(1):return
	var root=layers.main0
	var radius=par[0]*(.94+.049*beat)
	var side=fold_side
	if root.visible:
		var axis=root.basis.x
		fold_angle=atan2(-axis.z,axis.x)
		side=signf(root.basis.determinant())
		if side!=fold_side:
			fold_side=side
			last_swap=stamp
	else:
		fold_angle+=side*dt_prev*9.7*par[5]
	var b=turn(fold_angle+.17*side,.062*sin(moment*6.),side,radius,.82+beat*.21+.22*crescendo)
	var xf=Transform3D(b,at+Y*.24)
	var build=smoothstep(.0,.121,stamp-last_swap)
	var unspool=1.
	for k in range(1,10):
		var d=beats[k]-.154-stamp
		if d>0. and d<.088:unspool=smoothstep(.0,.088,d)
	var bite=.164+.836*unspool
	edge("tide0",xf,volume*bite,2.25,.31+.77*build,.04+.1*(1.-beat),1.04)
	if q>0 and par[4]>1.1:
		var theta=phase*.85+1.36+.16*sin(6.4*moment)
		var v=turn(theta,.035*cos(4.*stamp),1.,.88*radius,1.08+.42*crescendo)
		edge("tide1",Transform3D(v,at+Y*.17),volume*.8,1.47,.96,.24,.37,.93)
func lift(at,volume,crescendo,beat):
	if not on(5):return
	var size=par[0]
	var height=par[7]
	var strength=par[8]*volume
	var index=0
	for h0 in fly:
		if index>=[1,2,3][q]:break
		var age=(stamp-h0[0])/(1.09+.08*sin(h0[4]))
		if age>=1. or age<0.:continue
		var k=smoothstep(.0,.166,age)*(1.-smoothstep(.61,.99,age))
		var spin=h0[2]
		var theta=h0[1]+spin*(.22+(phase-h0[3])*(.83-.31*age))
		var radius=(.82+.16*age+.027*sin(h0[4]))*size
		var high=minf(.94,.3+age*.88+.16*crescendo+.14*sin(h0[4]*4.1))*height
		var b=turn(theta,.056*sin(moment*4.+index),spin,radius,high)
		edge("rake"+str(index),Transform3D(b,at+Y*(.11+.49*age)),k*strength,h0[4]*.587,.23+smoothstep(.0,.37,age)*.9,smoothstep(.47,1.,age)*.88,.91)
		index+=1
	# Sustained, skyward cutting front. It carries through the change of hand direction.
	var b=turn(.596*phase+.79,.056,1.,size*.94,height*minf(.958,.66+.16*sin(5.8*moment)+.13*beat+.21*crescendo))
	edge("rake3",Transform3D(b,at+Y*.16),strength*.91,6.2,1.08,.13,.62)
func climax(at,t):
	var end=beats.back()
	var windup=end-.385
	if t>=windup and t<end+.226 and on(1):
		var u=(t-windup)/(end-windup)
		var f=stage.p.face.normalized()
		var b=Basis(f,f.cross(Y),-Y)
		b=b.rotated(b.y,lerpf(1.33,-.36,smoothstep(.29,1.035,u)))
		b=b.scaled_local(Vector3(.99,1.26,1.07)*par[0])
		edge("over",Transform3D(b,at+Y*.61),smoothstep(.0,.38,u),3.91,1.1,smoothstep(1.01,1.56,u),1.43)
	if not heavy or not on(12):return
	var age=t-end
	if age<0. or age>.76:return
	var expel=1.-pow(1.-minf(1.,age/.297),3.)
	var high=(.28+1.03*sin(PI*pow(minf(1.,age/.76),.76)))*(1.-smoothstep(.27,.73,age))
	var b=turn(impact_axis+.39*expel,.0,1.,par[0]*(.29+.697*expel),maxf(.007,high*par[0]))
	edge("burst",Transform3D(b,impact_at),par[12]*(1.-smoothstep(.29,.68,age)),.42,.43+.64*expel,smoothstep(.143,.641,age),1.2)
	if q:
		bounce.position=impact_at+Y*1.96
		bounce.light_energy=par[12]*(1.-smoothstep(.01,.55,age))*6.96
func tick(dt,s):
	super.tick(dt,s)
	if not cast and not fading:return
	var t=stamp
	var at=stage.p.position if cast else impact_at
	var first=beats[0]
	var end=beats.back()
	var prep=smoothstep(.0,first-.12,t)
	var tension=smoothstep(.0,.19,t)*(1.-smoothstep(first-.31,first-.12,t))
	var volume=smoothstep(first-.236,first+.042,t)*(1.-smoothstep(end-.48,end-.149,t))
	var crescendo=smoothstep(beats[6],beats[10],t)
	var beat=1.-smoothstep(.0,.224,absf(t-beats[clampi(fired-1,0,beats.size()-1)]))
	moment+=dt*par[5]
	project_bodies(at)
	backdrop(at,tension,volume,t)
	if tension>.001:charge_up(at,prep,tension)
	if volume>.001:
		sweep(at,volume,crescendo,beat)
		lift(at,volume,crescendo,beat)
		if q and on(1):
			bounce.position=at+Y*1.68+X.rotated(Y,fold_angle)*2.27
			bounce.light_energy=(1.3+1.81*beat+1.08*crescendo)*volume*par[3]
	climax(at,t)
	sparks_3d.advance(self,at,tension,volume,beat,crescendo)
