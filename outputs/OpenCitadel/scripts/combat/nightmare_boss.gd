extends "res://scripts/combat/forest_casts.gd"
## Nightmare only. Auxiliary casts share the saved combat clock, hit records,
## cancellation and render pool but never replace the stag's active animation.
const TIDE_DELAY:=1.10
const SHADOW_DELAY:=.72
const BRIAR_LIFE:=4.2
const RIM_TARGET:=6.
const FINAL_SHADOW_STEP:=1.30
const FINAL_WAVE_START:=4.35
const FINAL_END:=FINAL_WAVE_START+1.15+1.35
const FINAL_OPENING:=2.

func _nightmare_choice(e:Dictionary,gap:float)->Array:
	var next:int=e.get("nightmare_next",0)
	if next: return [next]
	if e.first_tide: return [35]
	var choices:=[]
	if e.phase>=3 and e.first_silver and e.cool.get(38,0.)<=EPS and e.cool.get(34,0.)<=EPS:
		choices.append(38)
	if e.phase>=2 and e.cool.get(36,0.)<=EPS and e.previous==35:
		choices.append(36)
	if gap<=3.3 and e.cool.get(37,0.)<=EPS: choices.append(37)
	if gap>=3. and gap<=10. and e.cool.get(34,0.)<=EPS and 38 not in choices:
		var silver:bool=e.phase>=3 and not e.silver_last and e.cool.get(38,0.)<=EPS
		choices.append(38 if silver else 34)
	if e.phase>=2:
		if gap<=10.8 and e.cool.get(35,0.)<=EPS: choices.append(35)
		if e.cool.get(36,0.)<=EPS and 36 not in choices: choices.append(36)
		# In rage the double sweep can cool down before its animation ends.
		# Prefer another available skill, retaining the sweep if it cannot launch.
		if e.previous==37 and choices.size()>1 and 37 in choices:
			choices.erase(37)
			choices.append(37)
	# Vary legal follow-ups, without displacing the first silver charge
	# or letting repeated double sweeps starve other moves.
	if e.phase>=3 and not e.first_silver and choices.size()>1 and e.previous not in [35,37]:
		var pick:=mini(choices.size()-1,int(c.run.randf_combat()*choices.size()))
		choices.push_front(choices.pop_at(pick))
	return choices

func _omen(e:Dictionary,at:Vector3,kind:String,wind:float,life:float)->Dictionary:
	s.sequence+=1
	var a:={"id":36,"owner":e.id,"uid":s.sequence,"omen":kind,"origin":at,"face":Z,
		"from":at,"point":at,"start":at,"stop":at,"dist":0.,"t":0.,"flight":0.,"lead":0.,
		"wind":wind,"duration":wind+life,"broken":-1.,"ally":"","released":false,
		"hit":false,"hits":{},"done":false}
	s.casts.append(a)
	return a

func _nightmare_phase(e:Dictionary):
	e.nightmare_next=0
	var center:Vector3=d.layout.boss
	if e.phase==2:
		e.nightmare_cue="狼群应召   ·   避开两处青色印记"
		# Warn at two opposite sites. Choose the pair with most clearance
		# from both combatants, without drawing from the run's random stream.
		var best:=-INF
		var offset:=X*5.
		for i in 4:
			var side:=X.rotated(Y,i*PI*.25)*5.
			var clearance:=INF
			for p:Vector3 in [hero.global_position,e.pos]:
				clearance=minf(clearance,minf(flat(p-center-side).length(),flat(p-center+side).length()))
			if clearance>best:
				best=clearance
				offset=side
		for site in [center+offset,center-offset]:
			_omen(e,ground(site),"wolf",1.,.34)
	else:
		e.nightmare_cue="鹿神狂暴   ·   远离四周荆棘，向内移动"
		var rim:=_omen(e,center,"rim",2.,INF)
		rim.boundary=EDGE
		rim.inner=RIM_TARGET
		rim.outer=EDGE
		if e.phase==4: _last_fury(e,center)

func _last_fury(e:Dictionary,center:Vector3):
	# Each shade traverses a different, fixed diameter. A 1.2 s warning
	# precedes each pass. The finale clock and hit sets live in the save.
	e.time=FINAL_END+FINAL_OPENING
	e.nightmare_cue="幽林末怒   ·   连避三道银线"
	var axis:=flat(hero.global_position-center).normalized()
	if axis.is_zero_approx(): axis=Z
	for i in 3:
		var dir:=axis.rotated(Y,i*PI/3.)
		var start:=center-dir*7.
		var ghost:=_omen(e,start,"cross",0.,1.2+14./8.+.1)
		ghost.id=38
		ghost.dist=14.
		ghost.point=center+dir*7.
		ghost.face=dir
		ghost.t=-i*FINAL_SHADOW_STEP
		ghost.delayed=true
	var tide:=_omen(e,center,"last_wave",Skills[35].wind,TRAVEL[35]+.1)
	tide.id=35
	tide.t=-FINAL_WAVE_START
	tide.delayed=true
	tide.flight=TRAVEL[35]
	tide.dist=Skills[35].reach

func _echo(a:Dictionary,delay:float)->Dictionary:
	var echo:=a.duplicate(true)
	s.sequence+=1
	echo.uid=s.sequence
	echo.parent_cast=a.uid
	echo.t=-delay
	echo.delayed=true
	s.casts.append(echo)
	return echo

func _elite_combo(e:Dictionary,a:Dictionary):
	match a.id:
		22:
			a.double_charge=not e.get("charge_again",false)
			e.erase("charge_again")
		26:
			var twin:=_echo(a,0.)
			twin.twin=true
			twin.face=-a.face
			if not _egg_site(e,twin,a.point): s.casts.erase(twin)
		28:
			_echo(a,1.15)
			a.recovery+=1.15
			a.finish+=1.15
			a.duration=a.finish

func _crossing(a:Dictionary):
	# The second spirit crosses the first at the midpoint of the actual
	# (possibly shortened) dash. Both endpoints stay inside the sealed arena.
	var pivot:Vector3=a.origin.lerp(a.point,.5)
	var axis:=Y.cross(a.face)
	var left:=_walk_span(pivot,-axis,5.,true)
	var right:=_walk_span(pivot,axis,5.,true)
	if left+right<4.: return
	var echo:=_echo(a,a.wind+a.flight+SHADOW_DELAY)
	echo.omen="cross"
	echo.origin=pivot-axis*left
	echo.point=pivot+axis*right
	echo.face=axis
	echo.dist=left+right
	# Start at the silver trail warning. Only the returning spirit travels.
	echo.wind=0.
	echo.flight=0.
	echo.duration=1.2+echo.dist/8.+.1

func launch(e:Dictionary,id:int,focus:Vector3)->bool:
	if not super(e,id,focus): return false
	if e.rank==1 and e.get("enraged",false):
		_elite_combo(e,active(e))
	if e.rank!=2 or not d.get("nightmare",false): return true
	var a:=active(e)
	var follow:int=e.get("nightmare_next",0)
	e.nightmare_next=0
	var rest:=_recovery(e,a.id)
	match a.id:
		37: e.nightmare_cue="双角横扫   ·   绕到背后，留意第二击"
		34:
			e.nightmare_cue="踏雾奔角   ·   侧移后避开回身横扫"
			rest=.14
			if follow!=34 and flat(focus-e.pos).length()>=7.:
				e.nightmare_next=34
				e.nightmare_cue="连续奔角   ·   注意第二次瞄准"
			else:
				e.nightmare_next=33
		33: e.nightmare_cue="回身横扫   ·   离开金色扇形"
		35:
			e.nightmare_cue="两道根浪   ·   波峰到脚下时分别起跳"
			var wave:=_echo(a,TIDE_DELAY)
			wave.duration=wave.wind+wave.flight+.1
			a.recovery+=TIDE_DELAY
		36:
			e.nightmare_cue="荆棘长廊   ·   留在两道荆棘之间"
			a.omen="briars"
		38:
			e.nightmare_cue="交叉鹿影   ·   躲开两条银线，再跳过根浪"
			_crossing(a)
			e.nightmare_next=35
	a.finish=a.recovery+rest
	a.duration=maxf(a.finish,a.wind+BRIAR_LIFE) if a.id==36 else a.finish
	# Recovery can end while the first wave is still travelling.
	if a.id==35: a.duration=maxf(a.duration,a.wind+a.flight+.1)
	return true

func resolve(e:Dictionary,a:Dictionary,u:float,prev:float):
	match a.get("omen",""):
		"last_wave":
			if flat(hero.global_position-a.origin).length()>=2.2: _wave(e,a,u,prev)
			if u>=a.flight: a.done=true
		"wolf":
			if a.done: return
			var wolf:Dictionary=c.spawn_enemy("morgas_wolf_%d"%a.uid,"forest_wolf",a.origin,e.id)
			wolf.aggro=true
			# Offset the two windups so the hero can answer each lunge.
			wolf.wait=.55 if a.uid%2 else 1.12
			a.done=true
		"briars","rim":
			var p:=flat(hero.global_position-a.origin)
			var danger:bool
			if a.omen=="rim":
				a.boundary=lerpf(a.outer,a.inner,smoothstep(0.,6.,u))
				danger=maxf(absf(p.x),absf(p.z))>=a.boundary
			else:
				var off:=absf(p.dot(Y.cross(a.face)))
				danger=off>=1.4 and off<=3.4 and p.dot(a.face)>=0. and p.dot(a.face)<=a.dist
			if danger and u>=a.get("next_hit",0.):
				hit_hero(a,e,a.hits.size())
				a.next_hit=u+1.25
		_:
			super(e,a,u,prev)
