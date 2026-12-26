extends "res://scripts/world/ember/kit.gd"
## The Iron Sun. Keep the furnace, chains and colliders behind the seal.
const Arena=preload("res://scripts/world/boss_arena.gd")
func tower(p:Vector3,sz:float):
	var r=1.62*sz
	var h=7.8*sz
	cyl(p+Y*(h*.5-1.),r,h+2.,D,.21,8,r*.83)
	for k in 8:
		var v=Basis(Y,TAU*k/8.)
		var q=p+v.z*r*.88
		box(q+Y*h*.5,.74*sz,h-.5,.32,PLATE,.35,v)
		box(q+Y*h*.52+v.z*.18,.17*sz,h*.74,.09,ORE,.99,v)
		box(q+Y*h*.75+v.z*.26,.27*sz,.55,.18,GOLD,.6,v)
	for y in [.04,.32,.89,1.]:
		cyl(p+Y*y*h,1.19*r,.51*sz,EDGE,.45,8)
		cyl(p+Y*(y*h+.26*sz),1.2*r,.14*sz,B,.63,8)
	cyl(p+Y*(h+.68),r*.93,.93,D,.38,8,r*.73)
	cyl(p+Y*(h+1.17),r*.96,.18,B,.52,8)
	cyl(p+Y*(h+1.26),r*.82,.09,ORE,1.,8)
	fire(p+Y*(h+1.18),sz*2.4)
	vent(p+Y*(h+1.77),sz*1.48)
func cliff(p,r,h,skew):
	var begin=_c.size()
	rock(p,r,h,skew)
	for i in range(begin,_c.size()):
		_c[i]=_c[i]*Color(.53,.46,.41,1.)
func heart():
	is_backdrop=true
	var base=-Z*(Arena.EMBER+6.7)
	# The cliff and seated masonry stand entirely behind the combat circle.
	for i in range(-9,10):
		var w=1.63+sin(i*1.2)*.51
		var h=11.7+sin(i*2.8)*1.7+cos(i*.54)*1.6
		cliff(base+X*i*1.6-Z*(3.8+sin(i*.77))-Y*2.,w,h,.063*sin(i))
	for s in [-1.,1.]:
		for a in 5:
			var p=base+X*s*(7.1+a*1.95)+Z*(.4+.26*a*a)
			cliff(p-Y*2.8,1.83,8.+1.8*sin(a*3.),s*.105)
		# The upper chain terminates in a clevis keyed into a buttress.
		var socket=base+Vector3(s*12.5,8.47,1.89)
		for k in range(-1,2):
			cliff(socket+Vector3(s*(.52+k*1.62),-11.61,-1.62),2.86,13.76+sin(2.3*k+s),s*.09)
		box(socket-Z*1.22-Y*3.81,2.62,10.17,2.41,D,.35)
		for level in [-6.5,-2.3,.81]:box(socket+Y*level-Z*1.25,2.77,.29,2.84,LIP)
		box(socket-Z*.22,1.72,1.44,.58,PLATE)
		disc(socket+Z*.137,.59,.25,B,.56)
		disc(socket+Z*.31,.31,.17,BLACK)
		var brace=base+Vector3(s*11.21,5.14,7.38)
		bar(socket-Y*.47,brace,.66,EDGE,.85)
		bar(socket-Y*.35+Z*.2,brace+Z*.2,.24,B,.82)
		for y in [4.45,5.79]:
			pipe(base+Vector3(s*10.9,y,7.57),base+Vector3(s*12.63,y,7.57),.35,LIP)
			pipe(base+Vector3(s*12.63,y,7.57),base+Vector3(s*12.63,y,1.8),.35,PLATE)
		tower(base+Vector3(s*5.32,-.7,-1.4),1.14)
		tower(base+Vector3(s*10.9,-1.15,6.85),.89)
		standard(base+Vector3(s*8.91,7.06,6.91),1.65,4.64,Color("8e2131"))
		bar(base+Vector3(s*8.11,7.08,6.91),base+Vector3(s*11.23,7.08,6.91),.145,LIP)
		var foot=Vector3(s*(Arena.EMBER+3.52),-.65,-.36)
		for k in 3:
			box(foot+Y*(.65+k*.74),2.39-k*.23,.76,2.53-k*.24,[D,PLATE,EDGE][k])
		wheel(foot+Z*1.07+Y*1.88,.76,10,B,s*.22)
		for k in range(4):
			var v=base+Vector3(s*(3.7+k*.58),.15,-.57)
			pipe(v,v+Y*(7.35-k*.57),.27 if k%2 else .37,LIP if k%2 else SLATE)
			pipe(v+Y*(7.35-k*.57),v+Y*(7.35-k*.57)+X*s*3.4,.27,LIP)
		var tap=base+Vector3(6.92*s,3.59,3.25)
		box(tap-Z*.78,2.68,2.72,3.4,D)
		for a in [-1.,1.]:
			box(tap+X*a*1.12+Z*.36,.38,2.68,1.51,LIP)
			box(tap+X*a*1.12+Z*1.14,.24,1.74,.14,PLATE)
		box(tap+Z*.91,2.,1.66,.28,BLACK)
		box(tap+Z*1.04,1.63,1.44,.24,ORE,.99)
		box(tap+Z*1.19-Y*.85,2.42,.36,.58,B)
		spill(tap+Z*1.24-Y*.6,1.79,5.62)
		chain(base+Vector3(s*3.27,7.98,.87),foot+Y*2.29,.41,1.85)
		chain(base+Vector3(s*2.49,9.15,.1),base+Vector3(s*12.5,8.47,1.89),.3,1.48)
	# Layered octagonal shell, amber throat and furnace crown.
	for band_row in [[-.46,5.34,2.8,D],[.93,5.43,.43,LIP],[1.55,4.53,1.13,EDGE],[2.29,4.7,.3,B],
			[4.58,4.21,4.48,D],[6.79,4.48,.37,PLATE],[7.13,4.69,.23,B],[7.5,4.24,.62,EDGE],[8.2,3.95,.83,BLACK],
			[8.83,4.11,.51,PLATE],[9.19,4.25,.19,GOLD],[9.51,3.91,.46,D],[9.77,3.65,.18,ORE]]:
		cyl(base+Y*band_row[0],band_row[1],band_row[2],band_row[3],.98 if band_row[3]==ORE else .34,16)
	for j in 16:
		var rot=Basis(Y,TAU*j/16.)
		var axis=rot.z
		box(base+axis*3.89+Y*8.18,.48,1.82,.57,LIP,.52,rot)
		box(base+axis*3.97+Y*8.25+rot.x*.63,.47,.82,.12,FIRE,.99,rot)
		box(base+axis*4.18+Y*4.59,.73,4.64,.49,EDGE,.45,rot)
		box(base+axis*4.44+Y*4.52,.19,3.5,.14,ORE,.99,rot)
		var spike=base+axis*3.87+Y*9.55
		line(spike,spike+axis*.48+Y*(1.31+.49*(j%2)),.46,LIP,.42,5,.024)
		if j%2==0:fire(base+axis*2.26+Y*9.69,1.75)
	vent(base+Y*10.,3.)
	# Counter-rotating sun motif echoed by the feather engraving at the entrance.
	var o=base+Y*4.42+Z*4.08
	disc(o,3.84,1.12,BLACK,.36,32)
	disc(o+Z*.54,3.49,.46,PLATE,.43,32)
	torus(o+Z*.85,3.39,.18,B,32)
	disc(o+Z*.86,3.02,.22,D,.41,32)
	torus(o+Z*.95,2.74,.13,GOLD,32)
	disc(o+Z*1.01,2.52,.31,ORE,.99,32)
	disc(o+Z*1.22,2.23,.15,FIRE,.99,32)
	disc(o+Z*1.37,1.61,.18,Color("ffed95"),.99,24)
	var first=_v.size()
	for i in 24:
		var b=Basis(Z,i*TAU/24.)
		box(o+b.y*3.01+Z*.82,.32,.57,.3,EDGE if i%2 else B,.52,b)
		disc(o+b.y*3.03+Z*1.02,.083,.07,GOLD,.71,6)
		drive(first,Drive.HALO,o,.095)
		first=_v.size()
		if i%2==1:
			var e=o+b.y*2.51+Z*1.22
			var tail=o+b.y*1.47+b.x*.75+Z*1.43
			_face([e+b.x*.51,e-b.x*.51,tail],Z,PLATE,.47)
			bar(e-b.x*.48,tail,.11,GOLD)
		drive(first,Drive.HALO,o,-.148)
		first=_v.size()
	# Firebird wrought into the aperture, raised above the fire.
	var m=o+Z*1.63
	for s in [-1.,1.]:
		plate(m,[[s*.09,-.06],[s*1.95,1.28],[s*1.46,.09],[s*.39,-.44]],D,.22)
		for j in 3:
			bar(m+Vector3(s*.32,-.27-j*.2,.04),m+Vector3(s*(1.91-.26*j),1.22-.61*j,.06),.105,B,.1)
	plate(m,[[0,1.42],[.4,.03],[0,-1.74],[-.4,.03]],D,.29)
	plate(m+Z*.05,[[0,.82],[.18,-.04],[0,-.74],[-.18,-.04]],GOLD,.09,.61)
	disc(m+Z*.14,.24,.18,ORE,.99,8)
	for s in [-1.,1.]:
		var an=base+X*s*3.62+Z*3.17
		stack(an-Y*.51,1.25,4.82,2.,D)
		box(an+Z*1.05+Y*1.96,.42,3.49,.13,B)
		wheel(an+Y*3.3+Z*1.37,.83,10,LIP,s*.31)
		chain(an+Y*3.28+Z*1.38,an+Y*.28+X*s*1.6+Z*2.14,.18,.16)
	body(base+Z*2.64+Y*3.4,Vector3(7.1,7.6,4.79))
	for s in [-1.,1.]:
		body(base+Z*3.55+X*(s*4.9)+Y*1.56,Vector3(1.81,4.8,2.13))
	var h=Y*.036
	for row in [[8.78,.19,LIP],[8.48,.059,GOLD],[7.98,.11,EDGE],[5.73,.064,B],[5.42,.13,D],[2.48,.078,LIP],[2.07,.052,B]]:
		band(h,Z,X,row[0]*Arena.SCALE,row[1],row[2],72,.45)
	for k in 32:
		var b=Basis(Y,k*TAU/32.)
		box(h+b.z*8.24*Arena.SCALE,.17,.029,.27,GOLD if k%4==0 else LIP,.6,b)
		if k%4:continue
		var q=h+b.z*6.42*Arena.SCALE
		_face([q-b.x*.43,q+b.z*1.35,q+b.x*.43,q-b.z*.65],Y,LIP,.43)
		_face([q-b.x*.23+Y*.02,q+b.z*1.09+Y*.02,q+b.x*.23+Y*.02,q-b.z*.44+Y*.02],Y,PLATE,.37)
	for s in [-1.,1.]:
		for j in 4:
			var b=Basis(Y,s*(.28+.19*j))
			var end=b.z*2.09+h
			_face([h+X*s*.13+Y*.019,end+b.x*.24,end-b.x*.32],Y,B if j%2 else LIP,.43)
