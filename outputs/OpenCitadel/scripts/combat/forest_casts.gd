extends "res://scripts/combat/forest_rules.gd"
## A single immutable aim and shared timeline drive damage, travel and rendering.
const ARCS={5:80.,8:110.,9:95.,14:110.,15:130.,21:100.,23:160.,24:90.,33:150.,37:120.,39:105.,40:115.,42:120.,44:118.,54:155.}
const SHOTS={7:[.75,.385,0.,7.,.32],11:[.943,.60,.069,9.5,.83],12:[.943,.60,.069,9.5,.83],
	19:[1.06,1.2,0.,7.,.94],29:[.72,2.23,1.43,0.,.33],30:[0.,.79,0.,6.5,.79],
	41:[.57,.95,-.2,7.5,.74],46:[.7,.42,0.,7.,.28],48:[.36,.81,0.,10.,.78]}
const TRAVEL={1:.46,2:.46,3:.18,4:.52,10:1.4,13:.5,16:1.,17:.42,18:.38,20:.46,22:.78,28:1.2,34:.88,35:1.35,38:.88,45:.44,47:.72,50:1.,51:.62,56:1.2}
const WIDTH={13:1.1,17:.8,22:2.2,34:2.6,38:2.6,45:1.22}
const MOBILE=[1,2,4,10,13,17,18,20,22,34,38,45,51]

func _nightmare_ai(e:Dictionary)->bool:
	return d.get("nightmare",false) and not e.get("tutorial",false)

func _recovery(e:Dictionary,id:int)->float:
	var delay:float=Skills[id].rest
	if not d.get("nightmare",false): return delay
	if e.get("tutorial",false): return delay*Nightmare.TUTORIAL_RECOVERY
	if e.rank==2:
		return delay*Nightmare.BOSS_RECOVERY*(.58 if e.phase>=3 else 1.)
	# Keep the giant's punish window after the last wave.
	if id==28: return delay*Nightmare.TUTORIAL_RECOVERY
	return delay*Nightmare.RECOVERY

func _room_for(e:Dictionary,to:Vector3)->bool:
	if not dry(to): return false
	if not c.actors.has(e.id): return true
	var body:CharacterBody3D=c.actors[e.id].body
	var pose:=body.global_transform
	pose.origin=to+Y*.045
	return not body.test_move(pose,-Y*.035)

func can_walk(e:Dictionary,p:Vector3)->bool:
	return can_walk_from(e,e.pos,p)

# Retreat planning tests hypothetical steps with the same capsule as a live stride.
func can_walk_from(e:Dictionary,origin:Vector3,p:Vector3)->bool:
	if not dry(p) or absf(origin.y-p.y)>max_step+.012: return false
	if e.has("abyss_id") and not c.abyss.world.open(p,Stats.stats(e.kind).r*.89):return false
	if e.rank==2 or (e.owner=="morgas" and d.get("nightmare",false)):
		if not in_bounds(p,.58): return false
	elif d.layout.has("boss") and not d.boss_dead and in_bounds(p): return false
	if not c.actors.has(e.id):
		if c.trails:return c.trails.direct(origin,p,Stats.stats(e.kind).r>.55)
		return c.clear_line(origin+Y*.65,p+Y*.65)
	var raise:=maxf(0.,p.y-origin.y)
	var body:CharacterBody3D=c.actors[e.id].body
	var tx:=body.global_transform
	tx.origin=origin+Y*(raise+.035)
	var offset:=flat(p-origin)
	if body.test_move(tx,offset):
		# A capsule touches the next tread before its centre reaches the edge.
		tx.origin.y+=max_step-raise
		if body.test_move(tx,offset): return false
	return true

func walk(e:Dictionary,delta:Vector3)->bool:
	var p:=ground(e.pos+flat(delta))
	if not can_walk(e,p): return false
	place(e,p)
	return true

func place(e:Dictionary,p:Vector3):
	e.pos=p
	if c.actors.has(e.id): c.actors[e.id].body.global_position=p

func _walk_span(p:Vector3,dir:Vector3,length:float,arena:=false)->float:
	var distance:=0.
	while distance+EPS<length:
		var step:=minf(.16,length-distance)
		var next:=ground(p+dir*step)
		if (arena and not in_bounds(next,.61)) or not dry(next) or absf(next.y-p.y)>max_step+.012: break
		distance+=step
		p=next
	return distance

func _corridor(a:Dictionary)->bool:
	# Axis-aligned strips span the whole square. Choose a legal, inward exit.
	var center:Vector3=d.layout.boss
	var h:=hero.global_position
	var first:=X if absf(h.z-center.z)>absf(h.x-center.x) else Z
	for along:Vector3 in [first,Z if first==X else X]:
		var side:=Y.cross(along)
		var lateral:=clampf((h-center).dot(side),-EDGE+1.,EDGE-1.)
		var shift:=clampf(lateral-(2.4 if lateral>0. else -2.4),-EDGE+3.4,EDGE-3.4)
		var middle:=center+side*shift
		var delta:float=(h-middle).dot(side)
		var exit:=ground(h-side*(delta-clampf(delta,-.92,.92)))
		if absf(delta)>3.4: exit=ground(h)
		if not in_bounds(exit,.32) or flat(exit-h).length()>2.5 or not continuous(h,exit): continue
		if not c.clear_line(h+Y*.65,exit+Y*.65): continue
		a.face=along
		a.origin=middle-along*EDGE
		a.dist=EDGE*2.
		a.point=middle+along*EDGE
		return true
	return false

func _ward_target(e:Dictionary)->Dictionary:
	if _nightmare_ai(e):
		var wounded:Dictionary={}
		for g in c.near:
			if g.dead or g.rank!=1 or g.hp>=g.max_hp or e.pos.distance_to(g.pos)>6.: continue
			if not c.clear_line(e.pos+Y,g.pos+Y*.8): continue
			if wounded.is_empty() or g.hp/g.max_hp<wounded.hp/wounded.max_hp: wounded=g
		if not wounded.is_empty(): return wounded
	var ally:=e
	for g in c.near:
		if g.dead or g.kind not in ["goblin_guard","goblin_archer","goblin_berserker"] or e.pos.distance_to(g.pos)>6.: continue
		if _nightmare_ai(e) and g.get("tutorial",false): continue
		if not c.clear_line(e.pos+Y,g.pos+Y*.8): continue
		if ally==e or g.hp/g.max_hp<ally.hp/ally.max_hp: ally=g
	return ally

func _egg_site(e:Dictionary,a:Dictionary,avoid:=Vector3.INF)->bool:
	for ang in [0.,.85,-.85,1.75,-1.75,PI]:
		var heading:Vector3=a.face.rotated(Y,ang)
		var p:=ground(e.pos+heading*2.2)
		if p.distance_to(avoid)<2.5: continue
		if dry(p) and _room_for(e,p) and continuous(e.pos,p) and c.clear_line(e.pos+Y,p+Y*.4):
			a.point=p
			a.face=heading
			a.dist=2.2
			return true
	return false

func _prepare(a:Dictionary,e:Dictionary,focus:Vector3)->bool:
	var id:int=a.id
	var action:Dictionary=Skills[id]
	var gap:=flat(focus-e.pos).length()
	var direction:Vector3=a.face
	if id==12:
		var back:=ground(e.pos-direction*1.6)
		if continuous(e.pos,back) and _room_for(e,back) and c.clear_line(e.pos+Y*.5,back+Y*.5):
			a.lead=.38
			a.origin=back
			gap+=1.6
	a.dist=minf(action.reach,gap)
	if id in [2,10,13,16,18,22,28,34,35,38,45,47,50,56]:
		a.dist=action.reach
	if id==2: a.dist=-1.4
	if id in [13,16,22,34,38,45]:
		# Leave the hero within sweeping distance at the end of a nightmare charge.
		if id==34 and d.get("nightmare",false): a.dist=minf(a.dist,gap+1.6)
		a.dist=_walk_span(e.pos,direction,a.dist,e.rank==2)
		if a.dist<.65: return false
		if id in [13,22] and a.dist<action.reach-EPS:
			var end:=ground(e.pos+direction*a.dist)
			a.rock_wall=ground(end+direction*.16).y>end.y+max_step
		a.flight*=a.dist/action.reach
		if id==38 and a.dist<4.: a.id=34
	if id==18:
		direction=Y.cross(direction)
		if not _room_for(e,ground(e.pos+direction*1.8)) or not continuous(e.pos,ground(e.pos+direction*1.8)):
			direction=-direction
			a.dist=-1.8
		if not _room_for(e,ground(e.pos+direction*1.8)) or not continuous(e.pos,ground(e.pos+direction*1.8)): return false
	if id==20 and s.raven==e.id and s.mark>0.: a.dist=gap
	if id==23:
		a.face=e.face
		a.dist=-minf(3.,gap)
		direction=a.face
	a.point=ground(a.origin+direction*(absf(a.dist) if id==18 else a.dist))
	if id in [27,29] and not dry(a.point): return false
	if id==36: return _corridor(a)
	if id==26: return _egg_site(e,a)
	if id in [1,4,17,20,51]:
		if not _room_for(e,a.point) or absf(a.point.y-e.pos.y)>1.55: return false
		if not c.clear_line(e.pos+Y*.58,a.point+Y*.58): return false
	if id in [25,49]:
		for i in range(-5,6):
			var spot:=ground(a.point+Y.cross(direction)*i*.45)
			if not dry(spot) or not continuous(a.point,spot) or absf(spot.y-a.point.y)>.55: return false
			for side in [-1.,1.]:
				if not continuous(spot,spot+direction*side*.6): return false
	if id==31:
		var ally:=_ward_target(e)
		a.ally=ally.id
		a.point=ally.pos
		a.dist=flat(ally.pos-e.pos).length()
		if a.dist>.01: a.face=flat(ally.pos-e.pos).normalized()
	if SHOTS.has(id):
		var muzzle:Array=SHOTS[id]
		a.start=a.origin+direction*muzzle[0]+Y*muzzle[1]+Y.cross(direction)*muzzle[2]
		a.stop=a.point+Y*muzzle[4]
		if id!=29: a.stop.y=focus.y+muzzle[4]
		a.start_y=a.start.y
		a.aim_y=a.stop.y
		a.flight=.85 if id==29 else maxf(.04,a.start.distance_to(a.stop)/muzzle[3])
		if not c.clear_line(a.origin+Y*.85,a.start): return false
	if id==3 and not c.clear_line(e.pos+Y*.48,a.point+Y*.68): return false
	return true

func launch(e:Dictionary,id:int,focus:Vector3)->bool:
	var dir:=flat(focus-e.pos).normalized()
	if dir.is_zero_approx(): dir=e.face
	var a:={"id":id,"owner":e.id,"uid":s.sequence+1,"origin":e.pos,"face":dir,"t":0.,"dist":0.,
		"lead":0.,"flight":TRAVEL.get(id,0.),"point":focus,"start_y":e.pos.y,"aim_y":focus.y,
		"hit":false,"hits":{},"done":false,"released":false,"broken":-1.,"ally":"","health":[],
		"from":e.pos,"start":e.pos,"stop":focus,"blocked":false,"spawned":false,"from_yaw":e.face}
	if not _prepare(a,e,focus): return false
	id=a.id
	var action:Dictionary=Skills[id]
	a.wind=(Skills[34].wind if id==38 else action.wind)+a.lead
	var span:float=STEP
	if a.flight>0.: span=a.flight
	match id:
		25: a.health=[10.,10.]
		26: a.health=[18.]
		35: span=0.
		36: span=.35
		37: span=1.1+STEP
		38: span=a.flight+1.2+a.dist/8.
	a.recovery=a.wind+span
	a.finish=a.recovery+_recovery(e,id)
	a.duration=a.finish
	if id==25: a.duration=a.wind+4.35
	if id==26: a.duration=a.wind+3.25
	if id==31: a.duration=a.wind+5.35
	var cooldown_scale:=1.
	if d.get("nightmare",false):
		cooldown_scale=Nightmare.BOSS_COOLDOWN if e.rank==2 else Nightmare.SKILL_COOLDOWN
		if e.get("tutorial",false): cooldown_scale=Nightmare.TUTORIAL_COOLDOWN
	if id==38:
		e.cool[34]=Skills[34].cd*cooldown_scale
		e.first_silver=false
	if id in [34,38]:
		e.silver_last=(id==38)
		e.wall_dash=a.dist<7.95
	if id==35: e.first_tide=false
	e.repeat_step=-1.
	e.unreachable=0.
	if id in [2,6]: e.used_once=true
	if id in [13,20]:
		s.rush_kind=id
		s.rush_at=d.elapsed+a.wind+a.flight
	e.cool[id]=action.cd*cooldown_scale
	if id==38: e.cool[id]+=a.wind+a.flight
	var base:=34 if id==38 else id
	e.repeats=e.repeats+1 if e.previous==base else 1
	e.previous=base
	e.cast=a.uid
	e.skill=id
	e.age=0.
	e.mode="wind"
	e.time=a.wind
	e.face=a.face
	e.aim=a.point
	e.recoil=ZERO
	e.follow=0
	e.stride=0.
	s.sequence=a.uid
	s.casts.append(a)
	Tactics.commit(e,hero.global_position,a.wind)
	if e.rank==2: c.feedback.emit("wind/%d"%(34 if id==38 else id))
	return true

func _release(e:Dictionary,a:Dictionary):
	a.released=true
	match a.id:
		26:
			if not a.get("twin",false): e.eggs+=1
		31:
			var ally:Dictionary=d.enemies.get(a.ally,{})
			if ally.is_empty() or ally.dead or e.pos.distance_to(ally.pos)>6. or not c.clear_line(e.pos+Y,ally.pos+Y*.8):
				a.done=true
				a.duration=0.
				return
			ally.shield=12. if ally==e else 18.
			ally.shield_by=e.id
			# The existing bell windup can still be interrupted with a basic hit.
			if _nightmare_ai(e) and ally.rank==1 and ally.hp<ally.max_hp:
				ally.hp=minf(ally.max_hp,ally.hp+ally.max_hp*.12)
				c.fx.burst(ally.pos+Y,Color("82ed9e"),12)

func _shot(e:Dictionary,a:Dictionary,prev:float,u:float):
	var before:=clampf(prev/a.flight,0.,1.)
	var after:=clampf(u/a.flight,0.,1.)
	var p:Vector3=a.start.lerp(a.stop,before)
	var q:Vector3=a.start.lerp(a.stop,after)
	if a.id==46:
		p.y+=.53*absf(sin(3.*PI*before))
		q.y+=.53*absf(sin(3.*PI*after))
	if a.id==29:
		p.y+=6.72*before*(1.-before)
		q.y+=6.72*after*(1.-after)
	if world.is_safe(q) or not c.clear_line(p,q) or world.ground(q)>q.y+.01:
		a.blocked=true
		a.done=true
		a.duration=0.
		c.fx.burst(p,c.fx.HEAT,8)
		return
	var h:=hero.global_position
	if a.id==29:
		if after>=1.:
			if flat(h-a.point).length()<=1.6 and absf(h.y-a.point.y)<1.65 and c.clear_line(a.stop,h+Y*.65): hit_hero(a,e)
			a.done=true
		return
	var nearest:=Geometry3D.get_closest_point_to_segment(h+Y*.78,p,q)
	if flat(nearest-h).length()<=.405 and nearest.y>=h.y-.065 and nearest.y<=h.y+1.65 and c.clear_line(nearest,h+Y*.75):
		hit_hero(a,e)
		a.impact=nearest
		a.impact_at=u
		a.done=true
	if after>=1.: a.done=true

func _movement(e:Dictionary,a:Dictionary,u:float):
	var q:=clampf(u/a.flight,0.,1.)
	var p:=ground(a.origin.lerp(a.point,q))
	var last:Vector3=e.pos
	if a.id in [1,4,17,20,51]:
		p.y=lerpf(a.origin.y,a.point.y,q)
		if a.id in [1,4,51]: p.y+=4.*q*(1.-q)*(1.05 if a.id==1 else 1.28)
		else: p.y+=.5*(1.-q)
		if not c.clear_line(last+Y*.48,p+Y*.48):
			place(e,ground(last) if dry(ground(last)) else a.origin)
			interrupt(e,.5)
			return
		place(e,p)
	elif not can_walk(e,p):
		a.blocked=true
		if a.id in [2,13,22,45]:
			interrupt(e,2.2 if a.id==22 else 1.4)
			return
		if a.id==38: a.id=34
		a.done=true
		a.duration=a.t
		e.mode="recover"
		e.time=_recovery(e,a.id)
		e.cast=0
		return
	else:
		place(e,p)
	if WIDTH.has(a.id):
		_track(a,e,last,p,WIDTH[a.id],0)
	if q>=1.:
		if a.get("rock_wall",false):
			a.blocked=true
			interrupt(e,2.2 if a.id==22 else 1.4)
			return
		if a.id in [1,4,20,51]:
			var r:float={1:1.,4:1.6,20:1.1,51:Timing.POUNCE_RADIUS}[a.id]
			if flat(hero.global_position-p).length()<=r and absf(hero.global_position.y-p.y)<1.58 and c.melee_line(p+Y*.52,hero.global_position+Y*.65): hit_hero(a,e)
			if a.id==20 and s.raven==e.id: clear_mark()
		if a.id==13:
			# A landed rush never chains directly into the turn-around claw.
			if a.hit: e.cool[14]=maxf(e.cool.get(14,0.),_recovery(e,13)+.6)
			else: e.follow=14
		if a.id==22:
			e.follow=23
			if a.get("double_charge",false):
				e.charge_again=true
				e.cool[22]=0.
		if a.id==17: e.follow=18
		if a.id==38: c.feedback.emit("wind/38")
		else: a.done=true

func _track(a:Dictionary,e:Dictionary,p:Vector3,q:Vector3,width:float,slot:int):
	var h:=hero.global_position
	var delta:=flat(h-p)
	var dir:Vector3=a.face if slot==0 else -a.face
	var along:=delta.dot(dir)
	if along<-.09 or along>flat(q-p).length()+.09 or absf(delta.dot(Y.cross(dir)))>width*.5: return
	if h.y>q.y+1.74 or h.y+1.64<q.y or not c.melee_line(q+Y*.54,h+Y*.65): return
	hit_hero(a,e,slot)

func _wave(e:Dictionary,a:Dictionary,u:float,prev:float):
	var p:=hero.global_position
	var v:=flat(p-a.origin)
	var r:=v.length()
	var speed:=8. if a.id==35 else 5.
	var height:=.55 if a.id==16 else (.6 if a.id==28 else .67)
	var band:=.7 if a.id!=28 else .6
	if a.id==16:
		if absf(v.dot(Y.cross(a.face)))>.7: return
		r=v.dot(a.face)
	if r<0. or r>a.dist+EPS or r>speed*u+EPS or r<speed*prev-band: return
	var ground_y:float=world.ground(p)
	if p.y>ground_y+height or p.y+1.64<ground_y: return
	if a.id!=35 and not continuous(a.origin,p): return
	hit_hero(a,e)

func _melee(e:Dictionary,a:Dictionary,u:float):
	var p:=hero.global_position
	var offset:=flat(p-a.origin)
	var range_m:=offset.length()
	var slot:=1 if a.id==37 and u>=1.1-EPS else 0
	if a.hits.has(slot) or u-slot*1.10>STEP+EPS: return
	if absf(p.y-a.origin.y)>1.63 or range_m>Skills[a.id].reach: return
	if ARCS.has(a.id) and range_m>.01:
		var facing:Vector3=-a.face if a.id==23 else a.face
		if facing.dot(offset.normalized())<cos(deg_to_rad(.5*ARCS[a.id])): return
	if a.id==32 and range_m<1.6: return
	if not c.melee_line(a.origin+Y*.72,p+Y*.72): return
	hit_hero(a,e,slot)

func resolve(e:Dictionary,a:Dictionary,u:float,prev:float):
	if a.done or a.broken>=0.: return
	if SHOTS.has(a.id):
		_shot(e,a,prev,u)
	elif a.id in MOBILE:
		if a.flight>0. and prev<a.flight: _movement(e,a,u)
		if a.id==38 and u>=a.flight+1.2:
			var dist:=minf(a.dist,(u-a.flight-1.2)*8.)
			var old:=maxf(0.,(prev-a.flight-1.2)*8.)
			_track(a,e,a.point-a.face*old,a.point-a.face*dist,2.2,1)
			if dist>=a.dist: a.done=true
	elif a.id in [16,28,35,47,50,56]:
		_wave(e,a,u,prev)
		if u>=a.flight: a.done=true
	elif a.id==3:
		var h:=hero.global_position
		var along:float=flat(h-a.origin).dot(a.face)
		if absf(flat(h-a.origin).dot(Y.cross(a.face)))<=.275 and along>=0. and along<=a.dist*smoothstep(0.,a.flight,u)+EPS and absf(h.y-a.origin.y)<1.25 and c.clear_line(a.origin+Y*.48,h+Y*.66):
			hit_hero(a,e)
		if u>=a.flight:
			e.after_tongue=1.
			a.done=true
	elif a.id==25:
		var off:=hero.global_position-Vector3(a.point)
		if u>=4.: a.done=true
		elif not a.hit and absf(off.dot(a.face))<=.6 and absf(off.dot(Y.cross(a.face)))<=2.25 and hero.global_position.y-world.ground(hero.global_position)<.37:
			apply_web()
			a.hit=s.web>0.
	elif a.id==26:
		if u>=2.5-EPS:
			for j in 2:
				var site:=ground(a.point+Y.cross(a.face)*(.37 if j else -.37))
				if not dry(site): site=a.point
				var baby:Dictionary=c.spawn_enemy("young_%s_%d"%[a.uid,j],"spiderling",site,e.id)
				# In nightmare, hatchlings acquire a free attack slot on their next tick.
				baby.aggro=not _nightmare_ai(e)
			if e.get("enraged",false): spore_cloud(a.point)
			a.spawned=true
			a.done=true
	elif a.id==31:
		if u>=5. or not e.aggro:
			clear_guard(a)
			a.done=true
	elif a.id==27:
		var h:=hero.global_position
		if u<=STEP and flat(h-a.point).length()<=1.45 and absf(h.y-a.point.y)<1.75 and c.melee_line(a.origin+Y,h+Y*.66): hit_hero(a,e)
	elif a.id==36:
		var p:=flat(hero.global_position-a.origin)
		var off:=absf(p.dot(Y.cross(a.face)))
		if u<.35 and off>=1.4 and off<=3.4 and p.dot(a.face)>=0. and p.dot(a.face)<=a.dist: hit_hero(a,e)
	else:
		_melee(e,a,u)
