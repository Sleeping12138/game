extends "res://scripts/combat/crimson/encounter.gd"
func _drift(e:Dictionary,dt:float):
	if not water or e.mode=="wind":return
	var offset:=flat(hero.global_position-e.home).limit_length(.61) if e.aggro else ZERO
	var dest:Vector3=e.home+offset
	var candidate:Vector3=e.pos.move_toward(dest,dt*1.35)
	if absf(water.level_at(candidate)-e.home.y)>.18:return
	if not water.covers_feet(ground(candidate)+Y*.02):return
	if flat(candidate-e.pos).length()>EPS:
		e.steps+=dt*.78
		e.stride=1.
	place(e,candidate)

func fade(actor:Dictionary):
	actor.body.collision_layer=0
	actor.shape.set_deferred("disabled",true)
	actor.model.fall(0.)
	fading.append({"actor":actor,"time":0.})

func restore_scene():
	effects.prime(c)
	# Setup can restore a paused trial. Rebuild visuals without advancing the
	# fight or spending a release. Never save nodes or renderer references.
	c.fx.begin()
	for e in c.near:
		if e.dead:continue
		if e.stamp_time>0.:_stamp(e)
		if e.mode!="wind" or e.action_code in [700,701,1702,1803,2002,2207]:continue
		for v in e.volumes:
			if not v.done and e.age>=v.show_at and e.age<v.at:_trace(e,v,false)
	effects.sync(self)
	c.fx.end(0.)

func _twin_hit(e:Dictionary,key:String):
	if key not in ["black","white"]:
		key="black" if e.black.distance_to(hero.position)<=e.white.distance_to(hero.position) else "white"
	if e.linked!="":
		if key!=e.linked and e.age+EPS>=e.prepare:_break(e,1.65,"kneel")
		return
	var hits:Array=e.history[key]
	hits.append(e.clock)
	while hits.size() and hits.front()<e.clock-3.:hits.pop_front()
	if hits.size()>=3 and e.cooldown.get(3,0.)<=0.:
		e.history={"black":[],"white":[]}
		e.linked=key
		e.recoil=ZERO
		e.stun=0.
		e.wait=0.
		# Interrupt an unfinished pincer before starting the joint seal.
		_cast(e,3)

func direct(e:Dictionary,ordinary:bool,cut:int,instance:Dictionary)->float:
	var key:=part_name if part_id==e.id else ""
	var factor:=1.
	for other in c.near:
		if not other.dead and other.dirge>0. and flat(hero.position-other.pos).length()<4.:
			factor=.85
			break
	part_id=""
	var hard:=heavy(ordinary,cut,instance)
	var basic:bool=ordinary and not hard and (not c.warrior or c.warrior.s.action in [0,1,2,3,4])
	var dot:=flat(hero.global_position-e.pos).normalized().dot(e.face)
	var wind:bool=e.mode=="wind"
	if s.lock_owner==e.id and ((e.court_id==7 and basic) or e.court_id==17):free_control()
	match e.court_id:
		4:
			if e.mode=="recover" and e.action_code==400 and hard and e.cooldown.get(2,0.)<=0.:
				_cast(e,2)
				e.exposed=1.65
				e.next_move=0
		8:
			if wind and e.action_code==802 and e.age>=.35 and not (ordinary and c.warrior and c.warrior.s.action==4) and not (not ordinary and cut==4) and dot>=.5 and not e.has("v3_air"):
				_break(e,1.4,"sit")
				return 1.5*factor
		9:
			if wind and e.action_code==901 and basic:_break(e,.85,"crack")
		13:
			if e.get("scattered",false):_break(e,1.2,"fold")
		14:
			if basic and ((wind and e.action_code==1400) or e.dirge>0.):
				e.breaks+=1
				if e.breaks>=2:
					e.dirge=0.
					_break(e,.85,"silence")
		15:
			if e.turn>0.:return 1.25*factor
		16:
			if e.action_code==1600 and e.get("marching",false) and hard and absf(dot)<.57:_break(e,1.6,"tip")
		17:
			if e.false_time>0.:
				e.false_time=0.
				e.crumple=.31
				c.fx.burst(e.decoy+Y,ASH,13)
		18:_twin_hit(e,key)
		20:
			if hard and not e.buds.is_empty():_wilt(e)
			if e.cut_window>0.:return 1.35*factor
		22:
			if wind and e.action_code==2202 and e.age>=.55 and dot>=.5:
				if basic:e.breaks+=1
				if hard or e.breaks>=2:_break(e,1.8,"bow")
			if e.porcelain>0. and e.phase==2:return 1.4*factor
	return factor

func after_loss(e:Dictionary,before:float):
	if e.rank!=0 or e.hp>=e.max_hp*.5 or before<e.max_hp*.5:return
	for doll in c.near:
		if doll.court_id!=9 or doll.dead or doll.id==e.id or doll.spent_tears.has(e.id):continue
		if flat(doll.pos-e.pos).length()>6.:continue
		doll.spent_tears[e.id]=true
		if doll.tear_time>0. or doll.get("holding",false):continue
		var q:=ground(e.pos)
		if not dry(q):continue
		if not path_clear(doll.pos,q):continue
		doll.tear=q
		doll.tear_time=5.


func can_engage(e:Dictionary)->bool:
	if e.rank==2:return d.locked
	var count:=0
	for other in c.near:
		if not other.aggro or other.dead or other.id==e.id:continue
		if e.court_id in [7,16,17] and other.court_id in [7,16,17]:return false
		if e.court_id in [9,14] and other.court_id in [9,14]:return false
		count+=1
		if count>=2:return false
	return not d.locked

func _reset_move(e:Dictionary):
	e.volumes=[]
	e.wind=0.
	e.strike=0.
	e.special=""
	e.travel=ZERO
	e.time=0.
	e.mode="idle"
	e.age=0.
	e.chain=-1
	e.buds=[]
	e.marching=false
	e.scattered=false
	e.linked=""
	e.holding=false
	e.heat=0
	e.tracking=false
	e.erase("landing")
	e.erase("imprint")
	e.erase("bearing")
	e.erase("route")
	e.erase("aim_at")

func _clear(e:Dictionary):
	Tactics.reset(e)
	_reset_move(e)
	for key in ["dirge","eddy","flow","turn","tear_time","beached","ink_time","false_time","porcelain","stamp_time","cut_window","grip_delay","stagger_pose","glow","rear_time","exposed"]:
		e[key]=0.
	e.erase("memory")
	e.erase("ink")
	e.scars=[]
	e.crumple=0.
	e.history={"black":[],"white":[]}
	e.rear_used=false
	e.fall_pose=""
	if s.lock_owner==e.id:free_control()
	if e.court_id==21:_remove_stamp()
	if effects:effects.retire(e.id)

func disengage(e:Dictionary):
	super(e)
	_clear(e)
	e.next_move=0
	e.wait=.24
	e.mask=0
	if e.court_id==18:
		e.paired=false
		init_actor(e)

func interrupt(e:Dictionary,seconds:float):
	_reset_move(e)
	super(e,seconds)
	e.wait=seconds+.3
	if e.court_id==15:e.next_move=e.mask
	if e.court_id==9:e.holding=false

func on_death(e:Dictionary):
	if e.court_id==21:s.last_page={"at":e.pos,"u":e.face,"time":1.1}
	if e.rank==2:
		s.return_from=e.get("mirror",e.pos+Y.cross(e.face)*2.)
		s.return_to=e.pos
		s.bride_face=e.face
		s.clearing=0.
		s.opening=0.
		free_control()
	_clear(e)
	super(e)

func begin(dt:float):
	for i in range(fading.size()-1,-1,-1):
		var f:Dictionary=fading[i]
		f.time+=dt
		f.actor.model.fall(f.time/1.1)
		if f.time>=1.1:
			f.actor.body.queue_free()
			fading.remove_at(i)
	var boss:Dictionary=d.enemies.get("crimson_boss",{})
	if not boss.is_empty() and not d.boss_dead and not boss.dead and not d.locked and world.in_arena(hero.global_position):
		close_field()
		d.locked=true
		d.safe_pos=ground(hero.global_position)
		d.flawless=true
		boss.aggro=true
		boss.wait=2.15
		boss.intro=0
		s.opening=2.15
	if s.has("last_page"):
		s.last_page.time-=dt
		if s.last_page.time<=0. or d.locked:s.erase("last_page")
	if d.locked:
		if s.opening>1.58 and s.opening-dt<=1.58:c.feedback.emit("bell/1")
		s.opening=maxf(0.,s.opening-dt)
		restrict_player()
		c.fx.arc(d.layout.boss+Y*.12,d.layout.arena_radius,.11,Color("ff7b70cf"))
	elif d.boss_dead:s.clearing=minf(3.,s.clearing+dt)
	_conditions(dt)
	s.release_grace=maxf(0.,s.release_grace-dt)
	if s.lock_time>0.:
		s.lock_time-=dt
		if s.lock_time<=EPS or c.run.armored() or Hit.locked(s):free_control()
		elif controlled("bind"):
			hero.position=Vector3(s.bind_at.x,hero.position.y,s.bind_at.z)
			hero.velocity=Y*hero.velocity.y
	var stride:=flat(hero.global_position-s.court_last).length()
	s.motion_time=dt if stride>dt*.11 else 0.
	s.court_last=hero.global_position

func _shift(e:Dictionary):
	var ratio:float=e.hp/e.max_hp
	var phase:=3 if ratio<=.35 else (2 if ratio<=.7 else 1)
	if phase<=e.phase:return
	_clear(e)
	s.opening=0.
	e.phase=phase
	e.action_code=0
	e.intro=0
	e.next_move=(phase-1)*4
	e.wait=1.8
	e.stun=0.
	e.mode="phase"
	if phase==3:place(e,e.home)
	c.fx.burst(e.pos+Y*1.55,ASH,22)

func _ally_for(e:Dictionary)->Dictionary:
	var best:={}
	for other in c.near:
		if other.rank!=0 or other.dead or other.id==e.id or other.hp>=other.max_hp:continue
		if flat(other.pos-e.pos).length()>4. or not c.clear_line(e.pos+Y*.7,other.pos+Y*.7):continue
		if best.is_empty() or other.hp/other.max_hp<best.hp/best.max_hp:best=other
	return best

func _free_current(e:Dictionary)->bool:
	for other in c.near:
		if other.id==e.id or other.dead:continue
		if other.eddy>0. or other.flow>0. or (other.mode=="wind" and other.action_code in [1200,1900]):return false
	return true

func _wide(p:Vector3,r:float)->bool:
	for i in 8:
		var q:=ground(p+Z.rotated(Y,PI*i/4.)*r)
		if not dry(q) or absf(q.y-p.y)>.55 or not c.clear_line(p+Y*.55,q+Y*.55):return false
	return true

func _legal(e:Dictionary,n:int,gap:float)->bool:
	var id:int=e.court_id
	if e.cooldown.get(n,0.)>EPS:return false
	if Patterns.CD[id][n]==0. or (id==4 and n==2) or (id==18 and n==3):return false
	if e.rank==1 and n==3 and e.hp>e.max_hp*.5:return false
	if gap>Patterns.REACH[id][n]+.01:return false
	match id*100+n:
		102:return not e.has("imprint")
		202,1002,1302:return e.rear_time>0.
		300:return landing(e.pos,e.face,clampf(gap,3.,5.),3.)!=e.pos
		401:return e.next_move==1 and e.action_code==400
		501:return water and water.covers_feet(ground(hero.position)+Y*.02)
		700:return s.motion_time>0. and s.release_grace<=0.
		702:return not controlled("roll")
		900:return e.tear_time>.6 and flat(e.tear-e.pos).length()<.68
		1100:return flat(e.moonlit-e.pos).length()<=1.45
		1200,1900:return _free_current(e)
		1600:return _path_lane(e,5.,1.1)!=ZERO
		1602:return e.grip_delay<=0. and _wide(e.pos,2.55)
		1603:return _wide(e.pos,2.3)
		1702:return e.false_time<=0. and landing(e.pos,-e.face.rotated(Y,.64),2.8,2.8)!=e.pos
		1703:return e.false_time<=0.
		1801:return path_clear(e.black,ground(e.black+e.face*3.7))
		1901:return dry(ground(hero.position))
		2002:return e.blooms<2 and e.hp<e.max_hp
		2101:return e.ink_time>=1.5
		2102:return _wide(ground(hero.position),2.15) and e.stamp_time<=0.
		2205:return e.has("memory")
	return true

# These are priorities, never new permissions. The subsequent legality
# check still owns the water, bridge, flank, health, and cooldown gates.
func _response(e:Dictionary,gap:float)->int:
	var read:=Tactics.motion(e,hero.global_position)
	if read==Tactics.Motion.STILL:return -1
	var crossing:=read==Tactics.Motion.CROSS
	var pressed:=read==Tactics.Motion.PRESS
	match e.court_id:
		1,3,7,9,11:return 2 if pressed else 0
		4:return 1 if pressed else 0
		5:return 1 if crossing else 0
		8:return 1 if pressed else 2 if crossing else 0
		10:return 1 if crossing or gap<2. else 0
		12:return 1 if pressed else 0 if crossing else 2
		14:return 2 if pressed and gap<1.35 else 1
		16:return 2 if pressed else 0
		17:return 2 if crossing or gap<1.1 else 1
		18:return 1 if crossing else 0 if pressed else 2
		19:return 2 if crossing else 1
		20:return 1 if pressed else 0
		21:return 2 if pressed else 0
		22:
			match e.phase:
				1:return 3 if crossing else 2 if pressed else 1
				2:return 6 if crossing else 4 if pressed else 7
				3:return 8 if crossing else 10 if pressed else 9
	return -1

func _choose_move(e:Dictionary,gap:float)->int:
	var id:int=e.court_id
	if e.chain>=0:return e.chain
	if e.rank==2 and e.phase==3 and e.hp<=180. and not e.used_once:return 11
	if id==5 and e.beached>0. and not e.rear_used and gap<=1.6:return 2
	if id in [2,10,13] and e.rear_time>0. and _legal(e,2,gap):return 2
	if id==15:return e.mask if _legal(e,e.mask,gap) else -1
	var options:Array=[]
	if id==22:
		var lessons:Array=[[0,2],[4],[8]][e.phase-1]
		if e.intro<lessons.size():
			var first:int=lessons[e.intro]
			return first if _legal(e,first,gap) else -1
		options=[[0,1,2,3],[4,5,7,6,0],[8,9,10]][e.phase-1].duplicate()
	else:
		for k in Patterns.CD[id].size():options.append(k)
	if options.has(e.next_move):
		while options.front()!=e.next_move:options.append(options.pop_front())
	var preferred:=_response(e,gap)
	if preferred in options and e.action_code!=id*100+preferred:
		options.erase(preferred)
		options.push_front(preferred)
	if id==19 and e.shore_next:options=[1]
	if id==16 and _bridge(e.pos):
		return 0 if _legal(e,0,gap) else -1
	if id==21 and e.ink_time>0.:options.push_front(1)
	if id==9 and e.tear_time>0.:options=[0]
	if e.rank==1 and e.hp<=e.max_hp*.5 and id!=18:options.push_front(3)
	for n in options:
		if _legal(e,n,gap):return n
	return -1

func _bridge(p:Vector3)->bool:
	return p.x>=4. and p.x<=12. and absf(p.z)<=2.05

func _path_lane(e:Dictionary,length:float,width:float)->Vector3:
	if _bridge(e.pos):
		# Road is four metres wide. A 2.2m procession can use either edge.
		if absf(e.pos.z)<.66 or absf(e.pos.z)>.92:return ZERO
		var along:Vector3=X if e.face.x>=0. else -X
		if path_clear(e.pos,ground(e.pos+along*length),width):return along
		return ZERO
	for a in [0.,.32,-.32,.61,-.61,1.1,-1.1]:
		var u:Vector3=e.face.rotated(Y,a)
		var q:=ground(e.pos+u*length)
		if not path_clear(e.pos,q,width):continue
		for k in [-1.,1.]:
			var side:Vector3=Y.cross(u)*(width+.72)*k
			if path_clear(ground(e.pos+side),ground(q+side),.7):return u
	return ZERO

func _moon_axis(e:Dictionary)->Vector3:
	for a in [0.,.52,-.52,1.05,-1.05,1.57,-1.57,2.1,-2.1,PI]:
		var axis:Vector3=e.face.rotated(Y,a)
		if path_clear(e.pos,ground(e.pos+axis*8.05),1.2):return axis
	return -GATE

func _moon_spots(e:Dictionary)->Array:
	var hero_at:=ground(hero.global_position)
	var sites:=[]
	for distance in [3.3,2.4,4.6,1.75]:
		for j in 20:
			var q:=ground(hero_at+e.face.rotated(Y,j*TAU/20.)*distance)
			if not in_bounds(q,1.42) or flat(q-e.pos).length()<1.45:continue
			if not sites.is_empty() and flat(q-sites.front()).length()<3.2:continue
			if path_clear(hero_at,q,.9) and _wide(q,1.05):
				sites.append(q)
				if sites.size()==2:return sites
	# Also search the interior if the hero is against a post.
	for j in 20:
		var q:=ground(e.home+Z.rotated(Y,j*TAU/20.)*3.8)
		if not sites.is_empty() and flat(q-sites.front()).length()<3.2:continue
		if (not sites.is_empty() or flat(q-hero_at).length()<=5.) and path_clear(hero_at,q,.43) and _wide(q,.89):
			sites.append(q)
			if sites.size()==2:break
	return sites


func _reflection(e:Dictionary,axis:Vector3)->Vector3:
	# A two-metre lateral offset remains readable against the belfry even
	# if the bride turns after her original sweep. The cast axis never rotates.
	var screen_side:=Y.cross(GATE)
	var preferred:=Y.cross(axis)
	var best:Vector3=e.pos
	var score:=-INF
	for i in 16:
		var dir:=preferred.rotated(Y,TAU*i/16.)
		var q:=ground(e.pos+dir*2.)
		if not path_clear(e.pos,q,.57) or not _wide(q,.56):continue
		var cost:=absf(screen_side.dot(dir))*1.6+absf(preferred.dot(dir))-.43*GATE.dot(dir)
		if cost>score:
			score=cost
			best=q
	return best

func _cast(e:Dictionary,index:int):
	var id:int=e.court_id
	var code:=id*100+index
	var point:=ground(hero.global_position)
	var gap:=flat(point-e.pos).length()
	if e.face.is_zero_approx():e.face=Z
	var axis:Vector3=e.face
	var side:=Y.cross(axis)
	var sites:=[]
	e.start=e.pos
	e.chain=-1
	e.recoil=ZERO
	e.wait=0.
	e.stagger_pose=0.
	e.marching=false
	e.seen_beats={}
	e.seal_index=-1
	e.steps_taken=0.
	e.travel=ZERO
	e.tracking=false
	e.erase("route")
	if code in [802,1400,2202]:e.breaks=0
	match code:
		101:e.face=flat(e.get("imprint",point)-e.pos).normalized()
		201:e.face=e.get("bearing",axis)
		300:
			point=landing(e.pos,axis,clampf(gap,3.,5.),3.)
			e.landing=point
		301:e.face=e.get("kick_dir",axis)
		502:e.rear_used=true
		700:e.still=0.
		800:
			point=landing(e.pos,axis,clampf(gap-.82,0.,3.5),0.)
			e.route=point
		1100:e.heat=0
		1200:
			point=_whirlpool(e,point)
			e.pool=point
		1300:point=landing(e.pos,axis,minf(gap,4.),.85)
		1600:
			var lane:=_path_lane(e,5.,1.1)
			if lane!=ZERO:e.face=lane
		1702:e.retreat=landing(e.pos,-axis.rotated(Y,.64),2.8,2.8)
		1800,1801,1802,1803:
			e.black0=e.black
			e.white0=e.white
			if code==1800:e.face=flat(point-e.black).normalized()
			if code==1801:
				e.face=flat(point-e.black).normalized()
				point=landing(e.black,e.face,clampf(flat(point-e.black).length()+1.35,2.85,4.84),2.85)
				e.face=flat(point-e.black).normalized()
			if code==1802:
				e.palm=posmod(floori(e.clock)+e.intro,3)-1
				e.face=flat(point-e.black).normalized()
			if code==1803:
				if e.linked=="":e.linked="black"
				e.history={"black":[],"white":[]}
		1901:
			point=landing(e.pos,axis,minf(gap,5.),.9)
			e.shore_next=false
		2002:
			e.blooms+=1
			e.buds=[]
			for u in [side,-side,-axis]:
				var q:=ground(e.pos+u*1.92)
				if not path_clear(e.pos,q):q=landing(e.pos,u,1.73,1.2)
				e.buds.append({"p":q,"alive":true})
		2102:
			if not _wide(point,2.15):point=landing(e.pos,axis,3.,1.6)
		2205:
			if not e.has("memory"):
				_cast(e,4)
				return
			point=_reflection(e,e.memory.axis)
			if point==e.pos:
				_cast(e,4)
				return
			e.mirror=point
		2207:
			sites=_moon_spots(e)
			if sites.size()!=2:
				_cast(e,4)
				return
			e.mirror=_reflection(e,axis)
			if e.mirror==e.pos:
				_cast(e,4)
				return
		2209,2211:e.face=_moon_axis(e)
	if e.face.is_zero_approx():e.face=axis
	e.special=Stats.stats(e.kind).moves[index]
	e.cooldown[index]=Patterns.CD[id][index]
	e.next_move=(index+1)%(4 if e.rank else 3)
	if id==4:e.next_move=1 if index==0 else 0
	if id==19 and index!=1:e.shore_next=true
	if id==22:
		e.intro+=1
		var sequence:Array=[[0,2,1,3],[4,5,7,6,0],[8,9,10]][e.phase-1]
		e.next_move=sequence[(sequence.find(index)+1)%sequence.size()]
		if index==11:e.used_once=true
	Patterns.new().make(e,index,point)
	Tactics.commit(e,hero.global_position,e.prepare)
	var first:Dictionary=e.volumes[0]
	match code:
		500:
			# A pole never cuts across both edges of a crossing.
			var toward:=flat(shore_drop(e)-e.pos).normalized()
			if toward!=ZERO and not _wide(ground(hero.position),1.65):
				first.axis=toward
				first.reach=minf(3.6,flat(shore_drop(e)-e.pos).length()+.64)
		800:
			var mid:=ground(e.start.lerp(point,.48)+side*.39)
			e.mid=mid if path_clear(e.start,mid) and path_clear(mid,point) else ground(e.start.lerp(point,.5))
		1600,1603,2203,2208:
			if code==2203:
				var court:float=d.layout.arena_radius
				var offset:=clampf(flat(point-e.home).dot(axis),-court*.66,court*.66)
				var radius:=sqrt(court*court-offset*offset)
				first.p=e.home+axis*offset-side*radius
				first.reach=radius*2.
			for v in e.volumes:v.flight={1600:1.12,1603:1.4,2203:2.02,2208:1.91}[code]
			e.release_end+=first.flight
			e.finish+=first.flight
		1800:first.p=e.black0
		1801:
			first.p=e.black0
			e.white_goal=point
		1802:
			first.p=e.black+Y.cross(e.face)*e.palm*1.24
		1902:
			if not _wide(e.pos,2.55):e.volumes=[e.volumes[1]]
		2201:first.sampled=true
		2206:
			var next:=_flower_point(first.p,side)
			e.volumes[1].p=next
			if flat(next-first.p).length()<4.5:e.volumes[1].done=true
			if not _wide(first.p,.72):first.done=true
		2207:
			for k in 2:e.volumes[k].p=sites[k]
		2210:
			for v in e.volumes:v.reach=minf(v.reach,7.65)
	for v in e.volumes:
		v.show_at=maxf(0.,v.at-e.prepare)
		if code==2201:v.show_at=v.sample_at
		if code in [2207,1803,2103]:v.show_at=0.
		if code==2003 and v.at>e.prepare:v.show_at=e.prepare
		if code==2211:v.show_at=0. if v.at==e.prepare else v.at-1.25
		if code==2200 and v!=first:v.show_at=e.prepare
		if code in [1800,1802]:v.show_at=e.prepare
		if code==2204 and v!=first:v.show_at=e.prepare

func _flower_point(p:Vector3,side:Vector3)->Vector3:
	for k in 16:
		var q:=ground(p+side.rotated(Y,TAU*k/16.)*4.72)
		if in_bounds(q,1.3) and _wide(q,.91) and path_clear(p,q):return q
	return p

func _whirlpool(e:Dictionary,p:Vector3)->Vector3:
	if not water:return p
	for q in [p.lerp(e.home,.64),e.home,p]:
		if flat(q-e.pos).length()>4.:continue
		var deep:=true
		for k in 6:
			if not water.covers_feet(ground(q+Z.rotated(Y,TAU*k/6.)*.58)+Y*.02):deep=false
		if deep:return q
	return e.home

func _support(e:Dictionary,v:Dictionary):
	match v.tag:
		"paper":
			e.imprint=v.p
			e.imprint_until=e.clock+2.4
		"look":e.bearing=e.face
		"tear":
			if e.tear_time>0. and flat(e.pos-e.tear).length()<.75:
				e.tear_time=0.
				e.holding=true
		"repair":
			var ally:=_ally_for(e)
			if not ally.is_empty() and e.holding:
				ally.hp=minf(ally.max_hp,ally.hp+minf(9.,ally.max_hp*.15))
				c.fx.burst(ally.pos+Y,JADE,12)
			e.holding=false
		"eddy":e.eddy=2.4
		"gather":
			e.scattered=true
			e.route=v.p
		"dirge":e.dirge=3.
		"slip":
			e.decoy=e.pos
			e.false_time=3.
			e.travel=flat(e.retreat-e.pos)
		"grow":
			for bud in e.buds:
				if bud.alive:
					e.hp=minf(e.max_hp,e.hp+5.)
					c.fx.burst(bud.p+Y*.53,JADE,6)
			e.buds=[]
		"seal":
			if e.phase_hits==0:
				e.phase_hits=1
				var before:float=d.hp
				c.hurt(15.,e.face,e.kind)
				if d.hp<before:c.accents.landed(400+e.court_id,hero.position,e.face)
		"link":e.linked=""
	c.fx.burst(v.p+Y*.48,JADE if v.tag in ["grow","repair"] else ASH,7)

func _remove_stamp():
	if is_instance_valid(barrier):
		barrier.collision_layer=0
		barrier.queue_free()
		barrier=null

func _stamp(e:Dictionary):
	if not _wide(e.stamp,2.06) or is_instance_valid(barrier):return
	barrier=StaticBody3D.new()
	barrier.name="VermilionSeal"
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(2.2,.45,2.2)
	shape.shape=box
	barrier.add_child(shape)
	barrier.position=e.stamp+Y*.225
	barrier.rotation.y=atan2(e.stamp_dir.x,e.stamp_dir.z)
	c.add_child(barrier)
	var offset:=flat(hero.global_position-e.stamp)
	if absf(offset.dot(e.stamp_dir))<1.32 and absf(offset.dot(Y.cross(e.stamp_dir)))<1.32:
		hero.position.y=maxf(hero.position.y,e.stamp.y+.46)

func _release(e:Dictionary,v:Dictionary):
	v.done=true
	c.accents.court(e,v)
	if v.has("tag"):
		_support(e,v)
		return
	var code:int=e.action_code
	if not v.has("flight"):_trace(e,v,true)
	match code:
		101:e.erase("imprint")
		201:
			e.travel=v.axis*minf(2.8,maxf(0.,flat(e.aim-e.pos).length()-.79))
			e.erase("bearing")
		300:
			e.kick_dir=flat(hero.position-v.p).normalized()
			if e.kick_dir.is_zero_approx():e.kick_dir=e.face
		301:
			place(e,v.p)
			e.erase("landing")
		501:
			e.beached=1.6
			e.bank=shore_drop(e)
			e.rear_used=false
		502:e.beached=1.6
		1101:e.exposed=1.5
		1202:
			e.bank=shore_drop(e)
			e.beached=2.
			e.exposed=2.
		1301:e.scattered=false
		1501:e.travel=e.face*2.2
		1601:e.grip_delay=1.65
		1800:
			e.black=e.white0
			e.white=e.black0
			sync_pair(e)
		1900:
			e.flow=2.5
			e.pushed=0.
			e.current=v.duplicate()
		1901:place(e,v.p)
		2001:e.cut_window=1.5
		2100:
			e.ink=v.p
			e.ink_time=4.
		2101:
			e.ink_time=0.
			e.erase("ink")
		2102:
			e.stamp=e.aim
			e.stamp_dir=v.axis
			if _wide(e.stamp,2.06):
				e.stamp_time=2.
				_stamp(e)
		2200,2204:
			if v==e.volumes[0]:
				e.memory={"axis":v.axis,"code":code}
				if code==2200:
					var new_dir:=flat(hero.position-e.pos).normalized()
					e.volumes[1].axis=(new_dir if new_dir!=ZERO else e.face).rotated(Y,.115)
		2210:
			var trail:=v.duplicate()
			trail.life=3.
			e.scars.append(trail)
		2211:
			if v==e.volumes.back():e.exposed=3.
	_damage_volume(e,v)

func _damage_volume(e:Dictionary,v:Dictionary):
	if v.get("spent",false) or d.hp<=0. or c._hero_safe:return
	var code:int=e.action_code
	if e.phase_hits>=Patterns.CAPS.get(code,99):return
	var target:=hero.global_position
	var inside:=Patterns.contains(v,target)
	if code in [2209,2211] and Patterns.passage(v,target):inside=false
	if code in [1301,2211] and target.y-world.ground(target)>.45:inside=false
	if code==2000 and flat(d.face).normalized().dot(flat(e.pos-target).normalized())<.5:inside=false
	if code==701:inside=flat(target-e.pos).length()<=3.6
	if not inside:return
	if code==2003 and e.seen_beats.has(v.at):return
	var source:Vector3=v.p
	if v.has("flight"):source=e.pos if code==1600 else v.front
	var height:float=absf(target.y-source.y)
	if height>2.15 or not world.visible_at(target):return
	if not c.clear_line(source+Y*.64,target+Y*.64):return
	if not v.has("flight") and code not in [2201,2206,2209,2211] and not _has_sight(e):return
	v.spent=true
	e.seen_beats[v.at]=true
	var before:float=d.hp
	var axis:Vector3=v.axis if v.has("span") else flat(target-v.p).normalized()
	var power:float=v.damage*(Stats.ROAR_POWER if e.weaken>0. else 1.)
	c.hurt(power,axis,e.kind)
	if d.hp>=before:return
	c.accents.landed(400+e.court_id,target,axis)
	e.phase_hits+=1
	if Hit.locked(s):
		free_control()
		return
	match code:
		701:
			control(e,"roll",1.6)
			e.glow=1.6 if s.lock_owner==e.id else 0.
		801:
			if v==e.volumes.back():shove(e.face,.65)
		802:control(e,"stun",.25)
		1601:control(e,"bind",.45)
		1700:control(e,"bind",.55)


func _parade_step(e:Dictionary,v:Dictionary,dt:float):
	var t:=clampf((e.age-v.at)/v.flight,0.,1.)
	var was:=maxf(0.,t-dt/v.flight)
	v.front=ground(v.p+v.axis*t*v.reach)
	c.accents.parade(e,v,t)
	if e.action_code==1600:
		e.marching=true
		_stride_to(e,v.front)
		if flat(e.pos-v.front).length()>.38:
			v.done=true
			e.marching=false
			return
	var depth:=flat(hero.position-v.p).dot(v.axis)
	if depth>=was*v.reach-.27 and depth<=t*v.reach+.28:_damage_volume(e,v)
	if t>=1.:
		v.done=true
		e.marching=false

func _stride_to(e:Dictionary,point:Vector3):
	var delta:=flat(point-e.pos)
	var n:=maxi(1,ceili(delta.length()/.13))
	for k in n:
		if not super_walk(e,delta/n):break
		e.steps+=delta.length()/n
		e.stride=1.

func super_walk(e:Dictionary,v:Vector3)->bool:
	var q:=ground(e.pos+v)
	if not can_walk(e,q):return false
	place(e,q)
	return true

func _twins(e:Dictionary):
	var code:int=e.action_code
	var t:=clampf(e.age/e.prepare,0.,1.)
	if code==1800:
		var w:=smoothstep(.32,1.,t)
		var n:=Y.cross(flat(e.white0-e.black0).normalized())*.32*sin(PI*w)
		e.black=ground(e.black0.lerp(e.white0,w)+n)
		e.white=ground(e.white0.lerp(e.black0,w)-n)
	if code==1801:
		var line:Vector3=e.volumes[0].axis
		e.white=ground(e.white0.lerp(e.white_goal,smoothstep(0.,.72,t))-line*2.5*smoothstep(e.prepare+.7,e.prepare+1.12,e.age))
		e.black=ground(e.black0+line*2.5*smoothstep(e.prepare,e.prepare+.42,e.age))
	if code==1803:
		var middle:Vector3=e.white0.lerp(e.black0,.5)
		for key in ["white","black"]:
			var v:Vector3=e[key+"0"]-middle
			e[key]=ground(middle+v.lerp(v.limit_length(1.35),t))
	sync_pair(e)

func _contract(e:Dictionary,dt:float)->bool:
	if e.age<e.prepare:return false
	var index:=-1
	for k in e.volumes.size():
		if Patterns.contains(e.volumes[k],hero.position):index=k
	if index<0 or e.seal_index!=index:e.seal_time=0.
	e.seal_index=index
	if index>=0:e.seal_time+=minf(dt,e.age-e.prepare)
	if e.seal_time+EPS<.45 or e.age>e.release_end+EPS:return false
	for v in e.volumes:v.done=true
	_reset_move(e)
	e.porcelain=2.2
	e.wait=2.2
	e.exposed=0.
	c.fx.burst(e.mirror+Y, CERAMIC,16)
	return true

func _step_cast(e:Dictionary,dt:float):
	e.age+=dt
	c.accents.court_wind(e)
	e.time=maxf(0.,e.prepare-e.age)
	e.wind=clampf(e.age/e.prepare,0.,1.) if e.age<e.release_end else 0.
	e.strike=0.
	var code:int=e.action_code
	if e.travel.length_squared()>EPS:
		var step:Vector3=e.travel.limit_length(dt*8.5)
		e.travel-=step
		_stride_to(e,e.pos+step)
	if e.court_id==18:_twins(e)
	match code:
		700,701:
			if e.mode=="wind":
				e.still=e.still+dt if s.motion_time<=0. else 0.
				var v:=flat(hero.position-e.pos)
				if e.still+EPS>=.35 or v.length()>3.6 or v.dot(e.face)<0. or not _has_sight(e):
					_break(e,.85,"sniff")
					return
				e.tracking=true
				if code==700:e.volumes[0].p=ground(hero.position)
		800:
			var t:=clampf(e.age/(e.prepare-.30),0.,1.)
			_stride_to(e,e.start.lerp(e.mid,t*2.) if t<.5 else e.mid.lerp(e.route,t*2.-1.))
			if t>=1.:e.volumes[0].p=e.pos
		900:
			if e.tear_time<=0. and e.mode=="wind":
				_break(e,.45,"crack")
				return
		1100:
			e.heat=mini(3,floori((e.age+EPS)/.8))
			e.seal_time=e.seal_time+dt if flat(hero.position-e.volumes[0].p).length()<=.89 else 0.
			if e.seal_time+EPS>=.5:
				_break(e,1.5,"snuffed")
				e.exposed=1.5
				return
		1300:
			if e.scattered:
				var t:=clampf((e.age-e.prepare)/.9,0.,1.)
				_stride_to(e,e.start.lerp(e.route,t))
		1901:
			if e.age<e.prepare:place(e,ground(e.start.lerp(e.aim,smoothstep(.41,1.,e.age/e.prepare))))
		2207:
			if _contract(e,dt):return
	for v in e.volumes:
		if v.done:continue
		if v.has("sample_at") and not v.get("sampled",false):
			if e.age+EPS<v.sample_at:continue
			v.sampled=true
			v.p=ground(hero.position)
		if e.age+EPS>=v.at:
			if v.has("flight"):_parade_step(e,v,dt)
			else:_release(e,v)
			e.strike=1.
		elif e.age>=v.show_at:
			if code not in [700,701,1702,1803,2002,2207]:_trace(e,v,false)
	if e.age+EPS>=e.release_end:
		if e.mode=="wind" and code==1101:e.heat=0
		if e.mode=="wind" and e.phase_hits==0 and code in [102,1002,1201]:
			e.finish=e.release_end+(1. if code==102 else 1.2)
		e.mode="recover"
		e.time=maxf(0.,e.finish-e.age)
	if e.age+EPS<e.finish:return
	e.mode="idle"
	e.wind=0.
	e.strike=0.
	e.special=""
	e.volumes=[]
	e.wait=0.
	e.tracking=false
	if code in Patterns.CHAIN:
		if code==900 and (not e.holding or _ally_for(e).is_empty()):
			e.holding=false
			return
		if code==1300:e.scattered=false
		e.chain=1
		e.next_move=1
	if e.court_id==15:
		e.turn=.75
		e.mask=(e.mask+1)%3
		e.next_move=e.mask
	if code==402:e.exposed=0.
	if code==1803:e.linked=""

func _current(e:Dictionary,dt:float):
	var eddy:bool=e.eddy>0.
	var inside:=false
	var axis:=ZERO
	if eddy and flat(hero.position-e.pool).length()<1.9:
		inside=true
		axis=Y.cross(flat(hero.position-e.pool).normalized())
		if axis.is_zero_approx():axis=Y.cross(e.face)
	if e.flow>0. and e.pushed<1.2 and Patterns.contains(e.current,hero.position):
		inside=true
		axis=e.current.axis
	if not inside:
		if s.lock_owner==e.id and controlled("current"):free_control()
		return
	if s.lock_time<=0.:control(e,"current",maxf(e.eddy,e.flow))
	if s.lock_owner!=e.id or not controlled("current") or s.rolling:return
	var step:=dt*1.1 if eddy else minf(1.2-e.pushed,dt*.61)
	var q:=ground(hero.position+axis*step)
	var now:=ground(hero.position)
	if world.is_safe(q) or q.y<now.y-max_step:return
	if dry(now) and not dry(q):return
	if water and not dry(now) and absf(water.level_at(q)-water.level_at(now))>.16:return
	var before:Vector3=hero.position
	c._nudge_player(axis*step)
	if not eddy:e.pushed+=flat(before-hero.position).length()

const CLOCKS=["stun","flash","weaken","wait","exposed","dirge","eddy","flow","turn","tear_time","ink_time","beached","false_time","porcelain","stamp_time","grip_delay","cut_window","stagger_pose","glow"]

func _timers(e:Dictionary,dt:float):
	e.clock+=dt
	e.stride=0.
	var mirror:bool=e.porcelain>0.
	var cloth:bool=e.false_time>0.
	e.crumple=maxf(0.,e.crumple-dt)
	for key in CLOCKS:
		var left:float=e[key]
		if left!=0.:e[key]=maxf(0.,left-dt)
	for k in e.cooldown:e.cooldown[k]=maxf(0.,e.cooldown[k]-dt)
	for j in range(e.scars.size()-1,-1,-1):
		e.scars[j].life-=dt
		if e.scars[j].life<=0.:e.scars.remove_at(j)
	if cloth and e.false_time<=0.:e.crumple=.31
	if mirror and e.porcelain<=0.:c.fx.burst(e.mirror+Y*1.25,CERAMIC,19)
	if e.court_id==7 and s.lock_owner!=e.id:e.glow=0.
	if e.court_id==21:
		if e.stamp_time>0. and not is_instance_valid(barrier):_stamp(e)
		elif e.stamp_time<=0. and is_instance_valid(barrier):_remove_stamp()
	if e.has("imprint") and e.clock>=e.imprint_until:e.erase("imprint")
	if e.tear_time>0. and flat(hero.global_position-e.tear).length()<=.56:
		e.tear_time=0.
		c.fx.burst(e.tear+Y*.2,RED,7)
	if e.court_id in [12,19]:_current(e,dt)
	if e.court_id==11 and not e.aggro and e.pos==e.home and not e.get("lit_checked",false) and world.visible_at(e.pos):
		e.moonlit=landing(e.home,X,1.32,.91)
		e.lit_checked=true
	if e.court_id in [5,12]:
		if e.beached>0.:place(e,e.pos.move_toward(e.bank,dt*4.2))
		elif e.pos.distance_to(e.home)>.77:place(e,e.pos.move_toward(e.home,dt*3.8))
		else:_drift(e,dt)
	if e.court_id==18 and e.mode not in ["wind","recover"]:
		var distance:=flat(e.white-e.black).length()
		if distance>2.:
			var middle:Vector3=e.black.lerp(e.white,.5)
			for k in ["black","white"]:
				var next:=ground(e[k].move_toward(middle,dt*(2. if k=="black" else 2.85)))
				if path_clear(e[k],next,.22):e[k]=next
			sync_pair(e)

func _shore_step(e:Dictionary,step:Vector3)->bool:
	if not water:return false
	var at:=ground(e.pos+step)
	if world.is_safe(at) or in_bounds(at) or not world.visible_at(at):return false
	if water.covers_feet(at+Y*.02):at.y=water.level_at(at)-.37
	if absf(at.y-e.pos.y)>.49 or absf(at.y-e.home.y)>.72:return false
	if not c.clear_line(e.pos+Y*.63,at+Y*.63):return false
	place(e,at)
	return true

func _chase(e:Dictionary,point:Vector3,dt:float,stop:float):
	if e.court_id in ROOTED or e.phase==3:return
	var delta:=flat(point-e.pos)
	var speed:float=Stats.stats(e.kind).speed
	var wet:bool=e.court_id==19 and water and water.covers_feet(ground(e.pos)+Y*.02)
	if wet:speed=2.6
	var step:=minf(dt*speed,maxf(0.,delta.length()-stop))
	if step<=EPS:return
	var direction:=delta.normalized()
	if point==hero.position and e.court_id not in [16,18,19]:
		direction=Tactics.approach(c,e,direction,delta.length())
	for a in [0.,.67,-.67,1.12,-1.12]:
		var move:=direction.rotated(Y,a)*step
		if walk(e,move) or (e.court_id==19 and _shore_step(e,move)):
			e.stride=1.
			e.steps+=step/(1.36 if e.rank else 1.05)
			e.unreachable=0.
			return
	e.unreachable+=dt
	if e.rank<2 and e.unreachable>2.2:disengage(e)

func _free_court_step(e:Dictionary,gap:float,dt:float,speed:float)->bool:
	if e.chain>=0 or e.rank==2 or not e.has("tactic") or e.court_id in ROOTED:return false
	if e.rear_time>0. and e.court_id in [2,10,13]:return false
	if e.rank==1 and e.hp<=e.max_hp*.5 and _legal(e,3,gap):return false
	match e.court_id:
		9:if e.tear_time>0.:return false
		11:if _legal(e,0,gap):return false
		16:if _bridge(e.pos):return false
		17:if _response(e,gap)==2 and _legal(e,2,gap):return false
		21:if e.ink_time>0.:return false
	return Tactics.step(c,e,hero.global_position,dt,speed)

func _think(e:Dictionary,dt:float):
	_timers(e,dt)
	if c.cc.advance(e,dt):return
	if e.has("v3_air"):
		_fly_enemy(e,dt)
		return
	if c.homeward.step(c,e,dt):return
	if (e.rank==2)!=d.locked or c._hero_safe:
		if e.aggro:disengage(e)
		return
	if e.rank==2:
		e.entrance=s.opening
		_shift(e)
	if e.stun>0. or e.turn>0. or (e.mode=="phase" and e.wait>0.):return
	if e.mode in ["stun","phase"]:e.mode="idle"
	var delta:=flat(hero.global_position-e.pos)
	var gap:=delta.length()
	var info:=Stats.stats(e.kind)
	if e.rank!=2:
		if not e.aggro:
			var sight:float=info.sense
			if e.court_id in ROOTED:sight=Patterns.REACH[e.court_id].max()+.15
			if gap>sight or not can_engage(e) or not _has_sight(e):return
			e.aggro=true
			e.wait=.35
		if gap>(6.2 if e.court_id in ROOTED else 12.) or flat(hero.global_position-e.home).length()>14. or not world.visible_at(e.pos):
			disengage(e)
			return
	var visible_target:=_has_sight(e)
	Tactics.observe(e,hero.global_position,visible_target,dt)
	var rear:bool=visible_target and delta.normalized().dot(e.face)<-.38
	e.rear_time=e.rear_time+dt if rear else 0.
	if e.mode in ["wind","recover"]:
		_step_cast(e,dt)
		if e.chain>=0 and not Hit.locked(s):_cast(e,e.chain)
		return
	if e.recoil.length_squared()>.0001:
		walk(e,e.recoil*dt*knock_scale(e))
		e.recoil=e.recoil.move_toward(ZERO,dt*16.)
		return
	if e.wait>EPS or Hit.locked(s) or e.porcelain>0.:return
	var blocked:bool=e.court_id==18 and not path_clear(e.black,e.white,.23)
	if e.court_id==18 and not blocked and flat(e.black-e.white).length()>7.:return
	if blocked:
		var f:=flat(e.white-e.black).normalized()
		var near_twin:Vector3=e.black if e.black.distance_to(hero.position)<e.white.distance_to(hero.position) else e.white
		var q:=landing(near_twin,f,1.59,1.21)
		if q!=near_twin:
			if near_twin==e.white:e.black=q
			else:e.white=q
			sync_pair(e)
	if e.court_id==9 and e.tear_time>0. and flat(e.tear-e.pos).length()>.55:
		e.face=flat(e.tear-e.pos).normalized()
		_chase(e,e.tear,dt,.41)
		return
	if e.court_id==11 and flat(e.pos-e.moonlit).length()>1.45 and gap>1.6:
		_chase(e,e.moonlit,dt,.42)
		return
	if not visible_target and e.rank!=2 and e.chain<0:
		if e.lost>=3.25:disengage(e)
		elif flat(e.last-e.pos).length()>.85 and e.court_id not in ROOTED:
			e.face=flat(e.last-e.pos).normalized()
			_chase(e,e.last,dt,.8)
		return
	if visible_target and _free_court_step(e,gap,dt,info.speed):return
	if gap>EPS and e.chain<0 and not (e.court_id==5 and e.beached>0.):e.face=delta/gap
	var choice:=_choose_move(e,gap)
	if choice>=0 and (e.chain>=0 or visible_target or (e.rank==2 and e.phase==3)):
		if e.chain<0 and e.rear_time<=0. and e.court_id not in [5,9,18,19,21] and Tactics.yield_turn(c,e,Patterns.PREPARE[e.court_id][choice]):return
		if e.court_id==5 and choice==2:e.face=-e.face
		_cast(e,choice)
		return
	if e.court_id==16 and _bridge(e.pos):
		var lane_z:=.82 if e.pos.z>=0. else -.82
		if absf(e.pos.z-lane_z)>.045:
			_chase(e,Vector3(e.pos.x,e.pos.y,lane_z),dt,.018)
		else:
			e.face=-e.face
			e.wait=.26
		return
	if e.court_id==10 and gap<3.64:
		_chase(e,e.pos+Y.cross(e.face)*2.,dt,.3)
		return
	if e.court_id==19 and e.shore_next:
		var shore:=ground(hero.position) if dry(ground(hero.position)) else shore_drop(e)
		_chase(e,shore,dt,.72)
		if flat(shore-e.pos).length()<1.36:e.shore_next=false
		return
	_chase(e,hero.position,dt,maxf(.91,info.r+.39))

func advance(dt:float):
	if c._hero_safe and not d.locked:close_field()
	for e in c.near:
		if e.dead or d.hp<=0.:continue
		_think(e,dt)
	if controlled("bind"):hero.position=Vector3(s.bind_at.x,hero.position.y,s.bind_at.z)
	restrict_player()
	effects.sync(self)

