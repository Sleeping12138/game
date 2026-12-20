extends Node3D
## Preview directions, actor movement and simulated outcomes only.
## This director never writes gameplay state or edits the imported resources.
const Book=preload("res://forest_skills/book.gd")
const Cast=preload("res://forest_skills/cast.gd")
const CONTACT=preload("res://shaders/actor_contact.gdshader")
const HERO=preload("res://assets/actors/Warrior_Axe_Idle.glb")
const Y=Vector3.UP
const Z=Vector3.BACK
const X=Vector3.RIGHT
const O=Vector3.ZERO
var cast=Cast.new()
var actor:Node3D
var player:AnimationPlayer
var skeleton:Skeleton3D
var subject:Node3D
var shadow:Node3D
var other_shadow:Node3D
var babies:Array=[]
var gear:Node3D
var id:=0
var spec:Dictionary
var focus:Vector3
var hit:=true
var alternate:=false
const BREAK_AT={7:1.55,25:1.68,26:1.32,31:-.35}
const ALTERNATE={7:"挣脱黏网",16:"跳过树根",25:"击破丝结",26:"击破蛛卵",28:"跳过石浪",31:"打断庇护",35:"跳过根浪"}
var _models:Dictionary={}
var _parts:Array[Node]=[]

func _ready():
	add_child(cast)

func _model(which:int)->Node3D:
	if not _models.has(which):
		_models[which]=load("res://forest_skills/actors/%s.glb"%Book.MODELS[which])
	var ob:Node3D=_models[which].instantiate()
	add_child(ob)
	_parts.append(ob)
	return ob

func _shadow(r:float)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=PlaneMesh.new()
	m.mesh.size=Vector2(2.*r,1.48*r)
	var paint:=ShaderMaterial.new()
	paint.shader=CONTACT
	m.material_override=paint
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	_parts.append(m)
	return m

func _animation(model:Node3D,clip:String)->AnimationPlayer:
	var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play(clip)
	ap.seek(0.,true)
	return ap

func select(which:int):
	cast.cancel()
	for ob in _parts: ob.free()
	_parts.clear()
	babies.clear()
	subject=null
	gear=null
	id=which
	alternate=false
	spec=Book.profile(which)
	actor=_model(spec.species)
	player=_animation(actor,"attack")
	skeleton=actor.find_children("*","Skeleton3D",true,false)[0]
	shadow=_shadow([0.,.72,.87,.72,.92,.64,.68,.92,1.25,.63,.68,1.28,1.44,1.55,.74,1.73][spec.species])
	cast.configure(spec,skeleton)
	if id in [11,12,26]:
		for obj in actor.find_children("*","MeshInstance3D",true,false):
			if obj.name=="Arrow" or obj.name in ["EggSac.L","EggSac_L","EggSacL"]:
				gear=obj
				break
	if id==26:
		for i in 2:
			var baby:=_model(4)
			babies.append([baby,_animation(baby,"walk"),_shadow(.38)])
	elif id==31:
		subject=_model(5)
		_animation(subject,"idle")
		other_shadow=_shadow(.73)
	elif id in [3,5,6,7,8,9,10,11,12,13,14,15,16,17,19,20,21,22,23,24,25,27,28,29,30,32,33,34,35,36,37,38]:
		subject=HERO.instantiate()
		add_child(subject)
		_parts.append(subject)
		_animation(subject,"Idle")
		other_shadow=_shadow(.65)
	focus=Vector3(0,.75,0)+spec.end*.47
	if id in [6,28,32,35]: focus=Y*(.34 if id==35 else .58)
	if id==10: focus=Y*.8+Z*1.62
	if id==16: focus.y=1.03
	if id in [17,18,20]: focus.y=1.12
	if id==19: focus.y=1.0
	if id==29: focus.y=1.4
	if id in [33,34,36,37,38]: focus.y=1.24
	if id==36: focus.z=4.4
	if id==23: focus.z=-1.2
	sample(0.)

func _play(ap:AnimationPlayer,clip:String,phase:float):
	if ap.current_animation!=clip: ap.play(clip)
	ap.seek(clampf(phase,0.,.99999)*ap.get_animation(clip).length,true)

func _actor(t:float,u:float,w:float,q:float):
	var p:=Vector3.ZERO
	var ang:=Vector3.ZERO
	var size:=Vector3.ONE
	var action:float=.375*w+.25*smoothstep(-.12,.02,u)+.375*smoothstep(.05,.77,u)
	var movement:=false
	match id:
		1,4:
			p=cast.end*q+Y*4.*q*(1.-q)*(1.05 if id==1 else 1.28)
			var low:=smoothstep(.15,1.,w)*(1.-smoothstep(.0,.09,u))
			var land:=smoothstep(.85,1.,q)*(1.-smoothstep(.65,1.19,u-cast.flight))
			var squeeze:=low*.32+land*(.57 if id==1 else .21)
			size=Vector3(1.+squeeze*.46,1.-squeeze,1.+squeeze*.46)
		2:
			p=cast.end*smoothstep(0.,1.,q)
			ang.x=-TAU*q
			var pivot:=Y*.46
			p+=pivot-pivot.rotated(X,ang.x)
		10,13,17,18,20,22,34,38:
			p=cast.end*q
			movement=u>0. and q<1. and id in [10,13,22,34,38]
			if id in [17,20]:
				p.y=.5*w*(1.-q)
				ang.x=.51*sin(PI*q)
			if id==18: ang.z=-.39*w*(1.-q)
			if id in [13,22,34,38]:
				size.y=1.-.13*w*(1.-smoothstep(0.,.13,u))
			if id in [34,38] and q>=1.:
				ang.x=.14*sin(PI*clampf((u-cast.flight)/(spec.duration-spec.wind-spec.flight),0.,1.))
		12:
			p=cast.source*(1.-smoothstep(0.,spec.lead,t))
			movement=t<spec.lead
		14: ang.y=PI*(1.-smoothstep(0.,.66,w))
		15,33,37:
			var local:=u-1.1 if id==37 and u>=.31 else u
			var direction:float=-1. if id==37 and u<.31 else 1.
			var prep:=smoothstep(-.68,-.02,local)
			var after:=smoothstep(-.02,.18,local)
			ang.y=direction*(-.87*prep+1.64*after)*(1.-smoothstep(.2,.68,local))
			if id==37 and u>=.31: action=.375*prep+.25*after+.375*smoothstep(.21,.89,local)
		23: ang.y=-.34*sin(PI*clampf((u+.7)/1.14,0.,1.))
		28,35:
			var reach:=smoothstep(.41,.96,w)*(1.-smoothstep(-.14,.01,u))
			ang.x=-.26*reach
			p.y=.28*reach
			size.y-=.12*smoothstep(-.12,.0,u)*(1.-smoothstep(.12,.55,u))
		36: ang.x=-.18*w*(1.-smoothstep(0.,.23,u))
	actor.position=p
	actor.rotation=ang
	actor.scale=size
	if movement: _play(player,"walk",fposmod(t*(1. if id==10 else 2.65),1.))
	elif action>=1.: _play(player,"idle",fposmod(u-.77,2.)*.5)
	else: _play(player,"attack",action)
	if gear: gear.visible=(u<-.45) if id==26 else false
	shadow.position=Vector3(p.x,.014,p.z)
	shadow.material_override.set_shader_parameter("fade",clampf(1.-.48*p.y,.28,1.))

func _victim(u:float,t:float)->Vector3:
	var p:Vector3=cast.end
	match id:
		3: p.z-=1.2*smoothstep(.18,.50,u) if hit else 0.
		10: p.z=3.28
		13,17,22:
			p+=X*(.4 if id==17 else .65)+Z*.33
		20: p+=X*1.85*smoothstep(0.,.7,t)
		25: p.x=.64
		28: p.z=4.45
		34,38: p=Z*4.3+X*2.17*smoothstep(.35,1.06,t)
		35: p=Z*6.
		36: p=Z*5.35+X*2.23*(1.-smoothstep(.6,1.38,t))
	if not hit and id not in [20,31,34,36,38]:
		p+=X*smoothstep(-.4,.0,u)*1.83
	if not subject: return p
	subject.position=p
	subject.rotation.y=0. if id==23 else PI
	var ap:AnimationPlayer=subject.find_children("*","AnimationPlayer",true,false)[0]
	ap.seek(fmod(t,ap.current_animation_length),true)
	if id in [16,28,35] and (alternate or not hit):
		var speed:=8. if id==35 else 5.
		subject.position.y=maxf(0.,1.28-11.*pow(u-p.z/speed,2.))
	other_shadow.position=p+Y*.014
	return p

func sample(t:float):
	var u:float=t-spec.wind
	var w:float=clampf((t-spec.lead)/(spec.wind-spec.lead),0.,1.)
	var q:float=clampf(u/maxf(.001,spec.flight),0.,1.)
	_actor(t,u,w,q)
	var victim:=_victim(u,t)
	var state:Dictionary={}
	var age:float=u-spec.flight
	if hit and age>=0.:
		if id in [5,6,8,17,24] and age<3.:
			state={"poison":3-floori(age),"age":age,"next_tick":1.-fmod(age,1.)}
		if id in [7,25] and age<1.8: state={"web":1.8-age,"age":age}
		if id==19 and age<3.: state={"mark":age}
	if id==20 and age<0.: state={"mark":1.+t}
	if alternate and BREAK_AT.has(id) and u>=BREAK_AT[id]:
		state={"interrupted":u-BREAK_AT[id]}
	if id==26:
		var dt:=maxf(0.,u-2.5)
		for i in 2:
			var ob:Node3D=babies[i][0]
			ob.visible=u>=2.5 and not alternate
			ob.position=cast.end+Vector3((.24+dt*.92)*(i*2.-1.),0.,dt*.78)
			ob.rotation.y=(i*2.-1.)*.91
			ob.scale=Vector3.ONE*.404*smoothstep(-.05,.14,dt)
			_play(babies[i][1],"walk",fmod(dt*2.,1.))
			babies[i][2].visible=ob.visible
			babies[i][2].position=ob.position+Y*.015
	cast.sample(t,actor.position,victim,hit and not id in [20,34,36,38] and not (alternate and id in [16,28,35]),state)
