extends RefCounted
## Four bells. The same locked cast frame drives the warning, the running
## animal, the silver prints and the returning spirit. All lengths in metres.
const Y=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const O=Vector3.ZERO
const GOLD=Color("f0af49")
const HONEY=Color("fff1ad")
const JADE=Color("3cedbb")
const ICE=Color("adf2ff")
const MILK=Color("f3ffff")
const WOOD=Color("955036")
const THORN=Color("e9643e")
const FORK=[Vector3(.19,2.69,.964),Vector3(.51,3.04,.99),Vector3(.855,3.06,.98),Vector3(1.12,3.22,.94),Vector3(1.51,3.08,.98),Vector3(1.73,3.19,1.03),Vector3(1.96,3.43,1.06),Vector3(2.03,3.69,1.04)]
const TINES=[Vector3(.66,3.89,.78),Vector3(1.15,3.93,.65),Vector3(1.63,3.78,.71),Vector3(2.06,3.69,1.04),Vector3(2.14,3.18,1.16)]

func draw(f):
	match f.id:
		33: _sweep(f,f.u,1.,3.5,150.,GOLD,false)
		34,38: _charge(f)
		35: _tide(f)
		36:
			match f.omen:
				"rim": _perimeter(f)
				"wolf": _summon(f)
				_: _aisle(f)
		37:
			_sweep(f,f.u,-1.,3.3,120.,GOLD,false)
			if f.u>=.24: _sweep(f,f.u-1.10,1.,3.3,120.,ICE,true)

static func crown(f,phase:int):
	var breath:=.5+.5*sin(f.t*5.)
	var heart:Vector3=f.rest("spine",Vector3(0.,1.53,1.27))
	f.glow(heart,.77+breath*.22,Color("47ffcb99"))
	f.leaf(heart,Y+X*.13,.25+.11*breath,MILK)
	for s in [-1.,1.]:
		var flip:Vector3=Vector3(s,1.,1.)
		var hot:float=f.w*(1.-smoothstep(.0,.4,f.u))
		if f.id==37:
			hot=smoothstep(-.77,-.05,f.u)*(1.-smoothstep(.03,.29,f.u)) if s>0. else smoothstep(.3,1.06,f.u)*(1.-smoothstep(1.15,1.39,f.u))
		if f.id==33 and s>0.: hot*=.13
		var c:=ICE if phase==3 else (JADE if phase==2 else GOLD)
		if phase==4:
			c=Color("ff3524")
			var eye:Vector3=f.rest("head",Vector3(.178*s,2.416,1.337))
			f.glow(eye,.36+breath*.12,c)
			f.star(eye,.10,HONEY)
		if phase>=3 or hot>.01:
			var a:Vector3=f.rest("head",flip*FORK[0])
			for j in range(1,FORK.size()):
				var b:Vector3=f.rest("head",flip*FORK[j])
				f.line(a+f._view*.096,b+f._view*.096,.067+.049*hot,f.alpha(c,.79 if phase>=3 else hot))
				a=b
		for i in TINES.size():
			var twig:Vector3=f.rest("head",TINES[i]*flip)
			if phase==4:
				f.glow(twig,.46+.18*breath,Color("ff382cb0"))
				f.star(twig,.11,c)
			if phase==2:
				f.leaf(twig,Y+X*s*.56,.27,MILK)
				f.leaf(twig,Y-X*s*.61,.17,JADE)
			elif phase==1:
				f.leaf(twig-Y*.09,Y+X*s*.83,.28,Color("97b744"))
			if hot>.01:
				f.glow(twig,.28+hot*.42,f.alpha(c,hot))
				f.star(twig,.065+.14*hot,MILK)
				if i%2==1:
					var k:=fmod(f.t*2.4+i*.23,1.)
					f.leaf(twig+Y*k*.59-X*s*.26*k,Vector3(s*.45,1.,.1),.21*hot*(1.-k),c)
	# Glints echo the hanging bronze bells before release.
	for j in range(-1,2):
		var bell:Vector3=f.rest("head",Vector3(j*.48,3.38+abs(j)*.078,.96))
		var k:float=clampf(1.-absf(f.w-.24-j*.11)*8.,0.,1.)
		if k>0.:
			f.star(bell,.21*k,HONEY)
			f.glow(bell,.54*k,GOLD)

func _sweep(f,u:float,side:float,r:float,degrees:float,c:Color,lift:bool):
	var span:=deg_to_rad(degrees*.5)
	var q:=smoothstep(-.84,.0,u)
	if u<0.:
		f.warn(O,r,q,c,degrees)
		var toe:Vector3=f.dir(-side*span)*r*.82+Y*.11
		for i in f.count(17):
			var k:=fmod(i*.618+f.t*1.69,1.)
			var p:Vector3=toe+f.dir(i*.79)*(.15+k*.54)+Y*.87*k*q
			f.leaf(p,Y*.42+f.dir(i*2.4+k*6.),.29*q*(1.-k),HONEY if i%3==0 else c)
		return
	if u>=.68: return
	var tip:=clampf(u/.18+.06,0.,1.)
	var tail:=clampf((u-.185)/.175,0.,1.)
	var fade:=1.-smoothstep(.18,.36,u)
	if u<.18: f.arc(Y*.033,r,r,-span,span,f.alpha(c,.14))
	# A swept, asymmetric cut. Each segment has an inner wash and a bright cutting edge.
	for j in 36:
		var ends:Array[Vector3]=[]
		for k in [j,j+1]:
			var v:float=k/36.
			var a:=lerpf(tail,tip,v)
			var d:Vector3=f.dir(side*lerpf(-span,span,a))
			var h:=.33+(.88*a*a if lift else .21*sin(PI*a))
			var p:=d*r+Y*h
			ends.append_array([p,p-d*(.024+.092*v)*fade,p-d*v*.71*fade+Y*.16,p-d*.26-Y*.24])
		f.quad(ends[1],ends[5],ends[6],ends[2],f.alpha(c,fade*.59))
		f.quad(ends[0],ends[4],ends[5],ends[1],f.alpha(MILK,fade))
		f.line(ends[3],ends[7],.05*fade,f.alpha(c,fade*.9))
	for i in f.count(39):
		var fract:=fmod(.618034*i,1.)
		var k:=clampf((u-fract*.16)/.49,0.,1.)
		if k<=0. or k>=1.: continue
		var d:Vector3=f.dir(side*lerpf(-span,span,fract))
		var p:=d*r*(.65+.27*sin(5.1*i)+k*.08)+Y*(.18+4.*k*(1.-k)*(.56+.31*cos(i)))
		f.leaf(p,d.cross(Y)*sin(7.*k+i)+Y*.58,.32*(1.-k),c if i%2==0 else HONEY)
	if f.hit: f.burst(f.target+Y*.8,u-.074,.32,1.16,c,18)

func _charge(f):
	var silver:bool=f.id==38
	var c:=ICE if silver else GOLD
	var length:float=f.end.z
	var elapsed:float=f.u-f.flight
	if f.u<0.:
		f.lane(f.end*.5,2.6,length,f.w,c)
		for i in 2:
			var paw:=Vector3(.32 if i else -.32,.06,.74)
			f.burst(paw,f.t-.19-i*.42,.37,.76,c,13)
			for j in 3:
				var p:=paw+X*(j-1)*.08
				f.taper(p,p-Z*smoothstep(0.,.24,f.t-.19-i*.42)*.61,.049,.006,c)
		return
	if elapsed<.37 and f.omen!="cross":
		_stream(f,f.pos,1.,c,clampf(1.-elapsed/.37,0.,1.),1.3)
		f.burst(f.floor_at(f.end+Y*.29),elapsed,.36,1.73,c,21)
	if not silver or length<4.: return
	var back:=elapsed-1.20
	var gone:=maxf(0.,back)*8.
	if gone>=length: return
	if elapsed>=0. and back<0.:
		f.lane(f.end*.5,2.2,length,elapsed/1.2,ICE)
		f.glow(f.floor_at(f.end+Y*1.58),.8+elapsed,Color("97efffb0"))
	var reached:float=length if f.omen=="cross" else f.pos.z
	for i in ceili(length/.69):
		var z:=i*.69+.27
		if z>minf(reached,length-gone): break
		var k:=smoothstep((length-z)*.092,(length-z)*.092+.21,elapsed)
		var p:Vector3=f.floor_at(Z*z+Y*.064)
		var v:Vector3=f.dir(PI*k)
		var right:=Y.cross(v)
		for s in [-1.,1.]:
			var foot:Vector3=f.floor_at(Z*z+Y*.064+X*(.56*s)+Z*.073*s)
			for toe in [-1.,1.]:
				f.leaf(foot+right*toe*.067,v+right*toe*.22,.255,MILK)
		f.glow(p,.32,Color("60cee278"))
		for s in [-1.,1.]:
			f.taper(p-v*.095+right*.22*s,p+v*.15,.047,.113,ICE if k<.9 else MILK)
	if back>=0.:
		var p:Vector3=f.floor_at(f.end-Z*gone)
		_stream(f,p,-1.,ICE,smoothstep(0.,.55,length-gone),1.1)
		f.glow(p+Y*1.53,1.8,Color("5df2ff6a"))

func _stream(f,p:Vector3,s:float,c:Color,fade:float,r:float):
	for i in f.count(27):
		var side:=1. if i%2 else -1.
		var k:=fmod(f.t*3.2+.618*i,1.)
		var h:=.1+.7*(1.+cos(i*3.83))
		var a:=p+X*side*(r*.48+.33*sin(i*1.98)+k*.39)+Y*h-Z*s*k*1.68
		f.taper(a-Z*s*(.52+1.35*k)+Y*.13,a,.003,fade*.078,f.alpha(c,(1.-k)*fade))
		if i%3==0: f.star(a,.158*(1.-k)*fade,MILK)
	for side in [-1.,1.]:
		var v:Vector3=X*side*(r-.14)
		f.taper(p+v+Y*.16-Z*s*2.2,p+v+Y*.22,.012,.187,f.alpha(c,.77*fade))

func _tide(f):
	if f.omen=="last_wave":
		f.ring(Y*.08,2.2,.11,HONEY)
		if f.u<0.:
			f.ring(Y*.05,2.14,2.14,Color("ffdf6035"))
			return
		elif f.u*8.<2.2: return
	if f.u<0.:
		f.warn(O,1.56,f.w,JADE,360.,0.,1.28)
		for i in f.count(23):
			var k:=fmod(i*.3819+f.t*1.24,1.)
			var a:Vector3=f.dir(i*2.4)
			f.leaf(a*(2.5-1.63*k)+Y*k*.63,-a+Y*.36,.26*f.w,JADE)
		return
	f.burst(Y*.24,f.u,.46,1.68,GOLD,20)
	var r:=minf(10.8,f.u*8.)
	if f.u>1.35: return
	var inner:=maxf(0.,r-.7)
	f.ring(Y*.044,r,r-inner,Color("135349bf"))
	f.ring(Y*.065,r,.098,JADE)
	f.ring(Y*.054,inner+.048,.048,HONEY)
	var steps:=maxi(10,ceili(TAU*r/.48))
	for i in steps:
		var v:Vector3=f.dir(TAU*i/steps)
		var side:=v.cross(Y)
		var p:Vector3=f.floor_at(v*lerpf(inner,r,.48))
		var h:=.47+.20*sin(i*2.37+f.t*12.)
		var a:=p+Y*.028-v*.21
		var b:=p+Y*h+v*.20
		f.shard(a,b,.195,WOOD)
		f.shard(p+Y*.1+side*.092,b,.094,GOLD if i%4==0 else JADE)
		if i%3==0: f.leaf(p+Y*.34-side*.14,side+Y,.28,HONEY)

func _aisle(f):
	var length:float=f.end.z
	var n:=maxi(2,ceili(length/.48))
	var persistent:bool=f.omen=="briars"
	for s in [-1.,1.]:
		if f.u<0.:
			f.lane(Vector3(2.4*s,0,length*.5),2.,length,f.w,THORN)
		elif f.u>=.35 and not persistent: return
		elif persistent:
			var center:Vector3=X*2.4*s+Y*.035
			f.quad(center-X,center+X,center+X+Z*length,center-X+Z*length,f.alpha(THORN,.35))
		for i in n:
			var z:=length*(i+.5)/n
			var q:=smoothstep(.98*i/n-.14,.98*i/n+.02,f.w)
			if q<=0.: continue
			var p:Vector3=f.floor_at(Vector3(s*(2.4+.175*sin(1.67*i)),.042,z))
			if f.u<0.:
				var axis:=Z*(1.-q)+Y*q
				f.leaf(p+Y*.25*q,axis,.51*q,HONEY)
				f.glow(p+Y*.2,.47*q,GOLD)
			else:
				var height:=.42+1.72*sin(PI*pow(f.u/.35,.74))
				if persistent and f.u>.18:
					height=lerpf(2.1,.51+.12*cos(f.u*5.+i),smoothstep(.18,.56,f.u))
				for j in range(-1,2):
					var foot:Vector3=p+X*s*j*.57
					var v:=Y*height*(.79+.2*cos(i*4.3+j))
					var mid:Vector3=foot+v*.57-X*s*.12
					var tip:Vector3=foot+v+X*s*.087
					f.shard(foot,mid+Y*.12,.232,WOOD)
					f.shard(mid-Y*.31,tip,.176,THORN)
					f.taper(mid,tip,.086,.011,HONEY)
					if j==0: f.shard(mid,mid+X*s*.45+Y*.38,.132,GOLD)
				if i%2==0: f.burst(p,f.u,.34,.59,GOLD,5)

func _summon(f):
	if f.u>=0.:
		f.burst(Y*.29,f.u,.34,1.15,JADE,16)
		return
	f.warn(O,1.,f.w,JADE)
	f.orb(Y*.16,.21,JADE)
	for i in 4:
		var paw:Vector3=f.dir((i-1.5)*.63)*.45+Y*.15
		f.orb(paw,.11,HONEY)
		f.taper(paw,paw+Y*f.w*.47,.11,.01,JADE)

func _perimeter(f):
	var outer:float=f.rim.x
	var inner:float=f.rim.z
	var edge:float=f.rim.y
	var pulse:=.5+.5*sin(f.t*6.)
	# Corners meet on the diagonals, leaving the centre completely clear.
	for side in [X,Z,-X,-Z]:
		var axis:=Y.cross(side)
		var a:Vector3=side-axis
		var b:Vector3=side+axis
		var h:=Y*.04
		f.quad(h+a*outer,h+b*outer,h+b*inner,h+a*inner,f.alpha(THORN,.08+.07*pulse))
		f.line(h+a*inner,h+b*inner,.07,HONEY)
		if f.u<0.: continue
		f.quad(h+a*outer,h+b*outer,h+b*edge,h+a*edge,f.alpha(THORN,.32))
		f.line(h+a*edge,h+b*edge,.15,THORN)
		for i in 32:
			var p:Vector3=h+side*(edge+.16)+axis*edge*(i-15.5)/16.
			var tip:Vector3=p+Y*(.53+.14*cos(i*1.5+f.u*5.))-side*.14
			f.shard(p,tip,.24,WOOD)
			f.taper(p+Y*.22,tip+Y*.12,.11,.005,THORN)
