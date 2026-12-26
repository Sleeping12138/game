extends "res://scripts/combat/abyss/director.gd"
## Keep the move book shared with the trial. Only navigation and patrol
## need knowledge of the dungeon, its safe sites and the monster's home.
func _walkable(u,p:Vector3)->bool:
	if not world.permitted(p):return false
	if u.serial in [11,12,22] and world.length2(p,u.spawn)>64.:return false
	return super._walkable(u,p)

func _water(u,distance:float,dt:float):
	if world.active_fish!=u.spawn:
		world.active_fish=u.spawn
		world.bank_target=Vector3.INF
	super._water(u,distance,dt)

func idle(e:Dictionary,u,dt:float):
	u.life+=dt
	u.hurt=maxf(0.,u.hurt-dt)
	u.moving=false
	var clip=u.neutral()
	if u.serial==9 and not u.wake:clip="disguise"
	elif u.serial==2 and u.mode=="pose" and u.pose_clip=="roost":clip="roost"
	elif u.serial==11:clip="submerged"
	elif u.rank==0 and u.serial not in [2,9,10,12] and not c.d.locked:
		e.patrol_pause=maxf(0.,e.patrol_pause-dt)
		if e.patrol_pause==0.:
			if not e.has("patrol_to"):
				var heading=Vector3.BACK.rotated(UP,(e.patrol_leg+u.uid%113)*2.4)
				var dest=u.spawn+heading*(1.44+(u.uid%5)*.22) if e.patrol_leg%2==0 else u.spawn
				e.patrol_leg+=1
				e.patrol_to=world.travel(u.p,dest,minf(.82,u.radius*.78),true)
				e.patrol_left=3.6
			var v=_flat(e.patrol_to-u.p)
			e.patrol_left-=dt
			if v.length_squared()<.06 or e.patrol_left<=0.:
				e.erase("patrol_to")
				e.patrol_pause=1.16+fposmod(u.uid*.174,1.53)
			else:
				_turn(u,v.normalized(),dt)
				if u.face.dot(v.normalized())>.55:
					_chase(u,e.patrol_to,minf(.8,u.row[2]*.43),dt,false)
					if u.moving:clip="walk"
	u.visible_pose(clip,fposmod(u.walk if u.moving else u.life/u.length_of(clip),1.),world)

const Tactics=preload("res://scripts/combat/tactics.gd")

func begin(u,k:int):
	super(u,k)
	if not u.dead and u.mode=="action":
		var e:Dictionary=c.alive[u.uid]
		Tactics.commit(e,u.a.point,u.a.release)

func choose(u,distance:float,dir:Vector3)->int:
	var slot:int=u.next%3
	var original:=super(u,distance,dir)
	var e:Dictionary=c.alive[u.uid]
	var read:=Tactics.motion(e,c.hero())
	match u.serial:
		9:
			if distance>2.85 and u.last_shot!=1:return 1
			if read==Tactics.Motion.PRESS and u.last_shot!=0:return 0
		12:
			if read==Tactics.Motion.PRESS and u.last_shot!=1:return 1
		16:
			if read==Tactics.Motion.CROSS and distance<2.94 and u.last_shot!=1:return 1
		17:
			if u.rear>.75:return 2
			if read==Tactics.Motion.PRESS and distance<2.47:return 0
		19:
			if original!=3 and distance>3.34 and read==Tactics.Motion.WITHDRAW and u.last_shot!=2:return 2
		22:
			if read==Tactics.Motion.PRESS and distance<2.6 and u.last_shot!=2:return 2
		23:
			# Reorder only the opening pair. Keep every finisher and the
			# vulnerable core at the start of phase three.
			if slot==2 or u.phase==3:return original
			var first:int=(u.phase-1)*3
			if slot==1:return first+int(u.last_shot==first)
			if u.phase==1 and distance>=1.8 and distance<=9.5:
				for j in 3:
					if dir.dot(Auris.vein(j))>.978:return 1
			if u.phase==2 and (distance>5.8 or read==Tactics.Motion.CROSS):return 4
	return original

func _free(u,dt:float):
	var e:Dictionary=c.alive[u.uid]
	if e.lost>0.:
		Tactics.reset(e)
		if u.serial in [10,11]:
			super(u,dt)
			return
		var last:=_flat(e.last-u.p)
		u.moving=false
		if last.length()>.85:
			_turn(u,last.normalized(),dt)
			_chase(u,e.last,u.row[2],dt)
		else:_turn(u,u.face.rotated(UP,cos(e.lost*4.)*dt*2.4),dt)
		u.visible_pose("walk" if u.moving else u.neutral(),fposmod(u.walk if u.moving else u.life*.5,1.),world)
		return
	var delta:=_flat(c.hero()-u.p)
	var gap:=delta.length()
	var id:int=u.serial
	if id==10 and u.cd<=0.:
		# A cart can wait briefly for a crossing, never leave its rail.
		var along:=_flat(world.rail_target(u)-u.p).normalized()
		if absf(delta.dot(UP.cross(along)))>1.22 and not e.has("yield_at"):
			e.yield_at=e.clock+.36
		if e.has("yield_at") and e.clock<e.yield_at and absf(delta.dot(UP.cross(along)))>1.22:
			u.visible_pose(u.neutral(),fposmod(u.life*.5,1.),world)
			return
	if id==11 and u.cd<=0. and u.sense<=0. and gap<=4.49:
		# Give ripples priority over an immediate blind leap in quiet water.
		if not e.has("yield_at"):e.yield_at=e.clock+.38
		if e.clock<e.yield_at:
			u.cd=dt
			_water(u,gap,dt)
			return
	if id not in [10,11,23]:
		var linked:bool=(id==1 and c.units.size()>1 and turn!=u.uid)
		var urgent:bool=(id==12 and gap<1.94) or (id==17 and u.rear>.75) or (id==16 and gap<2.83)
		if not linked and not urgent and e.has("tactic"):
			var speed:float=u.row[2]*(DB.RAGE_SPEED if u.enraged else 1.)
			if Tactics.step(c.c,e,c.hero(),dt,speed,u):
				_turn(u,delta.normalized(),dt)
				return
		if not linked and not urgent and u.cd<=0. and gap<=u.row[5] and Tactics.yield_turn(c.c,e,.9):
			u.moving=false
			_turn(u,delta.normalized(),dt)
			u.visible_pose(u.neutral(),fposmod(u.life*.5,1.),world)
			return
	super(u,dt)
