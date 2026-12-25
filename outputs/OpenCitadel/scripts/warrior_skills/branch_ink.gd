extends "illuminate.gd"
## The actor, contact stamps, missiles and lasting buffs have independent lives.
## All use the combat clock and the same three depth-tested batches. No Timer,
## material per contact, screen pass, duplicate damage query or save data.
const Colors=preload("route_colors.gd")
const Quality=preload("res://scripts/environment/quality.gd")
const Blade=preload("blade_ink.gd")
const Elements=preload("element_ink.gd")
const Motion=preload("motion_ink.gd")
const ELEMENT_IDS=[2,5,6,8,14]
const MOTION_IDS=[4,7,9,11,12]
const LENGTH=[0.,.20,.45,.155,.32,.46,.32,.255,.38,.32,.26,.235,.28,.315,.42,.32]
var elements=Elements.new()
var motion=Motion.new()
var cuts=Blade.new()
var clock:=0.
var reduced:=false
var stamps: Array[Dictionary]=[]
var active:=false
var enabled:=DisplayServer.get_name()!="headless"

func painter(id:int):
	if id in ELEMENT_IDS:return elements
	if id in MOTION_IDS:return motion
	return cuts

func style(id:int,b:int,m:bool):
	amber=Colors.pigment(id,b)
	hot=amber.lerp(Color("fffbe6"),.76 if m else .58)
	ember=amber.lerp(Color("261332"),.49)
	dark=amber.lerp(Color("100d20"),.83)
	batch(1)

# Pixel chips are camera-aligned in 3D. Their size and occlusion follow the
# combat camera, while the cutting planes stay in the weapon's frame.
func chip(o:Vector3,size:float,col:Color,k:float):
	if size<=.001 or k<.025:return
	var x=cam_x*size
	var y=cam_y*size
	q(o-x-y,o+x-y,o+x+y,o-x+y,Color(col,k))

func glint(o:Vector3,size:float,k:float):
	if k<.01:return
	var x=cam_x*size
	var y=cam_y*size
	for h in [-1.,1.]:
		tri(o-x*.155,o+x*.155,o+y*h,Color(WHITE,k),Color(hot,k),Color(amber,k))
		tri(o-y*.11,o+y*.11,o+x*.74*h,Color(hot,k),Color(WHITE,k),Color(amber,k))
	chip(o,size*.128,WHITE,k)

func rune(o:Vector3,axis:Vector3,size:float,k:float):
	var a=axis.normalized()*size
	var b=perp(a)*size*.47
	for side in [-1.,1.]:
		q(o+a,o+b*side,o-a,o,Color(hot,k),Color(amber,k),Color(ember,k),Color(amber,k))
		q(o+a*.69,o+b*(side*.54),o-a*.64,o,Color(dark,k))
	chip(o,size*.13,hot,k)

# Curved, tapered cuts with a thin dark keyline, two solid facets and a
# moonlit edge. A narrower trailing edge keeps the direction clear.
func sickle(o:Vector3,dir:Vector3,side:Vector3,radius:float,width:float,arc_angle:float,k:float,skew:=0.):
	if k<.018 or width<.002 or radius<.01:return
	var steps=clampi(ceili(arc_angle*(5.0 if reduced else 8.0)),7,36)
	var a:Vector3
	var b:Vector3
	var c:Vector3
	var d:Vector3
	for i in steps+1:
		var u=float(i)/steps
		var angle=(u-.5)*arc_angle
		var ray=dir*cos(angle)+side*sin(angle)
		var edge=o+ray*(radius+skew*(u-.5))
		var w=width*sin(PI*u)*(.57+.81*u)
		var lo=edge-ray*w
		var ridge=edge-ray*w*.68
		var hi=edge-ray*w*.24
		var fade=k*minf(1.,.16+u*2.7)
		if i:
			q(a,b,ridge,lo,Color(dark,.71*fade))
			q(b,c,hi,ridge,Color(amber,.95*fade))
			q(c,d,edge,hi,Color(hot,fade))
		a=lo
		b=ridge
		c=hi
		d=edge

func queue_beat(s,n:int):
	if not enabled or s.ctx.get("branch",-1) not in [0,1,2] or s.ctx.get("rank",1)<2 or s.id<1 or s.id>15:return
	var origin:Vector3=s.p.position
	var dir:Vector3=s.p.face if s.id in [3,10] else s.axis
	var at:Vector3=s.ctx.get("focus",origin+dir*2.5)
	if s.id==11 and s.ctx.has("target"):
		var target=s.d.enemies.get(s.ctx.target)
		if target and not target.dead:at=target.pos+Y*target.lift
	stamps.append({"id":s.id,"b":s.ctx.branch,"m":s.ctx.rank==3,"at":origin,"axis":dir,
		"n":n,"age":0.,"span":LENGTH[s.id],"drop":s.ctx.get("drop",0.),
		"focus":at,"draw_cut":s.ctx.get("draw_cut",false),"again":s.ctx.get("again",false),
		"perfect":s.perfect,"bonus":s.bonus,"last":s.id==15 and s.chain==s.chain_limit(),
		"charged":s.ctx.get("charge",0.)>=s.MOON_HOLD,"air":s.airborne})

func break_guard(at:Vector3,dir:Vector3):
	if enabled:stamps.append({"id":5,"b":1,"m":true,"n":2,"at":at,"axis":dir,"age":0.,"span":.41,"drop":0.})

func reaction(id:int,b:int,m:bool,at:Vector3,kind:String):
	if not enabled or stamps.size()>22:return
	stamps.append({"id":id,"b":b,"m":m,"at":at,"age":0.,"span":.34,"kind":kind})

func _feedback(e,s):
	var o=e.at
	var t=e.u
	var k=e.k
	match e.kind:
		"charge":
			for j in 3:
				var dir=cam_y.rotated(cam_z,j*TAU/3.+t*1.9)
				rune(o+dir*(1.-t)*.68,dir,.16,k)
			glint(o,.44,sin(PI*t))
		"drain":
			var end=s.p.position+Y*.85
			for i in (2 if reduced else 4):
				var u=clampf(t*1.34-i*.098,0.,1.)
				var pt=o.lerp(end,u)+Y*sin(u*PI)*(.45+.14*i)
				chip(pt,.055,hot if i==0 else amber,sin(u*PI))
		"rend","break","crit":
			var rend=e.kind=="rend"
			if rend:glint(o,.69*k,k)
			elif e.kind=="crit":glint(o,.92*k,k)
			for h in [-1.,1.]:
				var v=o+cam_x*h*(.12+.42*t)-Y*t*t*.34
				if rend:
					sickle(v,cam_y*h,cam_x*h,.15+.5*t,.16,2.24,k)
				elif e.kind=="break":
					var pt=cam_x*.27*h
					q(v,v+Y*.44,v+pt+Y*.31,v+pt-Y*.16,Color(amber,k),Color(hot,k),Color(ember,k),Color(dark,k))
					stroke(v,v+Y*.44,.042,.015,Color(hot,k))
				for j in 3:chip(v+cam_x*h*j*t*.38+Y*t*(j-.75),.053,hot if j==1 else amber,k)

func _rest():
	if active:
		for layer in layers:layer.clear_surfaces()
		active=false

func reset():
	stamps.clear()
	clock=0.
	_rest()

func step(dt,s):
	if not enabled:return
	if not is_visible_in_tree():
		reset()
		return
	clock+=dt
	var casting=s.id>0 and s.id<=15 and s.ctx.get("branch",-1)>=0 and s.ctx.get("rank",1)>1
	var spirit=elements.active(s)
	var foot=s.c.state.get("hunt_crit",false) or s.c.state.get("wind_until",0.)>s.d.elapsed
	var missiles=false
	for j in s.jobs:
		if j.instance.get("branch",-1)>=0:
			missiles=true
			break
	if not casting and not stamps and not missiles and not spirit and not foot:
		_rest()
		return
	var camera=get_viewport().get_camera_3d()
	if not camera:
		reset()
		return
	reduced=OS.has_feature("mobile") or Quality.read(s.c.run.settings)==Quality.LOW
	active=true
	start(camera,false)
	if spirit:elements.aura(self,s)
	if foot:motion.aura(self,s)
	if casting:
		var b:int=s.ctx.branch
		var m:bool=s.ctx.rank==3
		style(s.id,b,m)
		painter(s.id).cast(self,s,b,m)
	if missiles:
		for j in s.jobs:
			var b:int=j.instance.get("branch",-1)
			if b<0:continue
			style(j.skill,b,j.instance.rank==3)
			cuts.missile(self,j)
	for i in range(stamps.size()-1,-1,-1):
		var e=stamps[i]
		e.u=e.age/e.span
		e.k=1.-smoothstep(.15,1.,e.u)
		style(e.id,e.b,e.m)
		if e.has("kind"):_feedback(e,s)
		else:painter(e.id).beat(self,e)
		e.age+=dt
		if e.age>=e.span:stamps.remove_at(i)
	finish()
