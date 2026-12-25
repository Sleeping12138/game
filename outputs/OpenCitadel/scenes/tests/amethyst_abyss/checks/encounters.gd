extends "base.gd"
## Isolate edge cases after the input-only checks. Calls deal() with raw
## damage to cross an exact threshold; it still goes through defence and AI.
const UP=Vector3.UP
const S=Vector3.BACK
const X=Vector3.RIGHT

func damage(u,amount:float,heavy:=false,part:="body"):
	return g.deal(u,amount*(100.+u.row[1])*.01,part,heavy)

func no_residue()->bool:
	return g.field.list.is_empty() and g.field.buds.is_empty() and g.world.blocks.is_empty()

func cases():
	if choose(1):await _pack()
	if choose(2):await _bat()
	if choose(3):await _slime()
	if choose(4):await _pillar()
	if choose(5):await _guard()
	if choose(6):await _chain()
	if choose(7):await _pick()
	if choose(8):await _wick()
	if choose(9):await _mimic()
	if choose(10):await _cart()
	if choose(11):await _fish()
	if choose(12):await _otter()
	if choose(13):await _eye()
	if choose(14):await _gas()
	if choose(15):await _gear()
	if choose(16):await _roll()
	if choose(17):await _tail()
	if choose(19):await _ape()
	if choose(20):await _heat()
	if choose(21):
		await _mirrors()
		await _numbers()
	if choose(22):await _crab()
	if choose(23):await _boss()

func _pack():
	trial(1,-1,4)
	var order=[]
	var last=0
	var max_active=0
	for frame in 678:
		await tick(1)
		var count=0
		for u in g.units:
			if u.mode=="action":
				count+=1
				if last!=u.uid:
					order.append(u.uid)
					last=u.uid
		max_active=maxi(max_active,count)
	print("PACK ",order)
	ok(order.size()>=3 and order.slice(0,3)==[1,2,3],"pack takes ordered turns")
	ok(max_active==1,"only one leaping rat")
	var current=g.units[g.director.turn-1]
	g.die(current)
	ok(g.director.turn!=current.uid,"dead rat yields turn")

func _bat():
	var u=trial(2,0)
	await tick(135)
	ok(u.pose_clip=="glide" and u.exposed,"low glide")
	damage(u,1.)
	ok(u.pose_clip=="grounded","knock down during glide")

func _slime():
	var u=trial(3,0)
	await tick(43)
	damage(u,1.,true)
	ok(u.pose_clip=="retract" and no_residue(),"snail retract cancels windup")
	var defended=damage(u,1.)
	ok(defended<.46,"retract mitigates")
	await tick(79)
	ok(u.pose_clip=="peek" and u.exposed,"snail opens after armour")
	u=trial(3,0)
	await tick(126)
	ok(g.hits==1 and g.field.slow<1.,"slime once followed by slow")
	u.rest(10.)
	await tick(99)
	ok(g.hits==1,"slime does not tick HP")
	await tick(115)
	ok(g.field.slow==1. and g.field.list.is_empty(),"slow expires")
	for j in 3:g.field.add(u,"slime",Z.disc(u.p,.75),1.,3.6)
	ok(g.field.list.filter(func(z):return not z.expired).size()==DB.MAX_MUD,"slime cap")

func _pillar():
	var u=trial(4)
	u.p=g.world.snap(Vector3(-2.3,0,2.5))
	u.face=X
	g._warp(Vector3(2.3,0,2.5))
	g.director.begin(u,0)
	ok(u.a.stop and u.a.dest.x< -1.,"mole stops on near side")
	ok(g.field.list.size()==1 and g.field.list[0].amount==0,"no strike through pillar")
	await tick(78)
	ok(u.pose_clip=="shake" and u.targetable and g.hits==0,"blocked dig emerges harmlessly")
	var frame=0
	while u.mode=="pose" and frame<86:
		await tick(1)
		frame+=1
	print("MOLE shook off in ",frame+78," ticks, ",u.mode," cd=",u.cd," blocked=",u.blocked)
	ok(u.targetable and u.mode=="free" and u.cd>.6 and u.blocked>1.4,"surface recovery")
	await tick(35)
	ok(u.targetable and u.mode=="free" and u.moving,"above ground pursuit")
	u=trial(4)
	u.p=g.world.snap(Vector3(-2.3,0,2.5))
	u.face=X
	g._warp(Vector3(2.3,0,2.5))
	u.cd=.25
	await tick(19)
	ok(u.mode=="action" and u.a.stop,"blocked mole starts a dig in free combat")
	ok(not g.world.clear(Vector3(0,.26,0),Vector3(0,.26,4.8)),"no lower layer ray")

func _guard():
	var u=trial(5)
	close_to(u,1.51,u.face)
	var from_front=damage(u,1.)
	close_to(u,1.51,-u.face)
	var behind=damage(u,1.)
	close_to(u,1.51,u.face)
	g.director.begin(u,0)
	var opened=damage(u,1.)
	ok(from_front<.5 and behind>.96 and opened>.96,"beetle front shield only outside clamp")
	g._warp(u.p+X*3.52)
	await tick(94)
	ok(u.pose_clip=="stuck","beetle missed clamp")

func _chain():
	var u=trial(6)
	await tick(31)
	g.parts()
	ok(g.near.size()==6 and g.near.all(func(p):return p.id==u.uid),"one health id for head and plates")
	var prev=u.pin("head")
	for j in 9:
		var p=u.pin("plate"+str(j))
		ok(prev.distance_to(p)<.42,"centipede link "+str(j))
		prev=p

func _pick():
	var u=trial(7,1)
	await tick(39)
	var dir=u.face
	g._warp(u.p+X*4.12)
	await tick(92)
	ok(u.face.is_equal_approx(dir) and u.pose_clip=="stuck","missed locked chop sticks")
	await tick(32)
	ok(u.pose_clip=="pry" and u.exposed,"two-foot pry")
	u=trial(7)
	g.director.begin(u,0)
	g._warp(u.p-u.face*3.18)
	await tick(95)
	ok(u.last_shot==0,"no second swing into empty space")
	u=trial(7)
	close_to(u,1.49,u.face)
	g.director.begin(u,0)
	await tick(95)
	ok(u.last_shot==1,"miner chains in front")

func _wick():
	var u=trial(8,0)
	await tick(65)
	ok(u.exposed and g.field.list.size()==1,"one dimmable wick")
	damage(u,1.)
	ok(u.pose_clip=="extinguish" and no_residue(),"striking wick removes light")
	await tick(62)
	ok(g.hits==0,"no delayed phantom fire")

func _mimic():
	var u=trial(9)
	var before=g.d.bag.duplicate(true)
	key(KEY_E)
	await tick(1)
	key(KEY_E,false)
	ok(u.wake and u.pose_clip=="reveal" and g.hits==0,"interact reveals without immediate bite")
	await tick(52)
	ok(g.hits==0 and g.d.bag==before and g.d.gold==0,"no key, loot or same-frame damage")
	g.die(u)
	g.die(u)
	ok(g.d.kills==1 and g.death_count==1,"mimic dies once")
	u=trial(9)
	damage(u,1.)
	ok(u.wake,"damage can reveal")

func _cart():
	var u=trial(10,0)
	ok(g.world.track_ready,"entire track and both retreat shoulders valid")
	var endpoints=[]
	var fine=true
	var signals=[]
	var previous=""
	for j in 770:
		await tick(1)
		if absf(u.p.x)>.0001 or absf(u.p.z)>g.world.TRACK_END+.01:fine=false
		var event=u.mode+" "+u.pose_clip
		if event!=previous:
			previous=event
			signals.append([j,event])
		if u.pose_clip=="uncovered" and (endpoints.is_empty() or absf(endpoints.back()-u.p.z)>1.):endpoints.append(u.p.z)
		if endpoints.size()>=2:break
	print("CART ",endpoints," ",g.hits," ",signals)
	ok(signals.map(func(s):return s[1])==["free ","action ","pose brake","pose uncovered","pose switch","free ","action ","pose brake","pose uncovered"],"cart brakes and resets before next run")
	ok(fine and endpoints.size()>=2 and endpoints[0]*endpoints[1]<0.,"braked reversal from valid endpoints only")
	ok(g.hits==2,"once per cart pass")

func _fish():
	var u=trial(11)
	ok(g.world.wet(u.p) and not g.world.solid(u.p),"spawn in accessible shallows")
	g._warp(Vector3(3.,0.,.21))
	var surfaced=false
	var sliding=false
	for j in 341:
		await tick(1)
		surfaced=surfaced or u.pose_clip=="surface"
		sliding=sliding or u.pose_clip=="slide" and u.targetable
	ok(surfaced and sliding,"dry bank forces voluntary fish attack")
	u=trial(11)
	g._warp(u.p+S*.71)
	g.pad.stick=Vector2(0.,.7)
	await tick(4)
	ok(u.sense>0.,"shoal movement triggers vibration")
	g.pad.clear()

func _otter():
	var u=trial(12,1)
	await tick(78)
	var shot=g.field.list[0]
	var mark=shot.shape.p
	g._warp(g.hero()+X*.99)
	await tick(12)
	ok(shot.shape.p.is_equal_approx(mark) and shot.has("thrown"),"stone release fixes target")
	await tick(34)
	damage(u,1.,true)
	await tick(71)
	ok(u.actions_started.size()<3 and g.field.list.is_empty(),"interrupted volley cancels unthrown stones")
	u=trial(12)
	close_to(u,1.49)
	await tick(5)
	ok(u.retreat_cd>0. and u.pose_clip in ["retreat","huddle"],"otter hops or huddles")
	var q=u.pose_end
	ok(g.world.open(q,.4) and not g.world.solid(q),"retreat target safe")
	ok(not g.director.retreat(u),"retreat cooldown")
	u=trial(12)
	for i in 8:
		var p=u.p+Vector3(sin(i*PI*.25),0.,cos(i*PI*.25))*1.22
		g.world.blocks.append({"unit":u,"p":p,"r":.42,"age":0.,"life":2.})
	g.director.retreat(u,true)
	ok(u.pose_clip=="huddle" and u.exposed,"no path forces huddle")
	g.die(u)
	ok(no_residue(),"otter death removes props")

func _eye():
	var u=trial(13)
	u.p=g.world.snap(Vector3(-2.3,0,2.5))
	g._warp(Vector3(2.3,0,2.5))
	g.director.begin(u,0)
	ok(u.a.projectile.shape.q.x< -1.,"arrow ends at obstacle")
	await tick(8)
	ok(u.mode!="action" and no_residue(),"target lost, aim stops")
	u=trial(13,0)
	await tick(60)
	var q=u.a.projectile.shape.q
	g._warp(g.hero()+X*2.64)
	await tick(68)
	ok(q.is_equal_approx(u.a.projectile.shape.q) and g.hits==0,"post-lock sidestep avoids projectile")

func _gas():
	var u=trial(14,0)
	await tick(59)
	damage(u,1.,true)
	ok(u.pose_clip=="deflate" and no_residue(),"gas interrupt")
	await tick(48)
	ok(u.pose_clip=="flat" and u.exposed,"gas interrupt recovery")
	u=trial(14,0)
	await tick(235)
	var events=g.field.history
	ok(events.size()>=2 and events.size()<=6,"finite gas pulses")
	for j in range(1,events.size()):
		ok(events[j][4]-events[j-1][4]>=DB.GAS_INTERVAL-DT-.001,"gas spacing")

	u=trial(14)
	g._warp(u.p+X*4.)
	var pool=g.field.add(u,"gas",Z.disc(u.p,2.3),.04,1.14,{"interval":DB.GAS_INTERVAL})
	u.cd=3.
	await tick(31)
	close_to(u,1.3)
	await tick(8)
	ok(pool.count==1,"enter gas between ticks")
	await tick(32)
	ok(pool.count==2,"gas next tick based on first contact")

func _gear():
	var u=trial(15,0)
	await tick(61)
	var distance=g.flat(g.hero()-u.p).length()
	await tick(34)
	var moved=distance-g.flat(g.hero()-u.p).length()
	ok(moved>.18 and moved<1.33 and g.hits==0,"magnet finite pull, no damage yet")
	await tick(111)
	ok(u.pose_clip=="fallen" and u.exposed,"overloaded gear falls")
	u=trial(15)
	u.p=g.world.snap(Vector3(-2.2,0,2.5))
	g._warp(Vector3(2.3,0,2.5))
	var old=g.hero()
	g.director.begin(u,0)
	await tick(77)
	ok(g.flat(old-g.hero()).length()<.02,"pillar severs magnetic field")
	g.nudge(-X*8.)
	ok(g.hero().x>1. and g.world.open(g.hero(),.28),"forced movement stops at column")

func _roll():
	var u=trial(16)
	var found=false
	for i in 32:
		var dir=Vector3(sin(i*PI/16.),0.,cos(i*PI/16.))
		var q=g.world.snap(dir*9.)
		if not g.world.open(q,.84):continue
		var stop=g.world.travel(q,q+dir*10.6,.76)
		if g.world.ground(stop+dir*.99)<5.5:continue
		u.p=q
		g._warp(q+dir*.85)
		g.director.begin(u,0)
		if u.a.wall:
			found=true
			break
		g.field.clear(u)
	ok(found,"rollable wall route")
	if not found:return
	await tick(51)
	ok(damage(u,1.)<.31,"closed plates")
	await tick(109)
	ok(u.pose_clip=="overturned" and u.exposed,"collision exposes abdomen")
	await tick(130)
	ok(2 in u.actions_started,"overturn schedules warning and get-up")
	u=trial(16,0)
	await tick(180)
	ok(u.pose_clip=="winded" or u.pose_clip=="overturned","bounded roll even without a wall")

func _tail():
	var u=trial(17,1)
	u.far=2.
	await tick(42)
	g._warp(u.p+X*3.68)
	await tick(104)
	ok(u.actions_started==[1,1],"far player gets a second independently aimed jab")
	var locked=u.a.needle
	g._warp(u.p-X*3.11)
	await tick(91)
	ok(u.pose_clip=="embedded" and u.exposed,"last jab miss exposes tail")
	g.parts()
	ok(g.near.filter(func(e):return e.part=="tail").size()==3,"tail capsules share owner")
	ok(g.flat(u.pin("needle_tip")-locked).length()<.12,"embedded needle stays on locked point")
	var normal=damage(u,1.,false,"body")
	var weak=damage(u,1.,false,"tail")
	ok(weak>normal*1.52,"tail weakness only while embedded")
	await tick(145)
	g.parts()
	ok(g.near.filter(func(e):return e.part=="tail").is_empty(),"tail retracts")

func _ape():
	var u=trial(19)
	damage(u,u.max_hp*.5)
	ok(is_equal_approx(u.hp/u.max_hp,.5) and u.roars==0 and not u.pending,"exactly 50 percent is calm")
	g.director.begin(u,3)
	await tick(46)
	damage(u,.022)
	ok(u.pending and u.roars==0 and u.mode=="action","roar waits for committed move")
	await tick(121)
	ok(u.roars==1 and u.pose_clip=="rage","single roar after shock")
	await tick(101)
	damage(u,1.)
	ok(u.enraged and u.roars==1,"enrage persists")
	g._replay()
	u=g.primary()
	ok(not u.enraged and u.roars==0 and u.hp==u.max_hp,"full low-health reset")
	u=trial(19,3)
	await tick(126)
	key(KEY_K)
	await tick(1)
	key(KEY_K,false)
	await tick(71)
	ok(g.hits==0 and u.pose_clip=="pant","jump clears ring, rest preserved")
	u=trial(19,1)
	await tick(82)
	var dest=u.a.dest
	g._warp(g.hero()+X*4.1)
	await tick(60)
	ok(g.hits==0 and u.p.distance_to(dest)<.11,"leap does not steer after takeoff")

func _heat():
	var u=trial(20)
	for i in [0,1,2,0]:
		var before=u.heat
		g.director.begin(u,i)
		var frames=ceili(u.a.time*60.)+2
		await tick(frames)
		ok(u.heat==before+int(i!=2),"furnace heat "+str(i))
	ok(u.pose_clip=="overheat" and u.exposed and g.field.list.is_empty(),"overheat clears molten pools")
	await tick(204)
	ok(u.heat==0 and not u.exposed,"cooled furnace resets pipes")

func _numbers():
	var u=trial(21,0)
	g.invincible=false
	var original=ceili(g.d.hp)
	await tick(130)
	ok(g.hits==1 and g.numbers.size()==1,"refraction creates one contact label")
	if not g.numbers.is_empty():
		ok(g.numbers.back().text=="−"+str(original-ceili(g.d.hp)),"player HP delta equals floating damage")
	var hp=ceili(u.hp)
	var hit=damage(u,3.16)
	ok(g.numbers.back().text==str(hp-ceili(u.hp)),"enemy HP delta equals floating damage")
	ok(absf(hit-3.16)<.0001,"rounding never changes combat values")
	ok(g._lost_hp(1.93,1.54)=="<1","chip damage remains visible")
	u=trial(21,0)
	await tick(130)
	ok(g.d.hp==g._sheet.hp and g.numbers.size()==1 and g.numbers.back().text.begins_with("练习 "),"practice differentiates simulated damage")

func _mirrors():
	var u=trial(21)
	for k in [0,1]:
		g.director.begin(u,k)
		if k==1:ok(u.a.placements.size()==3,"open three-mirror formation")
		await tick(ceili(60.*u.a.time)+2)
	ok(u.beams==2 and u.exposed,"calibration after two beams")
	await tick(48)
	var duration=u.until
	damage(u,1.)
	var once=u.until
	damage(u,1.)
	ok(u.extended and once>duration and is_equal_approx(once,u.until),"one extension per calibration")
	await tick(221)
	ok(u.beams==0 and not u.exposed,"prism reassembles")
	u=trial(21)
	var common={}
	for i in 2:g.field.add(u,"refraction",Z.disc(g.hero(),.8),.1,.17,{"group":"cross","hits":common})
	await tick(25)
	ok(g.hits==1,"overlapping beams one tick")

func _crab():
	var u=trial(22,2)
	await tick(142)
	ok(g.hits==1 and u.pose_clip=="buried" and u.exposed,"both claws share a hit id")
	await tick(149)
	ok(u.pose_clip=="sidestep" and not g.world.solid(u.pose_end),"lateral bank recovery")
	g._warp(Vector3(-1.41,0.,1.61))
	g.nudge(-X*11.5)
	ok(not g.world.solid(g.hero()) and g.world.ground(g.hero())>-.6,"no dragging player into deep water")

func _boss():
	var u=trial(23)
	for n in [1,2,3]:
		if n>1:g.set_phase(u,n,true)
		var from=u.actions_started.size()
		await tick(994)
		var moves=u.actions_started.slice(from)
		print("HEART ",n," ",moves)
		ok(moves.size()>=3 and moves.slice(0,3)==[(n-1)*3,(n-1)*3+1,(n-1)*3+2],"heart order "+str(n))
	u=trial(23)
	damage(u,u.max_hp*.30)
	ok(u.phase==2 and u.pose_clip=="split","70 percent starts phase 2")
	damage(u,u.max_hp*.35+.00001)
	ok(u.phase==3 and u.pose_clip=="shed","35 percent starts phase 3")
	u=trial(23,2)
	await tick(145)
	ok(g.field.buds.size()==2 and g.d.kills==0,"two removable shards")
	g.field.crack(g.field.buds[0])
	await tick(2)
	ok(g.field.buds.size()==1 and g.d.kills==0 and g.d.xp==0,"no summon rewards")
	damage(u,u.max_hp*.78)
	ok(u.phase==3 and absf(u.hp-u.max_hp*.22)<.01 and no_residue(),"skip both phase lines without losing damage")
	await tick(110)
	ok(u.phase==3 and not u.dead,"no phase regression")
	u=trial(23,8)
	await tick(167)
	ok(not g.world.blocks.is_empty(),"temporary outer blockage")
	ok(g.world.blocks.all(func(b):return g.flat(b.p).length()-b.r>5.7),"central lane stays open")
	g.die(u)
	g.die(u)
	ok(no_residue() and g.d.kills==1 and g.boss_count==1,"boss death cleanup and single settlement signal")
	u=trial(23,0)
	await tick(61)
	damage(u,u.max_hp*2.)
	ok(u.dead and u.transition==0 and g.boss_count==1 and no_residue(),"death has priority over crossing phases")
