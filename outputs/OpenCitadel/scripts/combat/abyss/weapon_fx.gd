extends "telegraph.gd"

func _plume(p:Vector3,v:Vector3,tone:Color,size:float,fade:=1.):
	var q=p+v*size
	taper(p,q,size*.34,.005,alpha(tone,.64*fade))
	taper(p+v*.03,q-v*size*.2,size*.18,.004,alpha(LIGHT,.91*fade))
	glow(p,size*.77,alpha(tone,.46*fade))

func _sparkles(p:Vector3,range_m:float,tone:Color,seed:int,n:int,lifetime:=.67):
	for j in n:
		var k=fposmod(floorf(now*22.)/22./lifetime+j*.618+seed*.36,1.)
		var v=dir(j*2.387+seed)*(.63+.37*sin(j+seed))
		var at=p+range_m*(v*k+UP*k*(1.-k)*(1.45+sin(j*1.937)))
		var tail=(v+UP*(1.-k*2.))*range_m*.175
		taper(at-tail,at,.009,.044*(1.-k*k),alpha(tone,.89-k*.77))
		if j%3==0:star(at,.088*(1.-k),alpha(LIGHT,1.-k))

func _motes(p:Vector3,r:float,tone:Color,n:int,rise:=1.23):
	for j in n:
		var f=fposmod(now*.71+j*.618,1.)
		var point=p+dir(j*2.471+f)*r*(.8+.18*sin(j*2.75))+UP*rise*f
		var power=sin(f*PI)
		shard(point,point+UP*.103,.044,alpha(tone,.74*power))
		if j%4==0:star(point,.09*power,alpha(LIGHT,power))

func _draw_trails(u):
	for trail in u.trails.values():
		if trail.size()<2:continue
		var top=Vector3.INF
		var bottom=Vector3.INF
		for j in range(trail.size()):
			var dot=trail[j]
			var t=clampf(1.-(now-dot.t)/dot.life,0.,1.)
			var n=UP if not dot.has("off") else dot.off
			var tip=dot.p+n*dot.w*t*.55
			var base=dot.p-n*dot.w*t*.45
			if j>0 and top!=Vector3.INF:
				var col=dot.c
				quad(bottom,top,tip,base,alpha(col,t*.74))
				var m=top.lerp(bottom,.26)
				var b=tip.lerp(base,.26)
				quad(top,m,b,tip,alpha(col.lightened(.49),t*.95))
				line(top,tip,maxf(.005,dot.w*.076*t),alpha(LIGHT,t))
				line(bottom,base,maxf(.006,dot.w*.057*t),alpha(col.darkened(.13),t*.97))
			top=tip
			bottom=base

func _ribbon(u,bone:String,tone:Color,w:float,life:=.167,ext:=Vector3.ZERO,normal:=UP):
	var p:Vector3=u.pin(bone)+ext
	u.trail(bone,p,w,now,life,tone)
	if u.trails.has(bone):
		u.trails[bone].back().off=normal
	return p

func _weapon(u,tag:String,tone:Color,scale_factor:=1.):
	var v=u.pin(tag)
	star(v,.14*scale_factor,LIGHT)
	glow(v,.46*scale_factor,alpha(tone,.77))
	return v

func _dust(u,mult:=1.):
	var p=foot(u.p)
	for j in 8:
		var k=fposmod(now*1.88+j*.618,1.)
		var o=p+dir(j*2.42)*(.21+k*.68)*mult+UP*(.07+k*(1.-k)*.51)
		orb(o,mult*(1.-k)*(.055+.043*absf(cos(j))),alpha(Color("9f96b8"),.66*(1.-k)))

func _under(u):
	if not u.visible:return
	if not c.inspect_mode and (u.rank>0 or u.serial in [7,9,10,14,15]):
		u.mat.set_shader_parameter("warrior_foot",c.hero())
	var p=foot(u.p)+UP*.006
	var r=u.radius
	var opacity=.45
	if u.serial in [2,8,13,15,21]:opacity=.33
	if u.serial==4 and not u.targetable:opacity=0.
	if u.dead:opacity*=1.-minf(1.,u.age/u.until)
	if u.serial==6:
		for i in [2,5,8]:
			var a=foot(u.pin("plate"+str(i)))
			if absf(a.y-p.y)<.48:ring(a,.36,.38,Color(.018,.023,.09,.34))
	if u.serial==10:p.y+=.127
	ring(p,r*1.08,r*1.1,Color(.017,.015,.065,opacity))
	ring(p,r*.71,r,Color(.005,.019,.041,opacity*.65))
	if u.dead:return
	if u.exposed and not c.inspect_mode:
		for j in 3:
			var start=now*.92+TAU*j/3.
			arc(p,r+.24,.044,start,start+1.25,GAP)
	if u.guard>0.:
		for j in 3:
			var m=along(u.face)+.61*(j-1)
			var high=p+UP*.49
			arc(high,r+.17,.066,m-.21,m+.21,alpha(RIM,u.guard/.19))

func _weapon_fx(u):
	if u.dead or u.mode!="action" or (u.rank!=2 and not u.a.on):return
	var a=u.a
	var k=a.k
	var p=u.p
	var t=a.fx
	var v=u.face
	var w=UP.cross(v)
	var q=clampf(u.age/a.release,0.,1.)
	var tone=TONES[u.row[8]]
	var wind=1.-smoothstep(.51,.631,t)
	var cutting=t>=.419 and t<=.696
	match u.serial:
		1:
			if not a.on:
				var tip=_weapon(u,"tail4",tone,.78+q*.3)
				if q>.64:_sparkles(tip,.37,TONES[1],1,4,.33)
			if cutting:
				var tip=_ribbon(u,"incisors",tone,.226,.164)
				star(tip,.14,LIGHT)
				_dust(u,.53)
		2:
			for s in [-1.,1.]:
				var key="wing.L" if s>0. else "wing.R"
				var tip=u.pin(key)+w*.44*s
				if cutting:
					_ribbon(u,key,tone,.24,.218,w*.44*s)
					star(tip,.11,LIGHT)
				elif t<.435:glow(tip,.44*q,alpha(tone,.74))
		3:
			if not a.on:
				var blob=u.pin("mouth")+v*.14
				orb(blob,.19*q,Color("97e9de"))
				orb(blob+UP*.06,.108*q,LIGHT)
				_motes(blob,.27,TONES[0],5,.32)
		4:
			var h=foot(u.p)
			if u.age<a.emerge:
				_dust(u)
				for j in 8:
					var t0=fposmod(j*.125+now*1.36,1.)
					var r=h+dir(j*2.41)*.32-v*t0*.82
					shard(r-UP*.08,r+UP*(1.-t0)*.39,.145,Color("62537a"))
			elif cutting:
				for s in ["dig.L","dig.R"]:
					_ribbon(u,s,tone,.32,.188,v*.36,w)
				_sparkles(h,1.18,tone,0,12,.37)
		5:
			for side in [-1.,1.]:
				var key="mandible.L" if side>0. else "mandible.R"
				var tip=u.pin(key)+v*.229
				if cutting:
					_ribbon(u,key,tone,.22,.151,v*.28)
					star(tip,.099,LIGHT)
				elif q>.54 and not a.on:glow(tip,.4*q,alpha(tone,.82))
		6:
			if cutting:_ribbon(u,"hooks",tone,.293,.193)
			else:_weapon(u,"hooks",tone,.81)
		7:
			var tip=u.pin("pick_tip")
			var hand=u.pin("weapon_socket")
			if t>.413 and t<.633:
				var axis=(tip-hand).normalized()
				_ribbon(u,"pick_tip",Color("ff7b30"),.452,.187,Vector3.ZERO,axis)
				_ribbon(u,"weapon_socket",Color("ffa448"),.157,.116,axis*.29,axis)
				star(tip,.19,LIGHT)
				glow(tip,.64,alpha(tone,.61))
			if (k==0 and t<.467) or (k==1 and t>.54):
				_sparkles(foot(tip),.66,tone,3,7,.285)
			if k==1 and t>.27 and t<.51:
				star(tip,.37*q,LIGHT)
				glow(tip,.81*q,alpha(RIM,.69))
		8:
			var at=u.pin("wick")
			var amp=1.-q
			_plume(at,UP,tone,.66*amp)
			if not a.on:
				for j in 5:
					var n=fposmod(now*.88+j*.21,1.)
					var spot=foot(a.spot.shape.p)
					var x=at.lerp(spot,n)+UP*n*(1.-n)*1.27
					orb(x,.049,tone)
					star(x,.084,LIGHT)
		9:
			if k==0 and cutting:
				var pt=_ribbon(u,"clasp",tone,.232)
				_sparkles(pt,.64,tone,0,5,.22)
			if k==1 and t>.43 and t<.693:
				_ribbon(u,"end",Color("ff828e"),.235,.11,v*.162)
				star(u.pin("end")+.19*v,.132,LIGHT)
		10:
			for s in [-1.,1.]:
				var key=".L" if s>0. else ".R"
				var head=u.pin("headlamp"+key)+v*.221+UP*.072
				if q>.14:
					taper(head,head+v*(.18+q*1.39)-UP*.67,.12,.57,alpha(RIM,.126))
					glow(head,.51*q,alpha(tone,.56))
					star(head,.18*q,LIGHT)
				for j in [-1,1]:
					var at=u.pin("wheel"+str(j)+key)-UP*.083+w*s*.166
					_sparkles(at,.87*q,tone,2+j,7,.294)
		11:
			if cutting:
				_ribbon(u,"fluke",tone,.31,.236)
				_sparkles(u.pin("jaw"),1.21,tone,0,10,.394)
			if not a.on:
				var end=foot(p)
				for s in [-1,1]:
					taper(end-v*1.23+w*s*.67,end+v*.58,.018,.082,alpha(tone,.88))
		12:
			var stone=u.pin("ore_socket")
			if t>.14 and t<.55:
				star(stone+UP*.216,.39*q,LIGHT)
				glow(stone,.69*q,alpha(tone,.63))
				_motes(stone,.27,tone,6,.41)
			if k==1:
				for j in 5-a.part:
					var b=foot(p-w*.65+dir(j*2.49)*.19)
					shard(b,b+UP*(.13+.06*(j%3)),.109,tone.darkened(.38))
		13:
			if not a.on:
				var dot=u.pin("pupil")
				for i in 6:
					var source=u.pin("blade"+str(i))
					line(source,dot,.024,alpha(tone,.47*q))
					star(source,.093*q,LIGHT)
		14:
			if not a.on:
				for key in ["lung.L","lung.R"]:
					var lung=u.pin(key)
					_motes(lung,.51*q,tone,5,.69)
					glow(lung,.68*q,alpha(tone,.38))
			elif t<.716:
				for j in 7:
					var q0=fposmod(now*1.85+j*.184,1.)
					var d0=v.rotated(UP,.51*sin(j*7.56))
					var origin=u.pin("tube")+v*.39
					orb(origin+d0*q0*2.12,.17+.16*q0,alpha(tone,.41*(1.-q0)))
		15:
			var at=u.pin("magnet")
			if not a.on:glow(at,.74,alpha(tone,.26))
			if t>.446 and t<.71:
				for j in 4:
					var r=now*13.5+PI*j*.5
					arc(p+UP*.51,1.47,.12,r,r+1.14,tone)
					arc(p+UP*.56,1.33,.034,r+.31,r+1.17,LIGHT)
		16:
			if k==0 and a.on:
				_dust(u,1.78)
				for j in [-1,1]:
					_ribbon(u,"roll",TONES[0],.52,.215,w*.429*j)
			if k==1 and cutting:
				var tip=_ribbon(u,"spade",RIM,.492,.21)
				_sparkles(tip,.76,tone,1,8,.298)
			if k==2 and not a.on:
				_weapon(u,"spade",RIM,q*1.29)
		17:
			if k==0:
				for j in 2:
					var name0="chela.R" if j==0 else "chela.L"
					var peak=.515+j*.15
					if absf(t-peak)<.096:_ribbon(u,name0,tone,.36,.176,v*.54)
					elif t<peak:_weapon(u,name0,tone,.83)
			else:
				var tip=_weapon(u,"needle_tip",tone,1.+wind*.38)
				if cutting:_ribbon(u,"needle_tip",tone,.315,.217,Vector3.ZERO,w if k==1 else UP)
				if k==1 and not a.on:
					taper(tip,foot(a.needle),.017,.042,alpha(tone,.66))
		19:
			if k==2 and not a.on and t>.12:
				var b=u.pin("boulder_socket")
				_motes(b,1.22,tone,10)
				star(b+UP*.68,.36*q,LIGHT)
			for j in 2:
				var suffix=".R" if j==0 else ".L"
				var fist=u.pin("fist"+suffix)
				var peak=.54+(.176*j if k==0 else 0.)
				if absf(t-peak)<.104:
					_ribbon(u,"fist"+suffix,tone,.53,.227,Vector3.ZERO,w)
				if k==3 and not a.on:
					var shoulder=u.pin("arm"+suffix)
					for m in 5:
						if q*6.>m:
							var point=shoulder.lerp(fist,m*.25)
							glow(point,.48,alpha(tone,.51))
							star(point,.179,LIGHT)
				if k==1 and .336<t and t<.61:
					_ribbon(u,"foot"+suffix,TONES[0],.36,.28)
		20:
			if k==0 and not a.on:
				var nozzle=u.pin("nozzle")
				_sparkles(nozzle,.52+q*.37,tone,3,8,.41)
				glow(nozzle,.91*q,alpha(tone,.57))
			elif k==1:
				for j in 3:
					var end=u.pin("smoke"+str(j))
					if absf(t-.504-.074*j)<.14:_plume(end,UP,tone,1.28)
			elif cutting:
				_ribbon(u,"nozzle",tone,.63,.16)
		21:
			_weapon(u,"launch",tone,.99+q*.87)
			for j in a.mirrors.size():
				var at=a.mirrors[j].origin
				glow(at,.65,alpha(tone,.25))
				star(at+UP*.88,.17,LIGHT)
				if k==2:
					var name0="mirror"+str(j)
					if u.age>1.12+j*.28:u.trail(name0,at,.71,now,.211,tone)
		22:
			for j in 2:
				var suffix=".L" if j==0 else ".R"
				var tip=u.pin("tip"+suffix)
				if k==0 and a.on:
					_sparkles(foot(tip),.91,tone,j,12,.319)
				if cutting and (k==2 or (k==1 and j==1)):
					_ribbon(u,"tip"+suffix,tone,.355,.193,Vector3.ZERO,w if k==2 else UP)
				if not a.on and k==2:
					glow(tip,.76*q,alpha(tone,.36))
					star(tip,.18*q,LIGHT)
