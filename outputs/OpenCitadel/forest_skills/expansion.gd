extends RefCounted
## Times are sampled from the saved cast. Positive Z follows the locked aim.
const Times=preload("res://data/forest_actions.gd")
const UP=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const O=Vector3.ZERO
const SUN=Color("ffd044")
const GREEN=Color("8fee57")
const SILVER=Color("e6f5fb")
const RUST=Color("f77337")
const PURPLE=Color("cc75ff")
const CYAN=Color("64faf4")
const RED=Color("fa4638")
const IRON=Color("493847")

func _blade(f,reach:float,angle:float,colour:Color,elapsed:float,side:float,point:Vector3):
	if elapsed<0. and not f.telegraphs: return
	var t:=clampf((elapsed+.06)/.25,0.,1.)
	if elapsed<0.:
		f.star(point,.095+.13*f.w,colour)
		f.glow(point,.28+.18*f.w,Color(colour,.53))
	if elapsed<-.06 or elapsed>.24: return
	var theta:=deg_to_rad(angle)
	for k in 9:
		var a:=maxf(0.,t-.57+k*.063)
		var b:=minf(1.,a+.064)
		if a==0. or a>=1.: continue
		var r:float=reach*(.91+.09*sin(a*PI))
		var p:Vector3=UP*(.42+.38*(1.-a))+f.dir(side*theta*(a-.5))*r
		var q:Vector3=UP*(.42+.38*(1.-b))+f.dir(side*theta*(b-.5))*r
		f.quad(p,q,q*.76,p*.76,Color(colour,.13+.062*k))
		f.line(p,q,.069,colour.lightened(.58))
	f.burst(Z*reach*.72+UP*.53,elapsed,.24,.55,colour,7)

func _bolt(f,col:Color):
	if f.u<0.:
		var source:Vector3=f.anchor("head",f.muzzle)
		if f.id==41: source=f.anchor("second_head",source)
		if f.id==48: source=f.anchor("weapon_socket",source)
		f.glow(source+Z*.28,.26+.28*f.w,Color(col,.57))
		f.star(f.muzzle,.10+.13*f.w,col)
		return
	var q:=clampf(f.u/maxf(.001,f.flight),0.,1.)
	var at:Vector3=f.muzzle.lerp(f.aim,q)
	if f.id==46 and not f.hit: at.y+=.53*absf(sin(q*3.*PI))
	if f.u>=f.flight:
		f.burst(f.aim,f.u-f.flight,.26,.66,col,10)
		return
	if f.id==48:
		var v:Vector3=(f.aim-f.muzzle).normalized()
		f.shard(at-v*.29,at+v*.14,.056,SILVER)
		f.taper(at-v*.29,at-v*.97+X*.045*sin(f.t*42.),.06,.01,RED)
	else:
		f.orb(at,.162,col)
		f.glow(at,.39,Color(col,.66))
		f.star(at,.23,SILVER)
		for j in 3:
			var v:Vector3=f.dir(j*TAU/3.+f.t*8.)
			var p:=at+v*.25
			if f.id==46:
				f.line(at,p+UP*.14,.038,SILVER)
				f.line(p+UP*.14,p+v*.21,.038,col)
			else: f.orb(p-Z*.29,.058,GREEN)

func _wave(f,col:Color):
	var r:float=f.end.z
	if f.u<0.:
		if f.id==47:
			var tip:Vector3=f.rest("crystal",Vector3(-.114,1.03,-.775))
			f.star(tip,.26+.22*f.w,SUN)
			f.glow(tip,.57,Color(SUN,.88))
		else:
			f.warn(O,r,f.w,col,360.,0.,maxf(0.,r-.21))
			f.glow(f.anchor("head",UP*1.5),.74,Color(col,.53))
		f.ring(UP*.06,.3+f.w*.94,.075,col)
		return
	if f.u>f.flight+.22: return
	var wave:=minf(r,5.*f.u)
	f.ring(UP*.05,wave,.23,Color(col,.74))
	f.ring(UP*.17,wave,.076,SILVER)
	for j in f.count(24):
		var mid:Vector3=f.dir(j*TAU/f.count(24))
		var at:Vector3=f.floor_at(mid*wave)
		var top:=at+UP*(.29+.23*sin(1.92*j+f.t*22.))
		if f.id==50: f.shard(at-mid*.3,top,.138,PURPLE)
		elif f.id==47:
			f.line(at+UP*.09,top,.055,SUN)
			f.line(top,at+UP*.11+X*.12,.04,SILVER)
		else: f.star(top,.103,CYAN)

func _thread(f):
	if f.u>Times.THREAD_LIFE: return
	var post:=Times.WIRE_HALF
	var tension:=smoothstep(-.52,0.,f.u)
	var last:Vector3
	for j in 17:
		var x:float=post*(j/8.-1.)
		var p:Vector3=f.floor_at(f.end+X*x)
		if j==0 or j==16:
			f.shard(p,p+UP*(.33+.43*tension),.113,Color("bd804a"))
			f.star(p+UP*.45,.143,RED)
		p+=UP*(.07+.256*tension+.026*sin(27.*f.t+.82*j))
		if j>0:
			f.line(last,p,.094,IRON)
			f.line(last+UP*.03,p+UP*.03,.06,RED)
		last=p

func _clapper(f):
	var hand:Vector3=f.anchor("weapon_socket",UP*1.18)
	if f.u<0.:
		f.lane(f.end*.5,1.02,f.end.z,f.w,CYAN)
		f.glow(hand,.42,CYAN)
		return
	var back:float=f.u-f.flight-Times.CHAIN_PAUSE
	var fraction:=clampf((f.u if back<0. else f.flight-back)/maxf(.01,f.flight),0.,1.)
	if back>f.flight: return
	var p:Vector3=f.floor_at(f.end*fraction+UP*.62)
	f.line(hand,p,.094,IRON)
	for j in range(1,14):
		f.orb(hand.lerp(p,j/14.),.069,Color("cca96a") if j%2==0 else IRON)
	f.orb(p,.365,Color("a86325"))
	f.ring(p*Vector3(1,0,1)+UP*.085,.51,.067,CYAN)
	f.star(p+UP*.31,.216,SILVER)
	f.burst(f.floor_at(f.end),f.u-f.flight,.34,.91,CYAN)

func draw(f):
	match f.id:
		40,42:
			var snake:bool=f.id==40
			var beat:float=Times.SECOND_BITE if snake else f.beat
			var slot:=clampi(floori((f.u+.14)/beat),0,1 if snake else 2)
			var point:Vector3=f.anchor((["head","second_head"] if snake else ["weapon_socket","offhand_socket"])[slot%2],UP)
			_blade(f,2.1,115. if snake else 120.,(GREEN if slot==0 else PURPLE) if snake else RUST,f.u-beat*slot,1. if slot%2==0 else -1.,point)
		41,46,48: _bolt(f,GREEN if f.id==41 else SUN if f.id==46 else RED)
		43,53:
			var col:=PURPLE if f.id==53 else RED
			var high:float=2.24 if f.id==53 else .79
			var center:Vector3=f.pos+UP*high
			f.glow(center,1.1*f.w,Color(col,.8))
			f.ring(f.pos+UP*.09,.52+f.w*.93,.106,col)
			f.burst(center,f.u,.55,high*.88,col,24)
			for j in 9:
				var p:Vector3=center+f.dir(j*TAU/9.+f.t*3.)*(.64+.23*sin(f.t*4.+j))
				f.shard(p-UP*.37,p+UP*.21,.086,col)
		44:
			_blade(f,2.55,118.,SUN,f.u,1.,f.anchor("head",UP))
			for j in 11:
				var v:Vector3=f.dir(j*2.4)
				f.leaf(v*(.57+f.w*.41)+UP*(.24+f.w*.53+.16*sin(f.t*13.+j)),v+UP*.7,.41,RUST if j%2 else SUN)
		45:
			if f.u<0.:
				for j in [-1.,1.]: f.star(f.anchor("claw.L" if j>0 else "claw.R",UP),.19,SUN)
			else:
				for j in [-1.,1.]:
					var a:Vector3=f.pos+UP*.58
					f.taper(a+X*j*.63+UP*.49-Z*.35,a-X*j*.58-UP*.39+Z*.32,.16,.021,SUN)
				f.burst(f.pos,f.u-f.flight,.29,.76,RUST)
		47,50,56: _wave(f,SUN if f.id==47 else PURPLE if f.id==50 else CYAN)
		49: _thread(f)
		51,57:
			var mark:bool=f.id==57
			var col:=CYAN if mark else PURPLE
			var radius:=Times.ECHO_RADIUS if mark else Times.POUNCE_RADIUS
			var pos:Vector3=O if mark else f.end
			if f.u<f.flight and not f.telegraphs: return
			if f.u<f.flight: f.warn(pos,radius,f.w,col)
			else: f.burst(f.floor_at(pos),f.u-f.flight,.41,radius,col,23)
			f.ring(pos+UP*.082,radius,.083,col)
			if mark: f.star(UP*.22,.44+.16*sin(f.t*11.),CYAN)
		52:
			if f.u<0.: f.warn(O,3.25,f.w,PURPLE)
			else:
				f.ring(UP*.25,minf(3.25,.54+12.*f.u),.21,PURPLE)
				f.burst(UP*1.2,f.u,.42,3.25,SILVER,21)
		54:
			if f.u<0.: f.warn(O,3.15,f.w,CYAN,155.)
			_blade(f,3.15,155.,CYAN,f.u,-1.,f.anchor("weapon_socket",UP))
		55: _clapper(f)
