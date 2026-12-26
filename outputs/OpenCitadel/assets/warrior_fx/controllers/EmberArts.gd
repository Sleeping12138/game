extends Node3D
## Visual events only. No timers, target queries, hit ledger or independent travel.
const Y=Vector3.UP
const X=Vector3.RIGHT
const B=preload("res://scripts/warrior_skills/book.gd")
const Pool=preload("EmberPool.gd")
const Rupture=preload("EmberRupture.gd")
const Spark=preload("EmberSparks.gd")
const HOT=Color("ff9825")
const BLOOD=Color("ff2135")
var stage
var q=2
var delta=1./60.
var pool=Pool.new()
var trail=preload("SteelTrail.gd").new()
var spark=Spark.new()
var scar=Rupture.new()
var lamp=OmniLight3D.new()
var par=[1.,1.,1.,1.,2.,1.,1.,1.,1.,1.,1.,1.,1.]
var marks=[]
var waves=[]
var cells={}
var scar_age=1.
var light_power=0.
var contacts=0
var prev=Vector3.ZERO
var next_ember=0.
var active=false

func setup(endpoint):
	stage=endpoint
	for node in [pool,trail,spark,scar,lamp]:add_child(node)
	pool.setup(stage.storm)
	lamp.omni_range=4.1
	lamp.light_color=Color("ff8629")
	lamp.light_energy=0.
	lamp.shadow_enabled=false
	reset()

func prime(holder):pool.prime(holder)

func reset():
	active=false
	contacts=0
	marks.clear()
	waves.clear()
	cells.clear()
	lamp.light_energy=0.
	light_power=0.
	scar_age=1.
	pool.clear()
	trail.reset()
	spark.reset()
	scar.clear()

func begin(id):
	# Never connect the last sword sample of a previous art to a new one.
	trail.reset()
	prev=stage.p.position
	next_ember=0.
	active=true
	if id==11 or id==12:
		spark.shower(prev,false,[4,9,14][q],.44,10)
	if id==12:
		mark("draft",prev,stage.s.axis,.27,1.1,1,12)

func finish(id):
	if id==2 and stage.s.d.blood>0.:
		mark("pulse",stage.p.position,Y,.39,1.86,1,id)
		ignite(stage.p.position,1.86,id)
		spark.shower(stage.p.position,false,[6,11,18][q],.69,10)
	if id in [7,9,12]:prev=stage.p.position

func mark(kind,at,axis,life,r,n,id,boost=1.):
	if marks.size()>=36:marks.pop_front()
	marks.append({"kind":kind,"at":at,"axis":axis,"life":life,"age":0.,"r":r,"n":n,"id":id,"boost":boost,"serial":stage.s.serial})
	active=true

func ignite(at,power,id):
	if not q or power<light_power:return
	lamp.position=at+Y*.9
	lamp.light_color=BLOOD if id==2 else HOT
	light_power=power

func slam(pos,r,id):
	mark("pulse",pos,Y,.43,r,1,id)
	if q:mark("pulse",pos,Y,.53,r*.93,2,id,.76)
	ignite(pos,minf(3.,r*.66),id)
	spark.shower(pos,true,[6,13,21][q],r/7.,12)
	if r>=1.95:
		scar_age=0.
		par[0]=r/7.
		par[12]=.96
		scar.explode(self,pos)
	# Keep stony chips and dust independent from the boss-sized effect.
	for i in [4,8,12][q]:
		var ray=X.rotated(Y,i*2.4)
		var pt=pos+ray*r*.38
		stage.evt("rock",pt,ray*(1.55+.16*i)+Y*(2.3+i%3),.074+.02*(i%3),id,.39)

func burst(id,n,pos,axis,heavy):
	var s=stage.s
	var root=pos+Y*.91
	var branch=s.ctx.get("branch",-1)
	var bonus=1.16 if s.bonus else 1.
	ignite(pos,1.26 if heavy else .63,id)
	match id:
		1: # Rising helix. Do not detach the low arc on an air link.
			mark("whirl",root,axis,.32,4. if branch==0 else 3.,n,id)
		3:
			mark("flurry",root,s.p.face,.183,2.8,n,id)
		4:
			mark("rise",pos+Y*.57,axis,.406,2.55,n,id)
		5:
			slam(pos,5.,id)
			mark("roar",pos,axis,.42,5.,n,id)
		7:
			if n<=2:mark("advance",root,axis,.37,1.39,n,id)
			else:
				mark("turn",root,axis,.35,3.,n,id)
				if heavy:slam(pos,3.,id)
		8:
			if heavy:slam(pos,4.2 if branch==2 else 3.,id)
			else:mark("wheel",root,axis,.341,2.64,n,id)
		9:
			mark("point",root,axis,.208,1.,n,id)
		11:
			mark("dance",pos,axis,.344,5.6,n,id)
		13:
			mark("gather",root,axis,.355,6. if branch==0 else 3.8,n,id)
		14:
			slam(pos,3.,id)
			mark("spike",pos,axis,.354,3.,n,id)
		15:
			if heavy:slam(pos,3.,id)
			mark("triple",root,axis,.413 if heavy else .341,3.2,n,id,bonus)

func projectile(j):
	# Read actual, collision-clipped positions, including split waves and recalls.
	active=true
	if not j.ground:
		waves.append([j.at+Y*.82,j.dir,j.w,j.n,j.get("moon",false)])
		return
	var key=Vector2i(j.instance.serial,j.n)
	var cell=floori(j.step/.68)
	if cells.get(key,-1)==cell:return
	if cells.size()>32:cells.clear()
	cells[key]=cell
	if cell==0:
		mark("fall",j.at+Y*.74,j.dir,.381,2.63,j.n,6)
		ignite(j.at,1.61,6)
	mark("seam",j.at,j.dir,.326,j.w,cell,6)
	spark.throw_spark(j.at+Y*.1,Y*4.+j.dir*1.63,.72,.087,10,HOT,.19)

func hit(pos,id,cut,face,first):
	if contacts>=[2,4,6][q]:return
	active=true
	contacts+=1
	var dir=Y.cross(face)*(1. if cut%2 else -1.)
	if id in [7,9,10]:dir=face
	elif id in [1,4,14]:dir=(Y+dir*.29).normalized()
	var heavy=id in [5,8,14,15]
	spark.contact(pos,dir,[1,3,5][q] if first else 1,first and heavy)
	if first:ignite(pos-Y*.73,2.1 if heavy else 1.13,id)

func basis(f,edge,r):
	# Z points towards the middle of the arc, X towards its leading tip.
	var k=r/6.63
	return Basis(edge*k,f.cross(edge).normalized()*k,f*k)

func curve(at,f,edge,r,u,n,width=1.14,k=1.,tail=true):
	var plane=basis(f,edge,r)
	pool.sweep(at,plane,u,width,k,n*.59)
	if tail and q>0 and u>.084:
		var lag=plane.rotated(plane.y.normalized(),-.36).scaled_local(Vector3(.82,.95,.82))
		pool.sweep(at+Y*.09,lag,(u-.084)*1.08,width*.69,k*.68,n*.71,true)
	if tail and q==2:pool.plume(at,plane,u,1. if n%2 else -1.,.65*n,k)

func track(mark0):
	return stage.s.serial==mark0.serial and stage.s.id==mark0.id

func _stamp(m):
	var u=m.age/m.life
	var k=m.boost
	var a=m.at
	var f=m.axis
	var r=m.r
	var n=m.n
	var signum=1. if n%2 else -1.
	var side=f.cross(Y)
	var edge=side*signum
	var fade=1.-smoothstep(.41,1.,u)
	var up=sin(PI*u)
	match m.kind:
		"whirl","turn":
			if track(m):a=stage.p.position+Y*.83
			var ray=f.rotated(Y,n*1.62+u*3.25)
			var e=ray.cross(Y)
			curve(a,ray,e.rotated(ray,.12),r,u,n,1.34,1.,false)
			if m.kind=="turn" or n==1:curve(a,-ray,-e,r*.98,u,n+1,1.18,.96,false)
			if q:pool.plume(a,basis(ray,e,r),u,1.,n*.53)
		"flurry":
			curve(a,f,edge.rotated(f,signum*(.27+.15*sin(n))),r,u,n,1.38,1.,false)
			var offset=f*2.
			pool.stroke(a+offset-edge*1.52+Y*.64,a+offset+edge*1.37-Y*.58,Y,.28,u,.93,.3)
		"rise","wheel","fall":
			var rising=m.kind=="rise"
			var dir=f.rotated(side,(-.53+1.66*u) if rising else (.88-1.76*u))
			if m.kind=="wheel" and track(m):a=stage.p.position+Y*.77
			var tip=dir.cross(side).normalized()*(-1. if rising else 1.)
			curve(a,dir,tip,r,u,n,1.56)
			if q:curve(a+side*.31,dir,tip,r*.86,u,n,.9,.72,false)
		"roar":
			var expand=r*(.36+.62*(1.-pow(1.-u,3.)))
			for i in 3:
				var ray=f.rotated(Y,i*TAU/3.-u*1.24)
				curve(a+Y*(.29+.43*u),ray,ray.cross(Y),expand,u,i,1.03,.86,false)
			pool.wind(a,.72,r,u*3.,fade)
		"pulse":
			if n==2 and u<.15:return
			pool.shock(a,r,(u-.15)/.85 if n==2 else u,k*1.3)
			if n==1 and u<.51:spark.star(a+Y*.56,r*(1.-u)*1.54,1.-smoothstep(.05,.51,u),.09)
		"advance":
			if track(m):a=stage.p.position+Y*.83
			var dir=f*signum
			curve(a,dir,dir.cross(Y),r,u,n,1.26,.96,false)
		"seam":
			var cross=side*signum
			var pt=a-Y*.076
			var tip=pt+(Y*(1.63+.46*sin(n))+.61*cross+f*.34)*up
			pool.stroke(pt-f*.41,tip,cross,.84,u,1.02,-.33)
			if n%2==0 and u<.91:
				# A fan of cutting edges travels with the ground samples.
				var tear=f.rotated(side,.53-.98*u)
				var wedge=basis(tear,tear.cross(side),r)
				wedge.x*=1.37
				wedge.z*=.63
				pool.sweep(pt-f*.71+Y*.18,wedge,u*1.07,1.45,.97,n,true)
			if q:pool.stroke(pt-cross*.47,tip+cross*.39,cross,.31,u,.98,.22)
			pool.stroke(pt-f*.64+Y*.19,pt+f*.34+Y*.1,side,.83,u,.86)
		"point","draft":
			# A swept collar at takeoff, not a detached area hit.
			var dir=f if m.kind=="point" else -f
			var pole=side.rotated(dir,u*.84)
			var middle=a if m.kind=="point" else a+Y*.8
			for j in 2:
				var b=basis(pole*(1. if j==0 else -1.),dir.cross(pole)*(1. if j==0 else -1.),r*(.46+.59*u))
				pool.sweep(middle+dir*(.14+.52*u),b,u,1.,.78,j*.75,true)
		"dance":
			var last=n==B.TIME[11].size() if not track(m) else n==stage.s.beats().size()
			var center=a+f*(r*.447)+Y*1.13
			var high=Y*(1.19 if n%3 else -1.19)
			var start=center-edge*1.64+high-f*1.16
			var stop=center+edge*2.12-high*.71+f*1.58
			if last:
				start=a+Y*3.17+f*.61
				stop=a+f*5.5+Y*.17
			# Keep cross-cuts visible from the fore and from a low side camera.
			var slant=edge.rotated(f,signum*(.48 if n%3 else -.44))
			var plane=basis(f,slant,r*.69)
			if last:
				var down=f.rotated(side,.91-1.32*u)
				plane=basis(down,down.cross(side),r*.84)
			else:
				plane=plane.rotated(Y,.27*signum)
			pool.sweep(a+Y*1.05,plane,u,1.41,.91,n)
			if q:pool.plume(a+Y*.78,plane,u,signum,n,.71)
			pool.stroke(start,stop,side if last else Y,1.46 if last else 1.07,u,1.1,.26*signum)
			if q:pool.stroke(start+Y*.3,stop+Y*.09,side if last else Y,.27,u,.88,-.45)
			if n>1:pool.stroke(start.lerp(stop,.29)+high*.36,stop+edge*.39,Y,.38,u,.83)
			spark.star(start.lerp(stop,minf(1.,u*3.1)),2.15,fade,n)
		"gather":
			# A single half-fan per swing, its final tangent aimed into the pull.
			var theta=(-.74+.48*u)*signum
			var dir=f.rotated(Y,-theta)
			var reach=dir.cross(Y)*signum
			var xf=basis(dir,reach,r)
			xf.x*=.48
			pool.sweep(a,xf,u,1.37,k,n*.62)
			pool.plume(a,xf,u,signum,n)
			if q:pool.sweep(a+Y*.25,xf.scaled_local(Vector3(.83,.81,.78)),u,1.,.82,n+.31,true)
		"spike":
			var high=Y*(3.03-1.2*u)
			pool.stroke(a+high,a+Y*.06,side,.83,u,1.)
			for i in [3,5,7][q]:
				var dir=f.rotated(Y,i*TAU/[3,5,7][q])
				var base=a+dir*r*.48
				pool.stroke(base,base+up*(dir*.98+Y*(2.17+.36*sin(6.*i))),dir,.48,u,k,-.28)
		"triple":
			if n in [3,5]:
				var dir=f.rotated(side,.92-1.4*u)
				curve(a,dir,dir.cross(side),r,u,n,1.63,k)
				pool.stroke(a+Y*2.7,a+f*2.48-Y*.76,side,.78,u,k,.35)
			else:
				curve(a,f,edge.rotated(f,signum*.259),r,u,n,1.42,k)
				if k>1.:spark.star(a+f*1.72,2.09,fade,signum*.41)

func _stream(a,frame):
	var pos=a.p.position
	var f=a.axis
	var side=f.cross(Y)
	var tip=frame.origin+frame.basis.y*a.p.avatar.blade_reach
	var t=a.t
	var dir=pos-prev
	if a.id in [7,9,12] and dir.length_squared()>.0001:
		var signum=1. if dir.dot(f)>0 else -1.
		var d=f*signum
		var r=.56 if a.id==7 else (.28 if a.id==9 else .39)
		var length=minf(2.76 if a.id==7 else 1.94,pos.distance_to(a.origin) if signum>0. else a.way-pos.distance_to(a.origin))
		if length>.02:
			for i in (2 if not q else 4):
				var v=-1. if i%2==1 else 1.
				var end=pos+Y*(.72+.26*sin(i*4.))+side*(v*r)
				var base=end-d*length*(1.-i*.104)+side*v*r*.18
				pool.stroke(base,end,Y,.33 if a.id==7 else .18,.23,.97 if i<2 else .66,.41*v)
		if a.id==12:
			var flare=clampf(t/.245,0.,1.)
			for v in [-1.,1.]:
				var end=pos+Y*.77+d*.1+side*v*r
				var a0=end-d*minf(length*1.7,2.95)+side*v*.36+Y*(.47*v)
				pool.stroke(a0,end,side,.52,flare,.96,.64*v)
				if q:pool.stroke(a0-Y*.16,end-Y*.1,Y,.23,flare,.87,-.36*v)
		if t>=next_ember:
			next_ember=t+.031
			spark.throw_spark(pos+Y*.53-d*.21,-d*5.4+Y*.7,.98,.072,10,HOT,.138)
	# The needle must match the swept end (including wall stops), not a guessed five metres.
	if a.id==9 and a.tip>.1:
		var end=pos+Y*.89+f*(a.tip-a.traveled)
		var start=end-f*minf(a.tip,4.23)
		var u=smoothstep(.14,.32,t)
		pool.stroke(start,end,Y,.44,u,1.07)
		pool.stroke(start,end,side,.64,u,.84)
		spark.star(end,1.89,1.-u,.11)
	if a.id==1:
		var lift=smoothstep(.01,.22,t)*(1.-smoothstep(.71,.98,t))
		pool.wind(pos-Y*.75,.66,4. if a.route(1,0) else 3.1,t*10.,lift)
	if a.id==2 or (a.id==5 and t<.34) or (a.id==6 and t<.47) or (a.id==10 and not a.stage):
		var lead={2:.7,5:.34,6:.47,10:.147}[a.id]
		var u=clampf(t/lead,0.,1.)
		var bright=smoothstep(.01,.63,u)
		spark.star(tip,(1.31+1.19*bright)*(.78+.22*sin(pool.clock*19.)),bright,.24)
		if a.id==2:
			var pulse=.58+.29*sin(u*PI)
			for j in 2:
				var d0=f.rotated(Y,u*4.69+j*PI)
				var b=basis(d0,d0.cross(Y).rotated(d0,.61),2.57-1.23*u)
				pool.sweep(pos+Y*(.47+1.51*u),b,.16+.58*u,1.19,pulse*bright,j*.27,true)
			for j in 2:
				var ray=f.rotated(Y,u*4.69+j*PI)
				pool.stroke(pos+ray*1.47+Y*.1,tip,ray.cross(Y),.4,u*.57,.82*bright,1.42,1.)
		if a.id!=10:pool.wind(pos,.56,2.52,u*4.72,bright)
		if q:ignite(frame.origin-Y*.65,.43+bright,a.id)
	if a.id==14 and a.land<0.:
		var fall=smoothstep(.27,.59,t)
		pool.wind(pos,.38,1.91,t*8.,fall)
		if fall>0.:
			for j in [-1.,0.,1.]:
				var at=tip+j*side*.31
				pool.stroke(at+Y*(1.91+.39*j),at,side,.35,0.,fall,.41*j)
	if a.id not in [0,11,12,16]:
		pool.steel(frame,a.p.avatar.blade_reach,.92)
		if q and a.id!=9:spark.draw_sprite(2,tip,0.,.91,.98,HOT,.52)

func _blood(a):
	# A light signal throughout the buff, even when another art starts.
	var t=pool.clock
	var base=a.p.position
	var gain=smoothstep(0.,.39,a.d.blood)
	for i in (3 if not q else 6):
		var u=fposmod(t*.864+i*.37,1.)
		var ray=X.rotated(Y,t*2.38+2.4*i)
		var pos=base+ray*(.79-.23*u)+Y*(.11+1.46*u)
		var angle=spark.head(ray.cross(Y)*.54+Y)
		spark.draw_sprite(0,pos,angle,.56,.078,BLOOD,gain*sin(PI*u))
		spark.draw_sprite(2,pos,angle,.84,.84,BLOOD,gain*.35*sin(PI*u))
	if a.id==0 and a.d.blood>9.49:
		var u=1.-clampf((a.d.blood-9.49)/.51,0.,1.)
		for j in 3:
			var ray=X.rotated(Y,t*6.+j*TAU/3.)
			var blade=ray.cross(Y).rotated(ray,.76)
			pool.sweep(base+Y*(.86+u*.41),basis(ray,blade,1.76+.43*u),u,1.22,.91,j*.43,true)
			pool.stroke(base+ray*.89,base+Y*(1.86+u*.55)+ray*.42,ray.cross(Y),.46,u,1.,1.29,1.)

func _wave(w):
	var at=w[0]
	var f=w[1]
	var size=w[2]
	var n=w[3]%40
	var j=f.cross(Y)
	var edge=Y if n==3 and not w[4] else j*(1. if n%2 else -1.)
	# The apex is at the collision sample. Stretch across, never ahead of it.
	var arc=basis(f,edge,size)
	arc.z*=.69
	arc.y*=1.53
	pool.sweep(at-f*size*.69,arc,.34,1.88,1.1,n)
	if q:
		pool.sweep(at-f*size*.94,arc.scaled_local(Vector3(.88,1.,1.)),.45,.93,.78,n*.35,true)
	# Flickering tips shed narrow fire ribbons towards the rear. Never extend the front.
	for flank in [-1.,1.]:
		var wing=at+edge*(size*.82*flank)-f*(size*.36)
		var root=wing-f*minf(1.43,size*1.24)-edge*flank*size*.23
		pool.stroke(root,wing,edge,.35,.24,.96,flank*.62)
		if q:
			spark.draw_sprite(0,wing,spark.head(f),size*.82,.08,HOT,.88)
			spark.draw_sprite(2,wing,0.,.9,.69,HOT,.84)
	spark.draw_sprite(2,at,0.,size*1.33,size*1.27,HOT,.94)

func tick(dt,a):
	delta=dt
	var blood=a.d.blood>0. and not a.c.run.disarmed() and not a.p.in_water()
	var casting=a.id>0 and a.id<16
	if not active and not casting and not blood:return
	pool.q=q
	pool.clock+=dt
	pool.clear()
	contacts=0
	spark.used=0
	spark.camera_basis=stage.cam.global_basis
	if casting:_stream(a,a.p.blade_frame())
	if blood and a.id!=16:_blood(a)
	for w in waves:_wave(w)
	waves.clear()
	for i in range(marks.size()-1,-1,-1):
		var m=marks[i]
		m.age+=dt
		if m.age>=m.life:marks.remove_at(i)
		else:_stamp(m)
	trail.draw_tick(dt,q,true)
	spark.advance_sparks(stage.storm,dt)
	if scar.visible:
		scar_age+=dt
		scar.animate(self,scar_age)
	prev=a.p.position
	light_power=maxf(0.,light_power-dt*7.2)
	lamp.light_energy=light_power if q else 0.
	active=casting or blood or marks or trail.samples or spark.free_sparks or scar.visible or light_power>0. or pool.visible_parts or spark.used>0

func instances():
	return pool.visible_parts.size()+marks.size()+waves.size()+trail.samples.size()+spark.free_sparks.size()+int(scar.visible)+int(lamp.light_energy>0.)+spark.used
