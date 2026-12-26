extends "contact_fx.gd"
## One transient mesh for independent actor attacks and all floor markings.
# The hazard and facing are still queried from field.buds. Only the persistent shafts
# are instanced. One draw for the complete set, no alpha layer or point lights.
const Appearance=preload("appearance.gd")
var shafts:MultiMeshInstance3D
var shaft_count=0
var old_look:=not Appearance.use_upgraded_art()
var limited:=OS.has_feature("mobile")

func reset():
	super.reset()
	if shafts:
		shafts.hide()
		shafts.multimesh.visible_instance_count=0

func build_buds(art:Appearance):
	var path:=Appearance.ROOT+("vein_bud_LOD2.glb" if limited else "vein_bud_LOD1.glb")
	if not ResourceLoader.exists(path):return
	var scene:=load(path) as PackedScene
	if not scene:return
	shafts=MultiMeshInstance3D.new()
	shafts.name="Heart buds"
	shafts.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var buds=MultiMesh.new()
	buds.transform_format=MultiMesh.TRANSFORM_3D
	var source:=scene.instantiate()
	buds.mesh=source.find_children("*","MeshInstance3D",true,false)[0].mesh
	source.free()
	buds.instance_count=maxi(24,c.field.buds.size()*3)
	buds.visible_instance_count=0
	shafts.multimesh=buds
	var paint=ShaderMaterial.new()
	art.bind_material(paint)
	shafts.material_override=paint
	add_child(shafts)

func grow_bud(p:Vector3,q:Vector3,j:int):
	if q.distance_squared_to(p)<.00002:return
	var d=q-p
	var r=1.-float(j)*.086
	var local=Basis(Quaternion(UP,d.normalized())).scaled_local(Vector3(r,d.length(),r))
	if shaft_count<shafts.multimesh.instance_count:
		shafts.multimesh.set_instance_transform(shaft_count,Transform3D(local,p))
		shaft_count+=1
	else:shard(p,q,.27,Color("925be1"))


func draw_all():
	shaft_count=0
	begin_frame()
	if c.inspect_mode:_scale_base(c.primary())
	for u in c.units:_under(u)
	for o in contacts:
		if o.tag in ["fist","leap","ore","boulder","pick","drill","jab","burst","breaker","collapse","stone"]:_debris(o)
	for z in c.field.list:
		if z.age<0. or z.expired:continue
		if not z.on:prediction(z)
		else:live(z)
		if not z.on and z.flight>0. and z.has("thrown"):projectile(z)
	for u in c.units:
		if not u.visible:continue
		if not c.inspect_mode:
			_weapon_fx(u)
			_extra(u)
			_draw_trails(u)
	if not c.inspect_mode:
		for b in c.field.buds:_crystal(b)
		for b in c.world.blocks:_block(b)
		if c.dev_boxes:debug_shapes()
	if shafts:
		shafts.multimesh.visible_instance_count=shaft_count
		shafts.visible=shaft_count>0
		if shaft_count>0:shafts.material_override.set_shader_parameter("clock_face",now)
	finish_frame()

func projectile(z):
	var p=z.point
	var tone=TONES[z.family]
	var v=flat(z.shape.p-z.from).normalized()
	var m=(z.shape.p-z.from)+UP*(4.*z.arc*(1.-2.*z.t))
	m=m.normalized()
	var side=UP.cross(m).normalized()
	var size=z.scale
	var pos=foot(p)
	if not c.world.solid(p):ring(pos,.19+.176*z.t,.4,Color(.075,.043,.152,.54))
	for j in 3:
		var point=p+side*(j-1)*size*.129
		taper(point,point-m*(.9-absf(j-1)*.28)*size,.129*size,.004,alpha(tone,.6))
		star(point-m*(.18+j*.31)*size,.078*size,LIGHT)
	if z.tag in ["ore","boulder"]:
		star(p+UP*(.82 if z.tag=="boulder" else .216)*size,.147*size,LIGHT)
		glow(p,.78*size,alpha(tone,.31))
	elif z.tag=="slime":
		orb(p,.248,Color("93e3ce"))
		orb(p+UP*.086,.153,Color("ca8cff"))
		for j in 4:orb(p-m*(.24+j*.127)+dir(j*2.51)*.081,.091-j*.016,Color("c8fafa"))
	elif z.tag=="droplet":
		orb(p,.244,Color("dd481e"))
		orb(p-UP*.038+_view*.083,.193,Color("ffda45"))
		_plume(p,-m,tone,.77)
	elif z.tag=="bud":
		shard(p-UP*.33,p+UP*.466,.23,tone)
		star(p,.166,LIGHT)
	elif z.tag in ["stone","collapse"]:
		orb(p,.61,Color("4a4469"))
		shard(p-UP*.76,p+UP*.69,.59,Color("796b87"))
		shard(p-v*.48,p+v*.61,.48,Color("8e7da5"))
		for j in 5:
			var a=p+dir(j*2.4)*.55
			taper(a,a+UP*(.77+.63*sin(j)),.083,.003,alpha(tone,.75))



func _slash_floor(z):
	var shade=TONES[z.family]
	var s=z.shape
	var h=UP*(.33+.14*sin(z.t*PI))
	var center=foot(s.p)+h
	var cross=-1. if z.tag in ["whip","hook"] else 1.
	var bearing=along(s.dir)
	var power=sin(PI*z.t)
	var tip=bearing+cross*s.half*(2.*z.t-1.)
	var tail=bearing+cross*s.half*(maxf(-1.,2.*z.t-2.09))
	var r=s.r*.93
	arc(center,r+.033,.264*power,tail,tip,alpha(shade,.63))
	arc(center,r+.043,.061,tail,tip,alpha(LIGHT,.91))
	arc(center-UP*.114,r*.85,.038,tail,tip,alpha(shade,.89))
	var p=center+dir(tip)*r
	star(p,.236*power,LIGHT)
	glow(p,.4,alpha(shade,.61))

func _laser(z):
	var tint=TONES[5] if z.tag=="furnace" else TONES[z.family]
	var s=z.hitbox
	var a=foot(s.p)+UP*.726
	var b=foot(s.q)+UP*.726
	if z.tag=="furnace":
		a=z.unit.pin("nozzle")
		b-=UP*.331
	if z.tag=="refraction" and z.seg==0:a=z.unit.pin("launch")
	if z.tag in ["refraction","triangle"]:
		b+=UP*.333
		if z.tag!="refraction" or z.seg>0:a+=UP*.333
	var d=b-a
	if d.length_squared()<.012:return
	var side=UP.cross(d.normalized())
	var front=sin(PI*clampf(z.t,0.,1.))
	var hot=z.tag=="furnace"
	var w=s.r*(.67+front*.42)
	var l=d.length()
	var n=maxi(4,ceili(l*2.75)) if old_look else clampi(ceili(l*(1.08 if limited else 1.73)),4,24)
	# Tapered white line and brighter intermittent nodes preserve readability
	# with environment glow off. No screen overlay is required.
	line(a,b,w*2.26,alpha(tint,.24))
	line(a,b,w*1.22,alpha(tint,.88))
	line(a,b,w*.54,LIGHT)
	line(a,b,w*.18,Color.WHITE)
	for j in n:
		var k0=fposmod(j*.618+floorf(now*36.)/18.,1.)
		var z0=a+d*k0
		var spiral=dir(j*2.83)
		var off=(side*spiral.x+UP*spiral.z)*w
		var at=z0+off*(1.21 if hot else .77)
		taper(at-d*.104,at,.004,w*(.43 if hot else .157),alpha(tint,.89))
		if hot:
			var plume=(UP*.31+d.normalized()).normalized()
			_plume(at,plume,tint,.294+.59*k0)
		elif j%3==0:star(at,w*.474,LIGHT)
		if j%(2 if old_look else 4)==0:glow(z0,w*2.79,alpha(tint,.44))
	for sign_dir in [-1.,1.]:
		var offset=side*w*.87*sign_dir
		line(a+offset,b+offset,w*.068,alpha(tint.lightened(.61),.94))
	var hit=foot(s.q)
	glow(b,w*3.15,alpha(tint,.82))
	star(b,w*1.34,LIGHT)
	_sparkles(hit+UP*.087,.69,tint,1,9,.278)
	if hot:
		_sparkles(b,1.38,LIGHT,4,11,.41)
	elif z.tag=="laser":
		var origin=z.unit.pin("pulse")
		var foot0=origin+UP*.71
		var axis=flat(b-a).normalized()
		taper(foot0,foot0+axis*1.21,.369,.014,alpha(tint,.72))
		star(a,.53,LIGHT)
		glow(a,1.26,alpha(tint,.73))

func _active_bolt(z):
	var tint=TONES[z.family]
	var at=z.point
	var v=z.shape.dir
	var dist=z.shape.r
	var tip=at+v*dist*1.19
	var tail=at-v*dist*1.22
	var edge=UP.cross(v)
	var weight=1.21 if z.tag=="splinter" else .86
	shard(tail,tip,dist*weight,tint)
	shard(tail+UP*.041,tip-UP*.04,dist*.45,LIGHT)
	taper(tail-v*1.43,tip,.008,dist*.68,alpha(tint,.73))
	glow(at,dist*(2.78 if old_look else 2.26),alpha(tint,.52))
	for side in [-1.,1.]:
		var p=tail+edge*dist*.62*side
		taper(p,p-v*.66,.056,.004,alpha(tint.lightened(.53),.82))
		if old_look or not limited:star(p-v*.36,.073,LIGHT)
	if z.tag in ["rain","splinter"]:
		star(tip,dist*.45,LIGHT)
	if not c.world.solid(at):
		ring(foot(at),dist,.048,alpha(tint,.65))

func _pool(z):
	var s=z.shape
	var hub=foot(s.p)
	var t=z.t
	var fade=1.-smoothstep(.77,1.,t)
	var thin=1.-t*.38
	var hot=z.tag=="droplet"
	var color=TONES[5] if hot else Color("ad83ef")
	var colour2=RIM if hot else Color("86fff4")
	zone(s,1.-t,alpha(colour2,.85*fade),(.27 if hot else .24)*fade,false)
	for j in 9:
		var a=j*2.4
		var p=s.p+dir(a)*s.r*(.34+.39*absf(sin(a)))
		if not ZONE.reachable(c.world,s,p):continue
		var v=foot(p)
		var q=fposmod(now*(1.086 if hot else .67)+j*.456,1.)
		var rad=(.17+.073*sin(j*4.))*thin
		if hot:
			orb(v,rad,alpha(Color("ff9332"),.66*fade))
			_plume(v,UP,color,rad*(1.-q)*3.71,fade)
			star(v+UP*q*.58,.062*(1.-q),alpha(RIM,fade))
		else:
			arc(v,rad*1.24,rad*1.3,0.,TAU,alpha(color,.53*fade*thin))
			ring(v+UP*.014,rad*q,.029,alpha(colour2,(1.-q)*fade))
			if j%3==0:orb(v+UP*.048,rad*.49,alpha(colour2,.63*fade))
	if hot:glow(hub,s.r,alpha(color,.43*fade))

func _fog(z):
	var s=z.shape
	var col=TONES[4]
	var alpha_scale=1.-smoothstep(.78,1.,z.t)
	var q=fposmod(z.age-z.wind,z.interval)/z.interval
	zone(s,q,alpha(col,alpha_scale*.87),.129*alpha_scale,false)
	for j in 33:
		var v=s.dir.rotated(UP,s.half*.94*sin(j*9.72))
		var k=fposmod(j*.618+now*.454,1.)
		var pos=s.p+v*s.r*(.19+k*.77)
		if not ZONE.reachable(c.world,s,pos):continue
		var f=foot(pos)+UP*(.157+k*.135)
		var r=.106+.255*absf(sin(j))
		var a=sin(PI*k)*alpha_scale
		orb(f,r,alpha(col,.285*a))
		if j%2==0:
			var h=f+UP*k*.316
			orb(h,.069,alpha(col,a*.74))
			star(h,.057,alpha(LIGHT,a))
	for j in 14:
		var a=along(s.dir)+s.half*(j/6.5-1.)
		var p=s.p+dir(a)*(s.r-.11)
		if ZONE.reachable(c.world,s,p):
			ring(foot(p),.082+.046*sin(now*6.+j),.029,alpha(col,.91*alpha_scale))

func _pull(z):
	var s=z.shape
	var end=z.unit.pin("magnet")
	zone(s,1.-z.t,TONES[7],.052,false)
	for j in 25:
		var t=fposmod(now*1.74+j*.618,1.)
		var p=s.p+s.dir*(1.+(s.r-1.)*(1.-t))
		var v=UP.cross(s.dir)
		p+=v*minf(width(s.p,p)*.43,1.74)*sin(j*2.8)
		if not ZONE.reachable(c.world,s,p):continue
		var b=foot(p)+UP*(.088+.44*t)
		var m=(end-b).normalized()
		shard(b,b+m*.244,.051,Color("92adc1"))
		taper(b,b-m*.28,.048,.003,alpha(TONES[7],.77))
		if j%5==0:star(b,.124,LIGHT)
	for sign_dir in [-1.,1.]:
		var v=s.dir.rotated(UP,sign_dir*.39)
		var p=s.p+v*(s.r*(1.-z.t)+.16)
		_arrow(foot(p),-v,.31,GAP)

func _wave(z):
	var s=z.hitbox
	var h=foot(s.p)+UP*.061
	var r=s.r
	var fade=1.-smoothstep(.89,1.,z.t)
	var tint=TONES[0]
	zone(s,1.,alpha(RIM,fade),.34*fade,false)
	var samples=56 if old_look else (24 if limited else 40)
	for j in samples:
		var d=j*TAU/samples
		var v=dir(d)
		var p=s.p+v*r
		if not c.world.clear(s.p,p,.54):continue
		var a=foot(p)
		var b=foot(p-v*.38)
		var power=.11+.32*absf(sin(j*2.41+now*3.))
		shard(b,a+UP*power,.073+.036*sin(j*3.23),alpha(tint,fade))
		if j%3==0:
			star(a+UP*.097,.114,alpha(LIGHT,fade))
	if z.t<.35:
		fissure(h,1.55,1.-z.t*1.9,TONES[0],7)
		burst(h,z.t,.35,1.98,RIM,18)

func _splash(at:Vector3,r:float,t:float,tint:Color,n:=16):
	var f=clampf(t,.001,1.)
	for j in n:
		var v=dir(j*2.39)
		var k=(.66+.27*sin(j*4.42))
		var p=at+v*k*f*r
		var y=r*f*(1.-f)*(3.41+.93*sin(j))
		var q=p+UP*y
		var tail=v*f*.12+UP*(.5-f)*.41
		taper(q-tail,q,.012,r*.07*(1.-f*.61),alpha(tint,1.-f*f))
		shard(q,q+UP*.084,.044,alpha(LIGHT,.89*(1.-f)))
	ring(at,r*f,.066*(1.-f),alpha(tint,1.-f))

func live(z):
	var p=foot(z.at)
	var t=z.t
	var s=z.shape
	var tone=TONES[z.family]
	if z.mode=="bolt":
		_active_bolt(z)
		return
	match z.tag:
		"bite":_rat_teeth(z)
		"jaw":_brass_jaw(z)
		"snap":_chest_slam(z)
		"cart":_rail_sparks(z)
		"dive","skate","fish","roll":
			if z.tag=="skate":_surf(z)
			var body=foot(z.unit.p)
			var v=flat(s.q-s.p).normalized()
			var w=UP.cross(v)
			for j in [-1.,1.]:
				var from=body+w*j*s.r*.86
				taper(from+UP*.211,from-v*1.68+UP*.196,.116,.009,alpha(tone,.74))
				if z.tag in ["fish","skate"]:_splash(from,s.r*.82,fposmod(t*2.+j*.24,1.),tone,8)
				if z.tag=="roll":_sparkles(from,1.19,tone,3,9,.24)
		"tunnel":
			var tip=foot(z.unit.p)
			for j in 8:
				var base=tip-z.unit.face*(j*.179)
				shard(base-UP*.07,base+UP*(1.-j*.119)*.34,.159,Color("907884"))
		"slime","droplet":_pool(z)
		"gas":_fog(z)
		"pull":_pull(z)
		"refraction","triangle","laser","furnace":_laser(z)
		"gap":_gate(s)
		"wave":_wave(z)
		"mirror":
			var at=foot(z.point)+UP*1.08
			taper(at-s.dir*.92,at,.024,.446,alpha(tone,.63))
			star(at,.221,LIGHT)
		"tongue","pinch":
			var v=s.dir
			var at=foot(z.point)+UP*.49
			for j in [-1,1]:
				var b=at+UP.cross(v)*.271*j
				taper(b,b-v*1.09,.096,.009,alpha(tone,.91))
				star(b,.141,LIGHT)
		"fist","leap","breaker":_fault(z)
		"burst":_uncoil(z)
		"drill":_rake(z)
		"pick":_pick_strike(z)
		"jab":_sting(z)
		"door":_iron_door(z)
		"shear":_pincer_cross(z)
		"hook","spade","whip","swing":_slash_floor(z)
		"spin":
			for j in 5:
				var start=t*TAU*.72+j*TAU/5.
				arc(p+UP*.41,s.r,.192,start,start+.98,tone)
				arc(p+UP*.414,s.r,.043,start,start+.96,LIGHT)
				star(p+dir(start+.98)*s.r+UP*.41,.147,LIGHT)
		"flare":
			for i in 9:
				var v=dir(i*2.41+t*1.32)
				var point=p+v*s.r*(.31+.27*sin(i*3.516))
				var h=(3.03+.61*sin(i))*(1.-pow(t,2.))
				_plume(point,UP+v*.061,tone,h)
			star(p+UP*.84,.42,LIGHT)
			ring(p,s.r,.141,alpha(tone,1.-t))
		"crush":_splash(p,s.r*1.15,t,tone,22)
		"spike":
			var q=smoothstep(.0,.55,t)*(1.-smoothstep(.69,1.,t))
			fissure(p,s.r,1.,tone,5)
			for j in 4:
				var v=dir(j*2.37)
				var base=p+v*j*.123
				var top=base+UP*q*(2.17-j*.377)+v*q*.216
				shard(base,top,.27,tone)
				shard(top.lerp(base,.32),top+UP*.11,.106,LIGHT)
				star(top,.124,LIGHT)
		"echo":
			zone(s,1.,alpha(RIM,1.-t),.39*(1.-t),false)
			for j in 17:
				var v=s.dir.rotated(UP,s.half*.9*sin(j*4.19))
				var at=foot(s.p+v*(1.81+fposmod(j*.618,1.)*7.97))
				var h=(.49+.26*absf(sin(j)))*(1.-t)
				shard(at,at+UP*h,.147,tone)
				star(at+UP*h,.134,LIGHT)
		"bud":_motes(p,.56,tone,11)
		_:
			if s.kind==ZONE.CIRCLE:
				var fade=1.-t
				var radius=s.r
				ring(p,radius*(.38+.62*t),.126*fade,alpha(tone,fade*.84))
				fissure(p,radius*.95,1.-t*.12,alpha(RIM,fade),5)
				burst(p,t,1.,radius*1.09,tone,12)

func _crystal(b):
	if not old_look and not shafts:build_buds(b.unit.art)
	var at=foot(b.pos)
	var t=smoothstep(0.,.33,b.age)
	for j in 3:
		var v=dir(j*2.41)
		var p=at+v*j*.121
		var q=p+UP*t*(1.42-.24*j)+v*t*.195
		if not shafts:
			shard(p,q,.31-j*.031,Color("9360cf"))
			shard(q.lerp(p,.46),q+UP*.057,.148,Color("f6bbff"))
		else:grow_bud(p,q,j)
	var aim=flat(c.hero()-at).normalized()
	var release=b.shot
	if release!=null:aim=release.shape.dir
	var root=at+UP*t*.84
	var tip=root+aim*.645
	shard(root,tip,.189,TONES[8])
	star(tip,.15,LIGHT)
	ring(at,.557,.037,Color("d6b7ff"))

func _block(b):
	var p=foot(b.p)
	var power=1.-smoothstep(b.life-.69,b.life,b.age)
	for j in 6:
		var v=dir(j*2.41)
		var root=p+v*(j*.092)
		orb(root+UP*.26*power,(.57-j*.035)*power,Color("635776"))
		shard(root,root+v*.39+UP*(1.57-j*.186)*power,.31*power,Color("685788" if j%2 else "ac80d2"))
	ring(p,b.r,.047,alpha(TONES[8],power*.84))

func _extra(u):
	if u.serial==23:
		_heart(u)
		return
	var ground0=foot(u.p)
	var tone=TONES[u.row[8]]
	if u.dead:
		burst(ground0+UP*.35,u.age,.77,u.radius*1.74,tone,12)
		return
	if u.serial==11 or (u.serial in [12,22] and c.world.wet(u.p)):
		for j in 2:
			var s=fposmod(now*.81+j*.5,1.)
			ring(ground0,u.radius*(.73+s),.042,alpha(TONES[2],(.91-s)*.64))
	if u.serial==22:
		for side in ["tip.L","tip.R"]:
			var t=fposmod(now*1.184+(.58 if side=="tip.L" else 0.),1.)
			var p=u.pin(side)
			var end=foot(p)
			orb(p.lerp(end,t*t),.05,Color("80ebff"))
			if t>.86:ring(end,(t-.86)*1.73,.024,TONES[2])
	if u.serial==20:
		for i in 3:
			var spout=u.pin("smoke"+str(i))
			if u.heat>i and u.pose_clip!="cool":
				var fire=spout+UP*.018
				ring(fire,.263,.054,RIM)
				_plume(fire,UP,tone,.5+.19*sin(now*12.+i))
				star(fire,.194,LIGHT)
				_sparkles(fire,.53,tone,i,7,.424)
			elif u.mode=="free":
				_motes(spout,.145,Color("ff9d53"),3,.49)
		if u.pose_clip=="overheat":
			for key in ["vent.L","vent.R"]:
				_motes(u.pin(key),.42,TONES[7],15,1.67)
	if u.serial==19 and (u.enraged or u.pose_clip=="rage"):
		for key in ["gauntlet.L","gauntlet.R"]:
			var p=u.pin(key)
			glow(p,1.41,Color(.97,.42,.53,.19))
			_motes(p,.49,Color("fd93c2"),8,1.24)
		if u.pose_clip=="rage":
			for i in 3:
				var time=fposmod(u.age*1.41+i*.33,1.)
				ring(ground0,.61+time*2.79,.073,alpha(tone,1.-time))
	if u.serial==8 and u.mode=="free":
		var at=u.pin("wick")
		glow(at,.417,alpha(tone,.42))
		_motes(at,.22,tone,4,.58)
	if u.serial==9 and u.mode=="mimic" and c.world.length2(u.p,c.hero())<6.85:
		star(u.pin("clasp")+UP*.21,.162+.049*sin(now*7.),RIM)
	if u.serial==15 and u.mode=="free":
		for j in 6:
			var at=u.pin("flake"+str(j))
			shard(at,at+UP*.066,.031,TONES[7])
	if u.mode!="pose":return
	var t=clampf(u.age/u.until,0.,1.)
	match u.pose_clip:
		"glide","slide","sidestep","retreat":
			if u.serial in [11,12,22] and c.world.wet(u.p):_splash(ground0,1.09,fposmod(u.age*2.,1.),TONES[2],10)
			else:_dust(u,.88)
		"brake","grounded","overturned","shake","submerge","emerge","stuck","pry":
			if t<.61:_dust(u,maxf(1.,u.radius*1.6))
			if u.serial==10:
				for k in [-1,1]:_sparkles(ground0+UP.cross(u.face)*.68*k+UP*.08,.8,tone,1,10,.29)
			if u.serial==7 and u.pose_clip=="pry" and t>.43:_sparkles(u.pin("pick_tip"),.78,tone,1,6,.24)
		"uncovered":_weapon(u,"core",TONES[7],1.74)
		"embedded":
			var p=u.pin("needle_tip")
			fissure(foot(p),.74,1.,RIM,6)
			_motes(p,.29,GAP,8,.76)
		"deflate":
			for key in ["lung.L","lung.R"]:
				burst(u.pin(key),u.age,.58,.81,tone,8)
		"misaligned","exposed","huddle":
			_motes(ground0,u.radius+.13,GAP,7,.88)
		"stall","fallen":
			_sparkles(ground0,.62,TONES[1],1,4,.367)
		"buried":
			for key in ["tip.L","tip.R"]:
				var p=u.pin(key)
				fissure(foot(p),.63,1.,tone,6)
				_motes(foot(p),.27,TONES[2],6,.46)

func _heart(u):
	const RADIUS=preload("res://scripts/world/boss_arena.gd").AZURE
	var pulse=u.pin("pulse")
	var beat=fposmod(now,1.36)
	var power=maxf(0.,1.-absf(beat-.215)/.146)+.61*maxf(0.,1.-absf(beat-.526)/.123)
	if u.dead:power=0.
	var strength=1.-smoothstep(.11,1.87,u.age) if u.dead else 1.
	if u.pose_clip=="vulnerable":strength*=.42
	glow(pulse,1.38+power*.64,alpha(TONES[8],strength*(.24+power*.37)))
	if u.dead:
		burst(pulse,u.age,1.18,3.78,TONES[8],28)
		for i in 6:
			var p=u.pin("spear"+str(i))
			burst(p,u.age-i*.176,.36,1.17,TONES[0],8)
	elif u.transition>0:
		var q=clampf(u.age/u.until,0.,1.)
		for i in 6:
			var at=u.pin("husk"+str(i))
			burst(at,u.age-i*.112,.84,1.9,TONES[0],11)
		ring(foot(u.p),1.43+q*5.84,.095,alpha(TONES[8],1.-q))
	elif u.exposed or u.phase==3:
		_motes(pulse,.974,TONES[8],17,1.72)
		star(pulse+_view*.86,.173+.164*power,LIGHT)
	if u.mode=="action":
		var a=u.a
		var q=clampf(u.age/a.release,0.,1.)
		for j in 6:
			var p=u.pin("socket"+str(j))
			var active=true
			if a.k==0:active=flat(p-u.p).normalized().dot(a.gap)<.78
			if a.k==3:active=absf(u.age-.98-.465*(j%3))<.59
			if active and a.k!=6:
				star(p,.12+.16*q,LIGHT)
				glow(p,.71,alpha(TONES[0],.51))
			if a.k in [2,3] and active and not a.on:
				taper(p,pulse,.098,.008,alpha(TONES[0],.45))
		if a.k==8:
			for j in 19:
				var k=fposmod(now+j*.617,1.)
				var p=foot(u.p+a.wall*(RADIUS-1.26)+UP.cross(a.wall)*2.43*sin(j*1.73))
				p.y+=4.27*(1.-k)
				orb(p,.099*sqrt(k),alpha(Color("c6bacd"),1.-k))
	for i in 3:
		var v=dir(i*TAU/3.+.43)
		var lit=u.mode=="action" and u.a.get("vein",-1)==i
		var limit=(RADIUS-.48)*(1.-clampf(u.age/u.until,0.,1.) if u.dead else 1.)
		for j in ceili((RADIUS-.48-1.73)/.403):
			var at=1.73+j*.403
			var r=foot(u.p+v*at+UP.cross(v)*.11*sin(i*3.24+j*1.44))
			if at>limit:
				line(r-v*.239,r+v*.239,.115,Color("253453"))
				continue
			var k=fposmod(now*.91-j*.048,1.)
			var bright=(1.-k)*(.83 if lit else .38)
			var tone=RIM if lit else TONES[0]
			line(r-v*.23,r+v*.23,.094 if lit else .066,alpha(tone,bright))
			if k<.115:star(r,.147 if lit else .085,alpha(LIGHT,.84))

func _scale_base(u):
	var r=clampf(u.radius*1.44+.41,1.21,2.78)
	if u.serial in [6,16,17,21,22]:r=2.57
	if u.serial==23:r=4.35
	var p=foot(u.p)
	var secondary=Color("6393a8",.48)
	ring(p,r,.031,secondary)
	for i in 12:
		var a=i*TAU/12.
		var v=dir(a)
		arc(p,r+.1,.019,a+.066,a+PI/6.-.066,secondary)
		line(p+v*r,p+v*(r-.13),.027,secondary)
		if i%3==0:_arrow(p+v*(r+.13),-v,.109,Color("c2c4b6"))
	ring(foot(c.hero()),.69,.032,Color("f3c588",.74))
