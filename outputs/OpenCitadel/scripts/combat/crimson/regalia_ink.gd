extends RefCounted
## The shared Compatibility effects mesh is rebuilt in simulation time. No gameplay RNG.
const U=Vector3.UP
const RED=Color("ff3151")
const ROSE=Color("ff8a83")
const GOLD=Color("ffcd67")
const IVORY=Color("fff3c4")
const DARK=Color("351430")
const JADE=Color("50f9de")
const INDIGO=Color("383471")
const PINK=Color("fa82e4")
var marks:Array=[]
var right:Vector3=Vector3(1.,0.,1.).normalized()
var up:Vector3=U

# Shift only artwork toward the viewing plane. Damage, line of sight and world
# occlusion still use the actual body, including on steeply tilted cameras.
func surface(c,e:Dictionary)->Vector3:
	var spec:Dictionary=c.Stats.stats(e.kind)
	var scale:float=c.Stats.visual_scale(e.kind)
	var face:=right.cross(up)
	var depth:=float(spec.r)*scale*1.32+.38
	return e.pos+U*(e.lift+float(spec.h)*scale*.53)+face*depth

func flash(kind:String,at:Vector3,t:float,other:=Vector3.ZERO):
	marks.append({"kind":kind,"p":at,"when":t,"other":other})

func _stroke(f,a:Vector3,b:Vector3,w:float,col:Color):
	var side:Vector3=(b-a).cross(right.cross(up)).normalized()*w
	f.quad(a-side,a+side,b+side,b-side,col)

func _gem(f,p:Vector3,u:Vector3,v:Vector3,color:Color):
	f.quad(p-u,p+v,p+u,p-v,color)

func _iris(f,p:Vector3,r:float):
	_gem(f,p,right*r*1.2,up*r*.84,DARK)
	_gem(f,p,right*r,up*r*.61,PINK)
	_gem(f,p,right*r*.7,up*r*.42,IVORY)
	_gem(f,p,right*r*.26,up*r*.49,DARK)
	_gem(f,p+up*r*.2-right*r*.23,right*r*.12,up*r*.12,Color.WHITE)

func _sigil(f,p:Vector3,n:int,r:float):
	var u:=right*r
	var v:=up*r
	_gem(f,p,u,v,Color(DARK,.88))
	var last:=p+u
	for point in [p+v,p-u,p-v,p+u]:
		_stroke(f,last,point,r*.063,RED)
		last=point
	_stroke(f,p-v*.57,p+v*.58,r*.068,GOLD)
	_stroke(f,p-u*.45+v*.14,p+u*.45+v*.14,r*.067,IVORY)
	_stroke(f,p-u*.32-v*.2,p+u*.32-v*.2,r*.059,ROSE)
	for i in n:
		_gem(f,p+u*(i-2)*.43-v*1.22,u*.155,v*.2,GOLD)

# Ribbed swept crescents. Water blades rise vertically, the wider moon sweeps horizontally.
func wave(f,kind:String,at:Vector3,dir:Vector3,fade:float,length:float):
	if kind=="shade":
		shade(f,at,dir,.5+length*.087,false)
		for j in [-1,1]:
			var tip:Vector3=at+dir*.41+dir.cross(U)*j*.32
			f.beam(tip,tip-dir*minf(length,1.42),.043,Color(JADE,fade*.7))
		return
	var water:=kind=="river"
	var side:=dir.cross(U)
	var axis:=U*.70+side*.34 if water else side*1.15+U*.27
	var span:=.51 if water else .92
	var head:=at+dir*.12
	# Trace a second narrow edge behind the front to keep the cut legible against red leaves.
	for k in 2:
		var x:=(-.61 if k==0 else .61)
		var a:=head+axis*x-dir*(span*x*x+.19)
		var tail:=a-dir*minf(length,.73 if water else 1.1)
		f.quad(a-axis*.059,a+axis*.059,tail,tail,Color(ROSE if k else IVORY,.86*fade))
	for lane in 3:
		var last:=Vector3.ZERO
		var back:=Vector3.ZERO
		for i in 15:
			var x:=i/7.-1.
			var wash:=1.-x*x
			var bend:=axis*x-dir*(span*x*x)
			var a:=head+bend-dir*(lane*.104*wash)
			var b:=a-dir*((.11 if lane<2 else .4)*wash)
			if i:
				var color:Color=[Color("fff9d2") if water else Color("fff1cc"),Color("ff3855"),Color("db1143")][lane]
				f.quad(last,a,b,back,Color(color,fade*(.95 if lane<2 else .56)))
			last=a
			back=b
	for j in 9:
		var x:=sin(j*4.83+length*1.32)
		var pos:=at+axis*x-dir*(span*x*x+fposmod(.31*j+length,1.2))
		_gem(f,pos,dir*.11,up*.036,Color(GOLD if j%2 else ROSE,fade*.9))

func shade(f,at:Vector3,dir:Vector3,time:float,red:bool):
	var alpha:=clampf((.86-time)*4.,0.,1.)
	var color:=Color(RED if red else JADE,alpha*.82)
	var dark:=Color(DARK if red else INDIGO,alpha*.77)
	var p:=at+U*(.09*sin(time*7.))+right.cross(up)*.84
	var side:=dir.cross(U)
	# Hood, glowing eyes, flared sleeves and a dissolving train.
	for i in 10:
		var a:=dir.rotated(U,i*TAU/10.)
		var b:=dir.rotated(U,(i+1)*TAU/10.)
		f.quad(p+a*.29+U*.31,p+b*.29+U*.31,p+U*.79-dir*.12,p+U*.79-dir*.12,dark)
		f.quad(p+a*.25+U*.22,p+b*.25+U*.22,p+b*.4-U*.39-dir*.24,p+a*.4-U*.39-dir*.24,dark)
		f.quad(p+a*.36-U*.3,p+b*.36-U*.3,p+b*.25-U*.65-dir*.6,p+a*.25-U*.65-dir*.6,Color(color,alpha*.42))
	for signum in [-1,1]:
		var off:Vector3=side*signum
		var tip:Vector3=p+off*.52-dir*.25
		f.quad(p+U*.25,tip+U*.14,tip-dir*.46-U*.13,p-U*.17,color)
		_gem(f,p+off*.11+U*.436+dir*.235,right*.07,up*.035,Color(IVORY,alpha))
		_stroke(f,p+off*.2+U*.24,p-U*.07,.031,color)
	f.arc(p+U*.31,.32,.045,color)

func cord(f,a:Vector3,b:Vector3,t:float):
	for strand in [-1.,1.]:
		var prev:=a
		for i in range(1,17):
			var x:=i/16.
			var p:Vector3=a.lerp(b,x)+U*(sin(x*PI)*(.24*sin(t*5.)-.04)+strand*.077*sin(x*PI*5.+t*5.))
			_stroke(f,prev,p,.025 if strand<0. else .016,RED if strand<0. else ROSE)
			prev=p
	for i in 3:
		var x:=fposmod(i*.333+t*.7,1.)
		var p:=a.lerp(b,x)+U*sin(x*PI)*(.24*sin(t*5.)-.04)
		_gem(f,p,right*.055,up*.09,GOLD)

func _knot(f,p:Vector3,r:float):
	for j in 4:
		var a:=right*cos(j*PI*.5)+up*sin(j*PI*.5)
		var b:=right*cos(j*PI*.5+PI*.5)+up*sin(j*PI*.5+PI*.5)
		_gem(f,p+a*r*.64,a*r*.68,b*r*.42,RED)
		_gem(f,p+a*r*.64,a*r*.38,b*r*.21,DARK)
	_gem(f,p,right*r*.35,up*r*.35,GOLD)

func _flare(f,m:Dictionary,t:float):
	var age:float=t-m.when
	var p:Vector3=m.p
	var fader:=clampf(1.-age*2.25,0.,1.)
	if m.kind=="double":
		shade(f,p,m.other,age,true)
		for j in 10:
			var dir:=Vector3.RIGHT.rotated(U,j*.63+age*2.)
			var q:=p+dir*(.43+age)+U*(sin(j*3.7)+age*.8)
			_gem(f,q,dir.cross(U)*.088,up*.165,Color(ROSE if j%2 else RED,1.-age))
		return
	if age>.44:return
	var r:=.15+.6*sin(age*6.)
	match m.kind:
		"snap":
			var mid:Vector3=p.lerp(m.other,.5)
			for end in [p,m.other]:
				_stroke(f,end,mid.lerp(end,1.-fader)+up*age,.035*fader,RED)
			_knot(f,mid,r*fader)
		"knot":_knot(f,p,r*fader)
		"envoys":
			for j in 2:
				var prev:=p
				for i in 13:
					var a:=age*11.+j*PI+i*.21
					var q:=p+(right*cos(a)+up*sin(a))*r
					var col:=Color(IVORY if j else Color("483769"),fader)
					if i>0:_stroke(f,prev,q,.01*i,col)
					if i==12:_gem(f,q,right*.064,up*.064,DARK if j else IVORY)
					prev=q
		"break":
			_sigil(f,p,0,r*fader*1.7)
			for i in 8:
				var s:=right*cos(i*.785)+up*sin(i*.785)
				_stroke(f,p+s*age*4.,p+s*age*6.,.035*fader,RED)
		"stamp":_sigil(f,p,0,r*fader*.73)
		"flower":_iris(f,p,r*fader)
		"ready":f.arc(p,.7+age,.055,Color(ROSE,fader),Vector3.BACK,2.85)

func draw(c,weapon:Dictionary):
	if marks.is_empty() and not c.run.blood_moon() and not c.d.gear.get("ring",{}).get("yin",false) \
			and weapon.get("id") not in ["fate_brush","moon_blade"] and c.d.gear.get("neck",{}).get("id")!="lotus_heart":return
	var f=c.fx
	var t:float=c.d.elapsed
	var cam=c.get_viewport().get_camera_3d()
	if cam:
		right=cam.global_basis.x
		up=cam.global_basis.y
	for i in range(marks.size()-1,-1,-1):
		var m:Dictionary=marks[i]
		if t-m.when>.87:marks.remove_at(i)
		else:_flare(f,m,t)
	var p:Vector3=c.player.position
	if c.run.blood_moon():
		var remain:float=c.d.gear.head.moon_end-t
		var a:=clampf(remain*3.,0.,1.)
		for i in 2:
			var dir:=Vector3.RIGHT.rotated(U,t*2.+PI*i)
			f.arc(p+U*.18,.70,.064,Color(RED,a*.81),dir,1.18)
			f.arc(p+U*.2,.68,.026,Color(GOLD,a*.86),dir,1.04)
		for i in 7:
			var x:=fposmod(i*.143+t*.84,1.)
			var q:=p+Vector3.RIGHT.rotated(U,t+i*2.41)*.51+U*(x*1.97)
			_gem(f,q,right*.049,up*.102,Color(ROSE if i%2 else GOLD,a*sin(x*PI)))
		var top:=p+U*2.52+right.cross(up)*.26
		for i in 10:
			var x:=i*.2-1.
			var y:=x+.2
			var b:=right*.28
			var h:=up*.31
			f.quad(top+b*x+h*x*x,top+b*y+h*y*y,top+b*y+h*(.48+.52*y*y),top+b*x+h*(.48+.52*x*x),Color(RED,a))
	if c.d.gear.get("ring",{}).get("yin",false):
		for i in 2:
			var q:=p+Vector3.RIGHT.rotated(U,t*3.+PI*i)*.59+U*.83
			_gem(f,q,right*.085,up*.102,IVORY if i else INDIGO)
			_gem(f,q,right*.037,up*.053,DARK if i else IVORY)
	if weapon.get("id")=="moon_blade" and weapon.get("cuts",0)==5:
		f.arc(p+U*.38,.61,.073,ROSE,c.d.face,1.11)
	var lotus:Dictionary=c.d.gear.get("neck",{})
	var focus:String=lotus.get("focus","") if lotus.get("id")=="lotus_heart" and lotus.get("until",0.)>t else ""
	var brush:bool=weapon.get("id")=="fate_brush"
	if not brush and focus=="":return
	for e in c.near:
		if e.dead or not c.world.visible_at(e.pos):continue
		var q:=surface(c,e)
		if brush and e.get("ink_uid","")==weapon.uid:
			_sigil(f,q-right*.35+up*.064,e.seals,.31)
		if e.id==focus:
			for i in lotus.count_hits:
				_iris(f,q+right*(-.48+i*.30)+up*(.32+sin(PI*i*.25)*.15),.146)
