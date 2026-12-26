extends RefCounted
## Wind-up, damage interval and removal use simulation time exclusively.
## Events may survive recovery, never their owner or a boss transition.
const Z=preload("footprint.gd")
const DB=preload("roster.gd")
const UP=Vector3.UP
var c
var list=[]
var buds=[]
var history=[]
var slow=1.
var sequence=0
var released:Callable

func _init(test):
	c=test

func add(u,tag:String,shape:Dictionary,wind:float,live:float,options:={})->Dictionary:
	sequence+=1
	var shared=u.a.get("hits",{})
	var base=int(u.row[7][u.a.get("k",0)])
	var z={
		"id":sequence,"birth":c.d.elapsed,"unit":u,"tag":tag,"shape":shape,"hitbox":shape,"wind":wind,"life":maxf(live,.04),
		"age":-float(options.get("delay",0.)),"on":false,"expired":false,"strike":false,
		"amount":base,"family":u.row[8],"mode":"static","height":1.1,"ground":true,
		"interval":0.,"tick":0,"next":0.,"group":str(sequence),"hits":shared,"count":0,
		"scale":1.,"bridge":false,"prop":null,"from":Vector3.INF,"point":shape.p,
		"at":shape.p,"last":Vector3.INF,"t":0.,"q":0.,"delay":0.,"flight":0.,"arc":0.,
		"force":0.,"visible":true,"serial":u.serial,"cast":u.counter,"manual":false
	}
	z.merge(options,true)
	if tag=="slime":
		var old=[]
		for e in list:
			if e.unit==u and e.tag=="slime" and not e.expired:old.append(e)
		while old.size()>=DB.MAX_MUD:_dispose(old.pop_front())
	list.append(z)
	return z

func _dispose(z):
	z.expired=true
	if is_instance_valid(z.prop):
		z.prop.queue_free()
		z.prop=null

func clear(u=null,only:="",cast:=-1):
	for z in list:
		if u!=null and z.unit!=u:continue
		if not only.is_empty() and z.tag!=only:continue
		if cast>=0 and z.cast!=cast:continue
		_dispose(z)
	list=list.filter(func(z):return not z.expired)
	if only.is_empty():
		buds=buds.filter(func(b):return u!=null and b.unit!=u)
		c.world.blocks=c.world.blocks.filter(func(b):return u!=null and b.unit!=u)
		slow=1.

func _effect_point(z)->Vector3:
	var p=z.at if z.at!=Vector3.INF else z.shape.p
	return c.world.surface(p)+UP*.08

func mount_projectile(z):
	if z.has("mesh"):
		var mat=ShaderMaterial.new()
		z.prop=z.unit.prop(z.mesh,mat)
		c.add_child(z.prop)
		mat.set_shader_parameter("aura",.48)
		for m in z.prop.find_children("*","MeshInstance3D",true,false):
			m.material_override=mat
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _launch(z):
	var u=z.unit
	if z.has("socket"):
		z.from=u.pin(z.socket)
	elif z.from==Vector3.INF:
		z.from=u.p+UP*.92
	mount_projectile(z)
	# A thrown rock that hits an obstacle actually shatters there. Preflight
	# uses the same path as the visible prop, including the height of the arc.
	if z.tag in ["boulder","ore","slime","droplet"]:
		var target=z.shape.p
		for i in range(1,49):
			var a=i/48.
			var test=z.from.lerp(target+UP*.13,a)+UP*4.*a*(1.-a)*z.arc
			if c.world.ground(test)>test.y+.06 or not c.world._free(test,.04):
				var safe=c.world.snap(z.from.lerp(target,maxf(0.,a-.05)))
				if c.world.solid(safe):safe=c.world.nearest(safe,.07)
				z.shape=Z.disc(safe,z.shape.r)
				z.at=safe
				z.life=.09 if z.tag=="boulder" else z.life
				z.flight=maxf(.06,z.flight*a)
				z.wind=z.age+z.flight
				break
	z.thrown=true

func _lob(z):
	if not z.has("thrown"):_launch(z)
	var f=clampf(1.-(z.wind-z.age)/z.flight,0.,1.)
	z.t=f
	z.point=z.from.lerp(c.world.surface(z.shape.p)+UP*.09,f)+UP*4.*f*(1.-f)*z.arc
	if is_instance_valid(z.prop):
		z.prop.position=z.point
		z.prop.rotation=Vector3(f*5.,f*9.1,f*3.3)
		z.prop.scale=Vector3.ONE*z.scale

func _impact(z):
	if is_instance_valid(z.prop):
		z.prop.queue_free()
		z.prop=null
	z.on=true
	if released.is_valid():released.call(z)
	var p=_effect_point(z)
	if z.tag in ["ore","slime","boulder","droplet","stone","collapse","breaker","jab","claw","pick","stamp","fist","leap","crush","spike","bud","flare","echo","wave","burst","pop","drill","quake"]:
		c.fx.pop(p,z.family,z.scale,z.tag,z.shape.r)
	if z.tag in ["leap","wave","breaker","pick","crush","collapse","fist","echo","stamp"]:
		c.kick(.045*z.scale)
	if z.tag=="bud":
		sequence+=1
		buds.append({"id":-sequence,"unit":z.unit,"pos":z.shape.p,"age":0.,"dead":false,"aim":z.get("wait",1.2),"fired":false,"shot":null})
	if z.tag=="collapse" and z.get("barrier",false):
		var at=z.shape.p
		# Keep the entire inner arena walkable and never enclose the hero.
		if c.world.flat(at-z.unit.p).length()>6.65 and c.world.open(at,.79) and c.world.length2(at,c.hero())>2.2:
			c.world.blocks.append({"unit":z.unit,"p":at,"r":.85,"life":3.95,"age":0.})
	if z.tag=="shot":
		for b in buds:
			if z.get("source",0)==b.id:b.fired=true

func _move(z,dt:float):
	var s=z.shape
	var t=z.t
	match z.mode:
		"body":
			var p=z.unit.p+z.get("offset",Vector3.ZERO)
			var old=z.last if z.last!=Vector3.INF else s.p
			z.hitbox=Z.strip(old,p,s.r)
			z.last=p
			z.point=p
		"bolt":
			var p=s.p.lerp(s.q,t)
			var q=s.p if z.last==Vector3.INF else z.last
			z.hitbox=Z.strip(q,p,s.r)
			z.point=c.world.surface(p)+UP*z.get("lift",.76)
			z.last=p
			if z.get("rising",false):
				z.point.y+=maxf(0.,1.-t*4.)*1.12
		"extend":
			var end=s.p.lerp(s.q,minf(1.,t*1.35))
			z.hitbox=Z.strip(s.p,end,s.r)
			z.point=end
		"ring":
			var radius=lerpf(s.inner,s.r,t)
			var before=maxf(s.inner,lerpf(s.inner,s.r,maxf(0.,t-dt/z.life)))
			z.hitbox=Z.disc(s.p,radius,maxf(0.,before-z.width))
			z.point=s.p
		"turn":
			var k=1. if z.get("forward",true) else -1.
			var f=s.dir.rotated(UP,lerpf(-s.half,s.half,t)*k)
			var q=c.world.ray(s.p,s.p+f*s.r,.54)
			var root=s.p+f*minf(s.inner,c.world.flat(q-s.p).length())
			z.hitbox=Z.strip(root,q,z.width)
			z.point=q
		"reel":
			z.point=s.p.lerp(s.q,t)
			var q=z.last if z.last!=Vector3.INF else s.p
			z.hitbox=Z.strip(q,z.point,s.r)
			z.last=z.point
		_:
			z.hitbox=s

func _check(z):
	var p=c.hero()
	var step=z.age-z.wind
	var slab=c.world.ground(p)
	var in_zone=Z.reachable(c.world,z.hitbox,p,z.bridge)
	if not in_zone or p.y>slab+z.height or p.y<slab-.16:return
	if z.tag=="slime":
		slow=minf(slow,DB.SLOW)
		if step>.07:return
	if z.tag=="pull":
		var delta=c.flat(z.unit.p-p)
		if delta.length()>1.13:c.nudge(delta.normalized()*DB.PULL*c.dt)
		return
	if z.mode=="reel" and c.flat(p-z.unit.p).length()<1.06:return
	if z.amount<=0.:return
	var token=z.group
	if z.interval>0.:
		# Start the next interval at contact. Entering at the edge of an
		# existing global tick must not cause two hits in adjacent frames.
		if step+.00001<z.next:return
		z.next=step+z.interval
		z.tick+=1
		token+="."+str(z.tick)
	if z.hits.has(token):return
	# Consume contact even when a roll dodges it. Standing in the vacated
	# part of a sweep never causes a second hit from that attack segment.
	z.hits[token]=true
	var v=c.flat(p-z.unit.p).normalized()
	if not c.incoming(z,z.amount,v):return
	z.count+=1
	z.strike=true
	z.hits.landed=true
	z.unit.contact_count+=1
	if z.force!=0.:c.nudge(v*z.force)
	if z.tag=="shear":c.snare=maxf(c.snare,.115)
	if z.mode=="bolt":
		c.fx.pop(z.point,z.family,.77)
		_dispose(z)
	history.append([z.serial,z.tag,z.id,token,c.d.elapsed])
	if history.size()>512:history.pop_front()

func _sprouts(dt:float):
	for b in buds:
		b.age+=dt
		if b.dead:continue
		if b.age>=b.aim and b.shot==null:
			var v=c.flat(c.hero()-b.pos).normalized()
			var q=c.world.ray(b.pos,b.pos+v*10.,.54)
			b.shot=add(b.unit,"shot",Z.strip(b.pos,q,.285),.84,maxf(.12,b.pos.distance_to(q)/11.5),{
				"mode":"bolt","family":0,"lift":.77,"amount":9,"height":1.1,"source":b.id})
		if b.fired:
			c.fx.pop(b.pos+UP*.66,0,.76)
			b.shot.erase("source")
			b.shot=null
			b.dead=true
	buds=buds.filter(func(b):return not b.dead)
	for b in c.world.blocks:b.age+=dt
	c.world.blocks=c.world.blocks.filter(func(b):return b.age<b.life)

func crack(b):
	if b.dead:return
	if b.shot!=null:
		b.shot.erase("source")
		_dispose(b.shot)
		b.shot=null
	b.dead=true
	c.fx.pop(b.pos+UP*.6,0,1.)

func parts(out:Array):
	for b in buds:
		if b.dead or b.age<.16:continue
		out.append({"unit":b.unit,"bud":b,"part":"bud","shape":{"r":.52,"h":1.43},"id":b.id,"kind":"shard",
			"rank":2,"pos":b.pos,"lift":0.,"dead":false,"mode":"act","owner":"crystal","recoil":Vector3.ZERO,"stun":0.})

func step(dt:float):
	slow=1.
	_sprouts(dt)
	for z in list:
		if z.expired:continue
		if z.unit.dead:
			_dispose(z)
			continue
		if z.birth!=c.d.elapsed:z.age+=dt
		if z.age<0.:continue
		if z.age<z.wind:
			if z.flight>0. and z.wind-z.age<=z.flight:_lob(z)
			z.q=clampf(z.age/maxf(.0001,z.wind),0.,1.)
			continue
		if not z.on:_impact(z)
		z.q=1.
		z.t=clampf((z.age-z.wind)/z.life,0.,1.)
		_move(z,dt)
		_check(z)
		if z.t>=1.:
			if z.mode=="bolt" and not z.strike:c.fx.pop(z.point,z.family,.64)
			_dispose(z)
	list=list.filter(func(z):return not z.expired)

func cancel_wind(u):
	for z in list:
		if z.unit==u and not z.on and not z.has("thrown"):_dispose(z)
	list=list.filter(func(z):return not z.expired)
