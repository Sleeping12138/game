extends RefCounted
## The save holds all mutable records. Scene references never enter the snapshot.
const Tactics=preload("res://scripts/combat/tactics.gd")
const CaveGear=preload("res://scripts/combat/cave_effects.gd")
const Stats=preload("res://data/enemies.gd")
const Timing=preload("res://data/forest_actions.gd")
const Skills=Timing.SKILLS
const Motion=preload("res://data/movement.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Hit=preload("res://data/hit_reaction.gd")
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
const ZERO=Vector3.ZERO
const EPS=.00001
const EDGE=preload("res://scripts/world/boss_arena.gd").FOREST
const STEP=.18
const FLIERS=["giant_hornet","cursed_raven"]
# Per-type overrides for the fourth cut. Generics share the lab values.
const AIR_GRAVITY:=20.
const AIR_PROFILE={
	"cursed_bear":{"resist":.7,"knock":.24},
	"bell_keeper":{"resist":.53,"knock":.4},
	"stone_giant":{"immune":true,"knock":0.},
	"old_treant":{"resist":.4,"knock":.55},
	"briar_rider":{"resist":.65,"knock":.28},
	"broodmother":{"resist":.55,"knock":.32},
	"goblin_matron":{"resist":.45,"knock":.45}
}
var c
var s:Dictionary
var d:Dictionary
var water
var max_step:=.38
var hero:CharacterBody3D
var world
var patrol_hazards:=PackedVector3Array()

func attach(combat):
	c=combat
	d=c.d
	s=c.state
	hero=c.player
	world=c.world
	if c.trails: max_step=c.trails.max_step
	if world.get("_landscape"): water=world._landscape.water
	if c.trails: c.trails.water=water
	# The active spike list is empty between pulses. Avoid the whole trap
	# while roaming, without changing trap damage during a chase.
	for obj in d.objects.values():
		if obj.kind=="spike": patrol_hazards.append(flat(obj.pos))
	s.merge({"casts":[],"sequence":0,"poison":0,"poison_age":0.,"poison_next":0.,"poison_immunity":0.,
		"web":0.,"web_immunity":0.,"mark":0.,"raven":"","marked_at":ZERO,"rolling":false,
		"pull":0.,"pull_dir":ZERO,"rush_at":-10.,"rush_kind":0,"boss_delay":0.})
	for e in d.enemies.values(): init_actor(e)

func init_actor(e:Dictionary):
	e.merge({"cool":{},"phase":1,"skill":0,"age":0.,"cast":0,"previous":0,"repeats":0,
		"patrol_leg":0,"patrol_pause":0.,
		"v":ZERO,"fall":0.,"down":0.,"pull":0.,"grace":0.,"glide":0.,
		"poise":100.,"guard_break":0.,
		"shield":0.,"shield_by":"","exposed":0.,"eggs":0,"used_once":false,"follow":0,"follow_for":0.,
		"first_tide":false,"first_silver":false,"silver_last":false,"wall_dash":false,
		"wait":0.,"unreachable":0.,"repeat_step":-1.,"after_tongue":0.,"after_silk":0.})

func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.,v.z)

func ground(at:Vector3)->Vector3:
	at.y=world.ground(at)
	return at

func dry(p:Vector3)->bool:
	return p.y > (-.7 if d.layout.get("ember_encounters",false) else -4.5) and (not water or not water.covers_feet(p+Y*.02)) and not world.is_safe(p)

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
	if d.layout.get("abyss",false) or d.layout.get("ember_encounters",false):return flat(v).length()<=d.layout.arena_radius-pad+EPS
	return maxf(absf(v.x),absf(v.z))<=EDGE-pad+EPS

func bounded_position(pos:Vector3)->Vector3:
	if not d.locked: return pos
	var center:Vector3=d.layout.boss
	var diff:=pos-center
	if d.layout.get("abyss",false) or d.layout.get("ember_encounters",false):
		return center+flat(diff).limit_length(d.layout.arena_radius-Motion.BODY_RADIUS)+Y*diff.y
	var limit:=EDGE-Motion.BODY_RADIUS
	diff.x=clampf(diff.x,-limit,limit)
	diff.z=clampf(diff.z,-limit,limit)
	return center+diff

func restrict_player():
	if d.locked: hero.global_position=bounded_position(hero.global_position)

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
	if e.kind not in ["broodmother","morgas","goblin_matron"]: return
	for baby in d.enemies.values():
		if baby.owner==e.id and not baby.dead:
			baby.erase("v3_air")
			c.cc.release(baby)
			c.homeward.clear(baby)
			baby.dead=true
			baby.aggro=false
			remove_casts(baby)
			c._retire(baby.id)

func spore_cloud(at:Vector3):
	if not s.has("spores"): s.spores=[]
	s.spores.append({"center":ground(at),"left":3.5})

func on_death(e:Dictionary):
	Tactics.reset(e)
	c.cc.release(e)
	e.erase("v3_air")
	remove_casts(e)
	despawn_young(e)
	if s.raven==e.id: clear_mark()
	if e.kind=="toxic_mushroom" and d.get("nightmare",false):
		spore_cloud(e.pos)
	if e.rank==2:
		clear_conditions()
		s.bolts.clear()

func knock_scale(e:Dictionary)->float:
	if e.rank==2 or e.get("ember_id",0) in [12,18,26] or e.get("abyss_id",0) in [10,11]: return 0.
	return AIR_PROFILE.get(e.kind,{}).get("knock",.4 if e.rank==1 else 1.)

# Position remains the navigation/loot anchor. Lift drives both the model and
# the hurt capsule. Keep the physical shape aligned on load and pool reuse.
func sync_air_shape(e:Dictionary):
	if c.actors.has(e.id):
		var shape:CollisionShape3D=c.actors[e.id].shape
		shape.position.y=shape.shape.height*.5+.025+e.lift

func _land_enemy(e:Dictionary):
	if not e.has("v3_air"): return
	e.erase("v3_air")
	e.lift=Stats.stats(e.kind).get("lift",0.)
	sync_air_shape(e)

func disengage(e:Dictionary):
	Tactics.reset(e)
	var flight:=active(e)
	_land_enemy(e)
	c.cc.release(e,true)
	remove_casts(e)
	despawn_young(e)
	if e.dead: return
	if s.raven==e.id: clear_mark()
	e.aggro=false
	e.erase("charge_again")
	e.erase("repeat_pounce")
	e.erase("patrol_to")
	e.mode="idle"
	e.skill=0
	e.lost=0.
	e.unreachable=0.
	e.follow=0
	e.stride=0.
	e.wind=0.
	e.strike=0.
	e.recoil=ZERO
	c.homeward.begin(e)
	# These attacks move the body itself above the navigation surface.
	# A cancelled leap must land before normal step-height checks resume.
	if e.has("homeward") and flight.get("id",0) in [1,4,17,20,51]:
		var below:=ground(e.pos)
		if not dry(below):below=ground(flight.origin)
		if dry(below) and not below.is_equal_approx(e.pos):
			e.homeward_landing=below
	if c.trails: c.trails.forget(e.id)

func close_field():
	for e in d.enemies.values():
		if e.rank!=2 and not e.dead and (e.aggro or e.cast!=0 or e.mode!="idle"): disengage(e)
	for a in s.casts: clear_guard(a)
	s.casts.clear()
	s.erase("spores")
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
		if Nightmare.blessed(d,"goblin_matron") and not boss.is_empty() and not boss.dead:
			boss.regen_clock=boss.get("regen_clock",0.)+dt
			if boss.regen_clock>=Nightmare.HEAL_PERIOD-EPS:
				boss.regen_clock=maxf(0.,boss.regen_clock-Nightmare.HEAL_PERIOD)
				if boss.hp<boss.max_hp:
					boss.hp=minf(boss.max_hp,boss.hp+boss.max_hp*Nightmare.HEAL_FRACTION)
					c.fx.burst(boss.pos+Y,Color("a9eb95"),18)
	elif c._hero_safe:
		close_field()
	if not c._hero_safe:
		_conditions(dt)

func _conditions(dt:float):
	for k in ["web_immunity","poison_immunity"]: s[k]=maxf(0.,s[k]-dt)
	var rolling:=Motion.phase(d.roll_cd,Motion.cooldown(d))>=0.
	if c.run.armored() or s.get("art_invincible",false):
		s.pull=0.
		s.knock=ZERO
	if c.run.armored(): s.web=0.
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
			if not Hit.immune(s) and not s.get("art_invincible",false):
				var dealt:float=CaveGear.incoming(c, 2., "poison")
				if dealt>0.:
					s.cause="poison"
					c.fx.received(hero.global_position+Y*1.75,dealt,Color("c3ed60"))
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
	if c.run.armored() or s.get("art_invincible",false): return
	if d.get("nightmare",false) and s.pull>0.: return
	if s.web<=0. and s.web_immunity<=0. and not Motion.evading(d.roll_cd,Motion.cooldown(d)) and not Hit.immune(s):
		s.web=1.8

func poison():
	if s.poison_immunity>0. or s.get("art_invincible",false): return
	if s.poison<=0:
		s.poison_age=0.
		s.poison_next=1.
	s.poison=3

func nightmare_hit(e:Dictionary,action:int,raw:float,axis:Vector3)->bool:
	if c._hero_safe or d.hp<=0. or s.get("art_invincible",false): return false
	if d.get("nightmare",false) and not e.get("tutorial",false):
		raw*=Nightmare.DAMAGE_SCALE[e.rank]
		if e.rank==2 and action in [34,38] and Nightmare.blessed(d,"briar_rider"):
			raw*=1.3
	if e.weaken>0.: raw*=Stats.ROAR_POWER
	var before:float=d.hp
	c.hurt(raw,axis,e.kind)
	if d.hp>=before: return false
	if e.rank==2 and Nightmare.blessed(d,"broodmother"): poison()
	return true

func hit_hero(a:Dictionary,e:Dictionary,slot:=0):
	if a.hits.has(slot) or c._hero_safe or d.hp<=0.: return
	a.hits[slot]=false
	# Different projectiles may land together even with separated windups.
	if d.get("nightmare",false) and not d.locked and d.elapsed<s.get("next_field_hit",0.): return
	var action:int=a.id
	var raw:float=Skills[action].power
	if action==38 and slot==0: raw=Skills[34].power
	var axis:Vector3=flat(hero.global_position-e.pos).normalized()
	if action==3: axis=ZERO
	var armored: bool = c.run.armored()
	if not nightmare_hit(e,action,raw,axis): return
	a.hits[slot]=true
	a.hit=true
	if action!=14:c.accents.landed(c.accents.forest_key(action),hero.global_position,axis)
	if d.get("nightmare",false) and not d.locked: s.next_field_hit=d.elapsed+.20
	if not armored and action==37 and slot==1 and e.phase==1 and d.get("nightmare",false):
		s.knock=axis.normalized()*5.
	if action in [5,6,8,17,24,41]: poison()
	if action==52 and not armored: s.knock=axis*6.
	if not armored and action==3 and s.pull<=0. and (not d.get("nightmare",false) or s.web<=0.):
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
	Tactics.reset(e)
	var a:=active(e)
	if not a.is_empty() and not (a.released and a.id in [25,26,31,49]):
		a.broken=0.
		a.duration=a.t+.55
		# Linked windups are cancelled along with their parent. Once
		# detached, each egg can still be broken independently.
		for echo in s.casts:
			if echo.get("parent_cast",-1)==a.uid and not echo.released:
				echo.duration=0.
	if e.skill==22: e.erase("charge_again")
	e.erase("repeat_pounce")
	if e.skill==13: e.cool[14]=maxf(e.cool.get(14,0.),seconds+.6)
	if e.skill in [1,4,17,20,51]:
		e.pos=ground(e.pos)
	e.cast=0
	e.stun=maxf(e.stun,seconds)
	e.mode="stun"
	e.skill=0
	e.recoil=ZERO
	e.wind=0.
	e.strike=0.

func defend(e:Dictionary,amount:float,ordinary:bool)->float:
	if ordinary and e.skill in [46,47] and e.mode=="wind" and flat(hero.global_position-e.pos).normalized().dot(e.face)<-.38:
		interrupt(e,1.35)
		c.fx.burst(e.pos+Y*.92-e.face*.69,Color("ffda49"),12)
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
		if a.id==49 and a.released and not a.done and a.broken<0.:
			# Cut the nearest reachable portion of the cord, including its middle.
			for j in range(-9,10):
				var strand:=ground(a.point+Y.cross(a.face)*Timing.WIRE_HALF*(j/9.))+Y*.37
				var to_wire:=flat(strand-origin)
				if to_wire.length()>reach+.15 or absf(strand.y-origin.y)>1.15: continue
				if to_wire.length()>.2 and to_wire.normalized().dot(face)<Stats.SWORD_DOT: continue
				if not c.melee_line(origin,strand): continue
				a.broken=0.
				a.duration=a.t+.55
				c._hero_hit=true
				c.fx.burst(strand,Color("ff7660"),8)
				break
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
