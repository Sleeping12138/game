extends Node3D
## Adapter for live, streamed mine encounters. The run owns health, rewards,
## player actions and save data. The shared move books own the choreography.
const Tactics=preload("res://scripts/combat/tactics.gd")
const Stats=preload("res://data/enemies.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Motion=preload("res://data/movement.gd")
const DB=preload("res://scripts/combat/abyss/roster.gd")
const Ground=preload("res://scripts/combat/abyss_ground.gd")
const Director=preload("res://scripts/combat/abyss_director.gd")
const Field=preload("res://scripts/combat/abyss/field.gd")
const Effects=preload("res://scripts/combat/abyss/effects.gd")
const Snapshot=preload("res://scripts/combat/abyss_snapshot.gd")
const UP=Vector3.UP
# The live director never forces a move, stage or debug display.
const single=false
const chosen=-1
const inspect_mode=false
const dev_boxes=false
const pad={"presses":{}}

var art=preload("res://scripts/combat/abyss/appearance.gd").new()
var c
var d:Dictionary
var player
var world
var director
var field
var fx
var units=[]
var by_id={}
var alive={}
var falling=[]
var snare=0.
var dt=0.
var landed=false
var _grounded=false
var _foot=Vector3.ZERO
var _pack={}

func setup(combat):
	c=combat
	d=c.d
	player=c.player
	world=Ground.new(c)
	director=Director.new(self)
	field=Field.new(self)
	field.released=c.accents.mine_release
	fx=Effects.new()
	add_child(fx)
	fx.setup(self)
	field.sequence=c.state.get("abyss_sequence",0)
	field.slow=c.state.get("abyss_slow",1.)
	snare=c.state.get("abyss_snare",0.)
	_pack=c.state.get("abyss_pack",{})
	_foot=hero()
	c.run.saving.connect(snapshot)

func _exit_tree():
	if is_instance_valid(c) and c.run.saving.is_connected(snapshot):
		c.run.saving.disconnect(snapshot)

# Capturing all move, hit and projectile dictionaries is only necessary at
# save time. The callback also runs when physics is paused or in hit stop.
func snapshot():
	if not is_inside_tree() or not is_same(c.run.d,d):return
	c.state.abyss_sequence=field.sequence
	c.state.abyss_slow=field.slow
	c.state.abyss_snare=snare
	c.state.abyss_pack=_pack
	for u in units:
		if u.dead:continue
		var e=alive[u.uid]
		if e.aggro:Snapshot.write(e,u,self)
		else:e.erase("abyss_record")

func hero()->Vector3:return player.global_position
func flat(p:Vector3)->Vector3:return Vector3(p.x,0.,p.z)
func speed_scale()->float:
	if c.run.armored() or c.state.get("art_invincible",false):return 1.
	return field.slow*(.24 if snare>0. else 1.)
func kick(strength:float):
	if strength>0.:c.skill_impact.emit(strength,false)

func mount(e:Dictionary,u):
	var id:int=e.abyss_id
	var token:int=e.id.hash()
	var facing:Vector3=e.face
	if id==10:facing=flat(world.rails.get(e.home,e.home)-e.home).normalized()
	if id==23:facing=Vector3(.898794,0.,-.438371)
	if facing.length_squared()<.1:facing=Vector3.BACK
	u.top_level=true
	u.art=art
	u.start(id,token,Stats.stats(e.kind),e.pos,facing)
	u.spawn=e.home
	if id==22:u.shore=world.banks.get(u.spawn,Vector3.BACK)
	u.max_hp=e.max_hp
	u.hp=e.hp
	u.row=u.row.duplicate()
	if d.get("nightmare",false):u.row[2]*=Nightmare.SPEED
	u.phase=e.phase
	u.wake=e.get("revealed",false)
	u.enraged=e.get("enraged",false)
	if u.enraged:u.roars=1
	if id==9 and u.wake:u.rest(.54)
	if id==2:u.pose("roost",.58,false,"drop")
	if id==19 and e.hp<e.max_hp*DB.APE_RAGE and not u.enraged:u.pending=true
	units.append(u)
	by_id[e.id]=u
	alive[token]=e
	director.register(u)
	if e.has("abyss_record"):
		Snapshot.restore(e,u,self)
	else:
		var clip="disguise" if u.mode=="mimic" else u.neutral()
		if id==2:clip="roost"
		if id==11:clip="submerged"
		u.visible_pose(clip,0.,world)
	_publish(e,u)

func retire(id:String):
	if not by_id.has(id):return
	var u=by_id[id]
	field.clear(u)
	by_id.erase(id)
	alive.erase(u.uid)
	director.books.erase(u.uid)
	if u.dead:
		u.reparent(self)
		falling.append(u)
	else:units.erase(u)

func _publish(e:Dictionary,u):
	e.pos=u.p
	e.face=u.face
	e.phase=u.phase
	e.mode="act" if u.mode=="action" else u.mode
	e.move=u.a.k if u.mode=="action" else -1
	e.special=u.special
	e.exposed=maxf(.001,u.until-u.age) if u.exposed else 0.
	e.revealed=u.wake
	e.enraged=u.enraged

func _forget(e:Dictionary,u):
	Tactics.reset(e)
	field.clear(u)
	u.a={}
	u.trails.clear()
	u.exit_path.clear()
	u.route.clear()
	u.path_wait=0.
	u.vz=0.
	u.lift=0.
	u.stun=0.
	u.knock=Vector3.ZERO
	u.glow=0.
	u.far=0.
	u.close=0.
	u.rear=0.
	u.heat=0
	u.beams=0
	u.p=e.pos
	u.rest(.83)
	if u.serial==2:u.pose("roost",.58,false,"drop")
	if u.serial==9 and not u.wake:u.set_mode("mimic")
	if u.serial==10:u.face=flat(world.rails.get(u.spawn,u.spawn)-u.spawn).normalized()
	if u.serial==19 and not u.enraged and e.hp<e.max_hp*DB.APE_RAGE:
		u.pending=true
		u.roars=0
	u.place(u.p,u.face)

func disengage(e:Dictionary):
	if e.dead:return
	c.rules.disengage(e)
	e.erase("abyss_record")
	e.exposed=0.
	e.move=-1
	e.special=""
	e.wait=.68
	if by_id.has(e.id):_forget(e,by_id[e.id])

func _notice(e:Dictionary,u)->bool:
	if e.rank==2:
		e.aggro=d.locked and not d.boss_dead
		return e.aggro
	if d.locked or c._hero_safe:
		if e.aggro:disengage(e)
		return false
	if u.mode=="mimic":return false
	var hard:bool=d.get("nightmare",false)
	var gap:=flat(hero()-u.p).length()
	if not e.aggro:
		var radius:float=Stats.stats(e.kind).sense
		if hard:radius=clampf(radius*1.4,9.,12.)
		if u.serial==10:radius=16.
		if e.wait>0. or gap>radius:return false
	var sees:bool=c.world.visible_at(u.p) and world.clear(u.p,hero(),.81,true)
	if not e.aggro:
		if not sees or not c.rules.can_engage(e):return false
		if not hard:
			var count:=0
			for other in c.near:
				if other.dead or not other.aggro:continue
				if other.rank==1 and e.rank==1:return false
				count+=1
			if count>=2:return false
		e.aggro=true
		e.erase("patrol_to")
		u.cd=maxf(.34,u.cd)
		if u.serial==2:u.pose("roost",.58,false,"drop")
	if sees:
		e.last=hero()
		e.lost=0.
	else:e.lost+=dt
	var leash:float=Nightmare.LEASH if hard else c.rules.LEASH
	if u.serial in [11,12,22]:leash=minf(leash,10.)
	if e.lost>=3.25 or gap>leash or flat(hero()-e.home).length()>leash+1.:
		disengage(e)
		return false
	return true

func _mimic()->Dictionary:
	if d.locked or d.hp<=0. or c.world.is_safe(hero()):return {}
	var best:=2.63*2.63
	var choice:Dictionary={}
	for e in c.near:
		if e.dead or e.abyss_id!=9 or not by_id.has(e.id):continue
		var u=by_id[e.id]
		var dist:float=world.length2(hero(),u.p)
		if u.mode=="mimic" and dist<best and absf(hero().y-u.p.y)<.87 and world.clear(u.p,hero()):
			best=dist
			choice=e
	return choice

func mimic_near()->bool:return not _mimic().is_empty()
func use_mimic()->bool:
	var e:=_mimic()
	if e.is_empty():return false
	var u=by_id[e.id]
	e.aggro=true
	director.reveal(u)
	_publish(e,u)
	return true

func rat_turn(u):
	if not alive.has(u.uid):return
	var group=alive[u.uid].group
	var index=units.find(u)
	for i in range(1,units.size()+1):
		var candidate=units[(index+i)%units.size()]
		if candidate.dead or candidate.serial!=1:continue
		var other=alive[candidate.uid]
		if other.group==group and other.aggro:
			_pack[group]=candidate.uid
			candidate.cd=maxf(.05,candidate.cd)
			return
	_pack.erase(group)

func _rat(e:Dictionary,u):
	var current=_pack.get(e.group,0)
	if not alive.has(current) or not alive[current].aggro or alive[current].group!=e.group:
		_pack[e.group]=u.uid
	director.turn=_pack[e.group]

func targetable(e:Dictionary)->bool:
	return by_id.has(e.id) and by_id[e.id].targetable and not e.dead

func parts(e:Dictionary)->Array:
	var out:=[]
	if targetable(e):by_id[e.id].hit_parts(out)
	return out

func hit_objects(reach:float,face:Vector3,origin:Vector3):
	if not d.locked:return
	for bud in field.buds:
		if bud.dead or bud.age<.16:continue
		var v:=flat(bud.pos-origin)
		if v.length()>reach+.52 or v.dot(face)<v.length()*.19:continue
		if absf(origin.y-bud.pos.y)>1.86:continue
		if world.clear(origin,bud.pos,.65):field.crack(bud)

func _shield(u,front:float)->bool:
	match u.serial:
		3:return u.pose_clip=="retract"
		5:return front>.685 and u.mode=="free"
		10:return not u.exposed
		16:return u.mode=="action" and u.a.k==0 and u.age>.51
	return false

func defend(e:Dictionary,raw:float)->float:
	if not targetable(e):return 0.
	var u=by_id[e.id]
	var front:=flat(hero()-u.p).normalized().dot(u.face)
	if _shield(u,front):
		fx.pop(u.p+u.face*u.radius+UP*.69,1,.84)
		u.guard=.19
		return raw*(.24 if u.serial==16 else .36)
	var weak:bool=u.exposed
	match u.serial:
		17:weak=weak and e.get("part","")=="tail"
		20,22:weak=weak and absf(front)<.83
		23:weak=weak or (u.phase==3 and e.get("part","")=="core")
	return raw*DB.WEAK if weak else raw

func hit(e:Dictionary,before:float,heavy:bool):
	if not by_id.has(e.id) or e.hp<=0. or before<=e.hp:return
	var u=by_id[e.id]
	u.hp=e.hp
	u.hurt=.14
	u.last_hit=d.elapsed
	var front:=flat(hero()-u.p).normalized().dot(u.face)
	match u.serial:
		2:
			if u.pose_clip=="glide":u.pose("grounded",1.51,true)
		3:
			if heavy and front>.46 and u.pose_clip!="retract":
				field.cancel_wind(u)
				u.pose("retract",1.17,false,"peek")
		8:
			if u.mode=="action" and u.age<u.a.release:
				fx.pop(u.a.spot.shape.p+UP*.18,3,1.)
				field.clear(u)
				u.pose("extinguish",1.18,true)
		9:
			if u.mode=="mimic":
				director.reveal(u)
				e.aggro=true
		12:
			if u.mode=="action" and ((u.a.k==1 and u.age<u.a.release) or heavy):
				field.cancel_wind(u)
				u.pose("huddle",1.12,true)
		14:
			if u.mode=="action" and u.age<u.a.release and heavy:
				field.clear(u)
				u.pose("deflate",.62,true,"flat")
		19:
			if not u.enraged and u.roars==0 and before/u.max_hp>=DB.APE_RAGE and u.hp/u.max_hp<DB.APE_RAGE:
				if u.mode=="action":u.pending=true
				else:fury(u)
		21:
			if u.exposed and not u.extended:
				u.extended=true
				u.until+=.89
		23:
			var stage:=DB.phase(u.hp/u.max_hp)
			if stage>u.phase:set_phase(u,stage)
	if u.rank==0 and u.mode=="free" and u.serial not in [10,11] and not _shield(u,front):
		u.stun=.266
	if u.stun>0. or u.mode=="pose":Tactics.reset(e)
	_publish(e,u)

func fury(u):
	if u.dead or u.roars>0:return
	u.pending=false
	u.roars+=1
	u.pose("rage",1.49)
	kick(.042)

func vent(u):
	field.clear(u,"droplet")
	u.pose("overheat",2.36,true,"cool")

func set_phase(u,stage:int):
	if u.dead or u.serial!=23 or stage<=u.phase:return
	field.clear(u)
	u.trails.clear()
	u.a={}
	Tactics.reset(alive[u.uid])
	u.phase=stage
	u.next=0
	u.pose("split" if stage==2 else "shed",1.69)
	u.transition=stage
	fx.pop(u.p+UP*2.58,8,1.61)
	kick(.086)

func on_death(e:Dictionary):
	e.erase("abyss_record")
	if not by_id.has(e.id):return
	var u=by_id[e.id]
	u.dead=true
	u.hp=0.
	u.pending=false
	u.set_mode("death")
	u.until=u.length_of("death")
	u.a={}
	u.trails.clear()
	field.clear(u)
	if u.serial==1 and _pack.get(e.group)==u.uid:rat_turn(u)
	fx.pop(u.p+UP*minf(u.height*.57,1.68),u.row[8],1.04+u.rank*.56)

func incoming(z,raw:float,dir:Vector3)->bool:
	if d.hp<=0. or c._hero_safe or not alive.has(z.unit.uid):return false
	var e=alive[z.unit.uid]
	if e.dead or not e.aggro or (e.rank==2)!=d.locked:return false
	var hard:bool=d.get("nightmare",false)
	if hard and not d.locked and d.elapsed<c.state.get("next_field_hit",0.):return false
	var scaled:float=raw*(1.+Stats.LEVEL_STEP*(d.floor-1))
	# Reuse original immunity, boss/nightmare scaling and skill debuffs.
	if not c.rules.nightmare_hit(e,0,scaled,dir):return false
	c.accents.landed(200+z.serial,hero(),dir)
	if hard and not d.locked:c.state.next_field_hit=d.elapsed+.2
	return true

func nudge(motion:Vector3):
	if c.run.armored() or c.state.get("art_invincible",false):return
	var destination=world.travel(hero(),hero()+motion,Motion.BODY_RADIUS)
	var delta:=flat(destination-hero())
	if delta.length_squared()>.000001:c._nudge_player(delta)

func _push_out():
	if c._hero_safe or Motion.phase(d.roll_cd,Motion.cooldown(d))>=0. or c.state.dash>0.:return
	for u in units:
		if u.dead or not u.targetable or u.serial==10 or u.lift>.47:continue
		if (u.rank==2)!=d.locked or not by_id.has(alive[u.uid].id):continue
		if u.mode=="action" and u.a.move_at>=0. and u.age>=u.a.move_at and u.age<u.a.move_end:continue
		var v:=flat(hero()-u.p)
		var limit:float=u.radius*.79+.29
		if v.length_squared()<limit*limit and absf(hero().y-u.p.y)<1.2 and world.clear(hero(),u.p):
			var toward:Vector3=v.normalized() if v.length_squared()>.0001 else u.face
			nudge(toward*minf(dt*7.2,limit-v.length()))

func _blocks():
	# Collapse rubble is transient. Resolve against swept player movement
	# without writing anything into the terrain or the navigation map.
	if d.locked:
		for stone in world.blocks:
			var v=flat(stone.p-_foot)
			var leg=flat(hero()-_foot)
			var span=v-leg.limit_length(maxf(0.,v.dot(leg.normalized())))
			var limit:float=stone.r+Motion.BODY_RADIUS*.94
			if span.length_squared()>=limit*limit:continue
			if v.length_squared()<limit*limit and flat(hero()-stone.p).length()>v.length():continue
			var keep:Vector3=_foot
			keep.y=maxf(keep.y,hero().y)
			player.global_position=keep
			break
	_foot=hero()

func begin(delta:float):
	dt=delta
	snare=maxf(0.,snare-dt)
	landed=player.is_on_floor() and not _grounded
	_grounded=player.is_on_floor()
	if c._hero_safe:
		for e in c.near:
			if e.aggro and e.rank<2 and not e.dead:disengage(e)
		snare=0.
	_blocks()

func _controlled(e:Dictionary,u)->bool:
	var held:bool=c.cc.advance(e,dt)
	if e.has("v3_air"):
		c.rules._fly_enemy(e,dt)
		held=true
	if not held and e.stun<=0.:
		u.lift=0. if u.pose_clip not in ["roost","drop"] else u.lift
		return false
	if u.mode=="action":
		field.cancel_wind(u)
		u.rest(.45)
		if u.serial==19 and u.pending:fury(u)
	u.stun=0.
	u.life+=dt
	u.p=e.pos
	u.lift=e.lift
	u.hurt=maxf(0.,u.hurt-dt)
	var rebound:Dictionary=c.rebound_pose(e)
	if not rebound.is_empty():u.visible_pose(rebound.clip,rebound.phase,world)
	else:u.visible_pose("hit",clampf(1.-e.stun/.33,0.,1.),world)
	return true

func _tick(e:Dictionary,u):
	e.clock+=dt
	for key in ["stun","flash","weaken","wait"]:
		e[key]=maxf(0.,e[key]-dt)
	var alert:=false
	if not e.has("homeward") or e.aggro:alert=_notice(e,u)
	if _controlled(e,u):
		Tactics.reset(e)
		return
	if c.homeward.step(c,e,dt):
		u.life+=dt
		u.hurt=maxf(0.,u.hurt-dt)
		u.moving=world.length2(u.p,e.pos)>.000001
		u.p=e.pos
		u.face=e.face
		u.walk=e.stride
		var clip:String="walk" if u.moving else u.neutral()
		if u.serial==11:clip="submerged"
		u.visible_pose(clip,u.walk if u.moving else fposmod(u.life,1.),world)
		return
	if not alert:
		director.idle(e,u,dt)
		return
	if u.serial==1:_rat(e,u)
	if u.mode=="free" and u.serial not in [10,11,23]:
		if e.recoil.length_squared()>.01:u.knock=e.recoil
	e.recoil=Vector3.ZERO
	if u.serial==19 and u.pending and u.mode=="free":fury(u)
	director.advance(u,dt)
	if e.rank<2 and u.mode=="free" and u.serial not in [10,11]:
		var dist:=flat(hero()-u.p).length()
		e.unreachable=e.unreachable+dt if dist>u.row[5] and not u.moving else 0.
		if e.unreachable>3.25:disengage(e)

# Screen occupancy affects only the detail of small ordinary enemies.
func _crowded()->bool:
	if not art.enabled or units.size()<8 or not is_inside_tree():return false
	var camera:=get_viewport().get_camera_3d()
	if not camera:return false
	var count:=0
	for actor in units:
		if actor.rank!=0 or actor.dead or not actor.is_visible_in_tree():continue
		if camera.is_position_in_frustum(actor.global_position+UP*actor.height*.5):
			count+=1
			if count>=8:return true
	return false

func advance(delta:float):
	dt=delta
	var crowded:=_crowded()
	for e in c.near:
		if e.dead or not by_id.has(e.id):continue
		var u=by_id[e.id]
		u.crowd=crowded and u.rank==0
		_tick(e,u)
		_publish(e,u)
	_push_out()
	_blocks()
	field.step(dt)
	c.accents.mine(field,units)
	if d.hp<=0.:field.clear()
	for u in falling.duplicate():
		director.advance(u,dt)
		if u.age>=u.until:
			falling.erase(u)
			units.erase(u)
			u.queue_free()
	fx.step(dt)
	fx.draw_all()
