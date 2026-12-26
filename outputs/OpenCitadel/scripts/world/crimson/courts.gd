extends "res://scripts/world/crimson/joinery.gd"
## Small, front-open settings. All tall structures sit on the back or the
## flanks of an existing landing; no counter crosses the approach to its NPC.

func _crate(p:Vector3,s:float,cloth:=false):
	var last:=bounds
	bounds=last*Transform3D(Basis(U,p.x*.44).scaled(Vector3.ONE*s),p)
	box(U*.38,Vector3(1.,.86,.94),OAK,WOOD)
	for i in 4:
		box(Vector3(i*.227-.334,.806,0),Vector3(.22,.05,.94),"a06643",WOOD)
	for side:float in SIDES:
		box(U*(.4+side*.344),Vector3(1.08,.11,1.),"b37245",WOOD)
		box(U*.41+X*side*.42,Vector3(.097,.912,.99),BRONZE,METAL)
	if cloth:
		box(U*.934,Vector3(.882,.213,.88),"213e4a",0,Z*.03)
		box(U*1.064-X*.045,Vector3(.82,.139,.795),RED)
		box(U*1.142,Vector3(.268,.019,.823),GOLD)
	else:
		spar(Vector3(-.39,.07,.486),Vector3(.39,.71,.486),.107,"a5684d")
	bounds=last

func _jar(p:Vector3,s:float,hue:String,stopper:=true):
	drum(p,.261*s,.406*s,.43*s,hue,0,8,1.,false)
	drum(p+U*.43*s,.406*s,.191*s,.242*s,hue,0,8)
	drum(p+U*.669*s,.188*s,.222*s,.096*s,GOLD,METAL,8)
	if stopper:drum(p+U*.766*s,.169*s,.19*s,.106*s,RED,WOOD,8)
	else:drum(p+U*.769*s,.164*s,.167*s,.005*s,INK,0,8)
	drum(p+U*.314*s,.38*s,.396*s,.061*s,"e9bd71",2,8,1.,false)

func _cloth_end(p:Vector3,s:float,hue:String):
	# Gathered silk with a ridged hem. Each row shares wind weights.
	var prev:PackedVector3Array
	for j in 5:
		var v:float=[0.,.44,.769,.816,.84][j]
		var row:=PackedVector3Array()
		for i in 13:
			var u:float=i/12.
			var flute:=cos(u*TAU*4.)
			var drop:=v*(.884+.035*cos(2.*PI*u)+.017*flute)
			row.append(p+s*(X*(u-.5)*(1.-.179*v)+Z*(.049*flute+.091*v*v)-U*drop))
		if j>0:
			for i in 12:
				var tone:=(Color(GOLD) if j==4 or i==0 or i==11 else Color(hue))
				tone*=.694+.207*sin(i*2.13+.87)+.12*(1.-v)
				quad(prev[i],prev[i+1],row[i+1],row[i],tone,CLOTH,[0.,0.,.44,.769,.816][j],v)
		prev=row

func _shop():
	for x:float in SIDES:
		post(Vector3(x*1.91,0,-1.68),3.38,.207,OAK)
		post(Vector3(x*1.91,0,-3.26),3.63,.189,BEAM)
		spar(Vector3(x*1.92,2.27,-1.68),Vector3(x*1.92,3.28,-.691),.114,BRONZE)
		spar(Vector3(x*1.91,3.54,-3.58),Vector3(x*1.91,3.08,-.273),.132,OAK)
	for y:float in [.41,1.52,2.62]:
		box(Vector3(0,y,-2.992),Vector3(4.1,.16,.74),"a26543",WOOD)
		box(Vector3(0,y+.06,-2.582),Vector3(4.14,.074,.083),BRONZE)
	for j in 5:
		_jar(Vector3(-1.39+j*.702,.49,-2.712),.678 if j%2 else .89,"965639" if j%2 else "39817c")
	for k in 7:
		_jar(Vector3((k-3)*.515,1.6,-2.95),.532+(k%3)*.125,["7dbcaf","b34036","494775"][k%3])
	for k in 6:
		box(Vector3((k-2.5)*.61,2.04,-3.524),Vector3(.598,2.296,.11),OAK,WOOD)
	box(Vector3(0,3.11,-.45),Vector3(5.6,.138,.143),OAK,WOOD)
	# Indigo woven awning, sag between rafters. Two coral selvages and
	# rolled canvas strips silhouetted against the canopy.
	for k in 10:
		var x:=(k-5.)*.526
		var y:=3.13+.22*pow(absf((k-4.5)/4.5),2.)
		var hue:=Color("b83e36" if k in [1,8] else ("307073" if k%2 else "244659"))
		for j in 6:
			var t:=j/6.
			var q:=(j+1.)/6.
			var a:=Vector3(x,y+.75*t-.266*sin(t*PI),-.41-t*3.43)
			var b:=Vector3(x,y+.75*q-.266*sin(q*PI),-.41-q*3.43)
			quad(a,a+X*.532,b+X*.532,b,hue*(.91+.32*t),0)
			spar(a,b,.031,"ddb270" if k in [1,2,8,9] else "477d7c")
			if k==9:spar(a+X*.52,b+X*.52,.053,"438584")
		if k in [3,4,5,6]:
			for t in [.212,.772]:
				var stripe:=Vector3(x,y+.75*t-.266*sin(t*PI)+.054,-.41-t*3.43)
				spar(stripe,stripe+X*.529,.055,GOLD)
		var scallop:=Vector3(x+.259,y,-.409)
		_cloth_end(scallop,.504,"ae3831" if k in [1,8] else "326261")
	# Lashings tie the valance to each upright.
	string_of_prayers(Vector3(-1.889,2.985,-.417),Vector3(1.89,2.985,-.417),.222,9,true)
	box(Vector3(0,3.971,-3.86),Vector3(5.38,.139,.157),"87503c",WOOD)
	for side:float in SIDES:
		var hang:=Vector3(side*2.424,3.175,-.496)
		spar(hang,hang-U*.651,.049,BRONZE)
		lantern(hang-U*.951,1.16)
		_crate(Vector3(1.975*side,0,-1.392),.831)
	_crate(Vector3(-2.61,0,-.428),1.012,true)
	_jar(Vector3(-1.722,0,-.386),.838,"ab543e")
	_jar(Vector3(-2.424,0,.393),.61,"54a094")
	_jar(Vector3(2.74,0,-.745),1.19,"366c76")
	box(Vector3(2.078,.355,-.028),Vector3(1.284,.846,.781),"92583c",WOOD)
	box(Vector3(2.078,.794,-.028),Vector3(1.356,.098,.839),BRONZE,WOOD)
	for i in 3:_jar(Vector3(1.663+i*.403,.846,.027),.427+(.187 if i==1 else 0.),["d82e36","2a9385","7a4884"][i])
	# Woven runner, low enough for the visitor's boots.
	box(Z*.165+U*.009,Vector3(2.81,.014,2.473),"86333a")
	for x:float in SIDES:
		box(X*x*1.27+Z*.16+U*.021,Vector3(.093,.006,2.462),GOLD)
		for n in 7:
			box(X*x*1.057+Z*(n*.314-.81)+U*.02,Vector3(.132,.008,.132),IVORY,0,U*.785)

func _furnace(p:Vector3):
	var last:=bounds
	bounds=last*Transform3D(Basis(U,.243),p)
	drum(-U*.21,1.302,1.128,.59,IRON,0,10)
	drum(U*.37,1.047,.883,1.672,"71403b",0,10)
	drum(U*2.01,.91,.597,.621,"88473b")
	drum(U*2.618,.592,.574,1.102,IRON,0,8)
	drum(U*3.69,.782,.765,.166,BRONZE,METAL,8)
	drum(U*3.87,.533,.532,.01,INK,0,8)
	for i in 4:
		drum(U*(.35+i*.763),1.097-i*.137,1.09-i*.136,.141,METAL_TONE,METAL,10,1.,false)
	for k in 6:
		var a:=k*TAU/6.
		spar(radial(a)*.99+U*.37,radial(a)*.876+U*2.,.09,"995942",METAL)
	for i in 9:
		var t:=PI*i/8.
		box(Vector3(cos(t)*.64,.92+sin(t)*.717,.943),Vector3(.288,.295,.363),"bc6742",0,Z*t)
	box(Vector3(0,.849,1.079),Vector3(.937,.689,.093),"fe5b1c",LIT)
	box(Vector3(0,1.185,1.069),Vector3(.65,.337,.089),"ff811b",LIT)
	box(Vector3(0,.388,1.059),Vector3(1.38,.22,.729),IRON)
	for k in 6:
		flame(Vector3(k*.161-.411,.6,1.21),1.+absf(sin(k*4.))*.749)
	for k in 5:
		box(Vector3((k-2)*.22,.77,1.311),Vector3(.056,.67,.052),INK,METAL)
	lamps.append([bounds*Vector3(0,1.,1.444),2.732,false])
	drum(U*3.88,.38,.39,.023,"f35e1f",LIT)
	flame(U*3.91,.87)
	lamps.append([bounds*(U*4.),1.86,false])
	bounds=last

const METAL_TONE="5e4144"

func _forge():
	_furnace(Vector3(-2.13,0,-1.46))
	for x:float in [-.92,2.59]:
		post(Vector3(x,0,-2.66),3.094,.264,"67313a")
		spar(Vector3(x,2.174,-2.66),Vector3(x,3.15,-1.65),.163,OAK)
	# Backing boards carry the frame down into the ash bed.
	for j in 8:
		box(Vector3(-.546+j*.403,1.206,-3.019),Vector3(.395,2.689,.124),BEAM if j%2 else "643539",WOOD)
	box(Vector3(.842,2.91,-2.66),Vector3(4.47,.23,.33),OAK,WOOD)
	for i in 15:
		var x:=(i-7.)*.31+.837
		var y:=3.53+.264*pow(absf((i-7.)/7.),4.)
		box(Vector3(x,y,-2.897),Vector3(.317,.13,2.691),"3c4058",0,X*.269)
		spar(Vector3(x-.117,y+.47,-4.21),Vector3(x-.117,y-.267,-1.55),.082,"6b6272",0)
		box(Vector3(x-.117,y-.283,-1.576),Vector3(.143,.124,.127),BRONZE,METAL,X*.25)
	# A split banner and an ironworker's mark on the gable.
	var trim:=Vector3(.93,3.041,-1.365)
	for n in 5:
		_cloth_end(trim+X*((n-2)*.583),.559,"762636" if n%2==0 else "982f31")
	relief(trim+Z*.052,.564,BRONZE)
	relief(trim+Z*.11,.422,INK)
	relief(trim+Z*.144,.217,GOLD)
	var hang:=Vector3(2.5,2.96,-1.96)
	spar(hang,hang-U*.42,.058,BRONZE)
	lantern(hang-U*.764,.92)
	spar(Vector3(.906,2.934,-2.59),Vector3(.906,1.784,-2.59),.094,METAL_TONE,METAL)
	bell(Vector3(.906,.856,-2.54),.714)
	# Cooling ingots, anvil and late-stage castings.
	var at:=Vector3(-2.09,0,.32)
	drum(at-U*.18,.558,.45,.75,OAK,WOOD,8)
	box(at+U*.65,Vector3(.921,.17,.644),IRON,METAL)
	box(at+U*.824,Vector3(.565,.32,.428),"635867",METAL)
	box(at+U*1.043,Vector3(1.26,.206,.512),"908998",METAL)
	box(at+U*1.188,Vector3(.83,.077,.132),"ff9824",LIT,U*-.192)
	bell(Vector3(2.41,-.053,-.44),.821)
	for j in 5:
		spar(Vector3(-2.58,.124,-.8-j*.309),Vector3(-3.328,.135,-.83-j*.309),.146,OAK)
	for k in 6:
		var i:=k%3
		box(Vector3(1.726+i*.301,.083+floorf(k/3.)*.177,.632),Vector3(.29,.212,.471),"b3663a",METAL,Vector3.ZERO,.737)
	_crate(Vector3(-.47,0,-2.64),.889)

func _target(p:Vector3,s:float):
	var prior:=bounds
	bounds=prior*Transform3D(Basis(U,-signf(p.x)*.43).scaled(Vector3.ONE*s),p)
	drum(-U*.169,.32,.3,.54,SLATE,0,8)
	drum(U*.23,.196,.175,1.83,"a26940",WOOD,8)
	for k in 3:
		spar(Vector3(0,1.65-.341*k,0),Vector3((1. if k%2 else -1.)*.538,1.781-.34*k,.358),.147,"cb9659")
	for j in 7:drum(U*(1.49+.067*j),.216,.216,.061,"dbac69" if j%2 else "ac653b",0,8)
	drum(U*.56,.219,.226,.159,RED,0,8)
	bounds=prior

func _dojo():
	for side:float in SIDES:
		_target(Vector3(side*3.035,0,-.96),1.12)
		var p:=Vector3(side*2.2,0,-2.71)
		post(p,3.73,.171,OAK)
		box(p+U*3.5,Vector3(1.37,.08,.111),GOLD,METAL)
		drum(p+U*3.712,.14,.025,.353,GOLD,METAL,6)
		var base:=p+U*3.462
		for k in 5:
			var a:=base-U*(k*.415)
			var b:=a-U*.416
			var w:=X*.474
			quad(a-w,a+w,b+w,b-w,Color("214353" if k<4 else "aa382f"),CLOTH)
		relief(base-U*.92+Z*.052,.584,GOLD)
		relief(base-U*.92+Z*.083,.377,"37384d")
		relief(base-U*.92+Z*.109,.197,IVORY)
		stone_lamp(p+X*.43*side+Z*.18,.71,true)
	# Lacquered circular practice floor set flush with the paving.
	for side:float in SIDES:
		var top:=Vector3(side*2.18,2.871,-2.75)
		var back:=Vector3(side*3.08,.42,-.93)
		curve(top,back,.33,.046,"bb7649")
		var tail:=back+Z*.126
		for i in 3:
			box(tail+X*(side*.017)+U*(.11*i),Vector3(.67,.087,.147),"be814b",WOOD,YROT*side)
	var at:=U*.012
	drum(at,2.4,2.4,.005,"3f3a47",0,32)
	for k in 36:
		var ang:=k*TAU/36.
		for radius:float in [1.682,2.178]:
			box(U*.026+radial(ang)*radius,Vector3(.052,.008,radius*.167),"c89a68",0,-U*ang)
		if k%3==0:box(U*.026+radial(ang)*1.931,Vector3(.187,.008,.187),IVORY,0,U*(.785-ang))
	for i in 11:
		var t:=float(i)*1.395
		var a:=radial(t)*1.471+U*.033
		var b:=radial(t+.37)*.71+U*.033
		spar(a,b,.012,"cc9574",0,.056)

func build(key:String):
	match key:
		"shop":_shop()
		"forge":_forge()
		"master":_dojo()
		"cache_a":_tomb()
		"cache_b":_broken_hall()
		"cache_c":_landing()
		"altar":_shrine()
		"mask":_mask()
		"founder","paper","jetty":_trunk_charm(key)
		"pilgrim":
			stone_lamp(Vector3(.48,0,.799),.841,true)
		"ruin":
			_stele(Vector3(.52,-.054,.775),1.14,-.183)
		"chain":
			for j in 8:
				var y:=.46+float(j)*.231
				var dx:=.23*sin(y*.74)
				box(Vector3(dx,y,.841),Vector3(.284 if j%2 else .096,.307,.122),BRONZE,METAL)
				if j%2:box(Vector3(dx,y,.916),Vector3(.116,.166,.051),INK)
			bell(Vector3(-.384,-.12,.871),.478)
		"chest":_chest()
		"offering":_offering()
		"tiles","shards":
			for i in 3:
				box(Vector3(i*.194-.21,.021,.198*cos(i*8.)),Vector3(.222,.109,.345),BRONZE if key=="shards" else IRON,0,Vector3(.11,i*.655,.229))
		"base":
			drum(-U*1.01,1.12,1.084,.895,IRON,0,8)
			drum(-U*.115,1.143,1.098,.115,SLATE,0,8)


func _stele(p:Vector3,s:float,lean:float,moss:=true):
	var last:=bounds
	bounds=last*Transform3D(Basis(Z,lean).scaled(Vector3.ONE*s),p)
	box(U*.032,Vector3(.886,.402,.687),IRON,0,Vector3.ZERO,.91)
	box(U*.283,Vector3(.91,.146,.654),"807687")
	box(U*.862,Vector3(.609,1.132,.416),SLATE,0,Vector3.ZERO,.893)
	box(U*1.428,Vector3(.654,.146,.544),"777084",0,Vector3.ZERO,.78)
	relief(U*1.07+Z*.211,.204,BRONZE)
	relief(U*1.07+Z*.234,.097,GOLD)
	for j in 3:
		box(Vector3(.003,.817-j*.137,.218),Vector3(.21 if j!=1 else .123,.066,.023),"29243a")
	if moss:
		box(Vector3(.094,1.501,.058),Vector3(.433,.083,.372),MOSS,0,Z*.076)
		box(Vector3(-.187,.369,.174),Vector3(.325,.074,.291),MOSS)
	bounds=last

func _candle(p:Vector3,s:float,cold:=false):
	drum(p,.103,.106,.264*s,"e9cc98" if cold else "b62230",0,6)
	drum(p+U*(.239*s),.107,.097,.044,IVORY,0,6)
	flame(p+U*(.27*s),.52,cold)

func _roots(left:float):
	for j in 4:
		var p:=Vector3(.291*left,.48,-2.297)
		var bend:=Vector3((.957+.218*j)*left,.14,-1.88+.113*j)
		var tip:=Vector3((1.45+.27*j)*left,.036,-1.49+.534*j)
		spar(p,bend,.257,BEAM)
		spar(bend,tip,.16,"693d42")
		spar(tip,tip+Vector3(.29*left,-.1,.47),.105,OAK)

func _pavers(stone:=true):
	for j in 3:
		for k in 5:
			var x:=(k-2)*.623
			var p:=Vector3(x,.006,-.569+.531*j+sin(k)*.066)
			var height:=.048+.009*sin(j+k*2.2)
			box(p,Vector3(.591,height,.493),"5c526a" if stone else "674339",0,U*.039*cos(j*1.68+k))
	for side:float in SIDES:
		for j in 4:
			var p:=Vector3(side*(1.691+.43*cos(j*4.)),.011,.892-j*.416)
			drum(p-U*.07,.21+.103*sin(j),.125,.176,"60614b" if j%2 else "5f556b",0,5)

func _tomb():
	_pavers()
	_roots(-1.)
	_roots(1.)
	_stele(Vector3(-1.57,0,-.57),.87,.262)
	_stele(Vector3(1.61,0,-1.12),1.,-.31)
	_stele(Vector3(-.36,0,-1.98),1.94,.058)
	string_of_prayers(Vector3(-1.61,1.163,-.41),Vector3(-.457,2.31,-1.54),.26,3)
	string_of_prayers(Vector3(-.457,2.31,-1.54),Vector3(1.83,1.271,-.966),.36,5)
	for x:float in SIDES:
		for k in 3:_candle(Vector3(x*(.992+.143*k),0,-.16+.196*k),.81+.36*(k%2))
		lamps.append([Vector3(x*1.186,.35,.071),1.09,false])
	for j in 6:
		var p:=Vector3(-1.7+.67*j,.014,-1.02)
		box(p,Vector3(.644,.053,.887),SLATE,0,U*sin(j)*.17)

func _broken_hall():
	_pavers()
	for side:float in SIDES:
		for j in 6:
			box(Vector3(side*(1.86+.35*sin(j*6.82)),.042,-.957+j*.41),
				Vector3(.622,.182+.091*sin(j),.405),IRON if j%3 else "876d69",0,Vector3(.14,1.37*j,.18),.78)
	post(Vector3(-1.95,0,-1.28),3.42,.522)
	post(Vector3(1.95,0,-1.28),2.18,.534)
	for side:float in SIDES:
		var left:=side<0.
		var y:=3.24 if left else 1.957
		var top:=Vector3(1.95*side,y,-1.28)
		box(top,Vector3(1.046,.327,.776),"8f3a30",WOOD)
		box(top+U*.176,Vector3(1.24,.128,.833),GOLD,METAL)
		var end:=top+Vector3(-side, .07 if left else -.26,0)
		spar(top+X*.643*side+U*.329,end+U*.329,.258,"aa3b2e",WOOD)
		for i in 3:
			spar(end+Vector3(0,.314+i*.037,.09*i),end+Vector3(-.36*side,.24+.143*i,.08*i),.09,"ac734d")
	spar(Vector3(-1.89,.205,-2.29),Vector3(1.69,.637,-1.834),.362,OAK)
	spar(Vector3(-1.679,.542,-2.3),Vector3(1.796,.94,-1.914),.365,SLATE,0)
	for j in 6:
		box(Vector3(-1.117+j*.38,.04,-1.97+j*.04),Vector3(.356,.72,.81),IRON,0,YROT*j)
	string_of_prayers(Vector3(-2.,2.842,-.921),Vector3(1.95,1.87,-.989),.261,8,true)
	lantern(Vector3(-2.392,2.38,-1.142),.991)
	bell(Vector3(.86,.124,-1.76),.833)
	_jar(Vector3(-1.193,.014,-1.128),.81,"764b41",false)

const YROT=U*.364

func _landing():
	_pavers(false)
	for k in 6:
		var j:=k-3.
		box(Vector3(j*.732,-.051,-2.742+.15*sin(j)),Vector3(.719,.182,1.71),"695050",WOOD,U*(sin(j)*.093))
		var rib:=Vector3(j*.662,.04,-2.72)
		spar(rib,rib+Vector3(.083*j,.894+absf(j)*.194,-.652),.14,OAK)
		spar(rib,rib+Vector3(.083*j,.74+absf(j)*.094,.713),.147,OAK)
	for n in 3:
		spar(Vector3(-2.3,.64+n*.25,-3.22),Vector3(1.399,.162+n*.196,-3.28),.206,"8b5440")
	spar(Vector3(1.36,.51,-2.21),Vector3(2.26,3.023,-2.18),.169,"935f47")
	curve(Vector3(-2.,1.14,-.69),Vector3(2.26,3.023,-2.18),.662,.048,"ceb18b")
	for k in 5:
		var a:=Vector3(2.2-k*.07,2.867-k*.187,-2.18)
		var w:=X*(.616+.414*cos(float(k)*2.104))
		quad(a,a+w,a+w-U*.176-X*.078,a-U*.176-X*.078,Color("36647a" if k<4 else "9a7948"),CLOTH,.4,1.)
	# Dislocated planks and a broken skiff, caught on two mooring posts.
	for i in 9:
		var x:=(i-4)*.543
		box(Vector3(x,.004,-1.47+sin(i)*.197),Vector3(.52,.158,1.864+.35*sin(i*4.)),"674044" if i%3 else "583540",WOOD,U*.034*cos(i))
		for z:float in [-1.949,-.86]:drum(Vector3(x,.083,z),.05,.047,.023,BRONZE,METAL,5)
	for side:float in SIDES:
		var post_at:=Vector3(side*2.,0,-.68)
		drum(post_at-U*.27,.325,.247,1.487,OAK,WOOD,7)
		for t in 4:drum(post_at+U*(.723+t*.068),.31,.309,.062,"b79464",0,8,1.,false)
		var end:=Vector3(side*2.09,1.24,-1.87)
		curve(post_at+U*.81,end,.33,.081,"ab8053")
		spar(Vector3(.849*side,.666,-2.033),end,.259,"a26049")
	post(Vector3(-2.02,0,-.68),2.667,.192,BEAM)
	var hook:=Vector3(-1.71,2.65,-.68)
	box(hook,Vector3(1.266,.138,.16),OAK,WOOD)
	spar(hook+X*.358,hook+X*.358-U*.28,.042,BRONZE)
	lantern(hook+X*.358-U*.602,.906,true)
	for i in 3:box(Vector3(0,.236+i*.204,-2.134+i*.051),Vector3(3.12+.374*i,.194,.574),OAK if i<2 else BRONZE,WOOD)
	_jar(Vector3(1.25,.083,-1.298),1.067,"273d56",false)
	_jar(Vector3(1.775,.085,-.966),.674,"497b79",false)
	spar(Vector3(-1.94,1.097,-1.037),Vector3(-.263,.187,-1.47),.096,"bf8757")
	box(Vector3(-.531,.288,-1.38),Vector3(.78,.121,.297),"9e5d3e",WOOD,Vector3(0,.26,-.48))

func _shrine():
	for side:float in SIDES:
		var root:=Vector3(side*2.32,0,-1.63)
		post(root,3.838,.434,RED)
		box(root+U*2.74,Vector3(.611,.31,.602),BRONZE,METAL)
		box(root+U*3.528,Vector3(.843,.43,.752),LACQUER,WOOD,Vector3.ZERO,1.28)
		stone_lamp(Vector3(2.88*side,0,.21),.944)
		_roots(side)
		for j in 5:_candle(Vector3(side*(1.31+.197*j),0,-.784+.213*j),.72+.41*(j%3))
	box(Vector3(0,3.099,-1.63),Vector3(5.99,.269,.344),RED,WOOD)
	for j in range(-6,6):
		var x:=j*.559
		var a:=4.+.041*x*x
		var b:=4.+.041*pow(x+.559,2.)
		for k in 3:
			var f:=Vector3(x,a+k*.164,-1.63)
			var t:=Vector3(x+.559,b+k*.164,-1.63)
			spar(f,t,.185,[RED,BRONZE,IRON][k],WOOD,.582+k*.237)
	string_of_prayers(Vector3(-2.288,2.814,-1.36),Vector3(2.288,2.814,-1.36),.43,13)
	relief(Vector3(0,3.629,-1.219),.986,BRONZE)
	relief(Vector3(0,3.629,-1.159),.762,INK)
	relief(Vector3(0,3.629,-1.097),.429,GOLD)
	for k in 18:
		var a:=k*TAU/18.
		box(radial(a)*1.786-U*.073,Vector3(.356,.204,.584),SLATE if k%2 else IRON,0,-U*a)
		if k%3==0:_candle(radial(a)*1.786+U*.04,.713)

func _mask():
	# A carved fox face is tied directly to the maple. The cord goes all
	# the way around, so the back still reads correctly from a rotated view.
	for y:float in [1.19,1.34,1.484]:
		drum(U*y,.896,.881,.087,"c42835" if y<1.47 else BRONZE,0,12,1.,false)
	var p:=Z*.79+U*1.66
	drum(p-U*.673,.087,.521,.615,"d1ad88",0,8,.52)
	drum(p-U*.06,.527,.475,.406,"d7c6aa",0,8,.496)
	drum(p+U*.34,.475,.11,.194,"ecd6aa",0,8,.504)
	for s:float in SIDES:
		var tip:=p+X*s*.466+U*.811
		var a:=p+X*s*.12+U*.32
		var b:=p+X*s*.527+U*.12
		var center:=p+X*s*.338+U*.224+Z*.175
		tri(a,b,tip,Color("c99879"))
		tri(a,center,tip,Color("f9ebc5"))
		tri(b,center,tip,Color("ae3633"))
		var eye:=p+X*s*.232+Z*.209
		box(eye,Vector3(.293,.097,.064),INK,0,Z*s*.33)
		spar(eye-U*.044,eye-U*.211-X*s*.058,.034,"c42329")
		spar(p+X*s*.61-U*.369,p+X*s*.76-U*1.102,.079,RED)
		relief(p+X*s*.764-U*1.11,.147,GOLD)
	relief(p+U*.241+Z*.259,.147,RED)
	relief(p-U*.248+Z*.19,.139,INK)
	string_of_prayers(Vector3(-.764,1.38,.533),Vector3(.756,1.38,.524),.256,6)

func _trunk_charm(key:String):
	var cold:=key=="jetty"
	for h in [1.36,1.531]:drum(U*h,.838,.822,.127,"98805d" if cold else RED,WOOD,10,1.,false)
	if key=="paper":
		string_of_prayers(Vector3(-.85,1.6,.433),Vector3(.833,1.6,.421),.26,7)
		return
	var at:=Vector3(.498,2.513,.634)
	spar(at-X*.394,at+X*.808,.12,OAK)
	spar(at-U*.566,at+X*.566,.089,BRONZE)
	if cold:lantern(at+X*.665-U*.36,.752,true)
	else:
		spar(at+X*.665,at+X*.665-U*.466,.049,BRONZE)
		bell(at+X*.665-U*.91,.369)

func _chest():
	# Curved lid, lacquered slats and gold hinges share a single mesh.
	box(U*.355,Vector3(1.49,.65,.99),LACQUER,WOOD)
	for k in 3:box(U*(.133+.168*k)+Z*.5,Vector3(1.371,.153,.044),"953528",WOOD)
	for k in 7:
		var a:=PI*k/7.
		var b:=PI*(k+1)/7.
		var u:=U*(.65+.431*sin(a))+Z*.49*cos(a)
		var v2:=U*(.65+.431*sin(b))+Z*.49*cos(b)
		quad(u-X*.728,u+X*.728,v2+X*.728,v2-X*.728,Color("b34428")*(.79+.42*sin(a)))
		for s:float in SIDES:
			var p:=U*.65+X*s*.728
			tri(p,u+X*s*.728,v2+X*s*.728,Color(BEAM))
			var offset:=X*s*.562+U*.017
			spar(offset+u,offset+v2,.09,GOLD,METAL,.11)
	for s:float in SIDES:
		box(X*s*.562+U*.334,Vector3(.123,.667,1.067),"c38a48",METAL)
		for y:float in [.182,.481]:relief(Vector3(s*.555,y,.546),.063,IVORY)
	for y:float in [.077,.648]:
		box(U*y,Vector3(1.556,.112,1.063),GOLD,METAL)
	relief(Vector3(0,.558,.552),.445,GOLD)
	relief(Vector3(0,.558,.59),.31,"443545")
	relief(Vector3(0,.558,.63),.144,"ffdf87",LIT)
	lamps.append([Vector3(0,.55,.61),.722,false])

func _offering():
	drum(Vector3.ZERO,1.02,.948,.25,SLATE,0,8)
	drum(U*.25,.92,.64,.27,IRON,0,8)
	drum(U*.52,.642,.741,.113,BRONZE,METAL,8)
	drum(U*.628,.766,.71,.27,RED,0,8)
	drum(U*.887,.793,.884,.133,GOLD,METAL,8)
	drum(U*1.015,.807,.773,.048,INK,0,8)
	for side:float in SIDES:
		spar(U*.918+X*side*.58,U*1.327+X*side*.993,.144,BRONZE)
		flame(X*.681*side+U*1.107,.837)
	drum(U*1.141,.009,.367,.461,"d01249",LIT,6)
	drum(U*1.603,.367,.008,.504,"fb4757",LIT,6)
	relief(U*1.637+Z*.359,.198,"fff4c1",LIT)
	lamps.append([U*1.637,.979,false])
