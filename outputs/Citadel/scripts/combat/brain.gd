extends RefCounted
## Pure state machine. Stone occlusion, movement and hurt tests all use the same
## physics world as the hero. The action timer and the warning share one attack record.
const Rules = preload("res://data/enemies.gd")
const Fx = preload("res://scripts/combat/effects.gd")
const UP = Vector3.UP

static func step(c, e:Dictionary, dt:float) -> void:
	var t = Rules.TYPES[e.kind]
	e.clock += dt
	e.weaken = maxf(0,e.weaken-dt)
	e.stun = maxf(0,e.stun-dt)
	e.call_cd = maxf(0,e.call_cd-dt)
	e.flash = maxf(0,e.flash-dt)
	e.stride = 0.0
	e.strike = 0.0
	e.wind = 0.0
	if e.stun>0:
		return
	if e.recoil.length_squared()>.04:
		_move(c,e,e.recoil*dt)
		e.recoil = e.recoil.move_toward(Vector3.ZERO,17*dt)
	var hero:Vector3 = c.player.global_position
	var delta:Vector3 = c.flat(hero-e.pos)
	var range_m = delta.length()
	var aim = delta.normalized()
	if t.rank==2:
		if not c.d.locked:
			return
		e.aggro = true
		e.last = hero
	elif c.d.locked or c._hero_safe or c.world.is_safe(e.pos):
		_leave(e)
	else:
		e.mind -= dt
		if e.mind<=0:
			e.mind = Rules.MIND_INTERVAL
			_sense(c,e,t,hero,range_m,aim)
	if e.mode=="wind":
		var attack = Rules.ATTACKS[e.action]
		e.time = maxf(0,e.time-dt)
		e.wind = 1.0-e.time/attack.wind
		if t.rank>0 and c.world.visible_at(e.pos):
			c.fx.warning(e.aim if e.action in ["blink","call"] else e.pos,e.face,attack.radius,e.line,e.wind,e.action)
		if e.time<=0:
			e.mode = "act"
			e.strikes = 0
			e.time = attack.duration
			_launch(c,e,t,attack)
		return
	if e.mode=="act":
		_act(c,e,dt)
		return
	if e.mode=="rest":
		e.time -= dt
		if e.time>0:
			if e.kind=="bat":
				e.lift = move_toward(e.lift,.39,dt*5)
			return
		e.mode = "idle"
	if e.kind=="bat":
		e.lift = move_toward(e.lift,1.94+.16*sin(4*e.clock),dt*2.3)
	if not e.aggro:
		if c.flat(e.home-e.pos).length()>.27:
			e.face = c.flat(e.home-e.pos).normalized()
			_move(c,e,e.face*t.speed*dt)
		else:
			e.face = e.face.rotated(UP,dt*.44)
		return
	if not aim.is_zero_approx():
		e.face = c.flat(e.last-e.pos).normalized() if e.lost>0 else aim
	if e.lost<=0 and range_m<=t.trigger and c.clear_line(e.pos+UP*(e.lift+t.h*.55),hero+UP*.86):
		if e.kind=="archer" and range_m<3.35 and e.step<.82:
			e.step += dt
			_move(c,e,-e.face*t.speed*dt)
			return
		e.step = 0.0
		_plan(c,e,t,range_m)
	elif (e.last-e.pos).length()>.4:
		_move(c,e,e.face*t.speed*dt)

static func _leave(e:Dictionary) -> void:
	e.aggro = false
	e.lost = 0.0
	e.mode = "idle"
	e.time = 0.0
	e.action = ""
	if e.kind=="slime":
		e.lift = 0.0

static func _sense(c, e:Dictionary, t:Dictionary, hero:Vector3, dist:float, aim:Vector3) -> void:
	var leashed = c.flat(e.pos-e.home).length()>=t.leash
	if e.aggro and (leashed or dist>t.sight*1.48):
		_leave(e)
		return
	var in_cone = e.aggro or e.face.dot(aim)>.20
	# Leave a margin around the first landing in compact training maps.
	var sight = minf(t.sight,maxf(5.25,e.home.distance_to(c.d.layout.spawn)-.75)) if e.kind=="slime" else t.sight
	if not in_cone or dist>sight*(1.48 if e.aggro else 1.0) or not c.world.visible_at(e.pos):
		return
	var eye = e.pos+UP*(e.lift+t.h*.64)
	if c.clear_line(eye,hero+UP*.87):
		e.aggro = true
		e.lost = 0.0
		e.last = hero
	elif e.aggro:
		e.lost += Rules.MIND_INTERVAL
		if e.lost>2.15:
			_leave(e)

static func _move(c,e:Dictionary,step:Vector3) -> bool:
	var body: CharacterBody3D = c.actors[e.id].body
	var shape: CollisionShape3D = c.actors[e.id].shape
	shape.position.y = shape.shape.height*.5+.025+e.lift
	var goal = e.pos + step
	var floor_y:float = c.world.ground(goal)
	if absf(floor_y-e.pos.y)>.6 or c.world.is_safe(goal):
		return false
	if c.world.in_arena(goal)!=(e.kind=="boss"):
		return false
	goal.y = floor_y
	var start = e.pos
	var obstacle = body.move_and_collide(goal-start)
	if obstacle:
		var slide = obstacle.get_remainder().slide(obstacle.get_normal())
		if slide.length_squared()>.00001:
			body.move_and_collide(slide)
	if c.world.is_safe(body.position) or c.world.in_arena(body.position)!=(e.kind=="boss") or c.world.ground(body.position)<-5:
		body.position = start
		return false
	e.pos = body.position
	e.stride = 1.0
	return start.distance_squared_to(e.pos)>.0000001

static func _spot(c,e:Dictionary,dist:float) -> Vector3:
	var first = c.run.randf_combat()*TAU
	for i in 8:
		var at = e.pos+Vector3.BACK.rotated(UP,first+PI*i*.25)*dist
		var h = c.world.ground(at)
		if absf(h-e.pos.y)>.6 or c.world.is_safe(at) or c.world.in_arena(at):
			continue
		at.y = h
		if c.clear_line(e.pos+UP*.65,at+UP*.65) and c.clear_line(at+UP*3,at+UP*.22):
			return at
	return e.pos

static func _plan(c,e:Dictionary,t:Dictionary,dist:float) -> void:
	var move = t.move
	var locked:Vector3 = e.face
	e.line = 0.0
	if t.rank==2:
		var options = ["charge"]
		if dist<3.42:
			options = ["sweep","sweep","charge"]
		if e.phase>=2:
			options.append("shock")
		if e.phase>=3 and dist<3.42:
			options.append("combo")
		if options.size()>1:
			options.erase(e.prev)
		move = options[mini(options.size()-1,int(c.run.randf_combat()*options.size()))]
		if e.new_phase:
			move = "combo" if e.phase==3 and dist<3.2 else "shock"
			e.new_phase = false
	elif e.kind=="knight":
		move = "quake" if dist<3.6 and (e.prev=="rush" or c.run.randf_combat()>.42) else "rush"
	elif e.kind=="mage":
		if dist<2.8 and e.prev!="blink":
			move = "blink"
		elif e.call_cd<=0:
			move = "call"
		else:
			move = "orb"
	if move in ["rush","charge"]:
		e.line = minf(dist+1.9,t.trigger+.92)
		for i in range(1,ceili(e.line/.25)+1):
			var at = e.pos+locked*.25*i
			if c.world.in_arena(at)!=(t.rank==2) or c.world.is_safe(at) or absf(e.pos.y-c.world.ground(at))>.6 or not c.clear_line(e.pos+UP,at+UP):
				e.line = (i-1)*.25
				break
	elif move in ["pounce","dive"]:
		e.line = minf(dist,t.trigger)
	elif move=="orb":
		e.line = 11.0
	e.aim = _spot(c,e,4.2 if move=="blink" else 1.55) if move in ["blink","call"] else e.pos+locked*e.line
	e.mode = "wind"
	e.time = Rules.ATTACKS[move].wind
	e.action = move
	e.prev = move

static func _power(c,e:Dictionary,attack:Dictionary) -> float:
	return attack.damage*(Rules.ROAR_POWER if e.weaken>0 else 1.0)*(1+Rules.LEVEL_STEP*(c.d.floor-1))

static func _launch(c,e:Dictionary,t:Dictionary,attack:Dictionary) -> void:
	match e.action:
		"arrow","orb":
			var origin = e.pos+UP*(1.0 if e.action=="arrow" else 1.26)
			var dir = e.face
			var aim:Vector3 = e.last+UP*.74-origin
			if aim.length_squared()>.01:
				dir = (e.face*c.flat(aim).length()+UP*aim.y).normalized()
			c.project(e.action,origin,dir,9.5 if e.action=="arrow" else 6.5,12.0 if e.action=="arrow" else e.line,_power(c,e,attack),e.kind)
		"call":
			c.state.sequence += 1
			var minion = c.spawn_enemy(e.id+"_echo_"+str(c.state.sequence),"slime",e.aim,e.id)
			minion.aggro = true
			minion.last = c.player.global_position
			e.call_cd = 14.
			c.fx.burst(e.aim+UP*.45,Fx.SPELL)
		"blink":
			c.fx.burst(e.pos+UP,Fx.SPELL)
			e.pos = e.aim
			c.actors[e.id].body.position = e.pos
			c.fx.burst(e.pos+UP,Fx.SPELL)
		"boom":
			c.fx.burst(e.pos+UP*.73,Fx.HEAT,24)
		"shock","quake","sweep","combo":
			c.fx.burst(e.pos+UP*.32,Fx.FIRE,13 if t.rank==2 else 8)

static func _act(c,e:Dictionary,dt:float) -> void:
	var a = Rules.ATTACKS[e.action]
	e.time = maxf(0,e.time-dt)
	var f = 1.0-e.time/a.duration
	var step = minf(dt/a.duration,1.0)
	e.strike = sin(f*PI)
	match e.action:
		"rush","charge":
			_move(c,e,e.face*step*e.line)
			c.fx.arc(e.pos+UP*.22,a.radius,.19,Fx.HEAT,e.face,1.5)
		"dive","pounce":
			e.lift = maxf(0,(1-f)*1.98) if e.action=="dive" else sin(f*PI)*.91
			_move(c,e,e.face*step*e.line)
		"shock":
			c.fx.arc(e.pos+UP*.13,a.radius*f,.68,Fx.FIRE)
			c.fx.arc(e.pos+UP*.42,a.radius*f,.16,Fx.HEAT)
		"quake","boom":
			c.fx.arc(e.pos+UP*.24,a.radius,.32,Fx.FIRE)
		"sweep","combo":
			e.strike = sin(f*PI*3) if e.action=="combo" else sin(f*PI)
			c.fx.arc(e.pos+UP*1.03,a.radius,.29,Fx.HEAT,e.face,1.95 if e.action=="sweep" else PI)
	if a.damage>0 and e.action not in ["arrow","orb"]:
		_contact(c,e,a,f)
	if e.action=="boom":
		c._die(e)
		return
	if e.time<=0:
		e.mode = "rest"
		e.time = a.rest

static func _contact(c,e:Dictionary,a:Dictionary,f:float) -> void:
	var p:Vector3 = c.player.global_position
	if p.y>e.pos.y+a.height or p.y+c.PLAYER_H<e.pos.y:
		return
	var off:Vector3 = c.flat(p-e.pos)
	var dist = off.length()
	if dist>a.radius:
		return
	var slot = 2 if e.action=="combo" and f>.57 else 1
	if e.strikes>=slot:
		return
	match e.action:
		"shock":
			if dist>a.radius*f or dist<a.radius*f-.78:
				return
		"dive","pounce":
			if f<.72:
				return
		"sweep":
			if off.normalized().dot(e.face)<cos(1.95):
				return
		"sword":
			if off.normalized().dot(e.face)<.04:
				return
		"combo":
			if not (f<.26 or (f>.57 and f<.85)):
				return
		"rush","charge":
			var start = e.aim-e.face*e.line
			var along = (p-start).dot(e.face)
			if along<0 or along>e.line:
				return
	if not c.clear_line(e.pos+UP*.74,p+UP*.64):
		return
	e.strikes = slot
	c.hurt(_power(c,e,a),off.normalized(),e.kind)
