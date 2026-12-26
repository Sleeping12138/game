extends "impact.gd"
## Boundary vertices use the active height layer and are cropped by the
## same terrain rays used for damage. No decal projector reaches lower decks.
const GAP=Color("80ffe1")
const ALERT=Color("ff7845")
const DEBUG_HIT=Color("ff3080")
const DEBUG_BODY=Color("65efeb")
# Forest regulars signal with their pose. Reserve full amber markings for
# committed hazards and let the debug overlay describe the exact hitbox.
const COPPER=Color("e88b58")
const GLINT=Color("ffd597")

# Check the static height grid once. Only spokes from the exact heart of an
# unobstructed arena qualify. Falling rocks immediately restore the full ray.
const Ground=preload("../abyss_ground.gd")
var _origin:=Vector3.INF
var _reach_sq:=0.

func setup(scene):
	super.setup(scene)
	_origin=Vector3.INF
	if not c.world is Ground:return
	var w:Ground=c.world
	if not w.d.layout.has("boss") or not w.d.layout.has("arena_radius"):return
	var center:Vector3=w.d.layout.boss
	var h:=w.ground(center)
	# Include the slight overhang at the outer lip and a cell-boundary margin.
	var reach:float=w.d.layout.arena_radius+.05
	var bound:=reach+.05
	for x in range(floori(center.x-bound),floori(center.x+bound)+1):
		for z in range(floori(center.z-bound),floori(center.z+bound)+1):
			var dx:=center.x-clampf(center.x,x,x+1.)
			var dz:=center.z-clampf(center.z,z,z+1.)
			if dx*dx+dz*dz>bound*bound:continue
			var p:=Vector3(x,0.,z)
			if w.solid(p) or absf(w.ground(p)-h)>.54 or w.obstacles.has(Ground.Plan.cell(x,z)):return
	_origin=center
	_reach_sq=reach*reach


func _point(p:Vector3)->Vector3:
	return foot(p)+UP*.015

func _cut(a:Vector3,b:Vector3)->Vector3:
	if a==_origin and c.world.blocks.is_empty() and Ground.length2(a,b)<=_reach_sq:
		return _point(a.lerp(b,1.))
	var p=c.world.ray(a,b,.54)
	return _point(p)

func _border(p:Vector3,q:Vector3,color:Color,w:=.051):
	if absf(p.y-q.y)>.56 or p.distance_squared_to(q)<.000002:return
	line(p,q,w*1.91,alpha(EDGE,color.a*.85))
	line(p+UP*.006,q+UP*.006,w,color)

func _arrow(at:Vector3,v:Vector3,size:float,color:Color):
	var side=UP.cross(v)*size*.65
	var tip=at+v*size
	tri(tip,at-v*size*.46+side,at+v*.12*size,color)
	tri(tip,at+v*.12*size,at-v*size*.46-side,color)

func _hem(center:Vector3,r:float,inner:float,lo:float,hi:float,q:float,tint:Color,opacity:float,teeth:bool,cap:=false):
	var angle=hi-lo
	var steps=clampi(ceili(angle*r/.258),6,116)
	var radial=dir(lo)
	var outer=_cut(center,center+radial*r)
	var radius=minf(r,width(center,outer))
	var inside=_point(center+radial*minf(inner,radius))
	var moving_edge:=teeth and not cap and q<.98
	var current=_point(center+radial*lerpf(minf(inner,radius),radius,q)) if moving_edge else inside
	if angle<TAU-.01 and not cap:_border(inside,outer,tint,.035 if teeth else .051)
	for j in range(1,steps+1):
		var a=lo+angle*j/steps
		var v=dir(a)
		var b=_cut(center,center+v*r)
		var end=minf(width(center,b),r)
		var start=minf(inner,end)
		var x=_point(center+v*start)
		var pulse=_point(center+v*lerpf(start,end,q)) if moving_edge else x
		if end>inner+.025 and radius>inner+.025:
			quad(inside,outer,b,x,alpha(tint,opacity))
			_border(outer,b,tint,.044 if teeth else .035)
			if inner>.01:_border(inside,x,tint,.041)
			if moving_edge:
				line(current,pulse,.048,alpha(tint,tint.a*.52))
				if j%2:
					var mid=b.lerp(outer,.5)-dir(a-angle/steps*.5)*minf(.087+.05*q,end-start)
					tri(outer.lerp(b,.06),outer.lerp(b,.94),mid,alpha(COPPER,tint.a*.87))
		inside=x
		current=pulse
		outer=b
		radius=end
	if angle<TAU-.01 and not cap:_border(inside,outer,tint,.035 if teeth else .051)

func _track(s:Dictionary,q:float,tint:Color,opacity:float,teeth:bool):
	var v=s.dir
	var side=UP.cross(v)
	var length=width(s.p,s.q)
	var n=clampi(ceili(length/.34),2,76)
	var l=_cut(s.p,s.p-side*s.r)
	var r=_cut(s.p,s.p+side*s.r)
	var yaw=along(v)
	for i in range(1,n+1):
		var center=s.p.lerp(s.q,float(i)/n)
		var a=_cut(center,center-side*s.r)
		var b=_cut(center,center+side*s.r)
		if not c.world.solid(center) and absf(c.world.ground(center)-c.world.ground(s.p))<=.54:
			quad(l,r,b,a,alpha(tint,opacity*(1.35 if q*n>=i else .74)))
			_border(l,a,tint,.041)
			_border(r,b,tint,.041)
			if teeth and i%2==0:
				tri(l.lerp(a,.17),a,l.lerp(a,.58)+side*minf(.134,s.r*.22),alpha(COPPER,tint.a*.84))
				tri(r.lerp(b,.17),b,r.lerp(b,.58)-side*minf(.134,s.r*.22),alpha(COPPER,tint.a*.84))
		l=a
		r=b
	_hem(s.p,s.r,0.,yaw+PI*.5,yaw+PI*1.5,q,tint,opacity,teeth,true)
	_hem(s.q,s.r,0.,yaw-PI*.5,yaw+PI*.5,q,tint,opacity,teeth,true)

func zone(s:Dictionary,q:float,tint:Color,opacity:float,teeth:=true):
	if s.kind==ZONE.STRIP:
		_track(s,q,tint,opacity,teeth)
	else:
		var yaw=along(s.dir)
		_hem(s.p,s.r,s.inner,yaw-s.half,yaw+s.half,q,tint,opacity,teeth)

# Small tells stay on the source. The tail, wing, weapon and wake effects
# in weapon_fx.gd remain visible even when the player stands in front.
func _gleam(p:Vector3,tone:Color,q:float):
	var heat=smoothstep(.35,.94,q)
	glow(p,.17+.23*heat,alpha(tone,.31+.29*heat))
	star(p,.045+.113*heat,alpha(LIGHT,.52+.42*heat))

func _ordinary(z):
	var u=z.unit
	var s=z.shape
	var q=z.q
	var v=u.face
	var side=UP.cross(v)
	match z.tag:
		"bite":
			for sign0 in [-1,1]:
				var p=_point(u.p+side*.34*sign0)
				taper(p-v*(.17+.29*q),p+v*.12,.008,.039,alpha(GLINT,.26+.37*q))
		"dive":
			var a=_point(s.p)
			var b=_cut(s.p,s.p+v*minf(width(s.p,s.q),1.37+.72*q))
			taper(a,b,.061,.012,alpha(Color("e1c0ff"),.45+.38*q))
		"jaw":
			for arm in ["mandible.L","mandible.R"]:
				_gleam(u.pin(arm)+v*.23,GLINT,q)
		"swing":
			var p=u.pin("pick_tip")
			taper(p-v*.31,p,.012,.063,alpha(GLINT,.52+.32*q))
		"pick":
			# A few flecks bounce off the lifted pick. No reticle.
			var tip=u.pin("pick_tip")
			for i in 3:
				var t=fposmod(q*2.+i*.37,1.)
				var p=tip+side*(i-1)*.18*t-UP*t*t*.42
				taper(p,p+UP*.09,.031,.005,alpha(GLINT,(1.-t)*.82))
		"snap":_gleam(u.pin("clasp")+v*.07,GLINT,q)
		"tongue":
			var tongue=u.pin("end")+v*.12
			_gleam(tongue,TONES[6],q)
			taper(tongue,tongue+v*(.17+.55*q),.092,.008,alpha(TONES[6],.35+.38*q))
		"fish":
			for i in 2:
				var t=fposmod(q+i*.5,1.)
				var p=_cut(s.p,s.p+v*(.45+t*1.31))
				for k in [-1,1]:
					var a=_cut(p,p-v*.53+side*k*(.29+t*.21))
					taper(a,p,.009,.048,alpha(TONES[2],.78-.53*t))
		"tunnel":
			for i in 6:
				var p=_point(s.p.lerp(s.q,(i+.53)/6.))
				var r=.035+.058*maxf(0.,1.-absf(q*6.-i))
				shard(p,p+UP*r*1.48,r,Color("998471"))
		"cart":
			# A travelling glimmer on the sleepers, never a second track.
			for i in range(-12,13):
				var p=(u.a.src+u.a.dest)*.5+v*(i*.71)+UP*.195
				var lag=q*24.-(12.+i)
				if lag<0. or lag>5.:continue
				var heat=1.-lag*.2
				for k in [-1,1]:
					var edge=side*k
					line(p+edge*.55,p+edge*.98,.066,alpha(GLINT,.79*heat))
		_:return false
	return true

# One guide per optical path. Multiple rails and scrolling symbols would
# read as extra shots at the mirror joints and between the boss volleys.
func _aim_line(z,tint:Color):
	var s=z.shape
	var q=z.q
	var a=_point(s.p)
	var b=_point(s.q)
	var w=.026+.018*q
	if z.tag in ["refraction","triangle","mirror"]:
		var beam=alpha(tint,.64+.24*q)
		_border(a,b,beam,.044+.017*q)
		return
	if z.tag in ["rain","splinter"]:
		var length=width(a,b)
		if z.tag=="rain":
			b=a.lerp(b,minf(1.,(1.49+1.67*q)/maxf(.01,length)))
			taper(a,b,.123,.024,alpha(tint,.5+.34*q))
			return
		taper(a,b,.108,.023,alpha(tint,.34+.37*q))
		return
	if z.tag in ["arrow","shot"]:
		var dot=z.unit.pin("pupil") if z.tag=="arrow" else s.p+UP*.78
		_gleam(dot,TONES[z.family],q)
		# A shot may cross a chasm. Keep its sight line at muzzle height.
		a=dot
		b.y=dot.y
	line(a,b,w,tint)

func _sweep(z,tint:Color):
	var s=z.shape
	var q=z.q
	var sign_dir=1. if z.get("forward",true) else -1.
	var v=s.dir.rotated(UP,-sign_dir*s.half)
	var end=_cut(s.p,s.p+v*s.r)
	var start=_point(s.p+v*minf(s.inner,width(s.p,end)))
	var ray=alpha(GLINT,.72+.21*q)
	line(start,end,.064,ray)
	# One moving tip on the outside arc conveys the sweep direction.
	var f=v.rotated(UP,sign_dir*s.half*2.*q)
	var p=s.p+f*(s.r-.18)
	if c.world.clear(s.p,p,.54):
		var tip=_point(p)
		var tail=_cut(s.p,s.p+f.rotated(UP,-sign_dir*.071)*(s.r-.18))
		line(tail,tip,.043,ray)
		_arrow(tip,UP.cross(f)*sign_dir,.208,ray)
	zone(s,q,alpha(tint,.43+.19*q),.034+.023*q,false)

func prediction(z):
	if z.unit.rank!=2:return
	var s=z.shape
	var q=z.q
	var color=TONES[z.family]
	var center=_point(s.p)
	var locked=not z.has("lock") or z.age>=z.lock
	var warm=COPPER.lerp(GLINT,.58*smoothstep(.31,1.,q))
	var tint=alpha(warm,.55+.27*q) if locked else alpha(COPPER,.39)
	if z.serial<=15 and _ordinary(z):return
	match z.tag:
		"gap":
			_gate(s)
		"refraction","triangle","arrow","shot","splinter","rain","mirror":
			_aim_line(z,tint)
		"laser","furnace":
			_sweep(z,tint)
		"wave":
			# A low pressure ring leaves the distant floor readable.
			zone(ZONE.disc(s.p,1.81-.71*q),q,tint,.039,false)
			zone(ZONE.disc(s.p,s.r,s.r-.052),0.,alpha(color,.28),.066,false)
		"echo":
			# One tooth band contracts toward the core on each unsafe sector.
			zone(s,1.-q,tint,.075+.091*q,false)
			var radius=lerpf(s.r,s.inner,q)
			var n=maxi(3,roundi(s.half*2.*radius/.58))
			for i in n:
				var v=s.dir.rotated(UP,lerpf(-s.half,s.half,(i+.5)/n))
				var p=_cut(s.p,s.p+v*radius)
				if width(s.p,p)>s.inner+.17:
					tri(p+UP.cross(v)*.113,p-UP.cross(v)*.113,p-v*.17,alpha(GLINT,.69))
		"flare":
			zone(s,q,alpha(color,.57+.21*q),.044+.051*q,false)
			var left=ceili(8.*(1.-q))
			for j in 8:
				var d=dir(TAU*j/8.)
				var p=_cut(s.p,s.p+d*(s.r-.16))
				if j<left:
					shard(p,p+UP*(.24+.053*sin(now*9.+j)),.064,color)
				else:orb(p,.046,EDGE)
		"spike":
			fissure(center,s.r*.91,.21+.79*q,color,4)
		"bud","pull":
			zone(s,q,alpha(color,.34+.22*q),.043,false)
		"hook","gas","spin","slime","ore","drill":
			var hue=warm
			if z.tag=="gas":hue=Color("ceda79")
			if z.tag=="spin":hue=TONES[7]
			zone(s,q,alpha(hue,.37+.31*q),.024+.044*q,false)
		"boulder","collapse":
			zone(s,q,tint,.052+.061*q,false)
			for j in 7:
				var d=dir(j*TAU/7.+.32)
				var p=_cut(s.p,s.p+d*(s.r-.17))
				orb(p+UP*.082*q,.063+.021*sin(j*2.),Color("a07f73"))
		"roll","skate","leap":
			# Large committed charges retain the forest elite's toothed edge.
			zone(s,q,tint,.068+.073*q)
		_:
			zone(s,q,tint,.051+.071*q,false)

func _gate(s):
	var root=_point(s.p)
	var end=_point(s.q)
	for j in 9:
		if j in [3,4,5]:continue
		var a=root.lerp(end,j/9.)
		var b=root.lerp(end,(j+.56)/9.)
		line(a,b,.055,GAP)
	for j in [0,1]:
		var d=s.dir if j==0 else -s.dir
		var p=root if j==0 else end
		_arrow(p+d*1.21,-d,.22,GAP)

func fissure(at:Vector3,r:float,q:float,tone:Color,n:=6):
	for j in n:
		var v=dir(j*TAU/n+.31)
		var corner=at+v*.42*r*q+UP.cross(v)*sin(j*21.)*.19*q*r
		var tip=at+v*(.93+.07*sin(j*2.95))*r*q
		taper(at,corner,.118,.082,DARK)
		taper(corner,tip,.09,.011,DARK)
		taper(at+UP*.015,corner+UP*.015,.054,.04,tone)
		taper(corner+UP*.015,tip+UP*.015,.038,.006,tone)

func debug_shapes():
	for z in c.field.list:
		if z.age<0.:continue
		var tone=DEBUG_HIT if z.on else Color("ffe45c")
		if z.amount<=0.:tone=Color("83d4fb")
		zone(z.hitbox if z.on else z.shape,.99,tone,.21,false)
	c.parts()
	for part in c.near:
		var p=part.pos+UP*(part.lift+.07)
		var top=p+UP*part.shape.h
		var tint=GAP if part.part in ["core","belly","tail"] else DEBUG_BODY
		ring(p,part.shape.r,.033,tint)
		ring(top,part.shape.r,.026,tint)
		for i in 4:
			var offset=dir(i*PI*.5)*part.shape.r
			line(p+offset,top+offset,.018,alpha(tint,.82))
	ring(c.hero()+UP*.061,.32,.038,LIGHT)
