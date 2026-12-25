extends "weapon_fx.gd"
## Small, fast attacks need a silhouette outside the sprite at grazing angles.
## These strokes exist only inside the active window of the actual volume.

func _rat_teeth(z):
	var u=z.unit
	var f=u.face
	var cross=UP.cross(f)
	var nose=u.pin("incisors")
	var thrust=sin(PI*z.t)
	for side in [-1.,1.]:
		var edge=cross*side
		var tip=nose+f*(.15+.13*thrust)+edge*.126+UP*.043
		var tail=tip-f*(.49+.62*thrust)+edge*(.28+.13*thrust)+UP*.072
		taper(tail,tip,.012,.113,alpha(TONES[6],.81))
		taper(tail.lerp(tip,.26)+UP*.016,tip,.007,.049,LIGHT)
		taper(tip+UP*.188+edge*.062,tip-UP*.109,.092,.005,RIM)
	if thrust>.3:star(nose+f*.21,.165*thrust,LIGHT)

func _brass_jaw(z):
	var s=z.shape
	var v=s.dir
	var p=foot(s.p)+UP*.36
	var close=smoothstep(.05,.78,z.t)
	var spread=s.half*(1.-close)
	for side in [-1.,1.]:
		var az=along(v)
		var a=az+side*(spread-.09)
		var b=az+side*(spread+.53)
		var tip=p+dir(a)*1.18
		arc(p,1.23,.132,a,b,TONES[1])
		arc(p+UP*.012,1.225,.033,a,b,LIGHT)
		taper(tip,tip-v*.36+UP.cross(v)*side*.055,.143,.008,LIGHT)
	if close>.42:
		var peak=p+v*1.13+UP*.036
		star(peak,.269,LIGHT)
		burst(peak,z.t-.41,.77,.82,RIM,9)

func _chest_slam(z):
	var u=z.unit
	var f=u.face
	var w=UP.cross(f)
	var snap=smoothstep(0.,.71,z.t)
	var strike=foot(u.p)+f*.886+UP*.702
	# Two sets of ivory triangles meet where the lid slams shut.
	for side in [-1.,1.]:
		var edge=strike+UP*side*(.48*(1.-snap)+.044)
		for j in range(-2,3):
			var pos=edge+w*j*.26
			var point=pos-UP*side*(.12+.037*(j%2))+f*.15
			tri(pos-w*.079,point,pos+w*.079,alpha(LIGHT,.914))
		taper(edge-w*.67,edge+w*.67,.066,.044,alpha(TONES[6],.91))
	if snap>.69:
		line(strike-w*.83,strike+w*.83,.042,LIGHT)
		burst(strike,z.t-.42,.64,1.21,TONES[6],11)

func _rail_sparks(z):
	var u=z.unit
	var f=u.face
	var cross=UP.cross(f)
	var speed=.46+sin(PI*z.t)*.54
	for side in [-1.,1.]:
		var w=cross*side
		var rail=u.p+UP*.223+w*.69
		var tail=rail-f*minf(3.11,z.t*9.1+.66)
		taper(rail,tail,.125,.009,alpha(TONES[1],.81))
		taper(rail+UP*.021,tail+UP*.021,.062,.004,LIGHT)
		# Throw brighter flakes out past the wheel, just above the rail head.
		for i in 10:
			var t=fposmod(now*3.12+i*.618+.141*side,1.)
			var from=rail+w*.111+f*(.691 if i%2 else -.692)
			var vec=w*(.489+.221*sin(i*.73))-f*(.92+.79*speed+.328*sin(i*1.43))
			var pos=from+vec*t+UP*t*(1.-t)*(1.57+.92*sin(i*3.72))
			var lead=pos+vec*.192+UP*(.41-t)*.42
			taper(pos,lead,.017,.076*(1.-t*.69),alpha(ALERT,.95-t*.69))
			taper(pos,lead,.006,.037*(1.-t*.81),alpha(LIGHT,1.-t*.73))
			if i%3==0:star(pos,.113*(1.-t),RIM)
		var bumper=u.p+f*1.37+w*.693+UP*.61
		var gust=bumper+w*.47-f*.32+UP*.27
		taper(bumper,gust,.034,.129,alpha(RIM,.91*speed))
		taper(gust,gust-f*1.78,.11,.004,alpha(RIM,.82*speed))
		star(bumper,.163*speed,LIGHT)

func _iron_door(z):
	var s=z.shape
	var gate=z.unit.pin("nozzle")
	var p=foot(s.p)
	p.y=lerpf(p.y+.94,gate.y,.77)
	var yaw=along(s.dir)
	var q=smoothstep(.0,.78,z.t)
	var radius=clampf(flat(gate-p).length()+.18+.59*q,2.94,s.r)
	var cross=UP.cross(s.dir)
	for side in [-1.,1.]:
		var end=gate+s.dir*.18+cross*side*.67
		_plume(end,s.dir*.21+cross*side*.89,TONES[5],.44+.43*q,.89)
		star(end,.201,LIGHT)
	glow(gate+s.dir*.32,.99,alpha(TONES[5],.51))
	var glow_t=sin(z.t*PI)
	# Put the valve jets on both sides of the moving jaw. The orange edge
	# on the ground uses the radius of the short shove, even at point blank.
	var gate_line=gate+s.dir*.38+UP*.11
	for side in [-1.,1.]:
		var start=gate_line+cross*.78*side
		var out=cross*side
		var peak=start+out*(.27+.47*glow_t)+UP*.13
		taper(start,peak,.248*glow_t,.022,TONES[5])
		taper(start+_view*.017,peak+_view*.017,.132*glow_t,.005,LIGHT)
		burst(peak,z.t,1.,.71,TONES[1],7)
		star(peak,.26*glow_t,LIGHT)
	var old=Vector3.INF
	for j in 13:
		var a=yaw+(j-6)*.069
		var v=dir(a)
		var edge=_cut(s.p,s.p+v*s.r)
		var lead=edge+UP*(.108+.12*glow_t)
		if j>0 and absf(lead.y-old.y)<.54:
			line(old,lead,.171*glow_t,alpha(TONES[5],glow_t*.81))
			line(old+UP*.043,lead+UP*.043,.05*glow_t,LIGHT)
		old=lead
		# Short jets sweep down and out. Their tips end at the fan edge.
		var k=fposmod(j*.618+.941*z.t,1.)
		var w=UP.cross(v)
		var tail=lead-v*(.78-.59*k)+w*.142*sin(1.718*j)+UP*(.79-.67*k)
		var spark=lead+w*.14*sin(7.7*j)+UP*(1.-k)*.22
		taper(tail,spark,.081*glow_t,.009,alpha(RIM,glow_t))
		if j%3==0:star(spark,(.111+.14*k)*glow_t,LIGHT)
	line(gate_line+cross*.84,gate_line-cross*.84,.089*glow_t,LIGHT)
	for side in [-1.,1.]:
		var at=p+dir(yaw+side*.399)*radius
		var end=at-s.dir*.946
		taper(at,end,.171,.012,alpha(TONES[5],.82))
		star(at,.177,LIGHT)
	arc(p,radius,.172,yaw-.4,yaw+.4,alpha(TONES[5],.95*glow_t))
	arc(p+UP*.02,radius-.024,.059,yaw-.37,yaw+.37,alpha(LIGHT,.94*glow_t))
	_sparkles(p+s.dir*radius,.94,TONES[1],5,11,.231)

func _pincer_cross(z):
	var s=z.shape
	var t=z.t
	var tip=foot(s.p.lerp(s.q,t))+UP*.83
	var w=UP.cross(s.dir)*z.side
	for j in [-1.,1.]:
		var from=tip-s.dir*.82+w*j*.36
		taper(from,tip,.01,.239,alpha(TONES[0],.74))
		taper(from+UP*.027,tip+UP*.027,.005,.042,LIGHT)
	star(tip,.244,LIGHT)

func _surf(z):
	var v=z.shape.dir
	var w=UP.cross(v)
	var center=foot(z.unit.p+z.get("offset",Vector3.ZERO))+.21*UP+v*.22
	var yaw=along(v)
	# Lift the two ends of the bow wave above the dark shell at grazing angles.
	for side in [-1.,1.]:
		var edge=center+v*(z.shape.r*.82)+w*side*.87
		for j in 9:
			var k=fposmod(now*2.73+.376*j+.32*side,1.)
			var root=edge+w*side*.22*sin(j*2.33)-v*k*.45
			var spray=w*side*(.37+.68*absf(cos(j*2.1)))-v*(.41+.395*sin(j*7.44))
			var up=3.25+1.46*sin(j*1.465)
			var b=maxf(0.,k-.231)
			var tail=root+spray*b+UP*up*b*(1.-b)
			var crest=root+spray*k+UP*up*k*(1.-k)
			taper(tail,crest,.195*(1.-k),.047,alpha(TONES[2],.92-.62*k))
			orb(crest,.081*(1.-k*.65),alpha(Color("e5ffff"),1.-k*.56))
			if j%3==0:star(crest,.129*(1.-k*k),LIGHT)
		var sweep=edge+w*side*.36
		var edge2=sweep-v*1.32+w*side*.316
		taper(edge,edge2,.21,.01,alpha(TONES[2],.86))
		taper(edge+.023*UP,edge2+.023*UP,.072,.01,LIGHT)
	for j in 2:
		var r=z.shape.r*(1.-j*.23)
		var p=center+v*(.24-j*.17)
		arc(p,r,.143-j*.037,yaw-1.47,yaw+1.47,alpha(TONES[2],.81-j*.26))
		arc(p+.016*UP,r,.054-j*.014,yaw-1.21,yaw+1.21,LIGHT)
	for i in 13:
		var theta=yaw+sin(i*2.4)*1.44
		var k=fposmod(now*3.74+i*.618,1.)
		var radial=dir(theta)
		var start=center+radial*(z.shape.r*.837+.24*k)
		var tip=start+radial*.49*k-v*.57*k+UP*k*(1.-k)*(3.28+1.15*cos(i*4.15))
		var tail=tip-(radial*.49-v*.57+UP*(.5-k)*4.89)*.166
		taper(tail,tip,.118*(1.-k),.02,alpha(TONES[2],.89*(1.-k)))
		orb(tip,.072*(1.-k*.71),alpha(LIGHT,1.-k*.72))


## Keep the impact readable around the edge of a planted paw. Only the
## on-window draws the ground contour. The chips that fall after it are
## attached to the existing short-lived hit flash and carry no hit data.
func _fault(z):
	var s=z.shape
	var p=foot(s.p)+UP*.024
	var t=z.t
	var leap=z.tag=="leap"
	var gauntlet=z.tag=="fist"
	var n=12 if leap else 7
	var tint=Color("dc9aff") if leap or gauntlet else TONES[z.family]
	var r=s.r
	var phase=(.32*z.get("side",1.) if gauntlet else .17)
	var fade=1.-smoothstep(.61,1.,t)
	var reach=.91+.09*smoothstep(.0,.51,t)
	var front=alpha(tint,.89*fade)
	# A wide flash at touchdown, in contrast with the narrow travelling
	# band of the ape's separate ground-wave attack.
	for j in n:
		var a=phase+j*TAU/n+sin(j*1.484)*.046
		var v=dir(a)
		var k=.74+.26*absf(sin(j*3.79))
		var end=_cut(p,p+v*reach*r)
		var len=width(p,end)
		if len<.3:continue
		var tip=end+UP*(.57+.69*k)*sin(t*PI)*(.67 if gauntlet else 1.)
		var other=_cut(p,p+dir(a+TAU*(.67+.21*sin(4.63*j))/n)*r*reach)
		var base=p.lerp(end,.54)
		var bend=p.lerp(end,.79)+UP.cross(v)*.13
		if absf(other.y-end.y)<.56:
			quad(p.lerp(end,.647),end,other,p.lerp(other,.861),alpha(tint,(.16+.18*k)*fade))
			taper(end,other,.131 if leap else .094,.011,alpha(LIGHT,fade))
		taper(base,bend,.152,.086,front)
		taper(bend,end,.098,.028,front)
		if leap or gauntlet:
			var root=p.lerp(end,.85)
			var peak=root.lerp(tip,k)+UP.cross(v)*(.16*sin(j*6.98))
			shard(root,peak,.149 if leap else .11,front)
			taper(root+.021*_view,peak+.021*_view,.088,.011,alpha(LIGHT,fade))
			if j%2==0:star(peak,.155*k*fade,LIGHT)
	glow(p+UP*.34,r*1.19,alpha(tint,.37*fade))

func _uncoil(z):
	var p=foot(z.shape.p)
	var r=z.shape.r
	var v=z.unit.face
	var t=z.t
	var strength=sin(t*PI)
	var yaw=along(v)
	# Sunlit scallops follow the back plates as the armour flips upright.
	for i in 7:
		var a=yaw+i*TAU/7.+t*.57
		var b=a+.73
		var center=p+UP*(.15+strength*.52)
		var rad=r*(.88+.12*t)
		arc(center,rad,.198*strength,a,b,alpha(TONES[1],.91))
		arc(center+.014*UP,rad,.056,a,b,alpha(LIGHT,strength))
		var point=center+dir(b)*rad
		taper(point,point+UP*.43*strength-dir(b)*.21,.197,.006,alpha(RIM,strength))
		star(point,.142*strength,LIGHT)

func _pick_strike(z):
	var p=foot(z.shape.p)
	var v=z.unit.face
	var r=z.shape.r
	var t=z.t
	var q=sin(t*PI)
	fissure(p,r,.98,RIM,6)
	for i in [-1.,1.]:
		var w=UP.cross(v)*i
		var root=p-v*.09
		var end=_cut(p,p+w*r*.88+v*.23)
		line(root,end,.092*q,LIGHT)
		for j in 4:
			var tip=root.lerp(end,.17+j*.226)+UP*q*(.56-.088*j)+v*.22*t
			taper(root.lerp(end,.11+j*.124),tip,.106*q,.009,alpha(TONES[1],.92))
			star(tip,.109*q,LIGHT)

func _rake(z):
	var p=foot(z.shape.p)
	var t=z.t
	var v=z.unit.face
	var w=UP.cross(v)
	var tint=TONES[1]
	for side in [-1.,1.]:
		for j in 3:
			var b=p+w*side*(.19+j*.236)+v*.39
			var tip=b+UP*(1.09-.135*j)*sin(t*PI)-v*t*.75
			taper(b,tip,.151,.013,alpha(tint,.83))
			taper(b+_view*.015,tip+_view*.015,.061,.005,LIGHT)
			star(tip,.112,LIGHT)

func _sting(z):
	var p=foot(z.shape.p)
	var t=z.t
	var r=z.shape.r
	var tone=TONES[0]
	fissure(p,r,.98,tone,7)
	for i in 6:
		var v=dir(i*TAU/6.)
		var a=p+v*.24
		var tip=p+v*r*.92+UP*(.36+.73*t)*sin(PI*t)
		shard(a,tip,(1.-t)*.132,tone)
		star(tip,(1.-t)*.152,LIGHT)

func _debris(o):
	var heavy=o.tag in ["fist","leap","boulder","collapse"]
	var tiny=o.tag=="ore"
	var life=.39 if heavy else .29
	var t=o.age/life
	if t>=1.:return
	var lift=t*(1.-t)*4.
	var p=o.node.position-UP*.14
	var tone=TONES[o.row]
	var n=15 if heavy else (6 if tiny else 9)
	var scale=.58 if tiny else (1.23 if heavy else .86)
	var r=o.radius
	var start=.68 if o.tag in ["leap","fist","burst"] else (.39 if o.tag in ["boulder","collapse"] else .19)
	var crystal=o.tag in ["boulder","ore","jab","fist","leap"]
	for j in n:
		var v=dir(j*2.4+.81)
		var k=.59+.39*absf(sin(j*1.579+.72))
		var offset=r*(start+(1.-start)*(1.-(1.-t)*(1.-t))*k)
		var pos=p+v*offset
		if absf(c.world.ground(pos)-c.world.ground(p))>.54:continue
		var at=pos+UP*(.41+.68*absf(cos(j*5.34)))*lift*scale
		var rad=(1.-t*t)*(.064+.052*k)*scale*(1.55 if o.tag in ["boulder","collapse"] else 1.)
		var tangent=v*.43+UP*(.5-t)*1.86
		if j%3==0:
			taper(at-tangent*.39,at,.01,rad*.87,alpha(tone,.83*(1.-t)))
			star(at,rad*1.53,alpha(LIGHT,1.-t*t))
		elif crystal and j%2:
			shard(at,at+tangent*.39,rad,alpha(tone.lightened(.23),1.-t*t))
		else:
			orb(at,rad,Color("7c6489" if crystal else "995f4b"))
			shard(at,at+UP*rad*1.31,rad*.69,alpha(tone,.98-t*.56))
