extends "res://scripts/world/crimson/courts.gd"
## Court landmarks and movable pieces share the lacquer mesh cache.
const JADE="76e2d9"
const PEACH="ffbd76"
const VERMILION="ce203d"
const WINE="5d1633"

func build(key:String):
	match key:
		"lotus":_lotus()
		"lycoris":_lycoris()
		"pale":
			_lycoris()
			for i in c.size():
				if c[i].r>c[i].g:c[i]=Color("ffefc5").lerp(Color("a1f1fa"),c[i].g*.87)
			for i in 12:
				var p:=radial(i*TAU/12.)
				tri(p*.92+U*.06,p*1.36+U*.06,radial(i*TAU/12.+.22)+U*.04,Color(JADE),LIT)
			lamps.append([U*1.075,3.21,true])
		"paper_line":_paper_line()
		"parasol":_parasol()
		"hull":_skiff()
		"bronze":_cast()
		"tide":_submerged()
		"bridal":_bridal()
		"moon":_moon()
		"memorial","grave":
			_stele(Vector3.ZERO,1.18,-.05)
			for s:float in SIDES:_candle(X*s*.51+Z*.37,1.2,key=="grave")
			if key=="memorial":
				_cloth_end(U*1.64+Z*.28,1.54,VERMILION)
				relief(U*1.64+Z*.34,.24,GOLD)
		"effigy":_paper_doll(U*.94,1.16)
		"vessel":_jar(Vector3.ZERO,1.17,"bc8362")
		"freight":_crate(Vector3.ZERO,.98,true)
		"old_lamp":stone_lamp(Vector3.ZERO,.79,true)
		"ribbon","letter","gift_chime":
			var scroll:=key!="ribbon"
			var base:=U*.94
			quad(base-X*.33,base+X*.33,base+X*.31-U*.66,base-X*.31-U*.66,Color(IVORY if scroll else VERMILION),CLOTH,0.,.31)
			for sign_x:float in SIDES:
				var p:=base+U*(sign_x-1.)*.33
				spar(p-X*.386,p+X*.386,.063,BRONZE)
				if not scroll:_cloth_end(base-U*.62+X*sign_x*.13,.52,RED)
			relief(base-U*.29+Z*.062,.24,LACQUER if scroll else GOLD)
			relief(base-U*.29+Z*.096,.104,"fff7c2",LIT)
			lamps.append([base-U*.3,1.48,false])
		"spool":
			_crate(Vector3.ZERO,.78,true)
			for i in 3:
				var p:=Vector3(.23*(i-1),.93,.0)
				spar(p-Z*.38,p+Z*.38,.187,[PEACH,RED,JADE][i],CLOTH)
				spar(p-Z*.4,p+Z*.4,.085,GOLD)
			relief(U*.51+Z*.423,.25,PEACH,LIT)
		"note_0","note_1","note_2":
			var k:=int(key.right(1))
			var r:=.38+.112*k
			for s:float in SIDES:post(X*s*.69,1.73,.112)
			box(U*1.69,Vector3(1.82,.135,.24),GOLD,METAL)
			bell(U*(1.62-1.55*r),r)
			relief(U*1.71+Z*.13,.332,RED)
			relief(U*1.71+Z*.168,.192,["ff7589","fff2b4",JADE][k],LIT)
			for n in k+1:_candle(Vector3(n*.242-k*.121,.012,.43),.73,k==2)
		"wick","lit":
			var lit:=key=="lit"
			stone_lamp(Vector3.ZERO,.99,true)
			if lit:
				flame(U*1.96,1.74,true)
				lamps.append([U*2.14,2.91,true])
			else:
				box(U*1.205,Vector3(.572,.485,.572),INK)
				relief(U*1.244+Z*.324,.221,JADE,LIT)
				lamps.clear()
		"boat_sign":
			post(Vector3.ZERO,2.17,.138)
			spar(U*2.1-X*.68,U*2.1+X*.68,.105,BRONZE)
			lantern(U*1.63+X*.48,.695,true)
			_cloth_end(U*2.-X*.35,1.21,"338087")
			spar(U*.07+X*.64,U*1.99-X*.3,.068,OAK)
			spar(X*.561+U*.251,X*.321+U*.73,.163,IVORY)
		"knot","gift_roots":
			var amber:=key=="gift_roots"
			for i in 9:
				var v1:=radial(TAU*i/9.)
				var p:=U*.65+v1*.47
				curve(v1*1.03-U*.09,p,.17,.14,"472134")
				spar(p,U*.97+v1*.33,.106,"924043")
			drum(U*.38,.26,.495,.5,BRONZE if amber else "bb0833",METAL,7)
			drum(U*.88,.495,.18,.439,PEACH if amber else "ee2442",LIT,7)
			drum(U*1.319,.18,.001,.193,IVORY,LIT,7)
			lamps.append([U*1.026,2.5,false])
		"veil","diving","return":
			var r:=.83 if key=="return" else 1.04
			for i in 16:
				var p:=radial(TAU*i/16.)*r+U*.077
				var q:=radial(TAU*(i+.83)/16.)*r+U*.077
				spar(p,q,.046,JADE,LIT)
			for s:float in SIDES:
				var p:=X*s*r
				if key=="return":p=Vector3(s*.58,0,.01)
				drum(p-U*.187,.174,.254,.413,BRONZE,METAL)
				flame(p+U*.234,1.61,true)
				lamps.append([p+U*.36,2.61,true])
			if key!="return":
				relief(U*.47,.27,JADE,LIT)
				relief(U*.47+Z*.036,.14,INK)
		"burrow","tablet","gate","open_root":
			var opened:=key in ["gate","open_root"]
			var woods:=key in ["burrow","open_root"]
			for s:float in SIDES:
				if woods:
					curve(X*s*1.31-U*.13,U*1.47+X*s*.74,-.23,.249,BEAM)
					spar(U*1.47+X*s*.74,U*1.68,.211,OAK)
				else:post(X*s*.758,1.94,.212)
				_candle(X*s*.7+Z*.355,1.2,opened)
			if not woods:box(U*1.95,Vector3(2.2,.218,.48),BRONZE,METAL)
			if opened:
				for i in 12:
					var a:=TAU*i/12.
					relief(Vector3(cos(a)*.56,.856+sin(a)*.65,0.),.107,JADE,LIT)
				lamps.append([U*.81,2.72,true])
			else:
				_stele(Vector3.ZERO,.84,.0,false)
				string_of_prayers(X*.88+U*1.32+Z*.34,-X*.88+U*1.32+Z*.34,.268,6)
		"gift_spring":_chest()
		"gift_veil":
			box(U*.315,Vector3(1.56,.674,.69),WINE,WOOD)
			box(U*.684,Vector3(1.78,.072,.81),BRONZE,METAL)
			for s:float in SIDES:_candle(X*.62*s+U*.73,1.95)
			box(U*.783,Vector3(.81,.071,.579),IVORY,0,U*.21)
			relief(U*.394+Z*.365,.289,GOLD)
		"hall_chime","hall_veil","hall_roots","hall_spring":_hall(key.substr(5))
		_:super(key)

func _lotus():
	drum(Vector3.ZERO,.183,.26,.071,BRONZE,METAL,8)
	for n in 2:
		for k in 8:
			var a:=k*PI*.25+n*.39
			var d:=radial(a)
			var side:=radial(a+PI*.5)*(.119-.034*n)
			var middle:=d*(.273-.106*n)+U*.118
			var base:=U*.032+d*.094
			var end:=d*(.442-.184*n)+U*(.216+.069*n)
			for s:float in SIDES:
				tri(base,middle+side*s,middle+U*.052,Color("b52451" if n==0 else "ff7734"))
				tri(middle+U*.052,middle+side*s,end,Color("ff8797" if n==0 else "ffd563"),LIT)
	flame(U*.147,.736)
	lamps.append([U*.23,1.52,false])

func _lycoris():
	# Spider lilies: recurved perianth, thread stamens and gold anthers.
	for i in 3:
		var origin:=radial(i*2.14)*.39
		var head:=origin*1.86+U*(2.29-i*.52)
		spar(origin-U*.19,head,.047,"609477")
		for n in 9:
			var a:=TAU*n/9.+.56*i
			var dir:=radial(a)
			var side:=radial(a+PI*.5)
			var prior:=head
			var width:=.014
			for j in range(1,6):
				var f:=float(j)/5.
				var p:=head+dir*(.76*sin(f*1.99))+U*(sin(f*3.88)*.341+.07*sin(a*4.))+side*.25*f
				var w:=.017+.098*sin(f*PI)
				quad(prior-width*side,prior+width*side,p+w*side,p-w*side,
					Color(["8f1139","dc1539","ff2345","fa3041","ff8b50"][j-1]),CLOTH,0.,.263)
				prior=p
				width=w
			var tip:=head+dir*.943+U*(.491+.17*sin(n*5.))
			spar(head+dir*.181,tip,.013,"ff7253",LIT)
			spar(tip,tip+dir*.089,.027,PEACH,LIT)
		for s:float in SIDES:
			tri(origin-X*.066,origin+X*.066,origin+radial(i*1.32)*s*.625+U*.681,Color("518567"),CLOTH,Vector3(0,0,.6))
	lamps.append([U*1.861,1.86,false])

func _paper_doll(p:Vector3,s:float):
	var old:=bounds
	bounds=old*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),p)
	relief(U*.147,.269,IVORY,0)
	relief(U*.173+Z*.032,.066,RED)
	for sign_x:float in SIDES:
		quad(Vector3(0,0,0),X*sign_x*.5+U*.175,X*sign_x*.485-U*.104,-U*.153,Color("fff0ce"),CLOTH,.11,.59)
		quad(X*.17*sign_x-U*.342,-U*.323,-U*.773,X*sign_x*.309-U*.736,Color(IVORY),CLOTH,.35,1.)
	box(-U*.206,Vector3(.316,.4,.044),IVORY,0,Vector3.ZERO,.686)
	box(-U*.241,Vector3(.329,.073,.079),RED)
	bounds=old

func _paper_line():
	for s:float in SIDES:post(X*s*2.54,3.19,.136,BEAM)
	curve(X*2.54+U*3.16,-X*2.54+U*3.16,.441,.04,RED)
	for j in range(-2,3):
		var p:=X*j*1.02+U*(2.29+.068*j*j)
		spar(p+U*.24,p+U*.47,.02,GOLD)
		_paper_doll(p,.893)

func _parasol():
	post(Vector3.ZERO,3.2,.109,BRONZE)
	for k in 18:
		var a:=k*TAU/18.
		var b:=(k+1)*TAU/18.
		var top:=U*3.29
		var p:=U*2.75+radial(a)*1.82
		var q:=U*2.75+radial(b)*1.82
		var m:=U*3.071+radial(a)*1.32
		var n:=U*3.071+radial(b)*1.32
		tri(top,m,n,Color("ec4938" if k%3 else "ab1a35"))
		quad(m,n,q,p,Color("b01731" if k%3 else "86243a"))
		spar(top,m,.021,GOLD,METAL)
		spar(m,p,.024,PEACH)
		spar(p,q,.042,GOLD)
		if k%6==1:lantern(p-U*.37,.544)
	drum(U*3.29,.117,.046,.319,GOLD,METAL)
	string_of_prayers(X*1.54+U*2.67,-X*1.54+U*2.67,.22,7)
	box(U*.68,Vector3(2.07,.136,.989),OAK,WOOD)
	for s:float in SIDES:
		box(X*s*.83+U*.295,Vector3(.233,.651,.641),BEAM,WOOD)
		_jar(X*s*.61+U*.74,.618,"5193a3")

func _skiff():
	for s:float in SIDES:
		var prior:=Vector3.ZERO
		for i in 11:
			var f:=i*.2-1.
			var p:=Vector3(f*3.,.361+f*f*.611,s*(.941-.841*f*f))
			if i>0:
				var o:=Vector3(prior.x,.013,prior.z*.77)
				var q:=Vector3(p.x,.013,p.z*.77)
				quad(prior,p,q,o,Color("6a3330" if i%3 else "86442a"))
				quad(o,q,Vector3(p.x,0,0),Vector3(prior.x,0,0),Color(BEAM))
				spar(prior,p,.084,BRONZE)
			prior=p
		box(X*1.28*s+U*.327,Vector3(.42,.118,1.379),OAK,WOOD)
	post(X*1.82,2.37,.1)
	spar(X*1.26+U*2.29,X*2.26+U*2.29,.075,BRONZE)
	lantern(X*1.4+U*1.824,.65,true)
	spar(Vector3(-2.3,.417,.46),Vector3(.57,1.181,-.36),.083,IVORY)
	_crate(Vector3.ZERO,.54,true)

func _cast():
	for s:float in SIDES:
		post(X*s*1.61,4.61,.32,BEAM)
		string_of_prayers(X*s*1.75+U*4.36,U*3.15,.18,5,true)
	box(U*4.47,Vector3(4.17,.316,.445),BRONZE,METAL)
	bell(U*1.36,1.848)
	drum(U*.093,1.915,1.636,.537,IRON,0,12)
	drum(U*.64,1.582,1.58,.039,"ff6320",LIT,12)
	for j in 8:
		var p:=radial(j*.785)*1.787
		box(p+U*.42,Vector3(.841,.671,.442),OAK,WOOD,U*(-j*.785+1.57))
	lamps.append([U*.77+Z*.83,3.98,false])
func _submerged():
	for s:float in SIDES:
		post(X*1.76*s-U*.62,2.47,.333,"396277")
		stone_lamp(X*1.76*s+Z*.55-U*.167,.73,true)
		var p:=X*s*2.385+Z*.58
		_stele(p-U*.51,1.213,s*.34)
		for i in 5:
			var end:=p+radial(i*2.46)*.438+U*.82
			tri(p-X*.081,p+X*.081,end,Color("438486"),CLOTH,Vector3(0,0,.84))
	box(U*1.464,Vector3(4.341,.183,.329),"447379")
	box(U*1.953,Vector3(4.916,.39,.621),INK,WOOD)
	box(U*2.19,Vector3(5.112,.127,.711),"66a3ad",METAL)
	string_of_prayers(X*1.555+U*1.56,-X*1.555+U*1.56,.227,9)

func _bridal():
	for s:float in SIDES:
		spar(Vector3(-2.22,.47,s*.694),Vector3(2.22,.47,s*.694),.124,BRONZE)
		for i:float in SIDES:
			post(Vector3(s*.827,0,i*.59),2.26,.124)
			lantern(Vector3(s*.982,1.98,i*.726),.523)
	box(U*.589,Vector3(2.01,.29,1.54),LACQUER,WOOD)
	box(U*1.34,Vector3(1.573,1.494,1.106),WINE)
	for s:float in SIDES:
		var a:=U*2.16+Z*.651
		quad(a,a+X*s*.941,Vector3(s*.872,.451,.734),Vector3(s*.48,.566,.92),Color(VERMILION),CLOTH,0.,.822)
		spar(a+Z*.03,Vector3(s*.48,.565,.946),.034,GOLD,METAL)
		box(U*1.414+X*s*.813,Vector3(.081,.84,.747),BRONZE)
		for k in 6:
			box(U*1.414+X*s*.869+Z*(k-2.5)*.121,Vector3(.038,.771,.061),WINE)
	box(U*2.178,Vector3(2.395,.135,1.924),GOLD,METAL)
	box(U*2.539,Vector3(2.466,.615,1.94),RED,0,Vector3.ZERO,.26)
	drum(U*2.831,.253,.058,.314,PEACH,METAL)
	relief(U*2.17+Z*.992,.421,VERMILION)
	relief(U*2.17+Z*1.039,.197,IVORY,LIT)

func _moon():
	# Hammered sun disc, torn cloud bands and a segmented, thin aureole.
	var center:=U*4.491
	for j in 64:
		var a:=TAU*j/64.
		var b:=TAU*(j+1)/64.
		var p:=X*cos(a)+U*sin(a)
		var q:=X*cos(b)+U*sin(b)
		tri(center,center+p*3.09,center+q*3.09,Color("c73346"),6)
		quad(center+p*3.06,center+q*3.06,center+q*3.137,center+p*3.137,Color("ffa579"),6)
		if j%8<7:
			spar(center+p*3.396,center+q*3.396,.036,BRONZE,METAL)
		if j%8==0:relief(center+p*3.395,.157,PEACH,LIT)
	for j in 7:
		var p:=center+X*(2.78 if j%2 else -2.28)+U*(j-3.)*.567+Z*.035
		var width:=1.44+sin(j*3.55)*.99
		tri(p-X*width,p+U*.182,p+X*width,Color("71233a"),6)

func _hall(key:String):
	var wet:=key=="spring"
	var warm:=key=="chime"
	var stone:=("30505c" if wet else ("734032" if warm else "403144"))
	var line:=JADE if wet else ("ffc157" if warm else "e9534c")
	var timber:=("335669" if wet else BEAM)
	# Concentric octagons grow into a broken ambulatory around the floor.
	for i in 36:
		var a:=TAU*i/36.
		var dir:=radial(a)
		var next:=radial(a+TAU/36.)
		var dist:=3.98+.22*sin(13.*i)
		var height:=maxf(.25,1.97-dir.z*2.62)+.68*sin(i*2.98)
		var p:=dir*dist
		quad(dir*2.43-U*.078,next*2.43-U*.078,next*11.81-U*.47,dir*11.81-U*.47,Color(stone)*.421)
		drum(dir*(6.5+sin(i*1.8))-U,1.24,.678,maxf(.6,height+1.37),"291e32" if not wet else "162639",0,6)
		if dir.z<.37:
			drum(p-U*.4,.645,.526,maxf(.9,height+.59),stone,0,7)
			drum(p+U*(height+.17),.549,.553,.060,timber,WOOD,7)
			# Bronze pinning rings and moss along the broken basalt pillars.
			drum(p+U*(height-.043),.553,.551,.087,BRONZE,METAL,7)
			if i%2==0:
				drum(p-dir*.142+U*(height+.213),.427,.375,.074,MOSS,0,6)
			if i%3==0:
				relief(p-dir*.536+U*(height-.345),.161,BRONZE)
		if i%3!=0:
			spar(dir*2.52+U*.031,next*2.52+U*.031,.033,line,LIT)
		spar(dir*2.32+U*.029,next*2.32+U*.029,.048,BRONZE,METAL)
		if i%3==0:
			for s:float in SIDES:
				spar(dir*2.05+U*.029,radial(a+s*.068)*2.3+U*.029,.038,BRONZE,METAL)
		if i%3==1 and dir.z<.94:
			_candle(dir*2.765+U*.022,.56+absf(sin(i*1.12)),wet)
	for s:float in SIDES:
		for i in 3:
			var p:=Vector3(s*(1.942+i*.594),0.,i*1.674-3.38)
			var h:=4.63-i*.913
			post(p,h,.263,timber)
			lantern(p+U*(h-.84)+Z*.354,.759,wet)
			if key=="roots":
				for j in 4:
					curve(p+U*h,p*.719+X*(j-1.5)*.337,-.461*sin(j+.8),.113+j*.038,OAK)
			if key=="veil":
				_cloth_end(p+U*h+X*s*.26+Z*.225,1.72+i*.21,VERMILION)
			if warm:bell(p-X*s*.46+U*1.41,.502+i*.061)
			if wet:_stele(p+Z*.46,1.26,s*.218)
	var head:=U*4.39-Z*3.32
	box(head,Vector3(5.65,.265,.494),timber,WOOD)
	string_of_prayers(head-X*2.316,head+X*2.316,.479,13,warm)
	var prev:=bounds
	match key:
		"veil":
			bounds=Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.781),-Z*3.286+U*.212)
			_bridal()
		"chime":bell(U*.982-Z*3.371,1.76)
		"spring":
			bounds.origin=-Z*3.241+U*.382
			_submerged()
		"roots":
			for j in 12:
				var p:=Vector3((j-5.5)*.227,0,-3.)
				curve(p,p+U*4.23+X*(j-5.5)*.257,-.324,.294,BEAM)
			relief(U*2.46-Z*2.658,1.121,BRONZE)
			relief(U*2.46-Z*2.613,.762,WINE)
			relief(U*2.46-Z*2.567,.326,PEACH,LIT)
	bounds=prev
