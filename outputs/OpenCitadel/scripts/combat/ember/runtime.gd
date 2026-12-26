extends "moves.gd"
## All rule state is attached to run.d. Render nodes are streamed and disposable.
const Tactics=preload("res://scripts/combat/tactics.gd")
const ACTIVE={
	2:[.43,.58,.21],3:[.54,1.88],4:[.91,1.04],5:[.65,.16],
	6:[.51,.16],10:[.15,1.],11:[.71,.98],13:[.13,.64],14:[.79,.1],
	15:[1.17,.14],17:[.18,1.68,.23,.18],19:[.16,.84,.18,.15],
	20:[.22,.55,.93,.85],22:[.79,1.53,.27,.17],23:[.91,.48,.29,.2],
	25:[.91,.48,.29,.2],24:[.2,.4,.86,.29,.71,1.46,.48,.27,.36,2.94,.94,.1]}
func setup(combat):
	c=combat
	add_child(warnings)
	add_child(wing)
	warnings.visible_line=sight
	d=c.d
	fx=c.fx
	if not c.state.has("foundry"):
		c.state.foundry={"zones":[],"shots":[],"waves":[],"links":[],"embers":[],"hits":{},"serial":0,"burn":0.,"cage":0.,"traces":[hero(),hero(),hero()],"trace_time":0.}
	field=c.state.foundry

func begin(seconds:float):
	dt=seconds
	warnings.begin(c.world,hero())
	wing.step(seconds)
	var boss:Dictionary=d.enemies.get("ember_boss",{})
	if not d.locked and not d.boss_dead and not boss.is_empty() and c.world.in_arena(hero()):
		for e in d.enemies.values():
			if not e.dead and e.rank!=2 and e.aggro:disengage(e)
		clear_field()
		d.locked=true
		d.flawless=true
		d.safe_pos=ground(hero())
		boss.aggro=true
		boss.wait=1.2
		boss.mode="phase"
		c.feedback.emit("bell/1")
	if d.locked:
		c.rules.restrict_player()
		fx.arc(d.layout.boss+U*.13,d.layout.arena_radius,.094,HOT)
	c.rules._conditions(dt)
	field.burn=maxf(0.,field.burn-dt)
	field.cage=maxf(0.,field.cage-dt)
	field.trace_time-=dt
	if field.trace_time<=0.:
		field.trace_time=.45
		field.traces.pop_front()
		field.traces.append(ground(hero()))

func disengage(e:Dictionary):
	e.erase("move_data")
	e.erase("charm")
	c.rules.disengage(e)
	if e.ember_id==8 and e.get("core",0.)>0.:
		e.core=0.
		e.hp=e.max_hp*.25

func retire(e:Dictionary,actor:Dictionary):
	if not e.dead or not actor.body.visible or e.ember_id==26:return
	var visual=actor.model
	visual.reparent(self)
	if visual.strip:visual.strip.hide()
	falls.append({"visual":visual,"age":0.})

func on_death(e:Dictionary)->bool:
	Tactics.reset(e)
	e.erase("move_data")
	if e.ember_id==24:clear_field()
	if e.ember_id==20:field.embers=field.embers.filter(func(x):return x[2]!=e.id)
	if e.ember_id in [23,25]:
		# The shield bearer owns the shared tether even when the blade bearer falls first.
		var sibling:=Book.twin_id(e.id,e.ember_id)
		field.links=field.links.filter(func(x):return x.owner!=e.id and x.owner!=sibling)
		var peer:=other(e)
		if not peer.is_empty():
			Tactics.reset(peer)
			peer.erase("move_data")
			peer.wait=1.5
			peer.handoff=1.5
			c.accents.emit_track(300+peer.ember_id,"burst","enrage",peer.pos,peer.face,1.51)
			peer.wind=0.
			peer.cool.clear()
			peer.mode="recover"
			peer.inherit=true
			peer.guard=true
			d.defeated[e.id]=true
			return false
	if e.ember_id==26:fx.burst(e.pos+U,GOLD,24)
	return true

func cancel(e:Dictionary,seconds:float,finished:=false):
	if not finished:Tactics.reset(e)
	e.erase("move_data")
	e.wind=0.
	e.wait=seconds
	e.exposed=seconds
	e.mode="recover"

# An independent skill keeps the same instance during its delayed impacts.
# Never infer the source of a projectile from the current sword animation.
func pin_contact(e:Dictionary,ordinary:bool,instance:Dictionary)->int:
	if not d.locked or e.dead:return 0
	if ordinary and c.warrior:
		var s:Dictionary=c.warrior.s
		if e.get("sword_use",-1)==s.serial:return 0
		var charged:bool=s.action==5 and s.ratio>=.999
		if charged and s.slam_step>1:return 0
		e.sword_use=s.serial
		return 2 if charged else 1
	if instance.is_empty():return 0
	if not instance.has("pins"):instance.pins={}
	if instance.pins.has(e.id):return 0
	instance.pins[e.id]=true
	return 1

func defend(e:Dictionary,amount:float,direct:bool,cut:int)->float:
	if e.get("egg",false):return 0.
	var i:int=e.ember_id
	var a:Dictionary=e.get("move_data",{})
	var n:int=a.get("n",0)
	var front:bool=flat(hero()-e.pos).normalized().dot(e.face)>.47
	if i==26:
		if not direct or e.get("pin_lock",0.)>0.:return 0.
		e.pin_lock=.132
		return 1.
	if not direct:return amount
	if i==25 and e.get("handoff",0.)<=0. and e.get("inherit",false) and e.get("guard",false) and front:
		e.guard=false
		return 0.
	if i==10 and n==2 and a.age>=a.wind and not a.has("counter") and front and dist(e.pos,hero())<3.:
		a.counter=a.age-a.wind+.65
		a.end=a.wind+a.counter+.12
		return amount*.3
	if i==11 and n==2 and a.age>=a.wind and a.age<a.wind+.2:return 0.
	if i==6 and n==2 and front and a.age<a.wind:cancel(e,1.6)
	if i==7 and n and not front:cancel(e,1.2)
	if i==15 and n==2 and a.age<a.wind:cancel(e,1.2)
	if i==22 and n==4 and front and a.age<a.wind and cut in [1,2,3,4]:cancel(e,2.)
	if i==17 and n==4:
		a.hits=a.get("hits",0)+1
		if a.hits>=2:cancel(e,1.2)
	if i==21:e.charm=0.
	if i==8 and e.get("core",0.)>0.:return e.hp
	return amount

func after_hit(e:Dictionary,before:float)->bool:
	var i:int=e.ember_id
	if e.hp<=0.:
		if i==8 and not e.used_once:
			e.used_once=true
			e.core=2.4
			e.hp=1.
			cancel(e,2.4)
			fx.burst(e.pos+U,HOT,21)
			return true
		if i==24 and not e.used_once:
			e.used_once=true
			e.egg=true
			c.accents.emit_track(324,"burst","rebirth",e.pos,e.face,1.63)
			e.phase=3
			e.hp=0.
			e.pos=d.layout.boss
			e.hatch=13.4
			for effect in ["bleed_clock","bleed_left","bleed_mastered","bleed_power","fang_clock","fang_ticks"]:
				e.erase(effect)
			cancel(e,1.4)
			clear_field()
			fx.burst(e.pos+U,GOLD,35)
			return true
		return false
	if i==24:
		var ph:=3 if e.hp<=e.max_hp*.3 else (2 if e.hp<=e.max_hp*.7 else 1)
		if e.phase<ph:
			e.phase=ph
			clear_field()
			cancel(e,1.2)
			e.mode="phase"
			e.previous=0
			fx.burst(e.pos+U*1.4,GOLD,30)
	if i==22:
		for percent in [.65,.3]:
			if before>e.max_hp*percent and e.hp<=e.max_hp*percent:e.repair=true
	if i==3 and e.hp<e.max_hp*.25 and not e.used_once:
		e.used_once=true
		e.detonate=true
		cancel(e,0.)
	return false

func egg(e:Dictionary):
	e.hatch=maxf(0.,e.hatch-dt)
	if e.hatch>12.:return
	if not e.get("laid",false):
		e.laid=true
		for j in 3:
			var offset:Vector3=Book.FEATHER_SITES[j]
			var pin:Dictionary=c.spawn_enemy("tail_"+str(j),PINS[j],ground(e.pos+offset),e.id)
			pin.max_hp=2.
			pin.hp=2.
			pin.face=Vector3.FORWARD
		# The new actors are mounted by _wake at the start of the next tick.
		e.hatch=12.
		return
	var left:=0
	for j in 3:
		var pin:Dictionary=d.enemies["tail_"+str(j)]
		if pin.dead:continue
		left+=1
		fx.beam(pin.pos+U*.758,e.pos+U*1.07,.043,HOT)
	e.remaining=left
	if left==0:
		e.egg=false
		c._die(e)
	elif e.hatch<=0.:
		for j in 3:
			var pin:Dictionary=d.enemies["tail_"+str(j)]
			if not pin.dead:c._die(pin)
		e.egg=false
		e.revived=true
		c.accents.emit_track(324,"burst","rebirth",e.pos,e.face,2.18)
		e.hp=e.max_hp*.3
		e.mode="phase"
		e.wait=1.2
		e.previous=0

func _executioner(e:Dictionary,gap:float,read:int)->int:
	# The spinning chain has a central hole. Save the short thrust for
	# the victim of a hook and cut off lateral movement with the barriers.
	var options:=[1,2,4,3]
	if gap>3.8:options=[2,4]
	elif gap<1.5 or (e.previous==2 and gap<=3.):options=[3,1,4,2]
	elif read==Tactics.Motion.CROSS:options=[4,1,2,3]
	for n in options:
		if n==1 and gap<1.5:continue
		if n==3 and gap>3.:continue
		if e.cool.get(n,0.)<=0.:return n
	return options.front()

func _escape_lane(e:Dictionary)->bool:
	var feet:=ground(hero())
	var side:=U.cross(flat(feet-e.pos).normalized())
	for sign_side in [-1.,1.]:
		var exit:=ground(feet+side*sign_side*1.68)
		if not dry(exit) or not c.rules.continuous(feet,exit) or not sight(feet,exit):continue
		var clear:=true
		for zone in field.zones:
			if zone.t<.4 or zone.style not in ["fire","vortex","mark"]:continue
			if dist(exit,zone.at)<zone.r+.38:
				clear=false
				break
		if clear:return true
	return false

func _phoenix(e:Dictionary,gap:float,read:int)->int:
	# The ring can be jumped in place. Don't layer a dive or crossing
	# rain over two blocked exits while the radial response is available.
	if e.phase==2 and not _escape_lane(e):return 7 if e.previous!=7 else 8
	var start:int=(e.phase-1)*4+1
	if e.previous==0:
		if e.phase==1 and gap>3.8:return 2
		return start
	if e.phase==3 and e.previous in [9,11]:return 10
	var pool:=[]
	for j in range(start,mini(start+4,12)):
		if j==e.previous:continue
		if (j==1 and gap>3.8) or (j==3 and gap>2.):continue
		if j==11 and not field.shots.is_empty():continue
		pool.append(j)
	var preferred:=0
	if e.phase==1:
		if read==Tactics.Motion.CROSS:preferred=4
		elif gap<2.:preferred=3
		elif gap>3.8:preferred=2
	elif e.phase==2:
		if read==Tactics.Motion.CROSS:preferred=6
		elif read==Tactics.Motion.WITHDRAW:preferred=5
		elif read==Tactics.Motion.PRESS:preferred=7
		elif gap>5.:preferred=8
	if preferred in pool:return preferred
	return pool[mini(pool.size()-1,int(c.run.randf_combat()*pool.size()))]

func pick(e:Dictionary,gap:float,dir:Vector3)->int:
	var i:int=e.ember_id
	var back:bool=dir.dot(e.face)<-.37
	var basic:=1 if e.previous!=1 else 2
	var read:=Tactics.motion(e,hero())
	match i:
		1:return 2 if gap<2. and not e.cool.get(2,0.) else 1
		2:return 3 if back and gap<2.3 else (2 if gap<1.76 else 1)
		3:return 2 if e.get("detonate",false) else 1
		4:return 1 if gap<=1.61 and e.cool.get(1,0.)<=0. else 2
		5:return 2 if back and gap<1.85 else 1
		6:return 2 if gap>1.62 else basic
		7:
			for mark in field.zones:
				if mark.style=="fire" and dist(mark.at,e.pos)<4. and e.previous==1:return 2
			return 1
		8,9,14:return 1
		10:return 2 if gap<2.36 and e.previous==1 else 1
		11,13:
			if read==Tactics.Motion.CROSS and e.cool.get(2,0.)<=0.:return 2
			return basic
		12:return 2 if gap<1.6 else 1
		15:return 2 if support_fire(e,4.).is_finite() and e.previous==1 else 1
		16:
			if gap>2.5 and e.cool.get(2,0.)<=0.:return 2
			if read==Tactics.Motion.PRESS and e.cool.get(3,0.)<=0.:return 3
			return e.previous%3+1
		18:
			if read==Tactics.Motion.CROSS and e.cool.get(2,0.)<=0.:return 2
			if read==Tactics.Motion.PRESS and e.cool.get(3,0.)<=0.:return 3
			return e.previous%3+1
		17:
			if e.get("hammers",0)>=2:return 4
			if gap<2.2 and e.previous!=3:return 3
			return 2 if e.previous==1 else 1
		19:return _executioner(e,gap,read)
		20:
			if not field.embers.is_empty():return 4
			return 2 if e.previous==4 else 3 if e.previous==2 else 1
		21:
			if e.get("charm",0.)>0.:return 1
			if read==Tactics.Motion.PRESS and e.cool.get(3,0.)<=0.:return 3
			if read==Tactics.Motion.CROSS and e.cool.get(4,0.)<=0.:return 4
			return e.previous%4+1
		22:
			if e.get("repair",false):
				e.repair=false
				if support_fire(e,7.).is_finite():return 4
			return e.previous%3+1
		23,25:return 1 if other(e).is_empty() else e.previous%3+1
		24:return _phoenix(e,gap,read)
	return 1

func cast(e:Dictionary,n:int,dir:Vector3):
	var row:=Book.stats(e.kind)
	var i:int=e.ember_id
	field.serial+=1
	warnings.strips.clear()
	var wind:float=row.wind[n-1]
	var active:float=ACTIVE[i][n-1] if ACTIVE.has(i) else .176
	var forward:=aim_toward(dir,aim_toward(e.face,S.AXIS))
	var aimed_back:bool=(i==2 and n==3) or (i==5 and n==2)
	if not aimed_back:e.face=forward
	var side:Vector3=forward.cross(U)
	var land:=ground(e.pos+side*2.86)
	if not dry(land) or not c.rules.continuous(e.pos,land):land=ground(e.pos-side*2.86)
	var data:={"n":n,"origin":e.pos,"target":ground(hero()),"age":0.,"wind":wind,"end":wind+active,
		"range":row.reach,"dir":forward,"last":e.pos,"to":land,"done":{},"seq":field.serial,"pair":field.serial}
	if i in [7,15,22]:data.source=support_fire(e,7. if i==22 else 4.)
	if i==3 and n==2:e.detonate=false
	if i==17 and n==4:e.hammers=0
	if i==24:
		if n==9:clear_field()
		data.traces=field.traces.duplicate()
		if n==9:
			var safe:=ground(hero().lerp(d.layout.boss,.39))
			if not dry(safe) or not sight(hero(),safe) or not c.rules.continuous(ground(hero()),safe):safe=ground(hero())
			data.safe=[safe,ground(d.layout.boss+side*2.4)]
	e.previous=n
	Tactics.commit(e,hero(),wind)
	e.move_data=data
	e.mode="wind"

func resolve(e:Dictionary):
	var a:Dictionary=e.move_data
	a.age+=dt
	if a.age<a.wind:
		e.wind=clampf(a.age/a.wind,0.,1.)
		telegraph(e,a)
		c.accents.fire_wind(e,a)
		if e.ember_id==24 and a.n==1:
			wing.prepare(e,a,c.actors[e.id].model if c.actors.has(e.id) else null,c.run.settings)
		return
	e.mode="act"
	e.wind=0.
	act(e,a)
	if not e.dead and a.age<a.end:telegraph(e,a)
	if e.dead or a.age<a.end:return
	var id:int=e.ember_id
	var n:int=a.n
	var rest:=1.6 if e.rank==2 else (1.15 if e.rank else .85)
	if id==1:rest=1.1 if n==2 else 1.2
	if id==2:rest=1.3
	if id==4:rest=1.25
	if id==5 and n==1:rest=1.4
	if id==13 and n==2:rest=1.25
	if id==11 and n==2:rest=1.2
	if id in [23,25] and n==2:rest=1.4
	if id==22 and n==3:rest=1.8
	if id==18:rest=2.6 if n==1 else 2.
	if id==20 and n==2:e.tool=(e.get("tool",0)+1)%3
	if id==24:rest=2.4 if n==11 else (2. if n>=5 else 1.6)
	e.cool[n]=(7. if id==1 and n==2 else (5. if e.rank==1 else 3.))+rest
	cancel(e,rest,true)

func _can_step(e:Dictionary,gap:float,dir:Vector3)->bool:
	if not e.has("tactic") or e.get("detonate",false) or e.get("repair",false):return false
	match e.ember_id:
		1:return gap>=2.
		2,5:return dir.dot(e.face)>-.37
		7,15:return e.previous!=1 or not support_fire(e,4.).is_finite()
		17:return e.get("hammers",0)<2
		19:return e.previous!=2
		20:return field.embers.is_empty()
		21:return e.get("charm",0.)<=0.
		24:return e.phase==1 and gap<4.
	return true

func think(e:Dictionary):
	var i:int=e.ember_id
	e.clock+=dt
	e.moving=false
	for key in ["flash","stun","wait","weaken","exposed","heat","pin_lock"]:
		if e.has(key):e[key]=maxf(0.,e[key]-dt)
	if i==26:return
	if e.get("handoff",0.)>0.:
		e.handoff=maxf(0.,e.handoff-dt)
		fx.arc(e.pos+U*.126,1.54-e.handoff*.76,.104,GOLD)
		return
	if e.get("egg",false):
		egg(e)
		return
	if e.get("core",0.)>0.:
		e.core=maxf(0.,e.core-dt)
		if e.core==0.:
			e.hp=e.max_hp*.25
			c.accents.emit_track(308,"burst","mend",e.pos,e.face,1.22)
		return
	for key in e.cool:e.cool[key]=maxf(0.,e.cool[key]-dt)
	var inactive:bool=(e.rank==2)!=d.locked or c._hero_safe
	if inactive and e.aggro:disengage(e)
	if inactive and not e.has("homeward"):return
	if e.get("charm",0.)>0.:
		e.charm=maxf(0.,e.charm-dt)
		if evading() or not sight(e.pos,hero()):e.charm=0.
		elif e.charm==0.:displace(flat(e.pos-hero()).normalized()*.8)
		else:fx.arc(ground(hero())+U*.088,.65,.098,Color("ff4e84"))
	if c.cc.advance(e,dt):
		Tactics.reset(e)
		if e.has("move_data"):cancel(e,.32)
		return
	if e.has("v3_air"):
		if e.has("move_data"):cancel(e,.32)
		c.rules._fly_enemy(e,dt)
		return
	if e.recoil.length_squared()>.002:
		if c.rules.knock_scale(e)>0.:c.rules.walk(e,e.recoil*dt)
		e.recoil=e.recoil.move_toward(Vector3.ZERO,dt*16.)
	if e.stun>0.:
		Tactics.reset(e)
		if e.has("move_data"):cancel(e,.32)
		return
	if c.homeward.step(c,e,dt) or inactive:return
	var gap:=dist(e.pos,hero())
	var row:=Book.stats(e.kind)
	var dir:=flat(hero()-e.pos).normalized()
	var visible_target:=sight(e.pos,hero())
	if not e.aggro:
		if gap>row.sense or not visible_target or not c.rules.can_engage(e):return
		e.aggro=true
	if not d.locked and (gap>17. or dist(e.pos,e.home)>14.):
		disengage(e)
		return
	Tactics.observe(e,hero(),visible_target,dt)
	if e.has("move_data"):
		resolve(e)
		return
	if e.wait>0.:return
	e.mode="idle"
	if not visible_target and e.rank!=2:
		if e.lost>=3.25:
			disengage(e)
			return
		var memory:=flat(e.last-e.pos)
		if memory.length()>.85 and row.speed>0.:
			e.face=memory.normalized()
			stride(e,e.face,dt*row.speed)
		return
	if visible_target and _can_step(e,gap,dir) and Tactics.step(c,e,hero(),dt,row.speed):return
	var n:=pick(e,gap,dir)
	var ready:bool=e.rank==2 or e.cool.get(n,0.)<=0.
	if i==5 and n==1 and ready and visible_target and gap<=row.reach:
		ready=passing_space(e,dir,gap)
	if i==24 and n==11 and not field.shots.is_empty():return
	var reach:float=row.reach
	if i==17 and n==2:reach=2.56
	if i==24 and n in [1,3]:reach=3.8 if n==1 else 2.
	if i==4 and n==1:reach=1.61
	if i==16 and n==1:reach=2.5
	if i==19 and n==3:reach=S.SENTENCE.x
	if i in [23,25]:
		var mate:=other(e)
		if not mate.is_empty() and not mate.has("homeward") and c.actors.has(mate.id) and dist(e.pos,mate.pos)<7.:
			if i==25:ready=false
			elif ready and gap<=(1.8 if n==1 else reach) and visible_target and mate.stun<=0. and not mate.has("move_data"):
				mate.aggro=true
				cast(e,n,dir)
				cast(mate,n,flat(hero()-mate.pos).normalized())
				mate.move_data.pair=e.move_data.pair
				mate.move_data.paired=true
				return
		else:
			n=1
			reach=1.87
			ready=e.cool.get(1,0.)<=0.
	if ready and visible_target and (gap<=reach or e.get("detonate",false)):
		if i not in [3,17,22,23,25] and Tactics.yield_turn(c,e,row.wind[n-1]):return
		cast(e,n,dir)
		return
	if not ready and visible_target and gap<=reach and i in [1,3,7,12,14,16,18,20]:
		if dir!=Vector3.ZERO:e.face=e.face.rotated(U,clampf(e.face.signed_angle_to(dir,U),-4.*dt,4.*dt))
		return
	if gap<row.r+.84 or row.speed==0. or (i==5 and not ready and gap<=reach):return
	if i not in [5,23,25]:dir=Tactics.approach(c,e,dir,gap)
	e.face=dir
	var step:float=dt*row.speed*(1.15 if e.get("inherit",false) else 1.)
	for angle in [0.,.65,-.65,1.34,-1.34]:
		if stride(e,dir.rotated(U,angle),step):return

func advance(seconds:float):
	dt=seconds
	for e in c.near:
		if not e.dead and d.hp>0.:think(e)
	obstacles()
	missiles()
	chains()
	warnings.flush()
	for item in falls.duplicate():
		item.age+=dt
		item.visual.sample("death",item.age/.66)
		if item.age>=.66:
			item.visual.queue_free()
			falls.erase(item)
	if field.hits.size()>128 and field.shots.is_empty():field.hits.clear()
