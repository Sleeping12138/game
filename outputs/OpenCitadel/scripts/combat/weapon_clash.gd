extends RefCounted
## Resolve the contest before either side's damage, hit passives or weapon procs.
## Enemy clocks have not advanced yet in Combat.tick. A move must actually
## threaten the player at their current position, not just be in wind-up.
const Mine=preload("res://scripts/combat/abyss/footprint.gd")
const Court=preload("res://scripts/combat/crimson/patterns.gd")
const S=preload("res://scripts/combat/ember/hit_shapes.gd")
const WINDOW:=.10
const HALF_ANGLE:=55.
const RECOIL:=.20
const DISTANCE:=.67
const EPS:=.00001
const UP:=Vector3.UP

static func try_meet(w,previous:float,dt:float)->bool:
	var c=w.c
	var s:Dictionary=w.s
	if s.action not in [1,2,3,4] or c._hero_safe:return false
	var live:Vector2=w.spec.active
	if s.phase<live.x or previous>=live.y:return false
	# Compare intervals, not tick endpoints. A quick fourth cut may enter
	# the active phase partway through the same tick as the enemy's release.
	var opens:=maxf(0.,dt-(s.phase-live.x)*c.state.period)
	var closes:=minf(dt,dt-(s.phase-live.y)*c.state.period)
	var p:Vector3=w.p.global_position
	var limit:=cos(deg_to_rad(minf(HALF_ANGLE,w.spec.arc*.5)))
	var best:Dictionary={}
	var soonest:=INF
	var gap:=INF
	for e in c.near:
		if e.dead or not e.aggro or e.stun>0. or c.state.hit.has(e.id):continue
		var v:Vector3=c.flat(e.pos-p)
		var dist:=v.length()
		if dist<.01 or w.p.face.dot(v)<limit*dist:continue
		var left:=_incoming(c,e,p)
		if left+EPS<opens or left>closes+WINDOW+EPS or left>soonest:continue
		if left==soonest and (dist>gap or (dist==gap and e.id>=best.id)):continue
		if not c._target(e,p.y,p.y+c.PLAYER_H) or not c.melee_line(p+UP*.72,e.pos+UP*.72):continue
		best=e
		soonest=left
		gap=dist
	if best.is_empty():return false
	var axis:Vector3=c.flat(best.pos-p).normalized()
	# Do not move out of a second, simultaneous strike before it resolves.
	var delay:=maxf(0.,soonest-dt)
	var lock:=RECOIL+delay+dt
	# Keep only the display sample. The cast itself is retired immediately
	# so it cannot reapply damage, rebuild a warning or revive after a load.
	var pose:=_contact_pose(c,best,soonest)
	if c.ember:
		c.ember.cancel(best,lock)
		best.stun=lock
	elif c.abyss:
		var u=c.abyss.by_id[best.id]
		c.abyss.field.cancel_wind(u)
		u.rest(0.)
		best.stun=lock
	else:
		c.rules.interrupt(best,lock)
	best.follow=0
	best.stride=0.
	best.wait=lock
	var clip:String=s.clip
	var contact:=lerpf(live.x,live.y,.46)
	w.cancel()
	s.rebound={"enemy":best.id,"axis":axis,"left":RECOIL+delay,"clip":clip,"contact":contact,"pose":pose}
	s.clip=clip
	s.phase=contact
	c.state.next=RECOIL+delay
	w.p.pose(dt,false,-1.,false)
	var at:=p+axis*clampf(gap*.54,.42,1.23)+UP*1.07
	w.vfx.clash(at)
	w.vfx.update(dt,s,null,PackedVector3Array(),false)
	c.feedback.emit("clash")
	return true

static func _contact_pose(c,e:Dictionary,until:float)->Dictionary:
	var index:=0
	var phase:=.565
	if c.ember:
		var move:Dictionary=e.move_data
		index=move.n-1
		phase=.56+.44*(move.age+until-move.wind)/(move.end-move.wind+.25)
	elif c.procession:
		index=e.move_index
	elif c.abyss:
		index=c.abyss.by_id[e.id].a.k
		phase=.51 if index==0 else .553
	else:
		var a:Dictionary=c.rules.active(e)
		# Sample the downward swing before it reaches the floor. Keep the
		# rewind within the current axe beat so the hand cannot switch sides.
		var t:float=a.t+until-.038
		return {"id":a.id,"wind":a.wind,"beat":a.get("beat",0.),"at":t,"t":t}
	return {"clip":"attack" if index==0 else "skill_%d"%(index+1),"at":phase,"phase":phase}

static func _incoming(c,e:Dictionary,p:Vector3)->float:
	# No inference from the item dropped, the monster's name or attack FX.
	if c.abyss:return _mine(c.abyss,e,p)
	if c.ember:return _forge(c.ember,e,p)
	if c.procession:
		# Scissor thrust, drawn blade, scabbard tip, sleeve blades, great shears.
		if e.action_code not in [102,201,202,1000,1001,1701] or e.mode!="wind":return INF
		for v in e.volumes:
			if v.done or v.get("spent",false) or not Court.contains(v,p):continue
			if c.world.visible_at(p) and c.rules._has_sight(e) and c.clear_line(v.p+UP*.64,p+UP*.64):
				return v.at-e.age
		return INF
	# Shield guard's chop, each timed axe beat, the keeper's chain sweep.
	if e.skill not in [9,42,54]:return INF
	var a:Dictionary=c.rules.active(e)
	if a.is_empty() or a.done or a.broken>=0.:return INF
	var v:Vector3=c.flat(p-a.origin)
	if absf(p.y-a.origin.y)>1.63 or v.length()>c.rules.Skills[a.id].reach:return INF
	if v.normalized().dot(a.face)<cos(deg_to_rad(c.rules.ARCS[a.id]*.5)):return INF
	for slot in (3 if a.id==42 else 1):
		var left:float=a.wind+slot*a.get("beat",0.)-a.t
		if left>=-EPS and not a.hits.has(slot):return maxf(0.,left)
	return INF

static func recoil(w,dt:float):
	var c=w.c
	var s:Dictionary=w.s
	var r:Dictionary=s.rebound
	var before:=clampf(r.left/RECOIL,0.,1.)
	r.left=maxf(0.,r.left-dt)
	var after:=clampf(r.left/RECOIL,0.,1.)
	# Integrate the same deceleration at any physics rate. Check both
	# paths independently so a wall behind one fighter cannot move the other.
	var travel:Vector3=r.axis*DISTANCE*(before*before-after*after)
	var e:Dictionary=c.d.enemies.get(r.enemy,{})
	if not travel.is_zero_approx():
		var n:=maxi(1,ceili(travel.length()/.10))
		for i in n:
			var end:Vector3=c.rules.ground(w.p.global_position-travel/n)
			if c.rules.dry(end):c._nudge_player(-travel/n)
			if not e.is_empty() and not e.dead and e.stun>0.:c.rules.walk(e,travel/n)
	s.clip=r.clip
	var pull:=1.-after*after
	s.phase=r.contact-.19*pull
	if r.pose.has("t"):r.pose.t=r.pose.at-.098*pull
	else:r.pose.phase=r.pose.at-.22*pull
	c.state.next=r.left
	if r.left<=EPS:
		s.erase("rebound")
		w.finish()
	w.p.pose(dt,false,-1.,false)
	w.vfx.update(dt,s,null,PackedVector3Array(),false)

static func _mine(mine,e:Dictionary,p:Vector3)->float:
	if e.abyss_id!=7 or not mine.by_id.has(e.id):return INF
	var u=mine.by_id[e.id]
	if u.mode!="action":return INF
	var elevation:float=p.y-mine.world.ground(p)
	for z in mine.field.list:
		if z.unit!=u or z.cast!=u.counter or z.expired or z.on:continue
		if z.tag not in ["swing","pick"] or z.hits.has(z.group):continue
		if elevation>=-.16 and elevation<=z.height and Mine.reachable(mine.world,z.shape,p,z.bridge):
			return z.wind-z.age
	return INF

# The forge resolves instantaneous strikes. Use each beat's actual release
# flag, projected origin and sector/lane, including gaps between repeated cuts.
static func _forge(forge,e:Dictionary,p:Vector3)->float:
	if not e.has("move_data"):return INF
	var a:Dictionary=e.move_data
	var t:float=a.age-a.wind
	if t < -WINDOW-forge.dt-EPS:return INF
	var origin:Vector3=e.pos
	var aim:Vector3=a.dir
	var shape:Vector4
	var when:=0.
	var key:="start"
	# Enemy index followed by the one-based move number in ember/moves.gd.
	match e.ember_id*10+a.n:
		101:shape=S.lane(S.GUARD)
		102:
			if not a.has("counter"):return INF
			key="sweep"
			when=a.counter
			shape=S.sector(S.COUNTER)
		111:
			if a.done.has("start"):
				key="twice"
				when=.65
			shape=S.sector(S.SPIN)
		112:
			key="cut"
			when=.9
			aim=forge.aim_toward(a.target-origin,aim)
			shape=S.sector(S.DANCE)
		131:shape=S.sector(S.SHEAR)
		132,151,172: # Shears, heated sword, hammer rhythm.
			var beat:=0
			while a.done.has(str(beat)):beat+=1
			if beat>2:return INF
			key=str(beat)
			when=beat*.55
			if e.ember_id==13:
				if beat>1 or when-t>WINDOW+forge.dt+EPS:return INF
				origin=forge.projected(e,aim,S.SNIP_STEP)
				shape=S.sector(S.SNIP)
			elif e.ember_id==15:
				shape=S.sector(S.hot_blade(e.get("heat",0.)>when-t,beat))
			else:
				when=S.RHYTHM[beat]
				aim=aim.rotated(UP,S.HAMMERS[beat])
				shape=S.sector(S.SMITH)
		161:shape=S.sector(S.OAR)
		191:shape=S.sector(S.EXECUTE)
		193:shape=S.lane(S.SENTENCE)
		202: # The arsenal switches between three weapons.
			match e.get("tool",0):
				0:shape=S.sector(S.BLADE)
				1:
					key="axe"
					when=.5
					shape=S.sector(S.AXE)
				2:shape=S.lane(S.SPEAR)
		231,251: # Only the twin wielding the blade can clash.
			if e.ember_id==23 and not e.get("inherit",false):return INF
			key="stab"
			when=.8 if a.get("paired",false) or e.ember_id==23 else 0.
			shape=S.sector(S.TWIN_B)
		_:return INF
	if a.done.has(key) or when-t>WINDOW+forge.dt+EPS:return INF
	if not S.contains(shape,origin,aim,p) or not forge.sight(origin,p):return INF
	return when-t
