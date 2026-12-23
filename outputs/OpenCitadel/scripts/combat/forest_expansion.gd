extends "res://scripts/combat/nightmare_boss.gd"
## The new species use IDs 40–57. Keep existing owners, saved IDs, and the
## physics timeline authoritative. Echoes have their own hit/blocked state.

func _prepare(a:Dictionary,e:Dictionary,focus:Vector3)->bool:
	if not super(a,e,focus): return false
	if a.id==55:
		if a.dist<.5 or not dry(a.point) or not continuous(a.origin,a.point): return false
		if not c.clear_line(a.origin+Y*.7,a.point+Y*.7): return false
		a.flight=a.dist/9.
	if a.id==49:
		if not dry(a.point) or not c.clear_line(e.pos+Y*.7,a.point+Y*.4): return false
		for side in [-1.,1.]:
			if not c.clear_line(a.point+Y*.45,a.point+Y*.45+Y.cross(a.face)*side*Timing.WIRE_HALF): return false
	return true

func _spread(a:Dictionary,angle:float):
	var needle:=_echo(a,0.)
	needle.face=a.face.rotated(Y,angle)
	needle.stop=a.start+(a.stop-a.start).rotated(Y,angle)
	needle.point=ground(needle.stop)

func launch(e:Dictionary,id:int,focus:Vector3)->bool:
	if not super(e,id,focus): return false
	if id<40: return true
	var a:=active(e)
	var span:float=maxf(STEP,a.flight)
	var rest:=_recovery(e,id)
	match id:
		40: span=Timing.SECOND_BITE+STEP
		42:
			var rate:=1.4 if e.get("frenzy",false) else 1.
			a.wind/=rate
			e.time=a.wind
			e.cool[id]/=rate
			a.beat=Timing.AXE_BEAT/rate
			span=2.*a.beat+STEP
			rest=maxf(.76,rest)
		45: rest=maxf(.82,rest)
		46:
			for j in [1,2]: _echo(a,Timing.SPARK_BEAT*j)
			span+=Timing.SPARK_BEAT*2.
		48:
			for side in [-1.,1.]: _spread(a,side*.29)
		51:
			a.double_pounce=e.get("awakened",false) and not e.get("repeat_pounce",false)
			e.erase("repeat_pounce")
			if a.double_pounce: rest=.2
		55:
			span=2.*a.flight+Timing.CHAIN_PAUSE
			if e.hp<=e.max_hp*.5:
				var mark:=_echo(a,a.wind+a.flight)
				mark.id=57
				mark.wind=Skills[57].wind
				mark.duration=mark.wind+.51
				mark.origin=a.point
				mark.flight=0.
				mark.dist=0.
		56:
			for j in [1,2]: _echo(a,Timing.KNELL_BEAT*j)
			span+=Timing.KNELL_BEAT*2.
	a.recovery=a.wind+span
	a.finish=a.recovery+rest
	a.duration=a.wind+Timing.THREAD_LIFE+.25 if id==49 else a.finish
	return true

func _release(e:Dictionary,a:Dictionary):
	super(e,a)
	if a.id==43:
		e.frenzy=true
		e.enraged=true
		e.cool[42]=0.
	if a.id==53:
		e.awakened=true
		e.enraged=true
		e.cool[51]=0.

func _combo(e:Dictionary,a:Dictionary,u:float):
	var beat:float=a.get("beat",Timing.SECOND_BITE)
	var slot:=floori((u+EPS)/beat)
	if slot>(1 if a.id==40 else 2) or u-slot*beat>STEP or a.hits.has(slot): return
	var p:=hero.global_position
	var gap:=flat(p-a.origin)
	if gap.length()>Skills[a.id].reach or absf(p.y-a.origin.y)>1.63: return
	if gap.length()>.01 and gap.normalized().dot(a.face)<cos(deg_to_rad(.5*ARCS[a.id])): return
	if c.melee_line(a.origin+Y*.72,p+Y*.72): hit_hero(a,e,slot)

func _chain(e:Dictionary,a:Dictionary,u:float,prev:float):
	var delay:float=a.flight+Timing.CHAIN_PAUSE
	if u>a.flight and u<delay and prev>=a.flight: return
	var back:=u>=delay
	var begin:=delay if back else 0.
	var start:Vector3=a.point if back else a.origin
	var stop:Vector3=a.origin if back else a.point
	var p:=start.lerp(stop,clampf((prev-begin)/a.flight,0.,1.))
	var q:=start.lerp(stop,clampf((u-begin)/a.flight,0.,1.))
	var hero_pos:=hero.global_position
	var nearest:=Geometry3D.get_closest_point_to_segment(flat(hero_pos),flat(p),flat(q))
	if flat(hero_pos).distance_to(nearest)<=.51 and absf(hero_pos.y-ground(nearest).y)<1.48 and c.melee_line(ground(nearest)+Y*.62,hero_pos+Y*.64):
		hit_hero(a,e,int(back))
	if u>=delay+a.flight: a.done=true

func resolve(e:Dictionary,a:Dictionary,u:float,prev:float):
	if a.id<40:
		super(e,a,u,prev)
		return
	if a.done or a.broken>=0.: return
	match a.id:
		40,42: _combo(e,a,u)
		43,53: a.done=true
		49:
			var p:=hero.global_position
			var offset:=flat(p-a.point)
			if u>=Timing.THREAD_LIFE:
				a.done=true
			elif absf(offset.dot(a.face))<.24 and absf(offset.dot(Y.cross(a.face)))<=Timing.WIRE_HALF and absf(p.y-world.ground(p))<.42:
				hit_hero(a,e)
		51:
			super(e,a,u,prev)
			if a.done and a.get("double_pounce",false) and e.cast==a.uid:
				e.repeat_pounce=true
				e.cool[51]=0.
		55: _chain(e,a,u,prev)
		57:
			var p:=hero.global_position
			if u<=STEP and flat(p-a.point).length()<=Timing.ECHO_RADIUS and absf(p.y-a.point.y)<1.55 and c.melee_line(a.point+Y*.4,p+Y*.6):
				hit_hero(a,e)
			if u>STEP: a.done=true
		_: super(e,a,u,prev)
