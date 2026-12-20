extends RefCounted
## The save holds all mutable records. Scene references never enter the snapshot.
const Stats=preload("res://data/enemies.gd")
const Skills=preload("res://data/forest_actions.gd").SKILLS
const Motion=preload("res://data/movement.gd")
const Hit=preload("res://data/hit_reaction.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const ZERO=Vector3.ZERO
const EPS=.00001
const EDGE=8.8
const STEP=.18
const FLIERS=["giant_hornet","cursed_raven"]
var c
var s:Dictionary
var d:Dictionary
var water
var max_step:=.38
var hero:CharacterBody3D
var world

func attach(combat):
	c=combat
	d=c.d
	s=c.state
	hero=c.player
	world=c.world
	if c.trails: max_step=c.trails.max_step
	if world.get("_landscape"): water=world._landscape.water
	if c.trails: c.trails.water=water
	s.merge({"casts":[],"sequence":0,"poison":0,"poison_age":0.,"poison_next":0.,"poison_immunity":0.,
		"web":0.,"web_immunity":0.,"mark":0.,"raven":"","marked_at":ZERO,"rolling":false,
		"pull":0.,"pull_dir":ZERO,"rush_at":-10.,"rush_kind":0,"boss_delay":0.})
	for e in d.enemies.values(): init_actor(e)

func init_actor(e:Dictionary):
	e.merge({"cool":{},"phase":1,"skill":0,"age":0.,"cast":0,"previous":0,"repeats":0,
		"shield":0.,"shield_by":"","exposed":0.,"eggs":0,"used_once":false,"follow":0,"follow_for":0.,
		"first_tide":false,"first_silver":false,"silver_last":false,"wall_dash":false,
		"wait":0.,"unreachable":0.,"repeat_step":-1.,"after_tongue":0.,"after_silk":0.})

func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.,v.z)

func ground(at:Vector3)->Vector3:
	at.y=world.ground(at)
	return at

func dry(p:Vector3)->bool:
	return p.y > -4.5 and (not water or not water.covers_feet(p+Y*.02)) and not world.is_safe(p)

func continuous(a:Vector3,b:Vector3,avoid_water:=true)->bool:
	var prev:=ground(a)
	var n:=maxi(1,ceili(flat(b-a).length()/.24))
	if prev.y < -4.5: return false
	for i in range(1,n+1):
		var p:=ground(a.lerp(b,float(i)/n))
		if absf(p.y-prev.y)>max_step+.012 or (avoid_water and not dry(p)): return false
		prev=p
	return true

func in_bounds(p:Vector3,pad:=0.)->bool:
	var v:Vector3=p-d.layout.boss
	return maxf(absf(v.x),absf(v.z))<=EDGE-pad+EPS

func restrict_player():
	if not d.locked: return
	var center:Vector3=d.layout.boss
	var diff:=hero.global_position-center
	var limit:=EDGE-.32
	diff.x=clampf(diff.x,-limit,limit)
	diff.z=clampf(diff.z,-limit,limit)
	hero.global_position=center+diff

func active(e:Dictionary)->Dictionary:
	if e.cast:
		for a in s.casts:
			if a.uid==e.cast: return a
	return {}

func has_cast(id:int)->bool:
	for a in s.casts:
		if a.id==id and a.broken<0. and not a.done: return true
	return false

func clear_mark():
	s.mark=0.
	s.raven=""
	s.marked_at=ZERO

func clear_conditions():
	for k in ["web","web_immunity","poison_age","poison_next","poison_immunity","pull"]: s[k]=0.
	s.poison=0
	s.knock=ZERO
	clear_mark()

func clear_guard(a:Dictionary):
	if a.id!=31: return
	var ally:Dictionary=d.enemies.get(a.ally,{})
	if not ally.is_empty() and ally.shield_by==a.owner:
		ally.shield=0.
		ally.shield_by=""

func remove_casts(e:Dictionary):
	for a in s.casts:
		if a.owner==e.id or a.ally==e.id:
			clear_guard(a)
			a.done=true
			a.duration=0.
	e.cast=0

func despawn_young(e:Dictionary):
	if e.kind!="broodmother": return
	for baby in d.enemies.values():
		if baby.owner==e.id and not baby.dead:
			baby.dead=true
			baby.aggro=false
			remove_casts(baby)
			c._retire(baby.id)

func on_death(e:Dictionary):
	remove_casts(e)
	despawn_young(e)
	if s.raven==e.id: clear_mark()
	if e.rank==2:
		clear_conditions()
		s.bolts.clear()

func disengage(e:Dictionary):
	remove_casts(e)
	despawn_young(e)
	if e.dead: return
	if s.raven==e.id: clear_mark()
	e.aggro=false
	e.mode="idle"
	e.skill=0
	e.lost=0.
	e.unreachable=0.
	e.follow=0
	e.stride=0.
	e.wind=0.
	e.strike=0.
	e.recoil=ZERO
	e.pos=e.home
	if c.actors.has(e.id): c.actors[e.id].body.position=e.home
	if c.trails: c.trails.forget(e.id)

func close_field():
	for e in d.enemies.values():
		if e.rank!=2 and not e.dead and (e.aggro or e.cast!=0 or e.mode!="idle"): disengage(e)
	for a in s.casts: clear_guard(a)
	s.casts.clear()
	s.bolts.clear()
	clear_conditions()

func begin(dt:float):
	var boss:Dictionary=d.enemies.get("morgas",{})
	if not boss.is_empty() and not d.boss_dead and not boss.dead and not d.locked and world.in_arena(hero.global_position):
		close_field()
		d.locked=true
		d.flawless=true
		d.safe_pos=ground(hero.global_position)
		boss.aggro=true
		boss.wait=.48
		c.feedback.emit("bell/1")
	if d.locked:
		restrict_player()
	elif c._hero_safe:
		close_field()
	if not c._hero_safe:
		_conditions(dt)

func _conditions(dt:float):
	for k in ["web_immunity","poison_immunity"]: s[k]=maxf(0.,s[k]-dt)
	var rolling:=Motion.phase(d.roll_cd)>=0.
	if s.web>0.:
		s.web-=dt
		if s.web<EPS or (s.rolling and not rolling):
			if s.rolling and not rolling:
				for a in s.casts:
					if a.id==7 and a.hit and a.broken<0.: a.broken=0.
			s.web=0.
			s.web_immunity=2.
	s.rolling=rolling
	if s.poison>0:
		s.poison_age+=dt
		s.poison_next-=dt
		if s.poison_next<=EPS:
			s.poison-=1
			s.poison_next+=1.
			if not Hit.immune(s):
				var dealt:float=c.run.hurt(2.)
				if dealt>0.:
					s.cause="poison"
					c.fx.damage(hero.global_position+Y*1.75,dealt,Color("c3ed60"))
					c.feedback.emit("hurt")
		if s.poison==0 or s.poison_age>=6.-EPS:
			s.poison=0
			s.poison_immunity=2.
	if s.mark>0.:
		s.mark-=dt
		if s.mark<EPS: clear_mark()
	if s.pull>0.:
		var delta:=minf(s.pull,dt*3.75)
		var p:=hero.global_position
		var next:Vector3=p+s.pull_dir*delta
		if rolling or not continuous(p,next) or absf(ground(next).y-p.y)>max_step+.08:
			s.pull=0.
		elif hero.move_and_collide(s.pull_dir*delta):
			s.pull=0.
		else:
			s.pull-=delta

func apply_web():
	if s.web<=0. and s.web_immunity<=0. and not Motion.evading(d.roll_cd) and not Hit.immune(s):
		s.web=1.8

func poison():
	if s.poison_immunity>0.: return
	if s.poison<=0:
		s.poison_age=0.
		s.poison_next=1.
	s.poison=3

func hit_hero(a:Dictionary,e:Dictionary,slot:=0):
	if a.hits.has(slot) or c._hero_safe or d.hp<=0.: return
	a.hits[slot]=false
	var action:int=a.id
	var raw:float=Skills[action].power
	if action==38 and slot==0: raw=Skills[34].power
	if e.weaken>0.: raw*=Stats.ROAR_POWER
	var before:float=d.hp
	var axis:Vector3=flat(hero.global_position-e.pos).normalized()
	if action==3: axis=ZERO
	c.hurt(raw,axis,e.kind)
	if d.hp>=before: return
	a.hits[slot]=true
	a.hit=true
	if action in [5,6,8,17,24]: poison()
	if action==3 and s.pull<=0.:
		s.pull=clampf(flat(e.pos-hero.global_position).length()-.9,0.,1.2)
		s.pull_dir=flat(e.pos-hero.global_position).normalized()
	if action==7:
		apply_web()
		e.after_silk=.9
	if action==19 and s.mark<=0.:
		s.mark=3.
		s.raven=e.id
		s.marked_at=ground(hero.global_position)

func interrupt(e:Dictionary,seconds:float):
	var a:=active(e)
	if not a.is_empty() and not (a.released and a.id in [25,26,31]):
		a.broken=0.
		a.duration=a.t+.55
	if e.skill==13: e.cool[14]=maxf(e.cool.get(14,0.),seconds+.6)
	if e.skill in [1,4,17,20]:
		e.pos=ground(e.pos)
	e.cast=0
	e.stun=maxf(e.stun,seconds)
	e.mode="stun"
	e.skill=0
	e.recoil=ZERO
	e.wind=0.
	e.strike=0.

func defend(e:Dictionary,amount:float,ordinary:bool)->float:
	if ordinary and e.skill==31 and e.mode=="wind":
		interrupt(e,1.6)
	if e.skill==10 and e.mode=="act":
		var dir:=flat(hero.global_position-e.pos).normalized()
		if dir.dot(e.face)>=cos(deg_to_rad(50.)): amount*=.4
		else: interrupt(e,1.)
	if e.shield>0.:
		var absorbed:=minf(e.shield,amount)
		amount-=absorbed
		e.shield-=absorbed
		if e.shield<=EPS:
			for a in s.casts:
				if a.id==31 and a.ally==e.id:
					a.duration=0.
					clear_guard(a)
	return amount

func hit_objects(reach:float,face:Vector3,origin:Vector3):
	# Only an ordinary sword stroke can sever the silk anchors or smash a sac.
	for a in s.casts:
		if not a.id in [25,26] or a.broken>=0. or not a.released or a.done: continue
		for i in a.health.size():
			var key:="fx_%d_%d"%[a.uid,i]
			if s.hit.has(key): continue
			var point:Vector3=a.point+Y*.39
			if a.id==25: point+=Y.cross(a.face)*(i*2.-1.)*2.25
			point=ground(point)+Y*.39
			var off:=flat(point-origin)
			if off.length()>reach+.21 or (off.length_squared()>.001 and face.dot(off.normalized())<Stats.SWORD_DOT) or absf(point.y-origin.y)>1.01 or not c.melee_line(origin,point): continue
			s.hit[key]=true
			a.health[i]-=c._sheet.atk
			c.fx.damage(point+Y*.35,c._sheet.atk,Color("ecf9fe"))
			c._hero_hit=true
			if a.health[i]<=0.:
				a.broken=0.
				a.duration=a.t+.55
				if a.id==26: interrupt(d.enemies[a.owner],1.6)
				break
