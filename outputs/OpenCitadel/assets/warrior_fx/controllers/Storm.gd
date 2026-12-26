extends Node3D
## Visual endpoint driven by battle_strokes.gd. Reads poses, never schedules damage.
const Y=Vector3.UP
const X=Vector3.RIGHT
const MODELS=["PrimarySlash","SecondaryHook","SecondaryBarb","SecondaryNeedle","SpiralLow","SpiralLift","OuterWindArc","FinalShockwave","Guillotine","Debris0","Debris1","Debris2","Debris3","Debris4"]
const B=preload("res://scripts/warrior_skills/book.gd")
var stage
var q=2
var par=[]
var enabled=[]
var models={}
var layers={}
var trail=preload("SteelTrail.gd").new()
var dust=preload("Scatter.gd").new()
var eff=preload("EffekseerVFXAdapter.gd").new()
var man=preload("ManekiVFXAdapter.gd").new()
var pending=[]
var stamp=0.
var style=0
var cast=false
var fading=false
var ended=0.
var contacts=0
var hit_total=0
var tip_ang=0.
var previous_ang=0.
var direction=1.
var speed=0.
var angular=0.
var phase=0.
var bounce=OmniLight3D.new()
var release_angle=0.
var emission=0.
var last_frame=Transform3D.IDENTITY
var h=1.
var feedback=preload("res://addons/sparkle_lite/players/feedback_player_lite.gd").new()
var marker=Vector3.ZERO
var impact_at=Vector3.ZERO
var heavy=false
var fired=0
var beats=[]
var timing=[]
var dt_prev=1./60.
var last_time=0.
func init(st):
	stage=st
	add_child(eff)
	add_child(man)
	add_child(trail)
	for name_id in MODELS:
		var obj=load("res://assets/warrior_fx/meshes/"+name_id+".glb").instantiate()
		var mesh=obj.find_children("*","MeshInstance3D",true,false)[0].mesh
		models[name_id]=mesh
		obj.free()
	for i in 3:
		make("main"+str(i),"PrimarySlash","slash",2+i)
		make("accent"+str(i),MODELS[i+1],"dissolve",1)
		make("air"+str(i),MODELS[i+4],"wind",-2)
		make("pressure"+str(i),"FinalShockwave","shockwave",-1)
	make("heat","PrimarySlash","heat",5)
	bounce.omni_range=4.55
	bounce.light_color=Color("ff892a")
	bounce.light_energy=0.
	bounce.shadow_enabled=false
	add_child(bounce)
	make("last","Guillotine","slash",5)
	var flare=ImmediateMesh.new()
	flare.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var a=X.rotated(Y,i*PI*.5)
		var b=a.rotated(Y,PI*.5)
		var normal=(a+b).normalized()
		var ring=[a*.042+Y*.16,b*.042+Y*.16,b*.093+Y*.29,a*.093+Y*.29,b*.05+Y*.88,a*.05+Y*.88,Y*1.04]
		for k in [0,1,2,2,3,0,3,2,4,4,5,3,5,4,6]:
			flare.surface_set_normal(normal)
			flare.surface_add_vertex(ring[k])
	flare.surface_end()
	models.Glow=flare
	make("steel","Glow","weapon",7)
	add_child(dust)
	dust.setup(self)
	var callfx=preload("res://addons/sparkle_lite/feedbacks/feedback_call_lite.gd").new()
	callfx.target=NodePath("..")
	callfx.method_or_signal=&"hit_accent"
	callfx.duration_ms=60.
	feedback.feedbacks.append(callfx)
	add_child(feedback)
func make(key,asset,shader,prior):
	var node=MeshInstance3D.new()
	node.mesh=models[asset]
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override=load("res://assets/warrior_fx/materials/"+shader+".tres").duplicate()
	node.material_override.render_priority=prior
	node.hide()
	node.extra_cull_margin=1.6
	add_child(node)
	layers[key]=node
func on(index):return enabled[index]
func configure(quality):
	q=quality
	par=[1.,1.,1.,1.,2.,1.,1.,1.,1.,1.,1.,1.,1.]
	enabled.resize(16)
	enabled.fill(true)
	eff.configure(q,{"tint":.082,"saturation":.13,"bright":.96,"opacity":.78})
	man.configure(q,{"bright":.89})
func warmup():
	if q>0 and DisplayServer.get_name()!="headless":eff.preheat("inflow")
	man.preheat("edge")
func hold(frozen):
	eff.frozen=frozen
	man.frozen=frozen
	for entry in pending:entry[0].hold(entry[1],frozen)
	dust.exhaust.speed_scale=0. if frozen else 1.
func instances():
	return pending.size()+trail.samples.size()+dust.active.size()+int(cast or fading)+int(dust.exhaust.visible and dust.exhaust.emitting)
func cue(driver,key,tr,layer):
	var effect=driver.launch(key,tr)
	if effect:pending.append([driver,effect,layer])
func clear_all():
	for item in pending:item[0].release(item[1])
	pending.clear()
	for node in layers.values():node.hide()
	bounce.light_energy=0.
	feedback.stop()
	dust.clear_all()
	trail.reset()
	cast=false
	fading=false
	style=0
	heavy=false
	contacts=0
func begin(id,_b=-1):
	clear_all()
	style=id
	cast=true
	stamp=0.
	fired=0
	emission=0.
	phase=0.
	angular=0.
	hit_total=0
	timing.clear()
	# milestones is destructively consumed by Arts. Restore from the full schedule.
	beats=B.FAST if stage.s.rate16 else B.TIME[B.U]
	fired=stage.s.stage
	stamp=stage.s.t
	phase=stamp*8.0
	if fired==beats.size() and stamp>=beats.back():
		heavy=true
		impact_at=stage.p.position
	last_time=stamp
	previous_ang=atan2(-stage.p.face.z,stage.p.face.x)
	tip_ang=previous_ang
	last_frame=stage.p.blade_frame()
	h=stage.p.avatar.blade_reach
	if on(7) and q>0 and stamp==0. and DisplayServer.get_name()!="headless":cue(eff,"inflow",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.79),stage.p.position),7)
func finish():
	if not cast:return
	cast=false
	ended=stamp
	fading=true
	style=0
	if not on(13) or not heavy:clear_all()
func ribbon(frame,reach):
	var tip=frame.origin+frame.basis.y*reach-stage.p.position
	last_frame=frame
	h=reach
	trail.sample(frame,h,dt_prev)
	if Vector2(tip.x,tip.z).length()<.28:return
	tip_ang=atan2(-tip.z,tip.x)
	angular=angle_difference(previous_ang,tip_ang)
	previous_ang=tip_ang
	if absf(angular)>.029 and absf(angular)<1.5:direction=signf(angular)
	speed=lerpf(speed,minf(25.,absf(angular)/dt_prev),.42)
func burst(_id,n,pos,axis,strong):
	fired=n
	timing.append(stage.s.t)
	heavy=strong
	if n==1 or strong:
		impact_at=pos
		dust.erupt(pos,strong)
	if on(10) and not strong:
		var v=Vector3.RIGHT.rotated(Y,tip_ang)
		dust.shower(pos+v*4.65+Y*1.11,Y.cross(v)*direction*6.,10,5)
	if strong and on(12):
		dust.shower(pos+Y*.35+axis*.46,axis*8.,12,27)
func hit(pos,_id,_branch=-1,_cut=1,face=Vector3.BACK,first=true):
	hit_total+=1
	if not on(11) or contacts>=[2,4,6][q]:return
	contacts+=1
	var v=Y.cross(face)*direction
	if trail.velocity.length()>1.2:v=v.lerp(trail.velocity.normalized(),.38)
	dust.contact(pos,v*6.2+Y*.24,false)
	if first and q>0:
		marker=pos
		feedback.play()
func hit_accent():
	if on(11):cue(man,"edge",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(1.13 if heavy else .73)),marker),11)
func bind(node,xf,props):
	node.transform=xf
	node.show()
	var mat=node.material_override
	for key in props:mat.set_shader_parameter(key,props[key])
func turn(theta,tilt,side,r,vertical=1.):
	return Basis(Y,theta)*Basis(X,tilt)*Basis.IDENTITY.scaled(Vector3(r,vertical,r*side))
func slash(node,rot,at,u,k,width,heat,seed):
	bind(node,Transform3D(rot,at),{"clock":stamp,"progress":u,"gain":k,"width":width*par[1],"length_scale":par[2],"intensity":par[3],"distortion":par[6],"seed":seed,"low":q==0,"finish":heat,"fade":clampf((stamp-5.15)/.36,0.,1.)})
func pressure(index,origin,age,life,size,k,hot):
	if age<0. or age>life:return
	var pos=origin
	pos.y=stage.arena.ground(pos)+.025
	bind(layers["pressure"+str(index)],Transform3D(Basis.IDENTITY.scaled(Vector3(size,1.,size)),pos),{"progress":age/life,"gain":k,"warm":hot,"seed":index*.31})
func tick(dt,s):
	if not cast and not fading:return
	dt_prev=maxf(.0002,dt)
	contacts=0
	stamp=s.t if cast else stamp+dt
	if stamp>=5.91:
		clear_all()
		return
	for i in range(pending.size()-1,-1,-1):
		var item=pending[i]
		if item[0]==man: item[1].core.process(dt)
		if not on(item[2]) or not item[1].is_playing():
			item[0].release(item[1])
			pending.remove_at(i)
	for node in layers.values():node.hide()
	var t=stamp
	var at=stage.p.position if cast else impact_at
	var finish=smoothstep(4.21,4.84,t)
	var envelope=smoothstep(.44,.91,t)*(1.-smoothstep(5.,5.56,t))
	var size=par[0]
	var blade=on(1)
	var wind=on(4)
	var pace=par[5]
	var dir=direction
	phase+=dt*(6.72+speed*.143+2.4*finish)*pace
	trail.draw_tick(dt,q,on(0) and t>.42)
	if on(6) and cast:
		var xf=last_frame.scaled_local(Vector3(1.,h,1.))
		bind(layers.steel,xf,{"reach":1.,"clock":t,"gain":smoothstep(.01,.48,t)*(1.-smoothstep(4.97,5.19,t))*(.91+.09*sin(22.*t))})
	if t<.65 and t>=.46 and last_time<.46 and on(6) and q>0:
		cue(man,"edge",Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*1.72),trail.tip),6)
	last_time=t
	if cast and t>=.7 and t<4.72 and on(10) and t>=emission:
		emission=t+.058
		var e=X.rotated(Y,tip_ang-direction*.39)
		dust.shower(at+e*5.89*size+Y*(1.1+.25*sin(fired)),(Y.cross(e)*direction*6.+e*1.3),10,3)
	if cast:dust.spawn(t,dt,at,tip_ang,dir)
	dust.tick(dt,at)
	# Split rotational momentum from the hand. Eased swing, release, then a short drifting echo.
	var n=0
	for i in beats.size()-1:
		if t>=beats[i]-.154:n=i
	var b=beats[n]
	var a=t-b
	var spin=1. if n%2 else -1.
	if b>4.3:spin=1.
	var look=atan2(-stage.p.face.z,stage.p.face.x)
	var anchor=look+spin*a*13.2*pace
	# Resolve shortest-angle wrapping once, then ease out after the contact.
	var follow=anchor+clampf(angle_difference(anchor,tip_ang),-1.29,1.29)*(.85*(1.-smoothstep(.025,.161,a)))
	if t<.74:release_angle=follow
	release_angle=rotate_toward(release_angle,follow,dt*23.4)
	follow=release_angle
	var beat=1.-smoothstep(.0,.184,absf(a))
	var flare=1.-smoothstep(.0,.35,absf(t-5.05))
	var vdir=X.rotated(Y,follow)
	bounce.position=at+Y*1.4+vdir*(1.14+1.57*beat)*(1.-flare)
	bounce.light_energy=(.21+.81*beat+1.6*flare)*envelope*par[3] if blade and q>0 else 0.
	if phase>0. and t<.635 and on(6):
		bounce.light_energy=1.3*smoothstep(.01,.4,t)*(1.-smoothstep(.45,.62,t))
		bounce.position=trail.tip
		if t<.55:dust.chip(7,6,trail.tip,Vector3.ZERO,.041,1.05,1.34,"ff983847")
	if n and a<-.031 and par[4]>=2 and q>0:
		var age=(t-beats[n-1])/.39
		if age>0 and age<1 and blade:
			slash(layers.main2,turn(look-spin*age*4.8,-spin*.11,-spin,size*.961,1.),at+Y*1.13,.43+.54*age,.73,.94,.05,n*.731)
	var count=mini(int(par[4]),[1,2,3][q])
	if blade and t>.65 and t<5.33:
		for i in count:
			var u=(a+.164-.033*i)/(.585 if b>=4.3 else (.639 if n<2 else .46))
			if u<=0. or u>=1.:continue
			var angle=follow-spin*i*(1.72+.25*sin(11.*t))
			var tilt=spin*(.10+.082*sin(n*1.96)) if i==0 else -.265*cos(n*1.07+i)
			var height=1.21+sin(n*2.03+i)*.21+.16*i
			var radius=[.993,.781,.663][i]*(.94+.05*ease(u,.45))
			var extra=.19 if b>4.3 else 0.
			slash(layers["main"+str(i)],turn(angle,tilt,spin,radius*size,.88),at+Y*height,u,[1.09,.84,.59][i],([1.21,.88,.62][i]+extra)*(.96+.11*sin(20.*t)),finish,n*.183+i*.21)
	if layers.main0.visible and q>0:
		var p=layers.main0.material_override.get_shader_parameter("progress")
		bind(layers.heat,layers.main0.transform,{"life":p,"heat":.34*par[3],"clock":t,"width":par[1]})
		if on(10) and beat>.1:
			var near=X.rotated(Y,follow-spin*.79)
			var glow=at+near*6.07*size+Y*(1.13+.23*sin(n))
			dust.chip(7,10,glow,Vector3.ZERO,.076,1.46,.87,"ff812f99")
	if on(2) and q>0 and t>.65 and t<4.87:
		for i in (3 if q==2 else 1):
			var u=(a+.112-i*.071)/.312
			if u<0 or u>1:continue
			var angle=look+spin*(a*16.1*pace+i*2.16+.42)
			var rot=turn(angle,sin(n*1.78+i*3.872)*.24,spin,size*(.975+.054*sin(n+i)),.91)
			bind(layers["accent"+str(i)],Transform3D(rot,at+Y*(1.22+i*.14)),{"age":u,"seed":i*.324+n*.086,"gain":.99})
	for i in 3:
		if not on([3,5,4][i]) or t<.22 or (q==0 and i!=0):continue
		var flow=phase*[.82,.68,.57][i]+i*2.18
		var r=size*(.8+.19*envelope+sin(t*13.+i)*.034)
		var height=[1.07,1.16,.89][i]*par[7]
		var amount=par[8]*[1.1,1.04,1.08][i]*smoothstep(.22,.72,t)*(1.-smoothstep(4.92,5.65,t))
		bind(layers["air"+str(i)],Transform3D(turn(flow,.034*sin(t*7.+i),1.,r,height),at+Y*.106),{"gain":amount,"clock":t,"seed":i*.31,"speed":pace*(.84+i*.21),"fade":smoothstep(5.11,5.6,t),"low":q==0})
	if wind and t>=.84 and t<1.22:pressure(0,impact_at,t-.84,.38,size,.66,.17)
	if t>=4.716 and t<5.36 and blade:
		var age=clampf((t-4.716)/.578,0.,1.)
		var f=s.p.face
		var angle=lerpf(1.89,-.1,smoothstep(4.805,5.025,t))
		var basis=Basis(f,-f.cross(Y),Y).rotated(f.cross(Y),angle)
		slash(layers.last,basis.scaled(Vector3.ONE*size),at+Y*.43,age,1.05,1.43,1.,.7)
	if t>=4.49 and t<5.24 and blade and par[4]>=2 and q>0:
		# carry the spin into the backswing, with a dissipating low scythe
		var v=clampf((t-4.49)/.75,0.,1.)
		slash(layers.main1,turn(look+1.03+v*5.,-.12,1.,size*.96,.73),at+Y*.86,v,.85,1.18,1.,.36)
	if heavy and on(12):
		var w=t-beats.back()
		pressure(1,impact_at,w,.318,size,par[12],.94)
		if q>0:pressure(2,impact_at,w-.073,.544,.975*size,par[12]*.75,.12)
func _exit_tree():
	stage=null
