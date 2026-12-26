extends "motion.gd"
## Short-lived visual samples only. The attack clocks, projectiles and
## hit ledgers belong to the existing four rule sets and remain untouched.
const Book = preload("res://forest_skills/book.gd")
const Forest = preload("res://scripts/combat/forest_casts.gd")
const Timing = preload("res://data/forest_actions.gd")
const Kiln = preload("res://scripts/combat/ember/roster.gd")
const Shape = preload("res://scripts/combat/ember/hit_shapes.gd")
const MAX_EVENTS := 48
var pulses: Array[Dictionary] = []
var active := false
var painting := false
var detail := 2

static func forest_key(id: int) -> int:
	return 123 if id==39 else 100+Book.species(id)

static func motion(key: int, move: int) -> String:
	var forms: Array = Profile.ROWS[key][3]
	return forms[clampi(move,0,forms.size()-1)]

func start_tick(dt: float, settings: Dictionary):
	active = true
	detail = Quality.read(settings)
	for i in range(pulses.size()-1,-1,-1):
		var event := pulses[i]
		event.t+=dt
		if event.t>=event.life:pulses.remove_at(i)

func use(key: int, t: float) -> bool:
	if not active or not Profile.ROWS.has(key):return false
	if not painting:
		open_sheet(detail)
		painting=true
	palette(key)
	clock=t
	return true

func emit_track(key: int, mode: String, form: String, at: Vector3, axis: Vector3, reach: float, half := PI, inner := 0., bend := 0., flip := 1.):
	if not Profile.ROWS.has(key) or not at.is_finite():return
	if pulses.size()>=MAX_EVENTS: pulses.pop_front()
	var direction := axis.slide(Y).normalized()
	if direction.is_zero_approx():direction=Z
	pulses.append({"key":key,"mode":mode,"form":form,"p":at,"v":direction,"r":reach,"half":half,
		"inner":inner,"bend":bend,"flip":flip,"t":0.,"life":.47 if mode=="burst" else .37})

func landed(key: int, point: Vector3, axis: Vector3):
	emit_track(key,"hit","",point,axis,0.)

func finish_tick():
	# Resolve only confirmed contacts on the victim. Every other event
	# stays at the sampled attack origin, even when the player rolls away.
	for j in range(pulses.size()-1,-1,-1):
		var e := pulses[j]
		if not use(e.key,e.t):continue
		match e.mode:
			"hit": confirmed(e.p,e.v,e.t)
			"cut": cut(e.p,e.v,e.r,e.half,e.inner,e.t,e.form,e.flip)
			"lane": lane(e.p,e.v,e.r,e.half,e.bend,e.t,e.form,false)
			"burst": burst(e.p,e.v,e.r,e.inner,e.bend,e.t,e.form)
	if painting:close_sheet()
	elif visible:reset()
	active=false
	painting=false

func forest(a: Dictionary, e: Dictionary, prev: float):
	var id: int = a.id
	if id==14 or a.get("blocked",false) or a.broken>=0.:return
	var key := forest_key(id)
	var form := motion(key,id-Book.FIRST[key-100] if id!=39 else 0)
	var u: float = a.t-a.wind
	var v: Vector3 = -a.face if id==23 else a.face
	var p: Vector3 = a.origin
	var q: Vector3 = a.point
	var omen: String = a.get("omen","")
	if omen=="rim":
		if u>=0. and prev<0.:
			for j in 4:
				var edge := Z.rotated(Y,j*PI*.5)
				emit_track(key,"lane","root",p+(edge-Y.cross(edge))*a.boundary,Y.cross(edge),2.*a.boundary,.38)
		return
	if omen=="wolf":
		if u>=0. and prev<0.:emit_track(key,"burst","soul",q,v,1.)
		return
	if u<-.00001:
		if e.rank==2 and u>-.38 and use(key,a.t):
			charge(p if id==57 else e.pos,v,-u,form)
		return
	var first := prev<-.00001
	var reach: float = Timing.SKILLS[id].reach
	if Forest.ARCS.has(id):
		var beat: float = a.get("beat",Timing.SECOND_BITE) if id in [40,42] else 1.1
		var count := 3 if id==42 else (2 if id in [37,40] else 1)
		for j in count:
			if prev<j*beat-.00001 and u>=j*beat-.00001:
				emit_track(key,"cut",form,p,v,reach,deg_to_rad(Forest.ARCS[id]*.5),0.,0.,-1. if j%2 else 1.)
		return
	if Forest.SHOTS.has(id):
		if not a.done and u<a.flight and use(key,u):
			var f := clampf(u/maxf(.001,a.flight),0.,1.)
			var pos: Vector3 = a.start.lerp(a.stop,f)
			var aim: Vector3 = a.stop-a.start
			if id==29:
				pos.y+=6.72*f*(1.-f)
				aim.y+=6.72*(1.-2.*f)
			if id==46:
				pos.y+=.53*absf(sin(3.*PI*f))
				aim.y+=.53*3.*PI*cos(3.*PI*f)*signf(sin(3.*PI*f))
			dart(pos,aim,.37 if id==29 else .21,form)
		if id==29 and prev<a.flight and u>=a.flight:emit_track(key,"burst","lob",q,v,1.6)
		return
	if id in Forest.MOBILE:
		if u<a.flight and use(key,u):
			var face := (q-p).slide(Y).normalized()
			rush(e.pos,face,Forest.WIDTH.get(id,1.25)*.5,u/maxf(.001,a.flight),form)
		if id in [1,4,20,51] and prev<a.flight and u>=a.flight:
			emit_track(key,"burst",form,e.pos,v,{1:1.,4:1.6,20:1.1,51:Timing.POUNCE_RADIUS}[id])
		if id==38:
			var time: float = u-a.flight-1.2
			if time>=0. and time*8.<a.dist and use(key,time):
				rush(q-v*time*8.,-v,1.1,time*8./a.dist,form)
		return
	if id in [16,28,35,47,50,56]:
		var speed := 8. if id==35 else 5.
		if u>=a.flight or not use(key,u):return
		var distance := minf(a.dist,u*speed)
		if omen=="last_wave" and distance<2.2:return
		if id==16:
			dart(p+v*distance+Y*.27,v,.365,form)
			stamp(p+v*distance+Y*.32,Y,.46,.17,1.)
		else:ring(p,v,distance,PI,u,1.-smoothstep(.87,1.,u/a.flight),form)
		return
	if id in [3,55]:
		var back: float = u-a.flight-Timing.CHAIN_PAUSE
		var amount := 1.-clampf(back/maxf(.001,a.flight),0.,1.) if back>0. else smoothstep(0.,a.flight,u)
		if (u<a.flight or (id==55 and back<a.flight)) and amount>.01 and use(key,u):
			lane(p,v,a.dist*amount,.3,0.,u,form,true)
			if id==55:stamp(p.lerp(q,amount)+Y*.83,Y,.45,u*5.,1.)
		return
	if not first:return
	match id:
		25,49:
			var side := Y.cross(v)
			emit_track(key,"lane","link",q-side*Timing.WIRE_HALF,side,Timing.WIRE_HALF*2.,.31)
		26,27,31,57:
			if id==31 and a.done:return
			emit_track(key,"burst",form,q,v,{26:.74,27:1.45,31:1.13,57:Timing.ECHO_RADIUS}[id])
			if id==31 and a.dist>.35:emit_track(key,"lane","link",p,v,a.dist,.24)
		36:
			for d in [-2.4,2.4]:emit_track(key,"lane","root",p+Y.cross(v)*d,v,a.dist,.74)
		_:
			emit_track(key,"burst",form,p,v,reach if reach>0. else 1.52,PI,1.6 if id==32 else 0.)

# The mine can keep an event alive after an actor returns to idle. The
# field passes the shape at its real activation, including delayed volleys.
func mine_release(z: Dictionary):
	if z.tag=="gap":return
	var shape: Dictionary = z.shape
	var key: int = 200+z.serial
	var form := motion(key,z.unit.a.get("k",0))
	match z.mode:
		"static":
			match shape.kind:
				0:
					var style: String = z.tag if z.tag in ["spike","bud","collapse","flare","drill","fall"] else form
					emit_track(key,"burst",style,shape.p,z.unit.face,shape.r,PI,shape.inner)
				1: emit_track(key,"lane",form,shape.p,shape.dir,shape.p.distance_to(shape.q),shape.r)
				2: emit_track(key,"cut",form,shape.p,shape.dir,shape.r,shape.half,shape.inner)
		"body":
			if z.tag in ["snap","bite","fish"]:emit_track(key,"cut","bite",z.unit.p,z.unit.face,1.24,.74)
		"bolt":
			if use(key,0.):flare(shape.p+Y*z.get("lift",.76),shape.dir,.88,.93)

func mine(field, units: Array):
	for u in units:
		if u.rank!=2 or u.dead or u.mode!="action" or not u.a.has("release"):continue
		var left: float = u.a.release-u.age
		var key: int = 200+u.serial
		if left>0. and left<.38 and use(key,u.age):charge(u.p,u.face,left,motion(key,u.a.k))
		if key==223 and u.a.k==6 and left<=0. and use(key,u.age):
			# A vulnerable core opens without dealing area damage.
			var pulse := .5+.5*cos(12.*left)
			var center: Vector3 = u.p+Y*1.14
			flare(center,Y,1.5+pulse,.34+.37*pulse)
			for j in 2:
				var path := PackedVector3Array()
				for i in 19:
					var f := i/18.
					var dir := Z.rotated(Y,f*PI*.91+PI*j+left*1.37)
					path.append(center+dir*(1.81+.36*pulse)+Y*(.32*sin(TAU*f)+.18*pulse))
				ribbon(path,.22+.1*pulse,gold if j else hue,.83)
			for j in 6:
				var dir := Z.rotated(Y,TAU*j/6.+left)
				var at: Vector3 = u.p+dir*(1.73+pulse*.26)+Y*(1.35+.48*sin(j-left*4.))
				stamp(at,Y,.38+pulse*.24,left,.96)
				flare(at,dir,.92,.37+.39*pulse)
	for z in field.list:
		if z.expired or z.tag=="gap" or not z.visible or z.age<0.:continue
		var key: int = 200+z.serial
		if not z.on and not z.has("thrown"):continue
		if not use(key,z.age):continue
		var s: Dictionary = z.shape
		var form := motion(key,z.unit.a.get("k",0))
		if not z.on:
			dart(z.point,s.p-z.from+Y*(4.*z.arc*(1.-2.*z.t)),s.r*.26,form)
			continue
		match z.mode:
			"body":rush(z.point,s.dir,s.r,z.t,form)
			"bolt","reel":dart(z.point if z.mode=="bolt" else z.point+Y*.76,s.dir,s.r,form)
			"extend","turn":
				var start: Vector3 = z.hitbox.p
				var offset: Vector3 = z.point-start
				if offset.length()>.05:lane(start,offset.normalized(),offset.length(),z.hitbox.r,0.,z.age,form,true)
			"ring":ring(s.p,s.dir,z.hitbox.r,PI,z.age,1.-smoothstep(.86,1.,z.t),form)


func fire_wind(e: Dictionary, a: Dictionary):
	if e.rank!=2:return
	var key: int = 300+e.ember_id
	if key==324 and a.n==1:return
	var left: float = a.wind-a.age
	if left<.38 and use(key,a.age):charge(e.pos,a.dir,left,motion(key,a.n-1))

func fire_release(e: Dictionary, a: Dictionary):
	var key: int = 300+e.ember_id
	if key==324 and a.n==1:return
	var form := motion(key,a.n-1)
	var f: Vector3 = a.dir
	match form:
		"blink","kindle","forge","ward","shift","slip","mend","enrage","rebirth":
			emit_track(key,"burst",form,e.pos,f,1.24)
		"stamp":
			emit_track(key,"lane",form,e.pos,f,Shape.BRAND.x,Shape.BRAND.y*.5)
		"fault":
			emit_track(key,"lane",form,e.pos,f,Shape.CRACK.x,Shape.CRACK.y*.5)
			emit_track(key,"burst","smash",e.pos+f*Shape.STAMP_SHIFT,f,Shape.STAMP_R)
		"leap":emit_track(key,"lane",form,a.target-f*Shape.WHALE.x*.5,f,Shape.WHALE.x,Shape.WHALE.y*.5)
		"smash":emit_track(key,"burst",form,a.target,f,Shape.SLAP_R)
		"sky":
			# Maintain both sanctuaries. The pillar stays above the phoenix.
			emit_track(key,"burst","sky",e.pos+Y*1.64,f,1.06)
		"brand","rain","halo","vortex","volley","pursuit","bolt","link","charm","converge","reel","cage":
			if use(key,0.):flare(e.pos+Y*.92+f*.4,f,1.34*body,1.)

func fire_cut(e: Dictionary, aim: Vector3, size: Vector3):
	var key: int = 300+e.ember_id
	var a: Dictionary = e.get("move_data",{})
	var form := motion(key,a.get("n",1)-1)
	if size.y>=359.:form="spin"
	elif key==302 and a.get("n",1)==2:form="bite"
	var rev := -1. if a.get("done",{}).size()%2 else 1.
	emit_track(key,"cut",form,e.pos,aim,size.x,deg_to_rad(size.y*.5),size.z,0.,rev)

func fire_thrust(e: Dictionary, dir: Vector3, size: Vector2):
	var key: int = 300+e.ember_id
	var form := motion(key,e.get("move_data",{}).get("n",1)-1)
	emit_track(key,"lane",form,e.pos,dir,size.x,size.y*.5)

func fire_dash(e: Dictionary, a: Dictionary, size: Vector3):
	var key: int = 300+e.ember_id
	var t: float = a.age-a.wind
	if t<=size.z and not a.get("blocked",false) and use(key,t):
		rush(e.pos,a.dir,size.y,t/size.z,motion(key,a.n-1))

func fire_zone(box: Dictionary, at: Vector3):
	var key: int = 300+int(Kiln.stats(box.key).get("id",0))
	if box.style=="safe":return
	var form: String = {309:"seal",318:"geyser",324:"rain"}.get(key,box.style)
	emit_track(key,"burst",form,at,Z,box.r)

func fire_spiral(at: Vector3, dir: Vector3, t: float, spin: float):
	if not use(324,t):return
	for j in 2:
		var path := PackedVector3Array()
		for i in 19:
			var f := i/18.
			var ray := dir.rotated(Y,(t*6.+f*6.2)*spin+PI*j)
			path.append(at+Y*(.12+1.77*f)+ray*(.27+.61*f))
		ribbon(path,.38 if not j else .25,hue if not j else gold,1.)
		stamp(path[16],path[15].direction_to(path[17]),.36,t*3.,1.)
		flare(path[14],dir,.87,.78)

func fire_shot(b: Dictionary, p: Vector3):
	var key: int = 300+int(Kiln.stats(b.key).get("id",0))
	if use(key,b.at.distance_to(b.from)/maxf(.01,b.speed)):
		dart(p,b.dir,b.width,"reel" if b.mark.begins_with("back") else "bolt")

func fire_ring(w: Dictionary):
	var key: int = 300+int(Kiln.stats(w.key).get("id",0))
	if not use(key,w.r/w.speed):return
	var gap: bool = w.gap!=Vector3.ZERO
	ring(w.at,-w.gap if gap else Z,w.r,PI-acos(Shape.WAVE_COS) if gap else PI,clock,1.,"halo" if key==324 else "wave")

func tether(key: int, start: Vector3, end: Vector3, t: float):
	if start.distance_squared_to(end)<.01 or not use(key,t):return
	lane(start,start.direction_to(end),start.distance_to(end),.26,0.,t,"link",true)

func court(e: Dictionary, v: Dictionary):
	var key: int = 400+e.court_id
	var form := motion(key,e.move_index)
	var p: Vector3 = v.p
	if v.has("span"):
		emit_track(key,"lane",form,p,v.axis,v.reach,v.span,0.,v.get("curve",0.))
	elif v.angle<PI-.001:
		var flip: float = -1. if e.age>e.prepare+.25 else 1.
		emit_track(key,"cut",form,p,v.axis,v.reach,v.angle,v.inner,0.,flip)
	elif form=="cross":
		emit_track(key,"cut",form,p-v.axis*.51,v.axis,v.reach+.4,.78)
	else:
		var gap: float = v.get("opening",1.2 if e.action_code in [2209,2211] else 0.)
		emit_track(key,"burst",form,p,v.axis,v.reach,PI,v.inner,gap)

func court_wind(e: Dictionary):
	if e.rank!=2:return
	var left: float = e.prepare-e.age
	var key: int = 400+e.court_id
	if left>0. and left<.38 and use(key,e.age):
		charge(e.pos,e.face,left,motion(key,e.move_index))

func parade(e: Dictionary, v: Dictionary, t: float):
	if use(400+e.court_id,e.age):rush(v.front,v.axis,v.span,t,"march")

