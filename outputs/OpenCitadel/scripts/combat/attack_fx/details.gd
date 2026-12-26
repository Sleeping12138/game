extends "brush.gd"
## Additional geometry attached to characteristic weapons and body parts.
## These use the same world-space basis as the primary cut or projectile.
func teeth(center: Vector3, side: Vector3, forward: Vector3, t: float, k: float):
	var gap := .54*(1.-smoothstep(.0,.09,t))+.07
	for sign_y: float in [-1.,1.]:
		var edge := PackedVector3Array()
		for i in 13:
			var s := (i/6.-1.)
			var point := center+Y*sign_y*(gap+.22*(1.-s*s))+side*.64*s+forward*(.24-.31*s*s)
			edge.append(point)
			if i%2==0 and i>0 and i<12:
				var h := .34 if i in [2,10] else .17
				ink.tri(point+side*.105,point-side*.105,point-Y*h*sign_y+forward*.13,Color(gold,k))
		ribbon(edge,.29,hue,k)
		flare(edge[3],side,.54,k*.6)

func crest(p: Vector3, f: Vector3, r: float, arc: float, t: float, fade: float, form: String):
	if not quality:return
	var side := Y.cross(f)
	match source:
		104,112,116,123,209,302,304,322:
			if form in ["pinch","bite","beak"]:
				var midpoint := p+f*(r*.83)+Y*(1.19 if source in [304,322] else .74)
				teeth(midpoint,side,f,t,fade)
		105,117,207:
			for i in 5+quality:
				var dir := f.rotated(Y,arc*(1.8*i/(4.+quality)-.9))
				var a := p+dir*(r*.88)+Y*.16
				var v := dir*(.65+.69*sin(i))+Y*(1.36+.76*(i%3))
				var b := a+v*t-Y*t*t*6.
				streak(b,v-Y*t*11.,.42*fade,.059,gold,fade)
				if source==207:ink.shard(b-dir*.09,b+dir*.11,.084,Color(hue.darkened(.28),fade))
		103,214,411:
			# Spores, gas and ash lift at different rates within the cone.
			for i in 7+quality*3:
				var dir := f.rotated(Y,arc*sin(i*2.4)*.91)
				var pos := p+dir*r*(.22+.68*minf(1.,t*3.4+.22*(i%3)))+Y*(.21+.18*(i%4)+t*1.88)
				stamp(pos,Y,.147+.033*(i%4),t*6.,fade)
				sparks.draw_sprite(2,pos,0.,.89,.69,gold,.33*fade)
		108,111,115:
			for i in 4+int(boss)*3:
				var dir := f.rotated(Y,arc*sin(i*2.4)*.96)
				var root := p+dir*r*.81+Y*.42
				var up := Y*(.59+t*2.+.19*(i%3))
				var tip := root+up+dir*r*.16
				ink.taper(root,tip,.094,.014,Color(hue,fade))
				if source==115:
					for j in [-1.,1.]:
						var fork: Vector3 = Y.cross(dir)*j*.23
						var off := root.lerp(tip,.54)+fork
						ink.taper(root.lerp(tip,.31),off,.056,.034,Color(gold,fade))
						ink.taper(off,off+up*.36,.035,.007,Color(gold,fade))
					sparks.draw_sprite(1,tip,.6,.49,.51,gold,fade)
		122,319:
			# Each link sits on the sweep radius. Alternate the link plane.
			var n := 11 if source==122 else 22
			for j in n:
				var d := f.rotated(Y,arc*(2.*j/n-1.)+t*2.)
				stamp(p+d*r*.89+Y*(1.21-.53*j/n),Y.cross(d),.27,.38 if j%2 else -.18,fade)
		311,410:
			for sign_x: float in [-1.,1.]:
				var path := PackedVector3Array()
				for i in 18:
					var u := i/17.
					var ray := f.rotated(Y,sign_x*arc*(u-.08)*(.9 if source==410 else 1.)+t*2.)
					var a := p+ray*r*(.81+.15*u)+Y*(.86+.57*sin(6.2*u+sign_x+t*8.))
					path.append(a)
					if source==410 and i>0:
						var b := path[i-1]
						ink.quad(b,a,a-Y*.26,b-Y*.26,Color(hue,fade*.61))
				ribbon(path,.19,gold,fade)
		313,417:
			for sign_x: float in [-1.,1.]:
				var root := p+f*r*.68+Y*(.44+.18*sign_x)
				var tip := p+f*r*.83+side*sign_x*.73+Y*1.52
				for i in 6:
					var point := root.lerp(tip,i/6.)
					ink.line(point-side*.085,point+side*.085,.026,Color(gold,fade))

func fletching(at: Vector3, dir: Vector3, side: Vector3, scale0: float, length0: float):
	match source:
		104,120:
			for j in 4:
				var ray := (side*cos(j*PI*.5+clock*4.)+Y*sin(j*PI*.5+clock*4.))*.24
				ink.taper(at,at-dir*length0+ray,.034,.006,Color(gold,.84))
		106,312,320:
			var end := at-dir*length0*.89
			ink.line(at,end,.057,Color(gold,.96))
			for sign_x: float in [-1.,1.]:
				ink.tri(end,end+dir*.44,end+side*sign_x*.15-dir*.22,hue)
		119:
			for sign_x: float in [-1.,1.]:
				var last := at
				for i in 6:
					var offset := side*sign_x*sin(i*3.6+clock*22.)+Y*cos(i*2.67)
					var cur := at-dir*.24*i+offset*.21
					ink.line(last,cur,.037,gold)
					last=cur
		213,221,223:
			var tip := at+dir*.35
			ink.shard(at-dir*.73,tip,.18,hue)
			for sign_x: float in [-1.,1.]:
				var ray := side*sign_x*.16+Y*.1
				ink.tri(tip,at+ray,at-dir*.84,Color(gold,.83))
				ink.shard(at-dir*.93+2.*ray,at-dir*.44+ray,.067,hue)
		110,114,324:
			var n := 5 if source==324 else 3
			for i in n:
				var root := at-dir*(.2+.15*i)
				for sign_x: float in [-1.,1.]:
					var fin := side*sign_x*(.19+scale0*.44)+Y*.17*sin(i+clock*11.)
					var tip := root-dir*(.4+.1*sin(i))+fin
					ink.tri(root,root-dir*.23,tip,hue if i%2 else gold)
					ink.taper(root,tip,.038,.004,Color(gold,.88))
			streak(at-dir*.67,dir,1.52,.058,gold,.95)
		301,303,321:
			for i in 3:
				var angle := i*TAU/3.+clock*12.
				stamp(at+scale0*(side*cos(angle)+Y*sin(angle)),dir,.19,angle*.5,1.)

func wakes(p: Vector3, f: Vector3, r: float, t: float, k: float):
	var side := Y.cross(f)
	var h := smoothstep(0.,.37,t)
	match source:
		101,102,211:
			for j in 5+2*quality:
				var u := fposmod(clock*2.39+j*.38,1.)
				var at := p+side*sin(3.71*j)*(.3+u*.37)-f*(.23+u*1.4)+Y*(.41+.61*sin(u*PI+j*.6))
				stamp(at,Y,.32-.18*u,u*3.,k*(1.-u*u))
		109,118:
			var tip := p+Y*.55+f*.78
			flare(tip,f,1.2,k)
			for i in [-1.,1.]:
				var diff: Vector3 = side*i*.77
				ink.tri(tip,p+diff+Y*.67-f*.65,p+Y*.56+diff*.65-f*.51,Color(gold,.81*k))
				if source==118:ink.taper(tip+diff-Y*.4,tip-diff+Y*.7,.142,.009,Color(hue,k))
		111,115,210,216,305:
			for j in 7+quality:
				var u := fposmod(clock*2.94+.618*j,1.)
				var sign_x := 1. if j%2 else -1.
				var at := p+side*sign_x*(r*.66+.44*u)-f*(.19+u*1.86)+Y*(.11+.46*sin(PI*u))
				stamp(at,Y,.166+.091*u,u*4.,k)
				streak(at,f-Y*.28,.6,.064,gold,k)
		202,110,324:
			# The wing tips leave a longer wake than the body. Match the
			# height of the bird instead of burying this under its torso.
			var wingspan := 2.18 if boss else .84
			for sign_x: float in [-1.,1.]:
				for j in 3 if boss else 2:
					var path := PackedVector3Array()
					for i in 14:
						var u := float(i)/13.
						var point := p+side*sign_x*wingspan*(.52+.46*sqrt(u)-.14*j)-f*(u*(2.72+h)-.31)
						path.append(point+Y*(1.16+.88*u+.3*sin(3.*u)-j*.21)*body)
					ribbon(path,.47 if j==0 else .21,gold if j==1 else hue,k)
					if not j:
						for i in 4:stamp(path[i*3+2],f,.29*body,sign_x*.65,k)
						flare(path[3],f,1.23*body,k)

