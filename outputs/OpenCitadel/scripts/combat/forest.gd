extends "res://scripts/combat/forest_expansion.gd"
## Decision loop. The world gives us an active set, the saved cast list ticks
## separately so a web, egg or blessing can outlast the next decision.
const LEASH=16.
const CONTROL=[3,7,25]
const PATROL_RADIUS:=3.6
const ENTRANCE_RADIUS:=2.
const SHRINE_RADIUS:=1.8

func can_engage(e:Dictionary)->bool:
	# Direct hits, raven calls and naturally alerted enemies share the same cap.
	if not d.get("nightmare",false) or e.rank==2 or e.owner=="morgas": return true
	var attackers:=0
	for ally in c.near:
		if ally.aggro and not ally.dead and ally.rank<2 and ally.id!=e.id:
			attackers+=1
	return attackers<Nightmare.ATTACKERS

func _sense(e:Dictionary)->float:
	if e.kind=="leaf_mantis" and not e.aggro: return 2.55
	var radius:float=Stats.TYPES[e.kind].sense
	if not _nightmare_ai(e): return radius
	return clampf(radius*1.4,9.,12.)

func _raven_call(e:Dictionary,gap:float)->bool:
	if s.mark<=0. or gap>18. or e.owner!="" or not _nightmare_ai(e): return false
	var raven:Dictionary=d.enemies.get(s.raven,{})
	return not raven.is_empty() and not raven.dead and e.pos.distance_to(raven.pos)<=17.

func _ally(e:Dictionary,kinds:Array)->Dictionary:
	var nearest:Dictionary={}
	var distance:=9.
	for other in c.near:
		if other.id==e.id or other.dead or not other.aggro or other.lost>0.: continue
		if other.kind not in kinds or other.get("tutorial",false): continue
		var gap:float=e.pos.distance_to(other.pos)
		if gap<distance:
			distance=gap
			nearest=other
	return nearest

func _can_combine(e:Dictionary,id:int)->bool:
	if id not in CONTROL and Skills[id].power<=0.: return true
	if s.pull>0. or (id in CONTROL and s.web>0.): return false
	# Separate windups and leave time to respond after a pull or a web.
	for a in s.casts:
		if a.done or a.broken>=0. or a.owner==e.id: continue
		if a.id not in CONTROL and Skills[a.id].power<=0.: continue
		if a.t<.28 or absf(a.wind-a.t-Skills[id].wind)<.24: return false
		# The ring reaches the player later than the giant stamps. Leave
		# room for the jump at the actual crossing, including the second ring.
		if a.id==28 and id in [3,7,13,20,22,25,45,51]:
			var radius:=flat(hero.global_position-a.origin).length()
			var crossing:float=a.wind-a.t+radius/5.
			if radius<=a.dist and absf(crossing-Skills[id].wind)<.48:return false
		if (id in CONTROL or a.id in CONTROL) and a.t<a.wind+a.flight: return false
	# Let a nearby spider pin the player before the mushroom starts its attack.
	if id in [5,6] and s.web<=0. and s.web_immunity<=0.:
		var spider:=_ally(e,["venom_spider"])
		if not spider.is_empty() and spider.mode=="idle" and spider.wait<=0. and _ready_skill(spider,7):
			var gap:=flat(spider.pos-hero.global_position).length()
			if gap>=2. and gap<=5.: return false
	return true

func _ready_skill(e:Dictionary,id:int)->bool:
	if e.cool.get(id,0.)>EPS: return false
	if _nightmare_ai(e) and not d.locked and not _can_combine(e,id): return false
	if id==7 and (has_cast(25) or has_cast(6)): return false
	if id==6 and has_cast(7): return false
	if id in CONTROL:
		if s.pull>0.: return false
		for a in s.casts:
			if a.id in CONTROL and a.broken<0. and not a.done and (a.t<a.wind+a.flight or a.id==id): return false
	if id==13 and _nightmare_ai(e) and s.rush_kind==13 and d.elapsed+Skills[13].wind+TRAVEL[13]-s.rush_at<.85: return false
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
		"jade_serpent":
			if gap<=2.1: options.append(40)
			if gap>=1.5 and gap<=6.: options.append(41)
		"goblin_berserker":
			if not e.get("frenzy",false) and e.hp<=.4*e.max_hp: options.append(43)
			if gap<=2.12: options.append(42)
		"leaf_mantis":
			if gap<=2.55: options.append(44)
			if gap<=4.3: options.append(45)
		"thunder_newt":
			if gap<=3.6: options.append(47)
			if gap>=1.4 and gap<=6.8: options.append(46)
		"cursed_scarecrow":
			if gap>=2. and gap<=5.4 and not has_cast(49): options.append(49)
			if gap<=7.: options.append(48)
		"cursed_bear":
			if not e.get("awakened",false) and e.hp<=.5*e.max_hp: options.append(53)
			if e.get("repeat_pounce",false) or (gap>2.7 and gap<=6.5): options.append(51)
			if gap<=3.25 and e.previous!=52: options.append(52)
			if gap<=5.: options.append(50)
		"bell_keeper":
			if gap<=3.15: options.append(54)
			if gap>=2. and gap<=7. and e.previous!=55: options.append(55)
			if gap<=6. and e.previous!=56: options.append(56)
			if gap>=2. and gap<=7. and 55 not in options: options.append(55)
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
			if e.get("charge_again",false) and gap>=1. and gap<=9.: options.append(22)
			if e.follow==23 and gap<=3. and e.face.dot(flat(hero.global_position-e.pos).normalized())<0.: options.append(23)
			if gap>=3. and gap<=8. and 22 not in options: options.append(22)
			if gap<=2.3: options.append(21)
		"broodmother":
			var earned:=int(e.hp<=e.max_hp*.7)+int(e.hp<=e.max_hp*.35)
			if e.get("enraged",false): earned=2
			if e.eggs<earned and not has_cast(26) and not _has_young(e): options.append(26)
			if gap<=2.2: options.append(24)
			if gap<=6.: options.append(25)
		"spiderling":
			if gap<=1.05: options.append(39)
		"stone_giant":
			if e.get("enraged",false) and gap<=6.: options.append(28)
			if gap>=4. and gap<=8.: options.append(29)
			if gap<=3.: options.append(27)
			if gap<=6. and 28 not in options: options.append(28)
		"goblin_matron":
			if not has_cast(31): options.append(31)
			if gap<=4.: options.append(32)
			if gap<=8.: options.append(30)
		"morgas": return boss_choice(e,gap)
	# Keep all unlock and range gates, including the enraged and one-shot moves.
	var read:=Tactics.motion(e,hero.global_position)
	var priority:=0
	if read==Tactics.Motion.CROSS:
		match e.kind:
			"stone_giant":priority=28
			"bell_keeper":priority=56
			"jade_serpent":priority=41
			"thunder_newt":priority=47
			"old_treant":priority=15
			"cursed_scarecrow":priority=48
			"fen_frog":priority=4
			"leaf_mantis":priority=45
	elif read==Tactics.Motion.WITHDRAW:
		match e.kind:
			"stone_giant":priority=29
			"bell_keeper":priority=55
			"thunder_newt":priority=46
			"broodmother":priority=25
			"jade_serpent":priority=41
	if priority in options and options.front() not in [26,43,53]:
		options.erase(priority)
		options.push_front(priority)
	return options.filter(func(id): return _ready_skill(e,id))

func boss_choice(e:Dictionary,gap:float)->Array:
	if d.get("nightmare",false): return _nightmare_choice(e,gap)
	if e.first_tide and _ready_skill(e,35): return [35]
	var options:=[]
	var wall:Vector3=flat(hero.global_position-d.layout.boss)
	var against:=maxf(absf(wall.x),absf(wall.z))>EDGE-1.45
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
	var nightmare:bool=d.get("nightmare",false)
	var thresholds:=Nightmare.BOSS_PHASES if nightmare else [.60,.30]
	var stage:=1
	for threshold:float in thresholds:
		if e.hp>e.max_hp*threshold: break
		stage+=1
	if stage<=e.phase: return
	# Finish just the currently active hit. No pending second hit or ghost
	# survives a threshold. An attack that has not released is cancellable.
	var a:=active(e)
	if not a.is_empty() and a.released and not a.done:
		var u:float=a.t-a.wind
		if a.id in [34,38] and u<a.flight: return
		if a.id in [33,37] and (u<STEP or (u>=1.1 and u<1.1+STEP)): return
	remove_casts(e)
	Tactics.reset(e)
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
	if nightmare: _nightmare_phase(e)
	c.feedback.emit("bell/%d"%stage)

func _rest(e:Dictionary):
	if e.rank==2 and d.get("nightmare",false): e.nightmare_cue=""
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
	if a.t<0.: return
	if e.rank==2 and a.get("delayed",false) and a.t<dt: c.feedback.emit("wind/%d"%a.id)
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
	c.accents.forest(a,e,prev)
	if e.cast!=a.uid: return
	if a.duration<=a.t and a.finish>a.t+EPS:
		e.mode="recover"
		e.time=_recovery(e,a.id)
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
	if e.owner=="morgas" and d.get("nightmare",false):
		e.aggro=d.locked and not d.boss_dead
		return e.aggro
	if d.locked or c._hero_safe: return false
	if e.owner!="" and (not d.enemies.has(e.owner) or d.enemies[e.owner].dead):
		e.dead=true
		c._retire(e.id)
		return false
	if not e.aggro and (e.wait>0. or (gap>_sense(e) and not _raven_call(e,gap))): return false
	var h:=hero.global_position
	var visible:bool=world.visible_at(e.pos) and c.clear_line(e.pos+Y*minf(1.21,Stats.TYPES[e.kind].h*.76),h+Y*.76)
	if not e.aggro:
		if not visible or not can_engage(e): return false
		if not _nightmare_ai(e):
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
	else:
		e.lost+=dt
		Tactics.reset(e)
	var hard:=_nightmare_ai(e)
	var leash:=Nightmare.LEASH if hard else LEASH
	if e.lost>=3.25 or gap>leash or flat(h-e.home).length()>(leash if hard else leash+1.):
		disengage(e)
		return false
	return true

func _patrol_route(e:Dictionary,to:Vector3)->bool:
	var start:=flat(e.pos)
	var end:=flat(to)
	if start.distance_squared_to(end)<1. or not dry(to): return false
	# Keep the entire leg outside the opening clearing, including the
	# middle of a chord between two otherwise safe endpoints.
	var origin:=flat(d.layout.spawn)
	var clear_radius:=_sense(e)+.9
	if origin.distance_to(Geometry3D.get_closest_point_to_segment(origin,start,end))<clear_radius: return false
	for trap in patrol_hazards:
		if trap.distance_to(Geometry3D.get_closest_point_to_segment(trap,start,end))<Stats.SPIKE_RADIUS+.45: return false
	if e.rank==2 and not in_bounds(to,1.): return false
	# Avoid picking a patrol leg through a nearby ally. A blocked first
	# choice should try the remaining directions before entering a pause.
	if d.get("floor",1)==1 and d.layout.get("open_field",false):
		var along:=end-start
		for other in c.near:
			if other.id==e.id or other.dead:continue
			var center:=flat(other.pos)
			if along.dot(center-start)<=0.:continue
			var gap:float=Stats.TYPES[e.kind].r+Stats.TYPES[other.kind].r+.25
			if center.distance_squared_to(Geometry3D.get_closest_point_to_segment(center,start,end))<gap*gap:
				return false
	# A wide body can touch a trunk before the point grid notices it.
	if Stats.TYPES[e.kind].r>.55:
		var probe:=ground(e.pos+flat(to-e.pos).limit_length(.56))
		if not can_walk_from(e,e.pos,probe):return false
	if c.trails: return c.trails.direct(e.pos,to,Stats.TYPES[e.kind].r>.55)
	return continuous(e.pos,to)

func _next_patrol(e:Dictionary):
	# Local, repeatable choices leave the combat and drop streams untouched.
	# Only test short straight legs. The flood-search budget belongs to combat.
	var seed_value:=hash([e.id,e.home,e.patrol_leg])
	e.patrol_leg+=1
	var radius:=SHRINE_RADIUS if e.rank==2 else PATROL_RADIUS
	# Keep the two sentries near the start on their respective forks and
	# leave the first river crossing out of their normal patrols.
	if flat(e.home-d.layout.spawn).length()<11.: radius=ENTRANCE_RADIUS
	for i in 16:
		var angle:=deg_to_rad(float(seed_value%360)+i*137.5)
		var distance:=radius*(.72+.28*float((seed_value>>8)%100)/100.) if i<4 else (1.35 if i<8 else 1.08)
		var target:=ground(e.home+Vector3(cos(angle),0.,sin(angle))*distance)
		if _patrol_route(e,target):
			e.patrol_to=target
			return
	e.patrol_pause=1.

func _patrol(e:Dictionary,dt:float):
	if e.kind=="leaf_mantis": return
	if e.dead or e.owner!="" or e.aggro or d.locked or e.mode!="idle" or e.cast or e.stun>0. or e.wait>0.: return
	if e.patrol_pause>0.:
		e.patrol_pause=maxf(0.,e.patrol_pause-dt)
		return
	if not e.has("patrol_to"):
		_next_patrol(e)
		if not e.has("patrol_to"): return
	var delta:=flat(e.patrol_to-e.pos)
	var speed:=.8 if e.rank==2 else clampf(Stats.TYPES[e.kind].speed*.5,.7,1.6)
	if _nightmare_ai(e) and e.rank<2: speed*=Nightmare.SPEED
	if e.get("gravity_until", 0.) > d.elapsed: speed *= .5
	var motion:=delta.limit_length(dt*speed)
	# Even when the aggro cap is full, don't let an idle walker overlap
	# the player. Monster bodies only collide with the map.
	var to_hero:=flat(hero.global_position-e.pos)
	var blocked:bool=to_hero.dot(motion)>0. and (to_hero-motion).length()<Stats.TYPES[e.kind].r+.6
	for other in c.near:
		if other.id==e.id or other.dead: continue
		var offset:=flat(other.pos-e.pos)
		var gap:float=Stats.TYPES[e.kind].r+Stats.TYPES[other.kind].r+.25
		if offset.dot(motion)>0. and (offset-motion).length_squared()<gap*gap:
			blocked=true
			break
	if blocked or delta.length()<.05 or not walk(e,motion):
		e.erase("patrol_to")
		e.stride=0.
		e.patrol_pause=.45+float(hash([e.id,e.patrol_leg])%100)*.01
		return
	e.face=motion.normalized()
	e.stride=fposmod(e.stride+dt*speed*.72,1.)

# Move into position before locking an aim. Never steer a released attack.
# Reject dangerous detours and let ordinary navigation handle the approach.
func _formation_target(e:Dictionary,gap:float)->Vector3:
	var h:=hero.global_position
	var partner:Dictionary
	var offset:float
	match e.kind:
		"goblin_guard":
			partner=_ally(e,["goblin_archer"])
			offset=1.5
		"goblin_archer":
			if gap<3.3: return h
			partner=_ally(e,["goblin_guard"])
			offset=6.
		"forest_wolf":
			partner=_ally(e,["forest_wolf","cursed_raven","briar_rider","old_treant","venom_spider","goblin_guard"])
			offset=3.
		"goblin_matron":
			if gap>3.: return h
			partner=_ally(e,["goblin_guard","stone_giant","briar_rider","broodmother"])
			offset=4.
		"fen_frog":
			for cloud in s.get("spores",[]):
				var site:Vector3=cloud.center
				if gap>3. and cloud.left>1.2 and e.pos.distance_to(site)<4. and h.distance_to(site)<5. and continuous(e.pos,site):
					if e.pos.distance_to(site)>.5: return site
					return h
			partner=_ally(e,["goblin_archer","goblin_guard","toxic_mushroom","forest_wolf","old_treant"])
			offset=2.8
		_: return h
	if partner.is_empty(): return h
	var axis:=flat(partner.pos-h).normalized()
	var current:=flat(e.pos-h).normalized()
	var facing:=current.dot(axis)
	if e.kind=="forest_wolf":
		if facing<.5 or gap<=2.45: return h
		axis=Y.cross(axis)
		if partner.kind=="forest_wolf":
			if e.id<partner.id: axis=-axis
		elif axis.dot(current)<0.: axis=-axis
	elif e.kind=="goblin_matron": offset=minf(5.,flat(partner.pos-h).length()+1.)
	elif facing<=0.: return h
	elif e.kind=="fen_frog" and (gap<=3. or facing>.94): return h
	var goal:=ground(h+axis*offset)
	if not dry(goal) or flat(e.pos-goal).length()<.35: return h
	if c.trails:
		if not c.trails.direct(e.pos,goal): return h
	elif not continuous(e.pos,goal): return h
	return goal

func _steer(e:Dictionary,dt:float,gap:float,focus:Vector3):
	var speed:float=Stats.TYPES[e.kind].speed
	var hard:=_nightmare_ai(e)
	if hard: speed=3.85 if e.rank==2 else speed*Nightmare.SPEED
	if e.get("gravity_until", 0.) > d.elapsed: speed *= .5
	var dir:=flat(focus-e.pos).normalized()
	if dir.length_squared()<.1: dir=e.face
	var retreat:bool=(e.kind=="moss_slime" and gap<1.25) or (e.kind=="giant_hornet" and gap<1.65) or (e.kind=="goblin_archer" and gap<3.3)
	var limit:=1.15 if e.rank<1 else 1.65
	if e.rank==2:
		limit=2.45
		if (e.repeats>=2 or e.repeat_step>0.) and e.previous==33 and gap<3.3: retreat=true
	if e.kind=="spiderling": limit=.68
	if e.kind=="cursed_raven" and s.raven==e.id and s.mark>0.: return
	if e.lost>0.:retreat=false
	if hard and e.kind=="goblin_matron" and gap<3. and focus!=hero.global_position:
		dir=flat(focus-e.pos).normalized()
	elif retreat:
		dir=-dir
	elif gap<limit and e.lost<=0.:
		dir=dir.rotated(Y,(1. if hash(e.id)%2 else -1.)*PI*.5)
		speed*=.26
	elif c.trails and e.rank!=2:
		dir=c.trails.direction(e,focus,Nightmare.LEASH if hard else LEASH,Stats.TYPES[e.kind].r>.55)
	if dir.is_zero_approx():
		if e.rank<2 and e.owner=="" and gap>1.:
			e.unreachable+=dt
			if e.unreachable>=3.25:
				disengage(e)
				e.wait=2.
		return
	if not retreat and e.lost<=0. and focus==hero.global_position:
		dir=Tactics.approach(c,e,dir,gap)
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

# Only the launch state is saved, never physics nodes or collision queries.
# Keep already released projectiles, wards, eggs and web anchors independent.
func launch_enemy(e:Dictionary,height:float,direction:Vector3)->bool:
	var profile:Dictionary=AIR_PROFILE.get(e.kind,{})
	var count:int=e.get("v3_air",{}).get("count",0)
	if e.dead or e.rank==2 or e.get("ember_id",0) in [12,18,26] or e.get("abyss_id",0) in [10,11] or profile.get("immune",false) or count>=profile.get("max_launches",1): return false
	height*=1.-profile.get("resist",.5 if e.rank==1 else 0.)
	if height<=EPS or not c.actors.has(e.id): return false
	var anchor:=ground(e.pos)
	if not dry(anchor): return false
	# Preserve height when interrupting a frog, slime or flying dive.
	var lift:=maxf(0.,e.pos.y+e.lift-anchor.y)
	var body:CharacterBody3D=c.actors[e.id].body
	if body.test_move(body.global_transform,Y*.04): return false
	var cast:=active(e)
	if cast.get("released",false) and cast.id in SHOTS: e.cast=0
	c.cc.release(e)
	interrupt(e,profile.get("stun",.33))
	e.follow=0
	e.stride=0.
	e.lift=lift
	place(e,anchor)
	sync_air_shape(e)
	e.v3_air={"count":count+1,"vy":sqrt(2.*AIR_GRAVITY*height),
		"drift":flat(direction).normalized()*1.9*knock_scale(e)}
	return true

func _fly_enemy(e:Dictionary,dt:float):
	var air:Dictionary=e.v3_air
	var body:CharacterBody3D=c.actors[e.id].body
	# Later hits may redirect a juggle but never reset gravity or award a hit.
	if e.recoil.length_squared()>.01:
		air.drift=e.recoil.limit_length(1.9)
		e.recoil=ZERO
	var feet:float=e.pos.y+e.lift
	var delta:Vector3=air.drift*dt
	if not delta.is_zero_approx():
		var next:=ground(e.pos+delta)
		# Stay over a legal landing. Check the swept body at its airborne height
		# too, so a short push cannot pass through a wall above the floor.
		# Allow the first upward tick to clear a slope before drifting over it.
		# Verify the full drop before accepting a new landing column, so even
		# a low prop under an airborne body cannot be crossed on descent.
		var drop:=feet-next.y
		if drop>=0.:
			var tx:=body.global_transform
			if can_walk(e,next) and not body.test_move(tx,delta) and (drop<=EPS or not body.test_move(tx.translated(delta),-Y*drop)):
				place(e,next)
				e.lift=drop
				sync_air_shape(e)
				air.drift=air.drift.move_toward(ZERO,dt*8.)
			else:
				air.drift=ZERO
	var dy:float=(air.vy-.5*AIR_GRAVITY*dt)*dt
	air.vy-=AIR_GRAVITY*dt
	if dy>0.:
		var hit:=KinematicCollision3D.new()
		if body.test_move(body.global_transform,Y*dy,hit):
			dy=clampf(hit.get_travel().y,0.,dy)
			air.vy=0.
	e.lift+=dy
	# The field ground sampler includes slopes and the top faces of platforms.
	if e.lift<=EPS and air.vy<=0.:
		_land_enemy(e)
		e.stun=maxf(e.stun,.1)
	else:
		e.stun=maxf(e.stun,dt)
		sync_air_shape(e)

func _enrage(e:Dictionary):
	e.enraged=true
	c.fx.burst(e.pos+Y,Color("ff4932"),22)
	if e.kind!="goblin_matron": return
	var count:=0
	for i in 8:
		var dir:Vector3=e.face.rotated(Y,i*PI/4.)
		var site:=ground(e.pos+dir*2.6)
		if site.distance_to(hero.global_position)<1.7 or in_bounds(site): continue
		if not _room_for(e,site) or not continuous(e.pos,site): continue
		var guard:Dictionary=c.spawn_enemy("escort_%s_%d"%[e.id,count],"goblin_guard",site,e.id)
		guard.wait=.9+.4*count
		c.fx.burst(site+Y*.5,Color("ffbc55"),12)
		count+=1
		if count==2: break

func _free_step(e:Dictionary,dt:float,gap:float)->bool:
	if not e.has("tactic") or e.follow or e.get("charge_again",false) or e.get("repeat_pounce",false):return false
	if e.rank==2:
		if e.get("nightmare_next",0) or e.first_tide or (e.phase>=3 and e.first_silver):return false
		if e.cool.get(34,0.)>EPS:return false
	elif e.kind=="cursed_raven" and s.mark>0.:return false
	elif e.kind=="stone_giant" and gap<=3.:return false
	elif e.kind=="goblin_matron" and _ready_skill(e,31) and not _ward_target(e).is_empty():return false
	elif e.kind=="goblin_berserker" and e.hp<=e.max_hp*.4 and not e.get("frenzy",false):return false
	elif e.kind=="cursed_bear" and e.hp<=e.max_hp*.5 and not e.get("awakened",false):return false
	elif e.kind=="broodmother" and 26 in choose(e,gap):return false
	var speed:float=Stats.TYPES[e.kind].speed
	if _nightmare_ai(e):speed=3.85 if e.rank==2 else speed*Nightmare.SPEED
	if e.get("gravity_until",0.)>d.elapsed:speed*=.5
	return Tactics.step(c,e,hero.global_position,dt,speed)

func _think(e:Dictionary,dt:float):
	e.clock+=dt
	for key in ["stun","flash","weaken","wait","exposed","after_silk","after_tongue","follow_for"]:
		e[key]=maxf(0.,e[key]-dt)
	for key in e.cool: e.cool[key]=maxf(0.,e.cool[key]-dt)
	if e.repeat_step>0.: e.repeat_step=maxf(0.,e.repeat_step-dt)
	if c.cc.advance(e,dt): return
	if e.has("v3_air"):
		_fly_enemy(e,dt)
		return
	if e.rank==2 and d.locked: _phase(e)
	var gap:=flat(hero.global_position-e.pos).length()
	if c.homeward.step(c,e,dt):return
	if not _notice(e,gap,dt):
		if not e.has("homeward"):_patrol(e,dt)
		return
	if e.has("patrol_to"):
		e.erase("patrol_to")
		e.stride=0.
		e.face=flat(hero.global_position-e.pos).normalized()
	if e.kind not in ["cursed_bear","bell_keeper"] and e.rank==1 and _nightmare_ai(e) and e.hp<=e.max_hp*Nightmare.RAGE_THRESHOLD and not e.get("enraged",false):
		_enrage(e)
	if e.mode=="phase":
		e.time-=dt
		if e.phase==4:
			if e.time<=FINAL_OPENING:
				e.exposed=maxf(0.,e.time)
				e.nightmare_cue="鹿神虚弱   ·   破甲 %.1f 秒"%maxf(0.,e.time)
			elif e.time<=FINAL_END+FINAL_OPENING-FINAL_WAVE_START:
				e.nightmare_cue="末怒根浪   ·   进入中心金圈或起跳"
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
	if e.follow_for<=0.:
		e.follow=0
		e.erase("charge_again")
	var focus:Vector3=e.last if e.lost>0. else hero.global_position
	if e.lost>0.:
		gap=flat(focus-e.pos).length()
		if gap<.85:
			e.stride=0.
			return
	if e.lost<=0.:
		if _nightmare_ai(e) and (not d.locked or e.owner=="morgas"): focus=_formation_target(e,gap)
		if e.kind=="goblin_matron" and gap<2.2 and focus!=hero.global_position and not _ready_skill(e,31):
			_steer(e,dt,gap,focus)
			return
		if focus==hero.global_position and _free_step(e,dt,gap):return
		for id in choose(e,gap):
			if id in [3,13] and focus!=hero.global_position: continue
			var target:Vector3=s.marked_at if id==20 and s.raven==e.id and s.mark>0. else hero.global_position
			if id==10 and focus!=hero.global_position:
				var intercept:Vector3=flat(focus-e.pos)
				if intercept.dot(flat(target-e.pos))>0.: target=focus
			if _nightmare_ai(e) and id in [7,11,25]:
				var motion:=flat(hero.velocity)
				# Commit once, before the warning. No steering after release.
				if id==11 or motion.dot(target-e.pos)>0.:
					var ahead:=ground(target+(motion*.48).limit_length(1.9))
					if dry(ahead) and c.clear_line(e.pos+Y,ahead+Y*.65): target=ahead
			if launch(e,id,target): return
	_steer(e,dt,gap,focus)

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
		# Cancel a delayed wave or ghost even before its local clock reaches zero.
		if a.duration<=0. or a.t+EPS>=a.duration:
			var owner:Dictionary=d.enemies.get(a.owner,{})
			if owner.get("cast",0)==a.uid: _rest(owner)
			clear_guard(a)
			s.casts.remove_at(i)
	restrict_player()
