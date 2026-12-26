extends RefCounted
## Combat decisions run between actions. Only plain values on the existing
## enemy record survive a checkpoint. No input polling or extra RNG stream.
const Stats=preload("res://data/enemies.gd")
const Y=Vector3.UP
enum Motion { STILL, PRESS, CROSS, WITHDRAW }
enum Role { HOLD, LINE, FLANK, SHOOT, CHARGE, HEAVY, SUPPORT, STAG }

const WOODS={
	"moss_slime":Role.CHARGE,"fen_frog":Role.SHOOT,"toxic_mushroom":Role.LINE,
	"venom_spider":Role.FLANK,"goblin_guard":Role.LINE,"goblin_archer":Role.SHOOT,
	"forest_wolf":Role.FLANK,"old_treant":Role.HEAVY,"giant_hornet":Role.FLANK,
	"cursed_raven":Role.FLANK,"briar_rider":Role.CHARGE,"broodmother":Role.LINE,
	"stone_giant":Role.HEAVY,"goblin_matron":Role.SUPPORT,"morgas":Role.STAG,
	"jade_serpent":Role.FLANK,"goblin_berserker":Role.LINE,"leaf_mantis":Role.FLANK,
	"thunder_newt":Role.SHOOT,"cursed_scarecrow":Role.SUPPORT,"cursed_bear":Role.CHARGE,
	"bell_keeper":Role.HEAVY,"spiderling":Role.FLANK
}
const CAVES={
	1:Role.FLANK,2:Role.CHARGE,3:Role.SHOOT,4:Role.CHARGE,5:Role.LINE,6:Role.FLANK,
	7:Role.LINE,8:Role.SHOOT,9:Role.LINE,10:Role.HOLD,11:Role.HOLD,12:Role.SHOOT,
	13:Role.SHOOT,14:Role.FLANK,15:Role.HEAVY,16:Role.CHARGE,17:Role.LINE,
	19:Role.HEAVY,20:Role.HEAVY,21:Role.SHOOT,22:Role.HOLD,23:Role.HOLD
}
const KILNS={
	1:Role.SHOOT,2:Role.CHARGE,3:Role.SHOOT,4:Role.FLANK,5:Role.CHARGE,
	6:Role.HEAVY,7:Role.SUPPORT,8:Role.LINE,9:Role.LINE,10:Role.LINE,
	11:Role.FLANK,12:Role.HOLD,13:Role.FLANK,14:Role.SHOOT,15:Role.FLANK,
	16:Role.SHOOT,17:Role.HEAVY,18:Role.HOLD,19:Role.LINE,20:Role.SHOOT,
	21:Role.FLANK,22:Role.HEAVY,23:Role.LINE,24:Role.FLANK,25:Role.FLANK
}
const COURT={
	1:Role.FLANK,2:Role.LINE,3:Role.CHARGE,4:Role.HOLD,5:Role.HOLD,7:Role.LINE,
	8:Role.FLANK,9:Role.LINE,10:Role.FLANK,11:Role.HEAVY,12:Role.HOLD,
	13:Role.CHARGE,14:Role.SHOOT,15:Role.FLANK,16:Role.CHARGE,17:Role.SUPPORT,
	18:Role.HOLD,19:Role.HOLD,20:Role.HOLD,21:Role.SUPPORT,22:Role.HOLD
}

static func role(e:Dictionary)->int:
	if e.has("abyss_id"):return CAVES.get(e.abyss_id,Role.HOLD)
	if e.has("ember_id"):return KILNS.get(e.ember_id,Role.HOLD)
	if e.has("court_id"):return COURT.get(e.court_id,Role.HOLD)
	return WOODS.get(e.kind,Role.HOLD)

static func flat(v:Vector3)->Vector3:
	return Vector3(v.x,0.,v.z)

static func reset(e:Dictionary):
	e.erase("tactic")
	e.erase("yield_at")

static func commit(e:Dictionary,h:Vector3,wind:float):
	if e.get("tutorial",false):return
	var side:float=e.get("tactic",{}).get("side",1. if hash(e.id)%2==0 else -1.)
	e.tactic={"at":h,"from":e.pos,"time":e.clock,"wind":wind,"side":side,"spent":false}
	e.erase("yield_at")

static func motion(e:Dictionary,h:Vector3)->int:
	if not e.has("tactic") or e.clock-e.tactic.time>9.:return Motion.STILL
	var t:Dictionary=e.tactic
	var delta:=flat(h-t.at)
	if delta.length_squared()<1.44:return Motion.STILL
	# Sample both ranges from the SAME point. A lunge by the monster
	# cannot be mistaken for the player stepping in.
	var old:=flat(t.at-t.from)
	var now:=flat(h-t.from)
	var dr:=now.length()-old.length()
	if absf(dr)>1.05 and absf(dr)>.6*delta.length():
		return Motion.PRESS if dr<0. else Motion.WITHDRAW
	return Motion.CROSS

# Keep a small gap between neighbouring tells. A contender can only be
# delayed once until its next action. Paired attacks and chains bypass this.
static func yield_turn(c,e:Dictionary,wind:float)->bool:
	if e.rank==2 or e.get("tutorial",false):return false
	if e.has("yield_at"):return e.clock<e.yield_at
	for other in c.near:
		if other.id==e.id or other.dead or not other.aggro or not other.has("tactic"):continue
		if other.pos.distance_squared_to(e.pos)>49.:continue
		var t:Dictionary=other.tactic
		var age:float=other.clock-t.time
		var until:float=t.wind-age
		if until<=0.:continue
		if age<.24 or absf(until-wind)<.2:
			e.yield_at=e.clock+clampf(maxf(.26-age,until-wind+.23),.08,.45)
			return true
	return false

# Split a crowded approach into lanes, then hand the last metre back to
# the regular attack-distance rules. No world scan or path job per pawn.
static func approach(c,e:Dictionary,forward:Vector3,gap:float)->Vector3:
	if gap<2.35 or e.rank==2 or e.get("tutorial",false):return forward
	var side:=Y.cross(forward)
	var bias:=0.
	for mate in c.near:
		if mate.id==e.id or not mate.aggro or mate.dead:continue
		var delta:=flat(mate.pos-e.pos)
		if delta.length_squared()>5.29 or absf(delta.dot(forward))>1.7:continue
		var across:=side.dot(delta)
		var sign_side:=signf(across) if absf(across)>.08 else (1. if mate.id>e.id else -1.)
		bias-=sign_side*maxf(0.,1.75-absf(across))
	return (forward+side*clampf(bias,-.72,.72)).normalized()

static func _clear(c,e:Dictionary,p:Vector3,r:float)->bool:
	for mate in c.near:
		if mate.dead or mate.id==e.id:continue
		var limit:float=r+Stats.stats(mate.kind).r+.14
		if flat(mate.pos-p).length_squared()<limit*limit:return false
	return true

static func _route(c,e:Dictionary,offset:Vector3,h:Vector3,r:float)->Vector3:
	var p:Vector3=e.pos+offset
	if not _clear(c,e,p,r):return Vector3.INF
	if e.has("abyss_id"):
		var cave=c.abyss.world
		p=cave.snap(p)
		if not cave.permitted(p) or not cave.clear(p,h,.54):return Vector3.INF
		if cave.travel(e.pos,p,r,true).distance_to(p)>.1:return Vector3.INF
		return p
	var rules=c.rules
	p=rules.ground(p)
	if e.has("court_id") and not rules.path_clear(e.pos,p,r):return Vector3.INF
	if not c.clear_line(p+Y*.8,h+Y*.65):return Vector3.INF
	var prev:Vector3=e.pos
	var count:=ceili(offset.length()/.25)
	for j in range(1,count+1):
		var next:Vector3=rules.ground(e.pos+offset*(float(j)/count))
		if not rules.can_walk_from(e,prev,next):return Vector3.INF
		prev=next
	return p

static func _plan(c,e:Dictionary,h:Vector3,t:Dictionary,speed:float)->bool:
	var reaction:=motion(e,h)
	if reaction==Motion.STILL:return false
	t.spent=true
	var delta:=flat(h-e.pos)
	var gap:=delta.length()
	if gap<.6 or gap>8.6 or reaction==Motion.WITHDRAW:return false
	var f:=delta/gap
	var side:=Y.cross(f)
	var cross_step:=side.dot(flat(h-t.at))
	var preference:float=-signf(cross_step) if absf(cross_step)>.45 else t.side
	var lateral:=0.
	var back:=0.
	match role(e):
		Role.SHOOT,Role.SUPPORT:
			lateral=1.16 if reaction==Motion.PRESS else 1.43
			back=.94 if reaction==Motion.PRESS else .12
			if gap>5.6:back=-.32
		Role.FLANK:
			lateral=1.26
			back=-minf(.74,gap-1.24)
			preference=-preference
		Role.LINE:
			if reaction!=Motion.CROSS or gap<1.55:return false
			lateral=.69
			back=-minf(.62,gap-1.35)
			preference=-preference
		Role.HEAVY:
			if gap<3.1:return false
			lateral=.46
			back=-.68
		Role.CHARGE:
			if gap>4.4:return false
			lateral=1.12
			back=.56 if gap<2.45 else -.16
		Role.STAG:
			if e.previous!=37 or gap<1.3 or gap>3.3:return false
			lateral=2.31
			back=1.42
		_:return false
	var radius:float=Stats.stats(e.kind).r
	for sign_side:float in [preference,-preference]:
		var offset:=(side*lateral*sign_side-f*back).limit_length(speed*.89)
		var goal:=_route(c,e,offset,h,radius)
		if not goal.is_finite():continue
		t.goal=goal
		t.side=-sign_side
		t.started=e.clock
		return true
	return false

# One committed, short step per observation. Recheck every actual stride
# against the floor's own collision rules, including moving obstructions.
static func step(c,e:Dictionary,h:Vector3,dt:float,speed:float,u=null)->bool:
	if not e.has("tactic") or speed<=0.:return false
	var t:Dictionary=e.tactic
	if not t.has("goal") and (t.spent or not _plan(c,e,h,t,speed)):return false
	var to:=flat(t.goal-e.pos)
	var age:float=e.clock-t.started
	var pace:=speed*clampf(minf(.48+age*4.,to.length()*3.7),.43,1.)
	var move:=to.limit_length(pace*dt)
	var forward:=flat(h-e.pos).normalized()
	if to.length()<.045 or age>=1.18 or not _clear(c,e,e.pos+move,Stats.stats(e.kind).r):
		t.erase("goal")
		return false
	if u!=null:
		var cave=c.abyss.world
		var q:Vector3=cave.snap(u.p+move)
		if not cave.open(q,u.radius*.78) or cave.wet(q) or not cave.permitted(q) or absf(q.y-u.p.y)>.36:
			t.erase("goal")
			return false
		u.p=q
		u.walk+=move.length()*.48
		u.moving=true
		u.visible_pose("walk",fposmod(u.walk,1.),cave)
		return true
	if not c.rules.walk(e,move):
		t.erase("goal")
		return false
	if not forward.is_zero_approx():
		e.face=e.face.rotated(Y,clampf(e.face.signed_angle_to(forward,Y),-dt*6.,dt*6.))
	if e.has("court_id"):
		e.stride=1.
		e.steps+=move.length()/(1.36 if e.rank else 1.05)
	else:
		e.stride=fposmod(e.stride+move.length()*.61,1.)
		if e.has("ember_id"):e.moving=true
	return true

# Active tells always use the authoritative direction. While searching,
# hold the last known position and sweep the view without tracking through walls.
static func observe(e:Dictionary,h:Vector3,visible:bool,dt:float):
	if visible:
		e.last=h
		e.lost=0.
	else:
		e.lost+=dt
		reset(e)

# Feed the existing model turn controller a visual heading. Collision,
# back strikes and telegraphs always use the unmodified simulation axis.
static func gaze(e:Dictionary,mounted_at:float)->Vector3:
	if e.mode!="idle" or e.stun>0. or e.has("v3_air") or e.has("homeward"):return e.face
	if role(e)==Role.HOLD or e.kind=="leaf_mantis":return e.face
	if e.lost>0. and flat(e.last-e.pos).length()<1.1:
		return e.face.rotated(Y,sin(e.lost*4.)*.66)
	if e.aggro or e.has("patrol_to") or e.clock-mounted_at<.3:return e.face
	# A held glance, a pause, then a look to the other side.
	var beat:float=e.clock*(.91 if e.rank else 1.34)+float(hash(e.id)%71)*.1
	var arc:=.42 if role(e) in [Role.SHOOT,Role.SUPPORT] else .27
	var angle:float=(smoothstep(-.72,.72,sin(beat))*2.-1.)*arc
	return e.face.rotated(Y,angle*smoothstep(.3,1.2,e.clock-mounted_at))
