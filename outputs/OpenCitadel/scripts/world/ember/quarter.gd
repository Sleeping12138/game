extends "res://scripts/world/ember/kit.gd"
## The ash quarter: open walls, half roofs and the last working canvas stall.
func lantern(p):
	box(p,.39,.74,.38,Color("ffb52f"),.99)
	for v in [-1.,1.]:
		box(p+Y*.39*v,.54,.115,.53,LIP)
		box(p+X*v*.19,.046,.79,.44,D)
	line(p+Y*.39,p+Y*.91,.045,EDGE)
func house(p:Vector3,w:float,h:float,broken=false):
	var timber=Color("643932")
	var brick=Color("77594e")
	var roof=Color("673039")
	box(p+Y*(h*.46),w,h*1.06,3.04,D)
	box(p+Y*.22,w+.35,.48,3.22,SLATE)
	body(p+Y*(h*.44),Vector3(w+.12,h*1.16,3.11))
	for row in 6:
		for j in 4:
			var q=p+Vector3((j-1.5)*w*.25,.44+(row+.5)*(h-.44)/6.,1.55)
			box(q,w*.25-.026,(h-.44)/6.-.021,.14,brick*(.79+.18*sin(row*1.6+j*.9)))
	for s in [-1.,1.]:
		var col=p+X*s*(w*.49)+Z*1.62
		box(col+Y*h*.49,.34,h,.43,timber)
		for f in [.14,.84]:box(col+Y*h*f,.42,.28,.48,LIP)
		for z in [-1.,1.]:
			bar(p+Vector3(s*w*.51,h*.41,z*1.46),p+Vector3(s*w*.51,h*.92,0.),.21,timber)
		var window=p+X*s*(w*.285)+Z*1.67+Y*h*.59
		box(window,1.0,1.38,.21,BLACK)
		box(window+Z*.11,.81,1.15,.09,Color("ff8931") if not broken else Color("a4462a"),.99 if not broken else .18)
		for i in [-1.,0.,1.]:box(window+X*i*.32+Z*.19,.072,1.25,.08,timber)
		box(window+Z*.21,.94,.092,.1,timber)
		box(window-Y*.72,1.25,.16,.54,LIP)
	for y in [.5,h-.18]:box(p+Y*y+Z*1.67,w+.45,.24,.32,timber)
	# Deliberately asymmetric damage, soot and exposed roof timbers.
	if broken:
		var side:float=signf(p.x)
		for i in 4:
			var base=p+X*side*(1.41-.5*i)+Z*1.89+Y*h
			bar(base,base+X*side*.46+Y*(.71+.51*sin(i+side*4.)),.18,BLACK,.241)
			bar(base+Y*.18,base-X*side*.79+Y*.38,.11,D)
		standard(p+X*side*1.52+Z*2.05+Y*(h-.28),1.23,2.21 if side>0. else 1.67,Color("762632"))
		for i in 7:
			var b=p+Vector3((i-3)*.54,.075,2.06+.44*cos(i*1.721))
			box(b,.31,.142,.26,SLATE if i%2 else BLACK,.05,Basis(Y,.95*i))
	var door=p+Z*1.74
	box(door+Y*1.22,1.46,2.55,.14,BLACK)
	disc(door+Y*2.51,.74,.14,BLACK)
	for j in 5:
		box(door+Vector3((j-2)*.25,1.27,.13),.23,2.41,.11,timber*(1.-.16*(j%2)))
	for y in [.74,1.93]:box(door+Z*.21+Y*y,1.38,.13,.07,D)
	disc(door+Y*1.24+X*.37+Z*.23,.091,.086,B)
	if broken:
		for i in [-1.,1.]:
			bar(door+X*.8+Y*(1.08+i*.26)+Z*.31,door-X*.82+Y*(1.08-i*.52)+Z*.31,.16,LIP)
	else:lantern(door+Y*2.55+Z*.57+X*.86)
	for s in [-1.,1.]:
		plate(p+Y*h+Z*(s*1.74),[[-w*.5,0],[0,1.81],[w*.5,0]],brick*.8,.28)
	for s in [-1.,1.]:
		var peak=p+Y*(h+1.89)
		var eave=p+Y*(h-.05)+X*s*(.55*w)
		var dir=(eave-peak).normalized()
		var basis=Basis(Z,atan2(dir.y,dir.x))
		var pitch=eave.distance_to(peak)
		for j in 7:
			var q=peak.lerp(eave,(j+.5)/7.)
			if broken and (j<=2 or (s<0 and j<=5)):continue
			box(q,pitch/7.+.17,.15,4.27,roof*(1.-.12*(j%2)),.22,basis)
			for k in range(-4,5):
				var z=k*.47+.04*(j%2)
				if broken and z<.18:continue
				box(q+Y*.132+Z*z,pitch/7.+.073,.092,.431,roof*(1.31+.16*sin(float(k+j*5))),.25,basis)
		bar(peak+Z*2.2,eave+Z*2.2,.21,LIP)
		bar(peak-Z*1.54,eave-Z*1.54,.17,BLACK)
		box(eave,.29,.28,4.8,timber)
	box(p+Y*(h+2.03),.39,.28,4.63,LIP)
	var chimney=p+Vector3(w*.29,0,-.39)
	box(chimney+Y*(h+1.3),.91,2.78,.96,SLATE)
	for y in [2.48,2.87]:box(chimney+Y*(h+y),1.11,.22,1.13,EDGE)
	vent(chimney+Y*(h+3.03),1.4)
func fabric(p):
	for s in [-1.,1.]:
		var post=p+X*s*3.4
		box(post+Y*1.96,.19,4.02,.19,PLATE)
		box(post+Y*.25,.45,.56,.42,SLATE)
		body(post+Y*1.78,Vector3(.32,3.7,.34))
		cyl(post+Y*4.08,.21,.42,GOLD,.45,6,.08)
		lantern(post-X*s*.35+Y*2.53)
		bar(post+Y*3.66,post-Z*3.2+Y*4.99,.12,LIP)
	box(p+Y*3.54,7.42,.16,.2,LIP)
	for i in 11:
		var q=p+X*(i-5)*.6
		var cloth=Color("276469") if i%2==0 else Color("549491")
		for j in 6:
			var a=float(j)/6.
			var b=float(j+1)/6.
			var qa=q+Vector3(0,3.61+1.42*a-.33*sin(PI*a),-3.13*a)
			var qb=q+Vector3(0,3.61+1.42*b-.33*sin(PI*b),-3.13*b)
			_face([qa-X*.31,qa+X*.31,qb+X*.31,qb-X*.31],Y,cloth,.05)
		box(q+Y*3.36,.59,.52,.08,cloth)
		plate(q+Y*3.11,[[-.29,0],[.29,0],[0,-.26]],cloth)
		box(q+Y*3.13+Z*.08,.55,.072,.046,GOLD)
		if i%2==0:
			plate(q+Y*3.39+Z*.071,[[0,.17],[.12,0],[0,-.17],[-.12,0]],IVORY)
func parcels(p,n):
	for j in n:
		var o=p+Vector3(j%2*1.16,.54+floori(j/2.)*1.08,0)
		box(o,1.06,1.02,1.04,PLATE)
		for a in [-1.,1.]:
			box(o+X*a*.46,.14,1.07,1.12,LIP)
			box(o+Y*a*.45,1.1,.14,1.12,LIP)
		bar(o-X*.44-Y*.43+Z*.59,o+X*.43+Y*.43+Z*.59,.12,B)
	body(p+Vector3(.57,.53,0),Vector3(2.23,1.13,1.14))
func market():
	house(Vector3(-5.96,0,-5.08),5.6,4.7,true)
	house(Vector3(.02,0,-6.43),5.21,4.32)
	house(Vector3(5.58,0,-4.91),4.95,4.01,true)
	fabric(-Z*1.66)
	# Glazed jars, a broken parasol wheel and samples at the existing stalls.
	for j in 5:
		var jar=Vector3(3.59+j*.34,1.08,-.42+.23*cos(j*1.6))
		cyl(jar+Y*.17,.16,.37,TEAL if j%2==0 else Color("874752"),.59,8,.237)
		cyl(jar+Y*.43,.21,.19,B,.53,8,.128)
		cyl(jar+Y*.54,.13,.068,BLACK,.27,8)
	wheel(Vector3(-4.83,1.01,.083),.86,12,LIP)
	for s in [-1.,1.]:
		var q=Vector3(s*3.34,4.35,-1.64)
		chain(q,q+X*s*3.81-Y*.54-Z*1.25,.106,.81)
		lantern(q+X*s*1.86-Y*1.91-Z*.59)
		for j in 4:
			var b=Vector3(s*(2.47+.39*j),.025,1.44+.23*cos(4.*j))
			box(b,.31,.04,.24,PLATE if j%2 else B,.21,Basis(Y,1.61*j))
	parcels(Vector3(-5.18,0,-.74),3)
	parcels(Vector3(3.94,0,-.43),2)
	for j in 4:
		var p=Vector3(4.71, .18,1.+j*.29)
		cyl(p,.52,.16,TEAL,.18,8)
	# Singed indigo carpet and brass knots below the merchant.
	box(Y*.016,4.22,.029,3.13,Color("21444c"),.03)
	for k in [-1.,1.]:
		for a in [1.71,1.93]:box(Y*.041+X*a*k,.077,.034,3.12,LIP)
		for j in range(-3,4):
			box(Vector3(1.28*k,.05,j*.42),.21,.028,.21,B,.23,Basis(Y,.78))
func ruins():
	for s in [-1.,1.]:
		house(Vector3(s*4.52,0,-3.82),5.4,3.95,true)
		# Hoist scars and a burnt-out workshop on opposite banks.
		if s<0.:
			wheel(Vector3(-4.22,1.69,.73),1.05,10,SLATE)
			for i in 4:
				var at=Vector3(-4.14+.38*i,1.72,.36)
				bar(at,at+Vector3(-1.62+.12*i,2.56+.42*sin(i),-.83),.179,BLACK)
		else:
			for i in 3:
				box(Vector3(4.04,1.39+.27*i,.31),1.14,.19,.78,D if i else B,.24,Basis(Y,.41*i))
		for j in 4:
			var o=Vector3(s*4.13+.13*sin(j),0.,.36+j*1.2)
			for k in (j+1)%4+1:box(o+Y*(.12+k*.39),1.08,.37,1.16,SLATE*.87)
			body(o+Y*.56,Vector3(1.,1.17,1.09))
		bar(Vector3(s*3.89,.25,1.3),Vector3(s*6.57,2.76,-.7),.26,PLATE)
		fire(Vector3(s*5.61,.42,2.55),.86)
func temple():
	var p=Vector3(0,0,-5.88)
	# Two rows of fallen mosaic, an open prayer floor and a gold-feathered idol.
	for i in range(3):
		cyl(p+Y*(.19+i*.37),3.37-i*.41,.37,D if i%2==0 else B,.31,12)
	for i in 14:
		var b=Basis(Z,PI*(i+.5)/14.)
		box(p+Y*2.68+b.x*4.06,.81,.84,1.21,Color("855341") if i%2 else LIP,.37,b)
		box(p+Y*2.68+b.x*4.07+Z*.68,.51,.31,.18,GOLD,.61,b)
		box(p+Y*2.68+b.x*4.67,.53,.16,.23,GOLD,.6,b)
	for s in [-1.,1.]:
		stack(p+X*s*4.1-Y*1.45,1.08,4.46,1.09,SLATE)
		chain(p+X*s*4.03+Y*3.11,p+X*s*8.27+Y*1.61,.22,.92)
		for j in 5:
			var q=Vector3(6.66*s,0,2.37-j*1.59)
			if j==3:continue
			if j<2:
				cyl(q-Y*.36,.72,1.69,D)
				cyl(q+Y*.46,.83,.24,GOLD)
				cyl(q+Y*.69,.51,.22,ORE,.99)
				fire(q+Y*.66,1.46)
				body(q,.99*Vector3(1,1.58,1))
			else:rock(q-Y*1.77,.94,3.2+s,.12)
		for j in 6:
			var ax=5.82-.49*j
			var ay=5.94-.91*j
			var core=p+Z*(.82+.07*j)
			var b0=Vector3(s*.42,2.61-.19*j,0)
			var b1=Vector3(s*ax,ay,0)
			var mid=b0.lerp(b1,.69)-Y*.42
			var poly=[b0,mid-Y*.34,b1,mid+Y*.61]
			_face(PackedVector3Array([core+poly[0],core+poly[1],core+poly[2],core+poly[3]]),Z,LIP if j%2 else B,.48)
			bar(core+mid+Z*.06,core+b1,.11,GOLD)
			bar(core+b0+Z*.06,core+mid,.085,ORE,.12,.99)
		standard(p+Vector3(s*4.36,5.44,.91),1.55,3.79,Color("a72d2a"))
		for j in range(3):
			var stem=p+Vector3(s*(2.18+.16*j),.94,2.03+.21*j)
			cyl(stem,.119,.49,IVORY,.21,6)
			line(stem+Y*.24,stem+Y*.46,.085,FIRE,.99,5,.002)
		var banner=p+X*6.33*s-Y*.61
		box(banner+Y*2.7,.14,6.28,.14,LIP)
		box(banner+Y*5.44,1.93,.13,.16,GOLD)
		box(banner+Y*3.71,1.66,3.56,.087,RED,.03)
		plate(banner+Y*1.97,[[0,-.84],[.83,0],[-.83,0]],RED)
		plate(banner+Y*3.69+Z*.09,[[0,1.16],[-.46,.06],[0,-.92],[.46,.06]],GOLD)
	var eye=p+Y*3.31+Z*1.36
	disc(eye,1.41,.66,D)
	torus(eye+Z*.35,1.26,.145,GOLD)
	disc(eye+Z*.47,1.04,.21,ORE,.99)
	disc(eye+Z*.59,.76,.15,FIRE,.99)
	plate(eye+Z*.84,[[0,1.71],[-.49,.07],[0,-1.87],[.49,.07]],PLATE)
	disc(eye+Z*.89,.23,.22,IVORY,.99,6)
	body(p+Y*1.,Vector3(5.44,2.42,3.14))
	for r in [2.03,2.44,4.16,4.48]:band(Y*.04,Z,X,r,.079,LIP,48)
	for j in 16:
		var b=Basis(Y,TAU*j/16.)
		var q=Y*.045+b.z*3.29
		_face([q-b.x*.28,q+b.z*.78,q+b.x*.28,q-b.z*.45],Y,GOLD,.48)
func ravine():
	# A walkable shelf is enclosed on three sides by fractured amethyst and falls.
	for s in [-1.,1.]:
		# Obsidian splinters at the back rim, cold faces with thin glassy edges.
		for k in 6:
			var origin=Vector3(s*(2.58+.73*k),-.79,-6.99+.64*cos(k*1.9))
			var tip=origin+Vector3(s*(.84+.64*sin(k)),3.46+cos(k*2.77)*1.1,.52)
			line(origin,tip,.56,Color("17162c"),.69,5,.055)
			bar(origin+Z*.48,tip+Z*.02,.059,Color("8d7aaa"),.071,.66)
		chain(Vector3(s*6.59,2.67,-4.47),Vector3(s*2.83,1.35,-1.18),.171,.92)
		for j in 9:
			if s>0. and j<4:continue
			var q=Vector3((6.3+1.74*sin(j*.87))*s,-3.45,-5.85+j*.91)
			rock(q,1.54+.36*sin(j*1.81),4.52+2.3*cos(j*.44)+sin(j*5.34),s*.17)
			if j==6:vent(q+Y*1.02,.59)
		for j in 5:
			var q=Vector3(s*(.78+j*1.51),-3.48,(-8.91 if s>0. else -8.19)+sin(j)*.56)
			rock(q,1.71,8.31+sin(j*7.13)*2.,s*.19)
			if s<0. and (j==2 or j==4):rock(q+Z*2.16,.83,5.03,-s*.17)
		if s<0.:spill(Vector3(-3.77,3.56,-6.52),1.29,6.78)
		else:
			# A second, dry lip threads behind the fall. The camera cuts
			# through the overhang only where the avatar actually walks.
			for j in 4:
				var x=4.67+j*1.44
				var z=-3.6-.29*x
				var ridge=Vector3(x,-3.6,z+2.71)
				rock(ridge,1.37,7.12+cos(j)*.72,.05)
				var rear=Vector3(x,-3.71,z-2.89)
				rock(rear,1.46,9.1+1.23*cos(j),.03)
				body(ridge+Y*4.6,Vector3(1.51,4.8,1.55))
				body(rear+Y*4.8,Vector3(1.56,5.1,1.51))
				if j==3:continue
				var arch=Vector3(x,2.58,z)
				line(arch-Z*2.96,arch+Z*2.81,.95,SLATE,.24,6,1.06)
				rock(arch-Y*.42,1.29,2.57+sin(j)*.63,-.16)
				rock(arch+Z*1.26-Y*.45,1.4,1.91+sin(3.*j),.13)
			spill(Vector3(5.94,3.61,-2.69),1.42,6.74)
			vent(Vector3(6.24,-1.22,-1.56),1.41)
			# A small open flame at the spillway powers the keeper's existing move.
			fire(Vector3(5.86,.28,-2.04),.92)
			for x in [3.11,10.34]:
				var o=Vector3(x,-.63 if x>9. else 0.,-3.6-.29*x)
				for j in 4:
					var p=o+Vector3(.29*sin(4.11*j),.08,1.03+.23*sin(j))
					rock(p,.28,.38+sin(j)*.13,-.02)
					if j==2:cyl(p+Y*.24,.135,.09,ORE,.99,5)
		for j in 4:
			var p=Vector3(s*(3.22-.41*j),-.11,-1.34+j*.37)
			rock(p,.45+.08*cos(j),.62+1.41*absf(sin(4.15*j+s)),s*.19)
		body(X*s*2.72-Z*.96+Y*.44,Vector3(1.33,1.46,.99))
func basalt():
	for s in [-1.,1.]:
		for j in 7:
			var p=Vector3((6.25+sin(j*2.7))*s,-1.8,-4.89+j*1.26)
			rock(p,.76+cos(j*4.1)*.33,3.88+sin(j+2.)*1.21,.15*s)
			if j%3==0:vent(p+Y*1.14,1.)
