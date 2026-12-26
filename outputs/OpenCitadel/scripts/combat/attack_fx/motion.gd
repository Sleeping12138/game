extends "details.gd"
## Analytic tracks. Positions are in combat space. No real-time animation
## or random sampling, including the crackle and ballistic debris.
func charge(p: Vector3, dir: Vector3, left: float, form: String):
	var k := smoothstep(.0,.38,.38-left)
	var v := Y.cross(dir)
	var height := .83 if source not in [101,102,104,109,119,123,201,205,206] else .49
	var center := p + Y*height*body + dir*.42*body
	if form in ["smash","fault","fall","sun","punch","chop","crown","rebirth"]: center += Y*.66*body
	if form in ["slash","lash","whip","chop","bough","silk","scissors","draw"]: center -= v*.63*body
	for j in 2 if form in ["pinch","bite","cross","dual","crown","rise","scissors"] else 1:
		var at := center + v*(.43-j*.86)*body if form in ["pinch","bite","cross","dual","crown","rise","scissors"] else center
		flare(at,v+Y*.39,(.43+.38*k)*body,k)
		if quality: stamp(at,dir+Y,.176*body,5.*left+float(j),k)
		for i in 2+quality*2:
			var a := i*2.4-left*4.6
			var f := fposmod(left*2.6+.38*i,1.)
			var r := (v*cos(a)+Y*sin(a)+dir*.25)
			streak(at+r*(.15+.76*f*f)*body,-r,.35*f+.14,.053,gold,k*sin(f*PI))
	if boss:
		for i in 5:
			var r := dir.rotated(Y,i*TAU*.2-left*2.)
			var at := p+r*(1.21+.67*left)+Y*(.18+.98*k+.17*sin(i))
			stamp(at,r+Y,.22*body,-left,k*.89)

func confirmed(p: Vector3, dir: Vector3, t: float):
	var at: Vector3 = p + Y*.86 + sparks.camera_basis.z*.42
	var flash := 1.-smoothstep(.008,.124,t)
	var r := body*.86
	if flash>0.:
		flare(at,dir+Y*.3,2.04*r,flash)
		streak(at,dir,2.61*r,.097,gold,flash)
		light(at,hue,flash*1.45*r,3.4)
	for i in 6+quality*4:
		var k := t/(.16+.033*(i%6))
		if k>=1.: continue
		var v: Vector3 = (dir*.72+sparks.camera_basis.x*cos(2.4*i)*1.4+sparks.camera_basis.y*sin(2.4*i)*1.61).normalized()
		var m := (.66+.215*(i%5))*r
		var tip := at+v*m*(.23+1.56*k-.8*k*k)-Y*.4*k*k
		streak(tip,v-Y*k*.64,(.42+.105*(i%4))*r*(1.-k),.084*(1.-k*k),gold if i%3 else hue,1.-k*k)
		if i%4==1:stamp(tip,v,.153*r,4.*k,1.-k*k)

func cut(p: Vector3, dir: Vector3, radius: float, half: float, inner: float, t: float, form: String, flip: float):
	var fade := 1.-smoothstep(.10,.365,t)
	var head := lerpf(.61,1.,smoothstep(-.016,.073,t))
	var tail := .74*smoothstep(.064,.347,t)
	if form=="resonate":
		# Radial rays occupy the active wedge only. The far edge of a
		# full-arena attack can be entirely outside the camera frustum.
		for j in range(-1,2):
			var ray := dir.rotated(Y,half*.68*j)
			var path := PackedVector3Array()
			for i in 15:
				var u := i/14.
				var at := p+ray*lerpf(inner+.17,radius,u)+Y*(.38+.13*sin(12.*u+t*8.))
				path.append(at)
				if i%3==1 and not j:
					var tip := at+Y*(.52+.38*sin(i+t*6.))
					ink.shard(at-Y*.24,tip,.147,Color(hue,fade))
					stamp(tip,Y,.24,t*2.,fade)
					flare(tip,ray,.95,fade*.78)
			ribbon(path,.54 if j==0 else .187,hue if j==0 else gold,fade,.21)
		return
	var wide := form in ["bough","silk","lash","whip","veil","surf","spin","guard"]
	var pair := form in ["pinch","bite","rise","crown","cross","scissors","dual","beak"]
	var height := (1.24 if source==304 else .81)*body
	var radius0 := maxf(inner+.11,radius*.91)
	crest(p,dir,radius,half,t,fade,form)
	var n := 12+quality*5
	var bands := (2 if pair else 1)+(1 if quality or boss else 0)
	if boss and form in ["bough","crown","veil"]:bands+=1
	for j in bands:
		var other := pair and j==1
		var echo := j>int(pair)
		var sign_x := -flip if other else flip
		var path := PackedVector3Array()
		var span := minf(1.9,half)
		var bend := .0
		if form in ["spin","roll"]:
			span=PI-.04
			bend=t*7.*flip
		for i in n+1:
			var s := lerpf(tail,head,float(i)/n)
			var x := 2.*s-1.
			var angle := sign_x*x*span
			var lift := (.5-s)*.97
			var r := radius0*(1.-.13*x*x)
			match form:
				"rise","drill","jab","punch","smash","ram":
					lift = (s-.49)*(1.7 if form=="rise" else 1.21)
					angle = sign_x*(.36-x*.31)*span if pair else sign_x*x*span*.66
					r *= .86+.14*sin(PI*s)
				"bite","pinch","beak":
					angle = sign_x*span*(.98-1.36*s)
					lift = sign_x*(.29-.61*s)
					r *= .72+.28*s
				"cross","scissors","dual","crown":
					lift = (.49-s)*1.41
				"silk","whip","lash","veil","surf":
					lift = .37*sin(s*TAU+.42+t*9.)+.13*x
					r *= .93+.068*sin(s*TAU-.9)
				"chop","bough","slash","draw":
					lift = (.53-s)*1.26+.21*sin(s*PI)
				"spin","roll","guard":
					lift = .24*sin(s*TAU+t*5.)
				"gust","mist","ash","petals","scream","glare","jet":
					r *= .53+.46*smoothstep(-.04,.19,t)
					lift = .18*sin(5.*s)
			if echo:
				r -= (.21+.13*(j-1))*body
				lift += (.19+.11*sin(5.*s))*(-1. if j>1 else 1.)
			r = clampf(r+minf(.12,.73*t),inner+.035,radius)
			var point := p+dir.rotated(Y,angle+bend)*r+Y*maxf(.14,height+lift*body)
			path.append(point)
		var width := (.59 if wide else .47) if not pair else .39
		if echo:width=.15
		ribbon(path,width*body*(.47+.53*fade),gold if echo else hue,fade*(.84 if echo else 1.))
		if echo:continue
		var at := path[n-2]
		var tangent := at.direction_to(path[n])
		flare(at,tangent,1.18*body,fade*.79)
		for i in 4+quality*2:
			var idx := clampi(1+int((i+.33)*n/(4+quality*2)),1,n-1)
			var a := path[idx]
			var axis := path[idx-1].direction_to(path[idx+1])
			var outward := (a-p).slide(Y).normalized()
			var v := outward*(.15+.29*(i%3))+axis*.53+Y*cos(i*4.)
			var off := a+v*t*(1.91+i%3)-Y*3.26*t*t
			if i%2==0 or glyph in ["antler","chain","sleeve","feather","shackle"]:
				stamp(off,axis if glyph in ["chain","shackle","sleeve"] else v,(.13+.039*(i%3))*body,t*(5.-i),fade)
			else:streak(off,v,.55*fade,.067,gold,fade)
			if quality: sparks.draw_sprite(2,a,0.,1.22*body,.8*body,hue,fade*.275)
		if form in ["gust","mist","ash","petals","scream","glare","jet","punch","bough"]:
			for i in 3+quality*2:
				var axis := dir.rotated(Y,half*(2.*(i+.5)/(3+quality*2)-1.))
				var start := p+Y*(height*.64)+axis*maxf(inner,radius*.19)
				var end := p+axis*radius*(.68+.31*smoothstep(0.,.15,t))+Y*(.55+.36*sin(4.*i))
				var mid := start.lerp(end,.55)+Y*.39
				ribbon(PackedVector3Array([start,mid,end]),.155*body,gold,.83*fade)
				stamp(end,axis,.21*body,t*3.,fade)

func dart(at: Vector3, dir: Vector3, radius: float, form: String):
	var v := dir.normalized()
	var side := Y.cross(v).normalized()
	var r := clampf(radius,.12,.52)
	var span := 2.16 if source==324 else clampf(.89+r*2.55,1.,2.18)
	var wave := 6.9 if form in ["slime","lob","fall","rain"] else 12.
	var width := .15+.74*r
	var bands := 1+int(quality>0)+int(boss and quality==2)
	for j in bands:
		var path := PackedVector3Array()
		for i in 9:
			var u := 1.-float(i)/8.
			var phi := u*5.-clock*wave+j*PI
			var delta := (Y*sin(phi)+side*cos(phi))*u*r*(1. if j else .37)
			path.append(at-v*(span*u-.04)+delta)
		ribbon(path,width if not j else .098,hue if not j else gold,.96 if not j else .81)
	if quality or boss:fletching(at,v,side,r,span)
	flare(at,v,.65+r*1.66,.75)
	stamp(at,v,.24+r*.56,0. if form not in ["lob","slime","reel"] else clock*9.,1.)
	if not quality: return
	for i in 3+quality:
		var u := fposmod(clock*2.7+.39*i,1.)
		var delta := side*sin(i*4.1)+Y*cos(i*3.4)
		var m := at-v*u*span+delta*(.44*r+.22*u)
		streak(m,v,.16+.32*(1.-u),.051,gold,1.-u*u)

func lane(p: Vector3, dir: Vector3, distance: float, width: float, curve: float, t: float, form: String, live: bool):
	var fade := 1. if live else 1.-smoothstep(.085,.37,t)
	var side := Y.cross(dir)
	var silk := form in ["silk","weave","hook","whip","flood","procession","dual","mirror","weep","march"]
	var h := .76*body if form not in ["fault","stamp","root"] else .22
	var count := 1 if quality==0 else (3 if silk or boss or form in ["laser","jet","lance","ray","converge"] else 2)
	var n := 10+quality*4
	for j in count:
		var path := PackedVector3Array()
		for i in n+1:
			var u := float(i)/n
			var phase := u*TAU*1.14-t*10.+j*2.1
			var off := 0. if j==0 else minf(width*.72,.3)*cos(phase)
			var lift := sin(phase)*(.27 if silk else .094)*sin(PI*u)
			if form in ["draw","chop"]:lift+=(.54-u)*1.11
			if form in ["fault","root","weep"]:lift+=.11*sin(u*29.)
			if form in ["lance","stab","stamp","pinch"]:off=0. if j==0 else width*.32
			if form in ["hook","reel","tongue","link"]:lift-=.26*sin(PI*u)
			if form=="draw":off+=width*(u-.5)
			path.append(p+dir*(distance*u)+side*(curve*sin(PI*u)+off)+Y*(h+lift))
		var w := clampf(width*.99,.3,.67) if not j else .127
		ribbon(path,w*body,hue if not j else gold,fade if not j else fade*.86,.47 if live or silk else .86)
		if j: continue
		var tip := path[n]
		flare(tip,dir,1.23*body,fade)
		for i in 4+quality*3:
			var u := fposmod((i+.35)/(4+quality*3)+t*.83,1.)
			var point := path[roundi(n*u)]
			if form in ["hook","reel","link","lance","silk","weave","fault","stamp","draw","procession","weep"]:
				stamp(point,dir if form!="fault" else Y,body*.18,.26*sin(i*4.+t),fade)
			else:
				var diff := Y*sin(i*4.3)+side*cos(i*4.3)
				streak(point+diff*.27,dir,.57*body,.064,gold,fade)
			sparks.draw_sprite(2,point,0.,1.34,.96,hue,.34*fade)

func rush(at: Vector3, dir: Vector3, radius: float, progress: float, form: String):
	var side := Y.cross(dir)
	var r := clampf(radius,.26,1.42)
	var lift := .31 if form in ["ram","roll","slip","leap"] else .62
	var n := 9+3*quality
	var strength := 1.-smoothstep(.82,1.,progress)
	if quality or boss:wakes(at,dir,r,progress,strength)
	var bands := 1 if source in [101,102,109,211] else 2+int(quality>0 or boss)
	for i in bands:
		var x := (1.-2.*i) if i<2 and bands>1 else 0.
		var path := PackedVector3Array()
		for j in n+1:
			var u := 1.-float(j)/n
			var spread := (.52+u*.69)*r
			if form=="cross":spread=(.84-1.92*u)*r
			if form in ["leap","dive","rush"]:spread+=.17*sin(u*5.+clock*6.)
			var height := lift+(.143 if i<2 else .49)*sin(1.92*u)
			if form=="dive":height+=u*u*.84
			if form in ["roll","ram"]:height+=.145*cos(9.*u-clock*8.)
			path.append(at-dir*(u*minf(2.52,.64+progress*8.)-.28)+side*spread*x+Y*height*body)
		ribbon(path,(.19 if i==2 else .39)*body,gold if i==2 else hue,strength)
		if i==2:continue
		flare(path[n-1],dir,.91*body,strength)
		for j in 2+quality:
			var u := fposmod(clock*2.1+.36*j,1.)
			var tip := path[int(n*(1.-u))]+side*x*.19+Y*sin(u*PI)*.29
			stamp(tip,dir,.18*body,4.*u,strength*(1.-u*u))
			streak(tip+Y*.07,dir,.82,.065,gold,strength*(1.-u))

func ring(p: Vector3, axis: Vector3, r: float, half: float, t: float, k: float, form: String):
	if r<.095 or k<.035:return
	var tall := form in ["roots","spike","quake","fault","collapse","bud","geyser","thorn","sun","resonate","stomp"]
	var petals := form in ["lily","bloom","iris","whirl","soul","knell","dirge","chime","veil","oath","rebirth","halo","eclipse","sleep"]
	var lobes := 7 if form in ["bloom","lily","veil"] else (9 if boss else 5)
	var steps := clampi(int(2.*half*r*3.5),16,36+quality*10)
	for j in 2 if (quality or boss) and r>.64 else 1:
		var path := PackedVector3Array()
		for i in steps+1:
			var u := float(i)/steps
			var angle := half*(2.*u-1.)
			var ray := axis.rotated(Y,angle)
			var pulse := sin(angle*lobes+t*6.)
			var rise := .19+.065*pulse
			if j:rise+=.23+.19*pulse if petals else .12
			if tall:rise+=.14*absf(sin(angle*lobes*1.5))
			var rad := r - j*minf(.115,r*.07)
			path.append(p+ray*rad+Y*rise)
		ribbon(path,(.334 if not j else .124)*body,hue if not j else gold,k,.08)
	var count := mini(8+quality*5,ceili(r*4.)+4)
	for i in count:
		var angle := half*(2.*(i+.5)/count-1.)
		var v := axis.rotated(Y,angle)
		var at := p+v*r+Y*.19
		var swing := sin(4.39*i+t*9.)
		var lift := (.45+.26*swing)*body
		var tip := at+Y*lift
		if tall:
			var point := at+Y*(.56+lift)*k
			ink.shard(at-Y*.25,point,.128*body,Color(hue,k))
			ink.taper(at+v*.067,point+v*.067,.083,.005,Color(gold,k))
			stamp(point,Y+v*.39,.17*body,swing*.56,k)
		elif petals or i%2==0:
			stamp(tip,Y+v*.6,(.17+.075*swing)*body,.61*swing+.7*t,k)
		else:
			streak(tip,Y+v*.48,.49*body,.058,gold,k)
		if i%2==0:sparks.draw_sprite(2,at+Y*.11,0.,1.32*body,1.07*body,hue,k*.56)

func burst(p: Vector3, dir: Vector3, r: float, inner: float, opening: float, t: float, form: String):
	var fade := 1.-smoothstep(.134,.465,t)
	var progress := smoothstep(-.03,.247,t)
	var inward := form in ["inhale","gather","mend","bud","wilt","shift","sleep","ward","blink","charm","whirl"]
	var at := p+Y*.34
	var radius := lerpf(maxf(inner+.12,r*.51),r,1.-progress if inward else progress)
	var half := PI-asin(clampf((opening+.12)/maxf(radius,.03),0.,1.)) if opening>0. else PI
	if form!="seal":ring(p,-dir if opening>0. else dir,radius,half,t,fade,form)
	if source==422 and opening>0. and form in ["sleep","eclipse"]:
		# The widened arena can put the outer edge off-screen. Sweep two
		# narrow fans along the inner lip, stopping short of the passage.
		var base := maxf(inner+.28,1.47)
		var border := asin(clampf((opening+.26)/base,0.,1.))
		for j in 13:
			var angle := lerpf(border,TAU-border,j/12.)
			var axis := dir.rotated(Y,angle)
			var ray := minf(r,base+1.44+sin(2.4*j+t*6.)*.54)
			var a := p+axis*base+Y*.18
			var b := p+axis*ray+Y*(.47+.25*sin(t*11.+j))
			var path := PackedVector3Array([a,a.lerp(b,.42)+Y*.38,b])
			ribbon(path,.17 if j%2 else .33,gold if j%2 else hue,fade)
			stamp(b,axis+Y,.28,t*2.,fade)
			if j%2==0:flare(b,axis,.97,fade*.65)
	if inner>0. or opening>0.:
		# Never paint the safe centre, wedges or the bridal procession exit.
		return
	var fall := form in ["pearls","tear","collapse","smash","dot","fall","stamp","geyser","rain","sun","lob","punch","drill","spike","flare","forge","stomp"]
	var rise := form in ["enrage","rebirth","mend","ward","forge","soul","brood","geyser","bud","spike","drill","bloom","sky"]
	var gain := minf(1.7,.53+.31*r)*body
	var response := 1.-smoothstep(.023,.238,t)
	flare(at,dir+Y*.46,gain*1.46,response*.84)
	if (fall or rise) and response>0.:
		var length := (1.38+gain)*(1.-.54*progress)
		for j in 3 if boss or form in ["drill","geyser","spike"] else 1:
			var v := dir.rotated(Y,TAU*j/3.+t*4.)
			var a := at+v*.18*j
			var b := a+Y*length+v*.43*j
			var mid := a.lerp(b,.6)+v*.24
			var coords := PackedVector3Array([a,mid,b]) if rise else PackedVector3Array([b,mid,a])
			ribbon(coords,.47*gain,hue if j==0 else gold,response)
	var count := 6+quality*3+int(boss)*4
	for i in count:
		var phase := i*2.4
		var v := dir.rotated(Y,phase)
		var m := clampf(t/(.28+(i%6)*.039),0.,1.)
		var height := .45+(i%5)*.22
		var tip := at+v*(.12+.83*m*(2.-m))*minf(r,2.9)+Y*(height*(3.5*m-3.26*m*m)*body)
		if inward:tip=at.lerp(tip,1.-progress)
		var axis := v+Y*(1.2-2.3*m)
		if i%2:stamp(tip,axis,(.12+.055*(i%4))*body,5.*m,1.-m*m)
		else:streak(tip,axis,(.57+.15*(i%3))*body*(1.-m),.071,gold,1.-m*m)
	if form=="seal" or form=="stamp":
		for j in 4:
			var a := dir.rotated(Y,PI*.5*j)
			var b := a.cross(Y)
			ink.line(at+(a-b)*r,at+(a+b)*r,.058,Color(gold,fade))
	if form in ["vortex","whirl","enrage","rebirth","sky","soul","knell"]:
		for j in 2:
			var path := PackedVector3Array()
			for i in 19:
				var f := i/18.
				var ray := dir.rotated(Y,f*5.+clock*7.+PI*j)
				path.append(at+Y*1.78*f*body+ray*r*(.37+.49*f))
			ribbon(path,.271*body,gold if j else hue,fade)

