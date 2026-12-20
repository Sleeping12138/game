extends "res://scripts/combat/forest_casts.gd"
## Decision loop. The world gives us an active set, the saved cast list ticks
## separately so a web, egg or blessing can outlast the next decision.
const LEASH=16.
const CONTROL=[3,7,25]

func _ready_skill(e:Dictionary,id:int)->bool:
	if e.cool.get(id,0.)>EPS: return false
	if id==7 and (has_cast(25) or has_cast(6)): return false
	if id==6 and has_cast(7): return false
	if id in CONTROL:
		if s.pull>0.: return false
		for a in s.casts:
			if a.id in CONTROL and a.broken<0. and not a.done and (a.t<a.wind+a.flight or a.id==id): return false
	if id in [13,20] and s.rush_kind!=id:
		if absf(s.rush_at-(d.elapsed+Skills[id].wind+TRAVEL[id]))<1.: return false
	return true

func _has_young(e:Dictionary)->bool:
	for child in d.enemies.values():
		if not child.dead and child.owner==e.id: return true
	return false

func choose(e:Dictionary,gap:float)->Array:
	var options:=[]
	match e.kind:
		"moss_slime":
			if not e.used_once and e.hp<=e.max_hp*.5: options.append(2)
			if gap>=1. and gap<=3.: options.append(1)
		"fen_frog":
			if gap>=2. and gap<=5.5: options.append(3)
			if gap<=2.4 and e.after_tongue<=EPS: options.append(4)
		"toxic_mushroom":
			if not e.used_once and e.hp<e.max_hp*.4 and gap<=2.5: options.append(6)
			if gap<=2.6: options.append(5)
		"venom_spider":
			if gap>=2. and gap<=5.: options.append(7)
			if gap<=1.55 and e.after_silk<=EPS: options.append(8)
		"goblin_guard":
			if gap<=1.8: options.append(9)
			if gap>=2. and gap<=4.: options.append(10)
		"goblin_archer":
			if gap>=3. and gap<=9.: options.append(11)
			if gap<=2.5: options.append(12)
		"forest_wolf":
			if gap>=2. and gap<=5.: options.append(13)
			if gap<=1.9:
				var behind:bool=e.face.dot(flat(hero.global_position-e.pos))<0.
				if e.follow!=14 or behind: options.append(14)
		"old_treant":
			if gap>=2. and gap<=5.: options.append(16)
			if gap<=2.6: options.append(15)
		"giant_hornet":
			if e.follow==18 and gap<=2.: options.append(18)
			if gap>=1.5 and gap<=4.: options.append(17)
		"cursed_raven":
			if s.mark>0. and s.raven==e.id:
				if s.mark<=2.+EPS: options.append(20)
			elif s.mark<=0.:
				if gap>=2. and gap<=6.: options.append(19)
				if gap<=2.: options.append(20)
		"briar_rider":
			if e.follow==23 and gap<=3. and e.face.dot(flat(hero.global_position-e.pos).normalized())<0.: options.append(23)
			if gap>=3. and gap<=8.: options.append(22)
			if gap<=2.3: options.append(21)
		"broodmother":
			var earned:=int(e.hp<=e.max_hp*.7)+int(e.hp<=e.max_hp*.35)
			if e.eggs<earned and not has_cast(26) and not _has_young(e): options.append(26)
			if gap<=2.2: options.append(24)
			if gap<=6.: options.append(25)
		"spiderling":
			if gap<=1.05: options.append(39)
		"stone_giant":
			if gap>=4. and gap<=8.: options.append(29)
			if gap<=3.: options.append(27)
			if gap<=6.: options.append(28)
		"goblin_matron":
			if not has_cast(31): options.append(31)
			if gap<=4.: options.append(32)
			if gap<=8.: options.append(30)
		"morgas": return boss_choice(e,gap)
	return options.filter(func(id): return _ready_skill(e,id))

func boss_choice(e:Dictionary,gap:float)->Array:
	if e.first_tide and _ready_skill(e,35): return [35]
	var options:=[]
	var wall:Vector3=flat(hero.global_position-d.layout.boss)
	var against:=maxf(absf(wall.x),absf(wall.z))>7.35
	if gap>=3. and gap<=9. and not (e.previous==34 and (e.wall_dash or against)) and _ready_skill(e,34):
		var silver:bool=e.phase==3 and not e.silver_last and _ready_skill(e,38)
		if silver and e.first_silver: return [38]
		options.append(38 if silver else 34)
	if gap<=3.5 and _ready_skill(e,33): options.append(33)
	if e.phase>=2:
		if gap<=10.8 and _ready_skill(e,35): options.append(35)
		if _ready_skill(e,36): options.append(36)
	if e.phase==3 and gap<=3.3 and _ready_skill(e,37): options.append(37)
	if options.size()==1 and (options[0]==e.previous or (options[0]==38 and e.previous==34)) and e.repeats<2:
		if e.repeat_step<0.: e.repeat_step=.6
		if e.repeat_step>EPS: return []
	if options.size()>1 or e.repeats>=2:
		options.erase(e.previous)
		if e.previous==34: options.erase(38)
	if options.size()>1:
		var j:=mini(options.size()-1,int(c.run.randf_combat()*options.size()))
		var first=options[j]
		options.remove_at(j)
		options.push_front(first)
	return options

func _phase(e:Dictionary):
	var stage:=3 if e.hp<=e.max_hp*.3 else (2 if e.hp<=e.max_hp*.6 else 1)
	if stage<=e.phase: return
	# Finish just the currently active hit. No pending second hit or ghost
	# survives a threshold. An attack that has not released is cancellable.
	var a:=active(e)
	if not a.is_empty() and a.released and not a.done:
		var u:float=a.t-a.wind
		if a.id in [34,38] and u<a.flight: return
		if a.id in [33,37] and (u<STEP or (u>=1.1 and u<1.1+STEP)): return
	remove_casts(e)
	e.phase=stage
	e.mode="phase"
	e.skill=0
	e.stun=0.
	e.time=1.
	e.stride=0.
	e.wind=0.
	e.strike=0.
	e.first_tide=stage==2
	e.first_silver=stage==3
	e.repeats=0
	e.wait=0.
	c.feedback.emit("bell/%d"%stage)

func _rest(e:Dictionary):
	e.skill=0
	e.cast=0
	e.age=0.
	e.mode="idle"
	e.wind=0.
	e.strike=0.
	e.time=0.
	if e.follow!=0: e.follow_for=.75

func _advance_cast(a:Dictionary,dt:float):
	if not d.enemies.has(a.owner) or a.duration<=0.: return
	var e:Dictionary=d.enemies[a.owner]
	if e.dead:
		a.duration=0.
		return
	var prev:float=a.t-a.wind
	a.t+=dt
	if a.broken>=0.:
		a.broken+=dt
		return
	var u:float=a.t-a.wind
	if a.id==31 and d.enemies.has(a.ally):
		a.point=d.enemies[a.ally].pos
	if e.cast==a.uid and a.id==12 and a.lead>0. and a.t<=a.lead+dt:
		var next:=ground(a.from.lerp(a.origin,smoothstep(0.,a.lead,a.t)))
		place(e,next)
	if e.cast==a.uid and a.id in [17,20] and u<0.:
		place(e,a.origin+Y*.5*(a.t/a.wind))
	if u>=-EPS:
		if not a.released: _release(e,a)
		resolve(e,a,maxf(0.,u),prev)
	if e.cast!=a.uid: return
	if a.duration<=a.t and a.finish>a.t+EPS:
		e.mode="recover"
		e.time=Skills[a.id].rest
		e.cast=0
		return
	e.age=a.t
	e.wind=clampf((a.t-a.lead)/(a.wind-a.lead),0.,1.) if u<0. else 0.
	e.strike=clampf(u/maxf(.18,a.flight),0.,1.) if u>=0. else 0.
	if a.t+EPS>=a.finish:
		_rest(e)
	elif a.t+EPS>=a.recovery:
		e.mode="recover"
		e.time=a.finish-a.t
	elif u>=-EPS:
		e.mode="act"
		e.time=a.recovery-a.t
	else:
		e.mode="wind"
		e.time=-u

func _notice(e:Dictionary,gap:float,dt:float)->bool:
	if e.rank==2: return d.locked
	if d.locked or c._hero_safe: return false
	if e.owner!="" and (not d.enemies.has(e.owner) or d.enemies[e.owner].dead):
		e.dead=true
		c._retire(e.id)
		return false
	if not e.aggro and (e.wait>0. or gap>Stats.TYPES[e.kind].sense): return false
	var h:=hero.global_position
	var visible:bool=world.visible_at(e.pos) and c.clear_line(e.pos+Y*minf(1.21,Stats.TYPES[e.kind].h*.76),h+Y*.76)
	if not e.aggro:
		if not visible: return false
		var count:=0
		for other in c.near:
			if other.dead or not other.aggro or other.owner!="": continue
			if other.rank==1 and e.rank==1: return false
			count+=1
		if count>=2: return false
		e.aggro=true
		e.wait=.22
	if visible:
		e.last=h
		e.lost=0.
	else: e.lost+=dt
	if e.lost>=3.25 or gap>LEASH or flat(h-e.home).length()>LEASH+1.:
		disengage(e)
		return false
	return true

func _steer(e:Dictionary,dt:float,gap:float):
	var speed:float=Stats.TYPES[e.kind].speed
	var focus:Vector3=e.last if e.lost>0. else hero.global_position
	var dir:=flat(focus-e.pos).normalized()
	if dir.length_squared()<.1: dir=e.face
	var retreat:bool=(e.kind=="moss_slime" and gap<1.25) or (e.kind=="giant_hornet" and gap<1.65) or (e.kind=="goblin_archer" and gap<3.3)
	var limit:=1.15 if e.rank<1 else 1.65
	if e.rank==2:
		limit=2.45
		if (e.repeats>=2 or e.repeat_step>0.) and e.previous==33 and gap<3.3: retreat=true
	if e.kind=="spiderling": limit=.68
	if e.kind=="cursed_raven" and s.raven==e.id and s.mark>0.: return
	if retreat:
		dir=-dir
	elif gap<limit and e.lost<=0.:
		dir=dir.rotated(Y,PI*.5)
		speed*=.26
	elif c.trails and e.rank!=2:
		dir=c.trails.direction(e,focus,LEASH,Stats.TYPES[e.kind].r>.55)
	if dir.is_zero_approx():
		if e.rank<2 and e.owner=="" and gap>1.:
			e.unreachable+=dt
			if e.unreachable>=3.25:
				disengage(e)
				e.wait=2.
		return
	e.unreachable=0.
	var old:Vector3=e.pos
	if not walk(e,dir*dt*speed):
		for a in [1.18,-1.18]:
			if walk(e,dir.rotated(Y,a)*dt*speed): break
	var progress:float=(e.pos-old).dot(dir)
	if c.trails: c.trails.progress(e,progress,dt)
	if old!=e.pos:
		e.face=-dir if retreat else dir
		e.stride=fposmod(e.stride+dt*maxf(1.,speed*.61),1.)
	else: e.stride=0.

func _think(e:Dictionary,dt:float):
	e.clock+=dt
	for key in ["stun","flash","weaken","wait","exposed","after_silk","after_tongue","follow_for"]:
		e[key]=maxf(0.,e[key]-dt)
	for key in e.cool: e.cool[key]=maxf(0.,e.cool[key]-dt)
	if e.repeat_step>0.: e.repeat_step=maxf(0.,e.repeat_step-dt)
	if e.rank==2 and d.locked: _phase(e)
	var gap:=flat(hero.global_position-e.pos).length()
	if not _notice(e,gap,dt): return
	if e.mode=="phase":
		e.time-=dt
		if e.time<=EPS: _rest(e)
		return
	if e.stun>0.: return
	if e.mode=="stun": _rest(e)
	if e.cast!=0:
		if e.skill==28 and e.mode=="recover": e.exposed=e.time
		return
	if e.mode=="recover":
		e.time-=dt
		if e.time>EPS: return
		_rest(e)
	if e.recoil.length_squared()>.01:
		walk(e,e.recoil*dt)
		e.recoil=e.recoil.move_toward(ZERO,dt*19.)
	if e.wait>0.: return
	if e.follow_for<=0.: e.follow=0
	if e.lost<=0.:
		for id in choose(e,gap):
			var target:Vector3=s.marked_at if id==20 and s.raven==e.id and s.mark>0. else hero.global_position
			if launch(e,id,target): return
	_steer(e,dt,gap)

func advance(dt:float):
	if c._hero_safe and not d.locked: close_field()
	# Resolve phases before an outstanding telegraph can release on a lethal
	# or threshold-crossing player hit in the same physics step.
	if d.locked and d.enemies.has("morgas"): _phase(d.enemies.morgas)
	for a in s.casts:
		if d.hp<=0.: break
		_advance_cast(a,dt)
	for e in c.near:
		if e.dead or d.hp<=0.: continue
		_think(e,dt)
	if d.hp<=0.:
		for a in s.casts: clear_guard(a)
		s.casts.clear()
		clear_conditions()
	for i in range(s.casts.size()-1,-1,-1):
		var a:Dictionary=s.casts[i]
		if a.t+EPS>=a.duration:
			var owner:Dictionary=d.enemies.get(a.owner,{})
			if owner.get("cast",0)==a.uid: _rest(owner)
			clear_guard(a)
			s.casts.remove_at(i)
	restrict_player()
