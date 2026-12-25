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
