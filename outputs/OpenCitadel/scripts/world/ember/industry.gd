extends "res://scripts/world/ember/kit.gd"
func vat(p,r=1.):
	if mould and r>.67:
		cast_piece("Cauldron",p,Basis.IDENTITY.scaled(Vector3.ONE*r))
		vent(p+Y*1.62*r,.85*r)
		return
	cyl(p+Y*.76*r,1.12*r,1.58*r,D,.24,12,1.42*r)
	cyl(p+Y*1.55*r,1.58*r,.23*r,B,.52,12)
	cyl(p+Y*1.68*r,1.27*r,.12*r,ORE,.99,12)
	cyl(p+Y*1.75*r,.85*r,.09*r,FIRE,.99,12)
	for j in 12:
		var b=Basis(Y,TAU*j/12.)
		var v=p+b.z*1.21*r
		bar(v-b.z*.19*r,v+Y*1.53*r+b.z*.2*r,.14*r,EDGE)
		cyl(v+Y*1.69*r,.08*r,.13*r,LIP)
	for s in [-1.,1.]:
		line(p+X*1.12*r*s+Y*r,p+X*1.86*r*s+Y*r,.31*r,SLATE,.39)
		disc(p+X*1.58*r*s+Y*r+Z*.26*r,.21*r,.22*r,B)
	vent(p+Y*1.62*r,.85*r)
func oven(p,w=1.):
	if mould:
		cast_piece("Hearth",p,Basis.IDENTITY.scaled(Vector3.ONE*w))
		body(p+Y*(3.8*w*.45),Vector3(2.77*w,3.8*w*1.1,2.51*w))
		fire(p+Y*5.89*w,1.31*w)
		vent(p+Y*6.18*w,w*1.75)
		return
	stack(p,2.77*w,3.8*w,2.51*w,D)
	var c=p+Z*1.31*w
	for i in range(5):
		for s in [-1.,1.]:
			box(c+X*s*1.17*w+Y*(i*.56+.81)*w,.49*w,.53*w,.59*w,LIP if i%2 else PLATE)
	for j in 10:
		var b=Basis(Z,(float(j)+.5)*PI/10.)
		box(c+Y*2.22*w+b.x*1.12*w,.54*w,.34*w,.56*w,PLATE if j%2 else LIP,.25,b)
	disc(c+Y*2.22*w,1.05*w,.25*w,ORE,.99,20)
	box(c+Y*1.61*w,1.87*w,1.44*w,.28*w,FIRE,.99)
	for j in range(-3,4):box(c+Vector3(j*.26*w,1.76*w,.24*w),.11*w,1.95*w,.12*w,D)
	box(c+Y*.72*w+Z*.31*w,2.89*w,.33*w,.95*w,LIP)
	for k in 3:line(c+Y*(1.+.166*k)*w+X*.56*w-Z*.19,c+Y*(1.+.166*k)*w+X*.56*w+Z*1.07*w,.065,ORE,.99)
	for row in [[4.05,1.32,.47,PLATE],[5.01,.99,1.56,EDGE],[5.54,1.12,.24,B],[5.81,1.23,.21,D],[5.93,.96,.14,ORE]]:
		cyl(p+Y*row[0]*w,row[1]*w,row[2]*w,row[3],.99 if row[3]==ORE else .31,8)
	fire(p+Y*5.89*w,1.31*w)
	vent(p+Y*6.18*w,w*1.75)
func anvil(p,s):
	if mould:
		cast_piece("Beak",p,Basis.IDENTITY.scaled(Vector3.ONE*s))
		body(p+Y*.77*s,Vector3(2.49,1.76,1.65)*s)
		return
	box(p+Y*.13*s,2.71*s,.47*s,1.73*s,SLATE)
	box(p+Y*.45*s,2.29*s,.21*s,1.61*s,LIP)
	box(p+Y*.91*s,1.39*s,.97*s,1.14*s,D)
	box(p+Y*1.46*s,2.7*s,.44*s,1.32*s,SLATE)
	box(p+Y*1.7*s,2.76*s,.11*s,1.34*s,TIN,.57)
	line(p-X*1.21*s+Y*1.47*s,p-X*2.41*s+Y*1.56*s,.38*s,SLATE,.49,8,.032*s)
	box(p+Y*1.8*s,.91*s,.17*s,.69*s,ORE,.99)
	body(p+Y*.77*s,Vector3(2.49,1.76,1.65)*s)
func smith():
	# Flywheels turn in opposing pairs. The lowest point meets the billet.
	var p=Vector3(.1,0,-4.94)
	oven(p-X*5.46-Z*.55,1.02)
	oven(p+X*5.48-Z*.7,.88)
	for s in [-1.,1.]:
		var a=p+X*2.62*s
		stack(a,1.11,6.41,1.24,D)
		pipe(a+Z*.68+Y*.47,a+Z*.68+Y*5.28,.21,SLATE)
		box(a+Z*.95+Y*3.06,.113,2.75,.101,ORE,.99)
		pipe(a+Y*5.29,p+X*s*5.45+Y*4.98,.27)
		bar(a+Y*4.26,p+Y*6.39+X*s*.74,.42,LIP)
		wheel(a+Y*4.87+Z*.94,.91,12,B,s*.82)
		wheel(a+X*s*.61+Y*3.61+Z*.86,.56,8,SLATE,-s*1.23)
		chain(a+Y*5.97,p+X*s*1.4+Y*2.82+Z*.1,.184,.24)
	box(p+Y*6.19,7.16,.66,1.65,EDGE)
	for y in [5.85,6.56]:box(p+Y*y,7.32,.16,1.78,LIP,.53)
	rivets(p+Vector3(-3.21,6.19,.89),p+Vector3(3.21,6.19,.89),15)
	var ram=_v.size()
	cyl(p+Y*5.42,.66,4.,SLATE,.57,8)
	for j in 4:cyl(p+Y*(4.63+j*.43),.83,.17,B,.58,8)
	box(p+Y*3.33,3.06,1.34,1.91,SLATE)
	box(p+Y*2.69,3.22,.19,2.06,TIN,.7)
	for x in [-1.02,1.02]:box(p+Y*3.35+X*x,.26,1.52,2.,B,.52)
	plate(p+Z*1.01+Y*3.39,[[0,.5],[.53,0],[0,-.5],[-.53,0]],GOLD)
	plate(p+Z*1.035+Y*3.39,[[0,.33],[.33,0],[0,-.33],[-.33,0]],RED)
	for s in [-1.,1.]:
		for i in range(3):
			var stud=p+Vector3(s*1.05,2.94+.38*i,1.058)
			disc(stud,.096,.07,BLACK,.32,8)
			disc(stud+Z*.047,.057,.06,GOLD,.57,6)
		bar(p+Vector3(.38*s,3.34,1.01),p+Vector3(.91*s,3.81,1.01),.105,B)
		bar(p+Vector3(.38*s,3.34,1.01),p+Vector3(.91*s,2.93,1.01),.105,EDGE)
		box(p+Vector3(.758*s,2.76,.989),.53,.084,.141,ORE,.98)
	drive(ram,Drive.RAM,p,1.)
	anvil(p,1.13)
	# Broken blades, guards and pommels leaning against the existing stockpile.
	for j in 5:
		var shoe=p+Vector3(-3.38+.31*j,.24,1.09)
		var tip=shoe+Vector3(-.17-.055*j,1.8+.33*sin(3.72*j),-.26)
		bar(shoe,tip,.136,SLATE if j%2 else TIN,.055,.61)
		bar(tip-X*.21,tip+X*.21,.105,B)
		var grip=tip+(tip-shoe).normalized()*.38
		bar(tip,grip,.085,BLACK)
		disc(grip,.098,.122,GOLD,.5,6)
	for s in [-1.,1.]:
		for j in 3:
			var furnace=p+Vector3(s*(3.57+.22*j),.11,.97)
			pipe(furnace-Y*.06,furnace+Z*2.56,.077,EDGE)
		for j in 22:
			var first=_v.size()
			var q=p+Vector3(.73*sin(j*1.7),2.12,.75+.2*cos(j*4.))
			bar(q,q+Vector3(.04*sin(j),.07,.02),.032,FIRE if j%2 else ORE,.036,.99)
			drive(first,Drive.EMBER,q,s*(1.+.04*j))
	for s in [-1.,1.]:
		var a=Vector3(s*5.61,0,-.32)
		if s<0:
			vat(a,.86)
			body(a+Y*.55,Vector3(2.18,1.56,2.18))
		else:
			box(a+Y*.38,3.02,.77,1.16,PLATE)
			body(a+Y*.38,Vector3(3.,.77,1.16))
			for i in 4:
				for j in 4-i:
					var q=a+X*(j* .48+.24*i-.73)+Y*(.93+.29*i)
					box(q,.43,.28,1.16,SLATE if j else LIP,.65)
					box(q+Z*.599,.26,.109,.04,B,.41)
	# Carved foundry crest, woven hazard pennants, floor grates.
	standard(p+Vector3(3.51,5.1,.82),1.22,3.03,Color("892934"))
	standard(p+Vector3(-3.51,5.1,.82),1.22,2.53,Color("892934"))
	for sign_x in [-1.,1.]:
		for step in range(3):
			brazed_tile(Vector3(sign_x*(2.11+step*1.33),0.,2.12),1.13,.86,EDGE)
		var mount=p+X*sign_x*1.64+Y*6.22+Z*.95
		for j in 4:
			var b=mount+X*(j*.51*sign_x)
			bar(b+Vector3(-.12*sign_x,-.23,0),b+Vector3(.12*sign_x,.23,0),.14,BLACK)
	# Forge apron with copper drains.
	for i in range(-2,3):
		for s in [-1.,1.]:
			box(Vector3(3.83*s,.014,i*.6),1.02,.025,.42,BLACK)
			for a in [-1.,0.,1.]:box(Vector3(3.83*s+a*.3,.031,i*.6),.083,.027,.28,B)
func gantry(p:Vector3,width=8.,lift=5.):
	for s in [-1.,1.]:
		var foot=p+X*s*width*.5
		stack(foot,.87,lift,.86,EDGE)
		for i in 4:
			var q=foot+Y*(.93+.81*i)+Z*.44
			box(q,.54,.71,.1,D)
			bar(q-X*.23-Y*.3+Z*.05,q+X*.23+Y*.3+Z*.05,.093,LIP)
			bar(q+X*.23-Y*.3+Z*.05,q-X*.23+Y*.3+Z*.05,.093,LIP)
		bar(foot+Y*(lift-2.),foot-X*s*1.92+Y*(lift-.04),.27,LIP,.41)
		wheel(foot+Z*.56+Y*(lift-.67),.55,8,LIP,s*.39)
	box(p+Y*lift,width+2.,.72,.98,D)
	for h in [lift-.43,lift+.43]:box(p+Y*h,width+2.12,.17,1.18,B)
	for i in 13:
		var q=p+Vector3((float(i)-6.)*(width+1.7)/13.,lift,.54)
		bar(q-X*.32-Y*.32,q+X*.32+Y*.32,.135,PLATE)
	rivets(p-X*(width*.5+.7)+Z*.601+Y*(lift+.44),p+X*(width*.5+.7)+Z*.601+Y*(lift+.44),12)
	var hoist=_v.size()
	wheel(p+Y*lift+Z*.72,.82,10)
	for s in [-1.,1.]:
		box(p+X*1.06*s+Y*lift,.18,1.19,1.43,BLACK)
		disc(p+X*1.06*s+Y*(lift+.51)+Z*.71,.251,.29,B,.63,8)
	for s in [-1.,1.]:
		chain(p+X*s*1.26+Y*(lift-.28),p+X*s*.93+Y*(lift-2.22),.144,.07)
	vat(p+Y*(lift-2.87),.62)
	if node:vents.pop_back()
	drive(hoist,Drive.HOIST,p,width*.241)
func wagon(p,theta=0.):
	if mould:
		cast_piece("Hopper",p,Basis(Y,theta))
		body(p+Y*.81,Vector3(2.46,1.49,1.62),theta)
		return
	var b=Basis(Y,theta)
	var o=p+Y*.66
	box(o,2.61,.27,1.38,D,.21,b)
	for s in [-1.,1.]:
		for t in [-1.,1.]:
			var c=p+b.x*s*.85+b.z*.73*t+Y*.43
			line(c-b.z*.1,c+b.z*.1,.39,BLACK,.28,10)
			line(c-b.z*.13,c+b.z*.13,.26,LIP,.46,10)
			line(c-b.z*.17,c+b.z*.17,.105,B,.53,8)
	for k in 4:box(o+Y*(.21+.24*k),1.99+.18*k,.28,1.41+k*.09,PLATE if k!=3 else B,.41,b)
	for dx in [-.86,0.,.86]:
		box(o+b.x*dx+Y*.54,.17,1.04,1.78,SLATE,.38,b)
		disc(o+b.x*dx+b.z*.92+Y*.74,.071,.058,GOLD)
	for i in 17:
		var a=Vector3(sin(9.3*i)*.94,1.04+.19*sin(3.*i),sin(7.1*i)*.48)
		box(o+b*a,.48,.49,.49,D if i%3 else ORE,.42 if i%3 else .99,Basis.from_euler(Vector3(1.8*i,i,1.1*i)))
	body(p+Y*.81,Vector3(2.46,1.49,1.62),theta)
func railway():
	var q=Vector3(0.,0.,-4.27)
	gantry(q,12.5,6.08)
	for s in [-1.,1.]:
		standard(q+X*s*5.14+Y*4.58+Z*.51,1.26,2.39,Color("27536a"))
		for k in [-1.,1.]:
			var support=q+X*s*(8.44+k*.78)
			pipe(support+Y*.29-Z*.9,support+Y*3.37-Z*.9,.16)
			bar(support+Y*3.37-Z*.9,q+X*s*6.25+Y*5.12,.165,B)
		var light=q+X*s*8.44+Y*3.31-Z*.73
		box(light,2.21,.24,.51,LIP)
		box(light-Y*.26,.91,.31,.22,ORE,.99)
		for j in 4:
			brazed_tile(Vector3(s*3.74,0.,.59+j*.73),.82,.65,SLATE)
	# Cantilevered sleepers tie the off-road sections back to the foundation.
	for side in [-1.,1.]:
		box(q+X*side*6.87-Y*.31,7.51,.68,2.22,EDGE)
		for idx in 3:
			var foot=q+X*side*(4.31+idx*2.82)
			box(foot-Y*1.5,.73,2.72,1.94,SLATE)
			bar(foot-Y*1.7,foot+X*side*1.22-Y*.34,.32,LIP)
	for j in range(-10,11):
		for z in [-.75,.75]:
			box(q+Vector3(j*1.01,.02,z),1.01,.054,.136,LIP,.62)
		box(q+X*j*1.01,.036,.092,2.31,D)
		for z in [-.75,.75]:box(q+Vector3(j*1.01,.13,z),1.01,.087,.12,TIN,.54)
	wagon(q+X*8.77+Y*.08,-.02)
	wagon(q-X*8.78+Y*.08,.09)
	for s in [-1.,1.]:
		var c=Vector3(s*4.5,0.,-.84)
		cyl(c+Y*.38,.62,.74,D)
		cyl(c+Y*.78,.69,.12,B)
		wheel(c+Y*1.04+Z*.46,.82,10,LIP,-s*.58)
		for j in 6:
			var pin=q+X*s*(j+.32)+Y*.23+Z*1.06
			box(pin,.66,.035,.11,GOLD if j%2==0 else BLACK,.36)
		for j in 3:
			var at=q+Vector3(s*(3.21+j*.54),.08,-.71)
			cyl(at+Y*.43,.21,.8,BLACK,.38,8)
			cyl(at+Y*.81,.25,.11,B,.58,8)
			cyl(at+Y*.87,.19,.045,ORE,.99,8)
		body(c+Y*.52,Vector3(1.14,1.24,1.09))
func storage():
	gantry(-Z*3.4,10.2,5.6)
	for i in 2:wagon(Vector3(4.12+i*1.36,0.,.64-i*1.62),.24)
	for j in 6:
		var a=Vector3(-5.1+j*.71,.45,-.95)
		line(a-Z*1.38,a+Z*1.03,.33,EDGE,.43,10)
		line(a+Z*1.03,a+Z*1.08,.26,LIP,.58,10)
		line(a+Z*1.08,a+Z*1.1,.17,BLACK,.2,10)
	body(Vector3(-3.35,.4,-1.),Vector3(4.3,.85,2.6))
func vault():
	for s in [-1.,1.]:
		var v=Vector3(s*4.6,0,-4.51)
		oven(v-X*s*2.14,.83)
		stack(v-Z*2.2,2.98,5.3,2.71,D)
		pipe(v-Z*1.04+Y*3.75,v-Z*1.04+Y*5.94,.76,PLATE)
		box(v-Z*.95+Y*3.94,1.87,1.39,1.8,LIP)
		box(v-Z*.089+Y*3.96,1.38,1.09,.57,BLACK)
		spill(v+Z*.03+Y*4.06,1.1,5.96)
		# Braced service galleries at the two ends of the open trench.
		gantry_end(Vector3(s*7.14,0.,2.33),s)
		wheel(Vector3(s*4.19,1.01,.31),1.19,12)
		body(Vector3(s*4.19,.82,0.),Vector3(1.91,1.72,.59))
		for j in 4:
			box(Vector3(2.45*s,.027,j*.45+1.),1.61,.052,.23,SLATE)
	chain(Vector3(-7.3,5.61,2.57),Vector3(7.3,5.61,2.57),.21,.95)
func gantry_end(p,side):
	stack(p,.95,5.72,.97,EDGE)
	box(p+Y*4.63-X*side*1.06,3.44,.28,1.12,LIP)
	bar(p+Y*2.11,p-X*side*2.41+Y*4.6,.19,B)
	box(p-X*side*2.03+Y*4.11,.44,1.32,.53,D)
	box(p-X*side*2.03+Y*3.94,.34,.63,.58,FIRE,.99)
	wheel(p+Z*.64+Y*5.13,.66,10)
