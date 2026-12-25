extends RefCounted
## Sword routes use the live edge for the tell and a detached plane on contact.
## Distances here are visual, sampled from the cast and the travelling hitbox.
const Y=Vector3.UP

func cast(g,s,b:int,m:bool):
	var frame:Transform3D=s.p.blade_frame()
	var h=frame.origin
	var tip=h+frame.basis.y*s.p.avatar.blade_reach
	var o:Vector3=s.p.position
	var d:Vector3=s.p.face
	var x=d.cross(Y)
	var t:float=s.t
	match s.id:
		1:_spin(g,s,o,d,x,b,m)
		3:
			var f=sin(PI*clampf(t/s.duration,0.,1.))
			if b==2:
				for a in [-1.,1.]:
					var at=o+x*a*.46+Y*.48
					g.sickle(at,x*a,Y,.58,.136,2.73,f)
					if m:g.sickle(at-Y*.24,x*a,Y,.75,.10,2.33,f)
			elif b==1:
				for a in ([-1.,1.] if m else [0.]):
					var at=o+(x*a*.95 if m else -d*.80)
					g.rune(at+Y*1.90,Y,.17,.88*f)
			elif m:
				for j in 3:
					g.chip(h.lerp(tip,.37+j*.23),.055,g.hot if s.stage>10 else g.amber,f)
		10:
			var q=s.ctx.get("charge",0.)/s.MOON_HOLD
			var fade=1.-smoothstep(.146,.30,t)
			if b==2:
				_moon(g,o+Y*.85,d,x,q,fade,m,tip)
			else:
				for a in [-1.,1.]:
					var pt=tip+x*a*(.12+.32*fade)
					if b==0:
						g.stroke(pt-d*.84,pt,.008,.066,Color(g.ember,0.),Color(g.hot,fade))
						if m:g.rune(pt,d,.19,fade)
					else:
						g.sickle(tip,x*a,d*a,.4,.13,2.51,fade)
						if m:g.chip(pt,.061,g.hot,fade)
		13:
			var u=sin(clampf(t,0.,1.)*PI)
			var at=o+d*1.76+Y*.91
			if b==0:
				for a in [-1.,1.]:
					for i in (4 if m else 2):
						var f=fposmod(t*1.9+i*.25,1.)
						var p=at+x*a*(1.-f)*4.2+d*(i*.36-.45)
						g.stroke(p+x*a*.46,p,.0,.034,Color(g.amber,0.),Color(g.hot,sin(f*PI)*u))
			elif b==1:
				if m:g.rune(at,Y,.13+.33*u,u)
				g.glint(tip,.25*u,u)
			else:
				for i in (3 if m else 2):
					var f=fposmod(t*3.+i*.39,1.)
					g.chip(tip-Y*f*.53,.068*(1.-f),g.amber,u)
		15:
			# Show remaining beats at the hilt. The two open petals close
			# exactly on the perfect window independently of the frame rate.
			var count:int=s.chain_limit()
			var open=clampf((s.duration-s.t)/.25,0.,1.)
			if s.chain<count and s.mark:
				var glow=1. if s.mark==2 else .54
				for a in [-1.,1.]:
					g.sickle(h,g.cam_x*a,g.cam_y*a,.24+.37*open,.084,1.76,glow)
				if s.mark==2:g.glint(h,.46,1.)
			if b==0:
				for j in count:
					var at=h+g.cam_y*.36+g.cam_x*.16*(j-(count-1)*.5)
					g.chip(at,.058,g.hot if j<s.chain else g.ember,.92)
			elif b==1:
				var u=sin(PI*clampf(t/s.duration,0.,1.))
				g.glint(tip,.32+.16*s.perfect,u)
				if m:
					for a in [-1.,1.]:
						g.rune(h+g.cam_x*a*.36,g.cam_y,.145,u)
			else:
				for j in (7 if m else 4):
					var phi=t*7.+j*TAU/(7. if m else 4.)
					g.chip(h+g.cam_x*cos(phi)*.47+g.cam_y*sin(2.*phi)*.19,.047,g.hot if j%2 else g.amber,.9)

func _spin(g,s,o:Vector3,d:Vector3,x:Vector3,b:int,m:bool):
	var t:float=s.t
	var k=smoothstep(.04,.17,t)*(1.-smoothstep(.77,1.04,t))
	if k<.015:return
	var center=o+Y*.81
	match b:
		0:
			# Rising, open-sided funnel, cinched at the feet.
			for j in (4 if m else 3):
				var u=fposmod(t*1.38+j*(.25 if m else .333),1.)
				var ray=d.rotated(Y,9.*t+j*2.4)
				var p=s.origin.lerp(center,u)+Y*u*.38
				var r=1.15+u*1.81
				g.sickle(p,ray,Y.cross(ray)+Y*.39,r,.29+.17*u,3.31,k*sin(u*PI),.44)
			for j in (8 if g.reduced else 16):
				var u=fposmod(j*.371+t*1.47,1.)
				var ray=d.rotated(Y,t*6.1+j*2.4)
				var p=s.origin.lerp(center,u)+ray*(4.-3.*u)
				g.chip(p,.044+.032*(j%2),g.hot if j%3 else g.amber,k*sin(u*PI))
		1:
			var count=5 if m else 3
			for j in count:
				var r=d.rotated(Y,j*TAU/count+12.*t)
				var at=center+r*2.51+Y*.48*sin(t*10.+j*2.1)
				var tangent=Y.cross(r)
				var a=at-r*.21
				var v=at+tangent*.68+r*.49
				g.tri(a,at+r*.21,v,Color(g.ember,k),Color(g.amber,k),Color(g.hot,k))
				g.tri(a,v,at-tangent*.48,Color(g.amber,k),Color(g.hot,k),Color(g.dark,k))
				g.stroke(at+r*.21,v,.046,.012,Color(g.hot,k))
				if m:g.chip(v,.066,g.hot,k)
		2:
			# Feather blades flare from the shoulder line as the ascent peaks.
			var unfold=smoothstep(.09,.51,t)
			for a in [-1.,1.]:
				for j in (4 if m else 3):
					var dir=(g.cam_x*a+Y*(.74-j*.34)).normalized()
					var at=center+g.cam_x*a*.25-Y*j*.066
					var reach=(1.04+unfold*1.51)*(1.-j*.10)
					var tip=at+dir*reach
					var root=at.lerp(tip,.45)+Y*.29
					g.tri(at,root,tip,Color(g.ember,k),Color(g.amber,k),Color(g.hot,k))
					g.stroke(root,tip,.053,.008,Color(g.hot,k))
					if m:g.chip(tip-Y*.23,.054,g.hot,k)

func _moon(g,o,d,x,q,k,m,tip):
	if k<.015:return
	var r=.69+q*1.42
	g.sickle(o,d,x,r,.17+.17*q,1.2+q*2.6,k)
	if m:
		g.sickle(o,d,-x,r+.19,.089,1.+q*2.1,.82*k)
		g.rune(o+d*(r+.22),d,.14+q*.13,k)
	for j in (6 if g.reduced else 13):
		var u=fposmod(j*.31+g.clock*1.4,1.)
		var p=tip+(x*cos(j*2.4)+Y*sin(j*2.4))*(1.-u)*1.32
		g.chip(p,.047,g.hot,k*q*sin(PI*u))
	g.glint(tip,.13+pow(q,3.)*.54,k)

func beat(g,e):
	var d:Vector3=e.axis
	var x=d.cross(Y)
	var u:float=e.u
	var k:float=e.k
	var signum=1. if e.n%2 else -1.
	var o=e.at+Y*.89
	var tilt=x*signum
	var arc=2.6+.84*u
	var f=1.-pow(1.-u,3.)
	match e.id:
		1:
			var radius=4. if e.b==0 else 3.
			var angle=e.n*2.399+u*2.25
			var dir=d.rotated(Y,angle)
			var side=Y.cross(dir)
			var lift=Y*(.09 if e.b==0 else (.17*signum if e.b==1 else .26))
			g.sickle(o,dir,side+lift,radius*(.83+.17*f),.39,4.72,k,.24)
			if e.m:g.sickle(o-Y*.27,-dir,-side+lift,radius*.87,.16,3.78,k*.83,.51)
			if e.b==2:
				for j in 4:
					var pt=o+dir.rotated(Y,j*PI*.5)*1.47-Y*u*1.85
					g.chip(pt,.074,g.hot,k)
		3:
			var vertical=e.b==2 and e.n>10
			var plane=Y if vertical else (tilt+Y*(.48 if e.b==2 else .19*signum)).normalized()
			if e.b==2 and not vertical:
				# Double back above the target. Until the actual aerial
				# finisher the strokes remain open at the bottom.
				plane=(tilt*.54+Y*.84).normalized()
				g.sickle(o+Y*.34,d,plane,2.13,.24,2.69,k,.21)
			g.sickle(o,d,plane,2.4+.38*f,.29,2.52,k,.41)
			if e.b==0:
				for j in (3 if e.m else 1):
					g.sickle(o-Y*(.19+j*.13),d,plane,2.26-j*.11,.112,1.87,k*.85,.24)
			elif e.b==1:
				for a in ([-1.,1.] if e.m else [0.]):
					var at=o+(x*a*.95 if e.m else -d*.8)
					g.sickle(at,d,-plane,1.91,.21,2.39,k)
			elif e.m:
				g.sickle(o+Y*.28,d,-plane,2.11,.17,2.69,k)
				g.glint(o+d*2.22,.35,k)
		10:
			if e.b==0:
				for j in (5 if e.m else 3):
					var ray=d.rotated(Y,(j-(2 if e.m else 1))*.34)
					g.stroke(o+ray*.4,o+ray*(1.1+f),.065,.01,Color(g.hot,k),Color(g.amber,k))
			elif e.b==1:
				for a in [-1.,1.]:
					g.sickle(o,d,x*a,1.20+f,.16,2.5,k,a*.71)
			else:
				g.glint(o+d,.83 if e.charged else .40,k)
				g.sickle(o,d,x,1.33+f,.18,2.44,k)
		13:
			# Match the two half-planes selected by the actual damage test.
			var side=-tilt
			var mid=(d+side*.91).normalized()
			var plane=(d*.91-side).normalized()
			var r=(6. if e.b==0 else 3.8)*(.69+.31*f)
			g.sickle(o,mid,plane,r,.41,1.84,k,-.56)
			if e.b==0:
				for j in (3 if e.m else 1):
					g.sickle(o-Y*.15*j,mid,plane,r*(.86-j*.12),.19,1.8,k,-1.37)
			elif e.b==1:
				if e.n==2:
					g.glint(o+d*1.75,1.04 if e.m else .64,k)
					if e.m:g.rune(o+d*1.75,Y,.49+.43*u,k)
			else:
				for j in (3 if e.m else 2):
					g.sickle(o+Y*(j*.24-.24),mid,plane+Y*.18,r*(.69+.06*j),.15,1.94,k,-.84)
					g.chip(o+d*(1.36+j*.47)-Y*u*u,.087,g.amber,k)
		15:
			var fin=e.n in [3,5]
			var plane=Y if fin else (tilt+Y*.53).normalized()
			var width=.59 if fin else .34
			var r=3.13 if fin else 2.83
			g.sickle(o,d,plane,r*(.77+.23*f),width,2.46 if fin else arc,k)
			# The last stroke returns to ground level and sheds short chips
			# along its arc. A perfect fifth strike opens the outer crown.
			if e.last:
				var perfect_fifth=e.n==5 and e.perfect==4
				var pos=e.at+Y*.15
				g.sickle(pos,d,x,.34+2.62*f,.23,2.47,k)
				var count=5 if g.reduced else 9
				for j in count:
					var ray=d.rotated(Y,lerpf(-1.08,1.08,float(j)/(count-1)))
					var top=pos+ray*(.69+f*2.08)+Y*sin(PI*u)*(.59+.3*(j%2))
					if perfect_fifth:g.rune(top,ray*.51+Y,.36*k,k)
					else:g.chip(top,.07*k,g.hot,k)
			match e.b:
				0:
					for j in e.n:
						var pt=o+d*(1.72+f)+x*(j-(e.n-1)*.5)*.36
						g.rune(pt,Y,(.18 if not e.last else .35),k)
					if e.m and e.last:
						for a in [-1.,1.]:
							g.sickle(o,d,(Y+x*a*.67).normalized(),r*.87,.26,2.12,k)
				1:
					g.glint(o+d*1.9,.45+e.perfect*.39,k)
					g.sickle(o,d,-plane,r*.88,.14,2.57,k)
					if e.m:g.sickle(o,d,x if fin else Y,2.16,.18,2.37,k)
				2:
					for a in [-1.,1.]:
						g.sickle(o+x*a*.82,x*a,d*a,1.27,.19,4.9,k)
						if e.m:g.rune(o+x*a*1.8,d,.27,k)
					if e.bonus:g.glint(o,.67,k)

func missile(g,j):
	var d:Vector3=j.dir
	var x=d.cross(Y)
	var b:int=j.instance.branch
	var master=j.instance.rank==3
	var o:Vector3=j.at+Y*.82
	var r:float=j.w
	if j.ground:
		var ray=j.at+Y*.12
		var height=.49 if b==0 else (.68 if b==1 else .93)
		for a in [-1.,1.]:
			g.tri(ray+x*a*.39,ray-d*.58,ray+Y*height,Color(g.ember),Color(g.amber),Color(g.hot))
			if master:g.chip(ray+x*a*.49+Y*.41,.066,g.hot,.97)
		return
	var moon=j.get("moon",false)
	var recalled=j.get("recall",true)==false
	var vertical=j.n==3 and not moon
	var side=Y if vertical else x
	var center=o-d*r
	var w=.24+minf(.33,r*.12)
	g.sickle(center,d,side,r,w,2.71,1.)
	if j.skill==10 and b==1:
		var clock_angle=g.clock*(13. if recalled else -13.)
		for a in [-1.,1.]:
			var dir=x.rotated(Y,clock_angle)*a
			g.sickle(o-d*.44,dir,Y.cross(dir),.73,.18,2.76,.91)
		if master:g.rune(o,d,.23,1.)
	elif j.skill==10 and b==2:
		g.sickle(center-d*.28,d,side,r,.13,2.27,.93)
		if moon:
			g.sickle(center-d*.51,d,-side,r,.085,2.03,.81)
			g.glint(o,.58,1.)
	elif master:
		g.sickle(center-d*.19,d,-side,r,.11,2.15,.92)
	for a in [-1.,1.]:
		var pt=center+side*a*r*.935+d*r*.35
		g.stroke(pt-d*.73,pt,.005,.046,Color(g.ember,.0),Color(g.hot,.9))
		g.chip(pt,.053,g.hot,.93)
