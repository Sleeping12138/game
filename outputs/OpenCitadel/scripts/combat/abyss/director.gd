extends RefCounted
## Decisions and reaction windows are separate from the choreography so
## replaying a move uses the very same mechanics as a live encounter.
const DB=preload("roster.gd")
const UP=Vector3.UP
const Natural=preload("natural.gd")
const Elite=preload("elites.gd")
const Auris=preload("auris.gd")
var c
var world
var books={}
var turn=1

func _init(test):
	c=test
	world=test.world

func register(u):
	var script=Auris if u.serial==23 else (Elite if u.rank==1 else Natural)
	books[u.uid]=script.new(c,u)

func begin(u,k:int):
	if u.dead:return
	books[u.uid].start(k)

func _flat(v:Vector3)->Vector3:return Vector3(v.x,0,v.z)
func _walkable(u,p:Vector3)->bool:
	if u.serial==11 and not world.wet(p):return false
	if u.serial==4 and world.wet(p):return false
	return world.open(p,minf(.82,u.radius*.77))

func _waypoint(u,to:Vector3)->Vector3:
	# Small cardinal grid fallback around the pillars. The continuous final
	# step is still checked against the same footprint and bank-height rule.
	if u.path_wait<=0.:
		u.path_wait=.6
		u.exit_path.clear()
		var from=Vector2i(floori(u.p.x),floori(u.p.z))
		var queue=[from]
		var seen={from:from}
		var best=from
		var best_d=world.length2(to,u.p)
		var ix=0
		while ix<queue.size() and ix<710:
			var cell=queue[ix]
			ix+=1
			var p=world.snap(Vector3(cell.x+.5,0.,cell.y+.5))
			var dist=world.length2(p,to)
			if dist<best_d:
				best=cell
				best_d=dist
			if best_d<1.:break
			for dir in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.UP,Vector2i.DOWN]:
				var n=cell+dir
				if seen.has(n):continue
				var q=world.snap(Vector3(n.x+.5,0,n.y+.5))
				if not _walkable(u,q) or absf(q.y-p.y)>.361:continue
				queue.append(n)
				seen[n]=cell
		while best!=from:
			u.exit_path.push_front(world.snap(Vector3(best.x+.5,0,best.y+.5)))
			best=seen[best]
	while not u.exit_path.is_empty() and world.length2(u.exit_path[0],u.p)<.127:
		u.exit_path.pop_front()
	return u.exit_path[0] if not u.exit_path.is_empty() else to

func _direct_route(u,to:Vector3)->bool:
	# Sight is a point ray. Travel also needs room for shoulders and,
	# for the blindfish, a continuous channel of shallow water.
	if u.path_wait>0. and not u.exit_path.is_empty():return false
	if not world.clear(u.p,to,.55):return false
	var leg=_flat(to-u.p).limit_length(2.32)
	var n=maxi(1,ceili(leg.length()/.23))
	var old=u.p
	for i in range(1,n+1):
		var v=world.snap(u.p+leg*float(i)/n)
		if not _walkable(u,v) or absf(v.y-old.y)>.361:return false
		old=v
	return true

func _chase(u,to:Vector3,speed:float,dt:float,steer:=true):
	var delta=_flat(to-u.p)
	if delta.length_squared()<.03:return
	var direct=delta.normalized()
	if steer and not _direct_route(u,to):
		var next=_waypoint(u,to)
		direct=_flat(next-u.p).normalized()
	for a in [0.,.51,-.51,.96,-.96,1.42,-1.42]:
		var dir=direct.rotated(UP,a*u.side)
		var probe=world.snap(u.p+dir*minf(delta.length(),speed*dt))
		if not _walkable(u,probe) or absf(probe.y-u.p.y)>.361:continue
		var blocked=false
		for other in c.units:
			if other==u or other.dead or other.serial==10:continue
			if world.length2(other.p,probe)<pow((other.radius+u.radius)*.96,2.) and world.length2(other.p,probe)<world.length2(other.p,u.p):
				blocked=true
		if blocked:continue
		u.p=probe
		u.moving=true
		u.walk+=dt*maxf(.7,speed*.41)
		if u.serial==6:u.face=dir
		return

func _turn(u,dir:Vector3,dt:float):
	var step=(1.83 if u.serial in [5,17,22] else 4.91)*dt
	if dir.length_squared()<.05:return
	var angle=u.face.signed_angle_to(dir,UP)
	u.face=u.face.rotated(UP,clampf(angle,-step,step)).normalized()

func _water(u,distance:float,dt:float):
	var pos=c.hero()
	if world.wet(pos) and (c.landed or c.flat(c.player.velocity).length()>.4):
		u.memory=world.snap(pos)
		u.sense=1.54
	if u.mode!="free":return
	var goal=world.nearest(pos,.38,true)
	if distance>4.49 and world.length2(goal,u.p)>.45:
		_chase(u,goal,u.row[2],dt)
	elif u.cd<=0.:
		u.pose("surface",.51,false,"fish")
	else:u.visible_pose("submerged",fposmod(u.life*.77,1.),world)

func retreat(u,force:=false)->bool:
	if u.retreat_cd>0. and not force:return false
	var v=_flat(u.p-c.hero()).normalized()
	for angle in [0.,PI*.49*u.side,-PI*.49*u.side]:
		var dir=v.rotated(UP,angle)
		var q=world.travel(u.p,u.p+dir*2.64,.45)
		if world.length2(q,u.p)<3.8:continue
		u.pose("retreat",.537,false,"",q)
		u.retreat_cd=DB.RETREAT_CD
		u.side=-u.side
		u.face=-dir
		return true
	u.pose("huddle",1.19,true)
	u.retreat_cd=DB.RETREAT_CD
	return false

func _free(u,dt:float):
	var at=c.hero()
	var delta=_flat(at-u.p)
	var distance=delta.length()
	var dir=delta.normalized() if distance>.01 else u.face
	var id=u.serial
	var desired=u.row[5]
	var speed=u.row[2]*(DB.RAGE_SPEED if u.enraged else 1.)
	u.moving=false
	var rear_sweep=(id==16 and c.chosen==1) or (id==17 and c.chosen==2)
	if id not in [10,23]:_turn(u,-dir if c.single and (rear_sweep or id==6) else dir,dt)
	if c.single:
		if u.cd<=0.:begin(u,c.chosen)
		else:u.visible_pose(u.neutral(),fposmod(u.life*.5,1.),world)
		return
	if id==11:
		_water(u,distance,dt)
		if u.moving:u.visible_pose("submerged",fposmod(u.walk,1.),world)
		return
	if id==12 and distance<1.94 and u.retreat_cd<=0.:
		retreat(u)
		return
	if id==22 and distance>3.86 and absf(delta.dot(UP.cross(u.shore)))<1.73 and absf(delta.dot(u.shore))>1.8:desired=7.6
	if id==17:desired=4.19
	if id==19 and u.next%4 in [0,3] and distance<3.45:desired=3.3
	if id==1 and c.units.size()>1 and turn!=u.uid:
		var hold=at+dir.rotated(UP,u.side*1.21)*2.72
		if world.length2(u.p,hold)>.7:_chase(u,hold,speed*.49,dt,false)
	elif id==23 or id==10:
		if u.cd<=0.:
			begin(u,choose(u,distance,dir))
			return
	else:
		var line=world.clear(u.p,at,.54)
		var obstacle_move=id in [4,16] and distance<=desired and u.blocked<=0.
		var aligned=dir.dot(u.face)>.63 or id in [6,15,16] or (id==17 and u.rear>.75)
		if u.cd<=0. and distance<=desired+.03 and (line or obstacle_move) and aligned:
			begin(u,choose(u,distance,dir))
			return
		var goal=at
		if id in [1,6] and distance>desired*.83:
			var bias=(1.31 if id==1 else 1.66)*u.side
			var side=UP.cross(dir)
			if id==6 or id==1:
				for s in [-1.,1.]:
					if world.solid(u.p+side*s*.98):bias=-s*.39
			goal=at+side*clampf(distance-desired,0.,1.)*bias
		if id==13 and not line:goal=at+UP.cross(dir)*u.side*1.16
		if id==22 and distance>2.:
			var along=delta.dot(u.shore)
			var across=UP.cross(u.shore)
			if absf(along)>1.69:
				goal=u.p+u.shore*signf(along)*2.9+across*clampf(delta.dot(across),-1.,1.)
		var pace=distance>desired*.96 or not line or (id in [1,4,6,7,16,17,19,22] and distance>1.94)
		if id==5 and not aligned:pace=true
		if pace:_chase(u,goal,speed,dt)
		elif id==1 and u.cd>.31:_chase(u,u.p+UP.cross(dir)*u.side,.96,dt,false)
	var clip=u.neutral()
	if u.moving:clip="walk"
	if id==6 and u.moving and world.solid(u.p+UP.cross(u.face)*u.side*.89):clip="cling"
	if id==17 and distance>2.86 and not u.moving:clip="high_tail"
	u.visible_pose(clip,fposmod(u.walk if u.moving else u.life/u.length_of(clip),1.),world)

func choose(u,distance:float,dir:Vector3)->int:
	var pick=0
	match u.serial:
		9:pick=u.next%2
		12:pick=u.next%2
		16:pick=1 if distance<2.83 and u.last_shot!=1 else 0
		17:
			if u.rear>.75:pick=2
			elif distance>2.47 or u.next%3==1:pick=1
		19:
			if u.next%4==3:pick=3
			elif distance>3.34:pick=2 if u.last_shot==1 else 1
			else:pick=[0,1,0,3][u.next%4]
		20:
			pick=2 if minf(distance,u.close)>1.07 and distance<2.67 and dir.dot(u.face)>.73 and u.last_shot!=2 else u.heat%2
		21:pick=[0,1,2][u.next%3]
		22:
			if absf(dir.dot(u.shore))>.66 and distance>2.2 and u.last_shot!=0:pick=0
			elif distance>3.28:pick=1
			else:pick=2 if u.last_shot!=2 else 1
		23:pick=(u.phase-1)*3+(u.next%3)
	u.next+=1
	return pick

func advance(u,dt:float):
	u.life+=dt
	u.age+=dt
	u.hurt=maxf(0.,u.hurt-dt)
	u.trim(c.d.elapsed)
	if u.dead:
		u.visible_pose("death",u.age/u.until,world)
		if u.age>u.until:u.hide()
		return
	u.cd=maxf(0.,u.cd-dt)
	u.retreat_cd=maxf(0.,u.retreat_cd-dt)
	u.sense=maxf(0.,u.sense-dt)
	u.path_wait=maxf(0.,u.path_wait-dt)
	u.blocked=maxf(0.,u.blocked-dt)
	u.guard=maxf(0.,u.guard-dt)
	u.glow=0.
	if u.lift>0. or u.vz>0.:
		u.vz-=dt*17.
		u.lift=maxf(0.,u.lift+dt*u.vz)
		if u.lift<=0.:u.vz=0.
	if u.knock.length_squared()>.0009:
		u.p=world.travel(u.p,u.p+u.knock*dt,u.radius*.74)
		u.knock=u.knock.move_toward(Vector3.ZERO,dt*14.)
	var delta=_flat(c.hero()-u.p)
	var distance=delta.length()
	u.far=u.far+dt if distance>2.55 else 0.
	u.rear=u.rear+dt if u.face.dot(delta.normalized())<-.35 else 0.
	u.close=u.close+dt if distance<2.73 else 0.
	if u.serial==11 and u.mode!="free":_water(u,distance,dt)
	if u.stun>0. and u.mode=="free":
		u.stun=maxf(0.,u.stun-dt)
		u.visible_pose("hit",1.-u.stun/.276,world)
		return
	match u.mode:
		"action":books[u.uid].update()
		"pose":_pose(u)
		"mimic":
			u.visible_pose("disguise",fposmod(u.life*.5,1.),world)
			if distance<2.63 and c.pad.presses.has("use") and world.clear(u.p,c.hero()):reveal(u)
		"free":_free(u,dt)

func reveal(u):
	if u.wake:return
	u.wake=true
	u.pose("reveal",.98)
	u.special="宝箱苏醒"
	c.fx.pop(u.p+UP*.89,1,.96)

func _pose(u):
	var t=clampf(u.age/u.until,0.,1.)
	if u.pose_start!=u.pose_end:u.p=world.snap(u.pose_start.lerp(u.pose_end,smoothstep(0.,1.,t)))
	var clip=u.pose_clip
	var phase=t
	if clip in ["overturned","buried","retract","embedded","overheat","grounded","stuck"]:phase=minf(1.,t*2.07)
	if clip=="switch" and t>=.5 and not u.pose_data.has("turned"):
		u.face=-u.face
		u.pose_data.turned=true
	if clip in ["idle","phase_2","vulnerable"]:phase=fposmod(u.age/u.length_of(clip),1.)
	if clip=="unpin" and u.age>.42:u.exposed=false
	if clip=="roost":u.lift=.72
	if clip=="drop":u.lift=.72*(1.-smoothstep(0.,1.,t))
	u.visible_pose(clip,phase,world)
	if t<1.:return
	match u.pose_to:
		"pry":u.pose("pry",1.05,true)
		"uncovered":u.pose("uncovered",1.64,true,"switch")
		"switch":u.pose("switch",.71,false,"")
		"fish":begin(u,0)
		"peek":u.pose("peek",.73,true)
		"shake":u.pose("shake",.89,true)
		"emerge":u.pose("emerge",.49,false,"shake")
		"tunnel":u.pose("tunnel",.53,false,"emerge")
		"drop":u.pose("drop",.57)
		"flat":u.pose("flat",1.29,true)
		"fallen":u.pose("fallen",1.42,true)
		"right":begin(u,2)
		"unpin":u.pose("unpin",.69)
		"cool":u.pose("cool",.87)
		"exposed":u.pose("exposed",1.78,true,"align")
		"align":u.pose("align",.73)
		"pull_free":u.pose("pull_free",.68,false,"side")
		"side":
			var q=u.p
			for s in [u.side,-u.side]:
				var p=world.travel(u.p,u.p+u.shore*s*2.41,.87)
				if world.length2(p,u.p)>world.length2(u.p,q):q=p
			u.side=-u.side
			u.pose("sidestep",.63,false,"",q)
		_:
			if clip=="cool":u.heat=0
			if clip=="align":u.beams=0
			if clip=="shake":u.blocked=1.93
			if clip=="rage":u.enraged=true
			if u.serial==23 and clip in ["split","shed"]:u.next=0
			u.rest(.22 if clip in ["drop","reveal","split","shed","switch"] else .73)

func force(u):
	if u.dead:return
	c.field.clear(u)
	u.trails.clear()
	u.a={}
	u.lift=0.
	u.glow=0.
	match u.serial:
		1:u.pose("brake",1.,true)
		2:u.pose("grounded",1.67,true)
		3:u.pose("retract",1.43,false,"peek")
		4:u.pose("submerge",.65,false,"tunnel")
		5:u.pose("stuck",1.14,true)
		6:u.pose("coil",1.05)
		7:u.pose("stuck",.63,true,"pry")
		8:u.pose("extinguish",1.,true)
		9:
			if u.wake:
				u.wake=false
				u.set_mode("mimic")
			else:reveal(u)
		10:u.pose("brake",.57,false,"uncovered")
		11:u.pose("surface",.84,false,"fish")
		12:retreat(u,true)
		13:u.pose("exposed",1.73,true)
		14:u.pose("deflate",.61,true,"flat")
		15:u.pose("stall",.63,false,"fallen")
		16:u.pose("overturned",2.16,true,"right")
		17:
			u.a.needle=world.ray(u.p,u.p+u.face*2.6)
			u.pose("embedded",2.,true,"unpin")
		19:
			if not u.enraged and u.roars==0:
				u.hp=minf(u.hp,u.max_hp*.49)
				c.fury(u)
			else:u.pose("pant",1.66,true)
		20:
			u.heat=3
			c.vent(u)
		21:
			u.beams=2
			u.pose("misaligned",.61,true,"exposed")
		22:u.pose("buried",1.73,true,"pull_free")
		23:c.set_phase(u,mini(3,u.phase+1),true)
