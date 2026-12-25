extends "res://tests/crimson_combat.gd"
## Probe actual damage routes, timed counters and checkpoints using a disposable save.
var r
const Y=Vector3.UP

func enter(id:int,dist:=2.6)->Dictionary:
	for other in c.near:
		if other.aggro and other.rank<2:r.disengage(other)
	var e:Dictionary=d.enemies["crimson_boss" if id==22 else "crimson_%02d"%id]
	d.hp=70.
	c.state.erase("reaction")
	c.state.release_grace=0.
	await visit(e,dist)
	e.aggro=true
	e.wait=0.
	e.face=c.flat(hero.position-e.pos).normalized()
	return e

func find_part(e:Dictionary,key:String)->Dictionary:
	for part in r.recipients(hero.position,false):
		if part.id==e.id and part.get("zone","")==key:return part
	return {}

func hit(part:Dictionary,factor:=.1,cut:=1):
	check(not part.is_empty(),"target present")
	if part.is_empty():return
	c.fx.begin()
	c.weapon_damage(part,factor,true,cut)
	c.fx.end(DT)

func multi(e:Dictionary):
	# Two overlapping capsules still share the skill's per-beat hit ledger.
	for id in [1,16]:
		var transaction={"serial":1,"id":id,"hits":0,"total":0.,"per":{},"units":{},"scale":1.,"rank":1,"branch":-1}
		c.fx.begin()
		for k in 2:
			for part in c.arts.recipients():
				if part.id==e.id:c.arts.apply(transaction,3,part,.05,false)
		c.fx.end(DT)
		check(transaction.hits==1 and transaction.units.size()==1,"one owner per skill beat "+str([e.kind,id]))

func save_phase(label:String)->Dictionary:
	var old:Dictionary=d.enemies.crimson_boss
	var stamp:=[old.age,old.action_code,old.used_once,old.phase,old.wait,old.seal_time,old.phase_hits,old.hp,d.hp]
	var volumes:Array=old.volumes.duplicate(true)
	check(app.save(),label+" saved")
	await close_game()
	await boot()
	app.start_crimson(354)
	await frames(4)
	bind_game()
	r=c.rules
	var now:Dictionary=d.enemies.crimson_boss
	check(app.page()=="pause" and d.locked,label+" paused")
	check(stamp==[now.age,now.action_code,now.used_once,now.phase,now.wait,now.seal_time,now.phase_hits,now.hp,d.hp] and volumes==now.volumes,label+" exact checkpoint")
	await key(KEY_ESCAPE)
	check(app.page()=="",label+" resumed")
	return now

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	app.start_crimson(354)
	await frames(7)
	bind_game()
	r=c.rules
	var paper:=await enter(1)
	r._cast(paper,0)
	var mark:Vector3=paper.aim
	tick(47)
	check(paper.action_code==101 and paper.volumes[0].p==mark and paper.cooldown[0]>5.,"one paper, one cut and start-based cooldown")
	tick(56)
	check(not paper.has("imprint"),"spent paper removed")
	var parasol:=await enter(3,3.61)
	r._cast(parasol,0)
	tick(47)
	check(parasol.action_code==301 and parasol.landing.distance_to(parasol.pos)>=2.99 and not find_part(parasol,"legs").is_empty(),"detached canopy and live legs")
	await picture("canopy")
	check(r.launch_enemy(parasol,1.4,hero.face) and not parasol.has("landing") and parasol.volumes.is_empty(),"launch cancels exchange")
	var lily:=await enter(4,2.3)
	r._cast(lily,0)
	tick(62)
	hit(lily,.12,5)
	check(lily.action_code==402 and lily.exposed>=1.64 and lily.next_move==0,"heavy severs calyx")
	var dream:=await enter(7)
	r._cast(dream,0)
	c.state.court_last=hero.position
	tick(20)
	check(dream.mode=="wind","scent holds until 0.35 seconds")
	tick()
	check(dream.mode=="stun" and dream.volumes.is_empty(),"standing still breaks scent")
	r.control(dream,"roll",1.6)
	r.control(dream,"bind",.55)
	check(r.controlled("roll") and not r.controlled("bind"),"single control")
	hit(dream)
	r.control(dream,"bind",.55)
	check(not r.controlled("roll") and not r.controlled("bind") and c.state.release_grace>1.9,"ordinary attack clears roll lock with immunity")
	var child:=await enter(8)
	r._cast(child,2)
	tick(23)
	c.fx.begin()
	check(is_equal_approx(r.direct(child,true,1,{}),1.5) and child.stun>1.39 and child.volumes.is_empty(),"revealed porcelain weak point")
	c.fx.end(DT)
	var doll:=await enter(9)
	var friend:Dictionary=d.enemies.crimson_01
	r.place(friend,r.landing(doll.pos,-doll.face,1.7,1.1))
	c._wake()
	friend.hp=friend.max_hp*.4
	r.after_loss(friend,friend.max_hp)
	check(doll.tear_time>4.9 and doll.spent_tears.has(friend.id),"first half threshold creates tear")
	if doll.tear_time>0.:
		hero.position=doll.tear+Y*.03
		tick()
		check(doll.tear_time==0.,"stomp removes tear")
	var hp:float=friend.hp
	doll.holding=true
	r._cast(doll,1)
	hit(doll)
	check(doll.volumes.is_empty() and not doll.holding,"ordinary attack breaks repair")
	doll.stun=0.
	doll.holding=true
	r._cast(doll,1)
	tick(70)
	check(is_equal_approx(friend.hp-hp,friend.max_hp*.15),"single capped repair")
	r.disengage(friend)
	var censer:=await enter(11)
	r._cast(censer,0)
	hero.position=censer.moonlit+Y*.03
	check(r.dry(censer.moonlit),"moon on land")
	tick(32)
	check(censer.exposed>1.42 and censer.volumes.is_empty() and censer.heat==0,"moon interception")
	var horse:=await enter(13,3.)
	r._cast(horse,0)
	tick(48)
	check(horse.scattered and horse.pos.distance_to(horse.start)>.1,"head travels")
	await picture("bridle")
	hit(find_part(horse,"head"))
	check(not horse.scattered and horse.chain<0 and horse.volumes.is_empty(),"bridle cancels stomp")
	var mourner:=await enter(14)
	r._cast(mourner,0)
	tick(67)
	check(mourner.dirge>2.8,"dirge persists")
	hit(mourner)
	hit(mourner)
	check(mourner.dirge==0.,"two attacks stop lament")
	var masks:=await enter(15)
	r._cast(masks,0)
	tick(102)
	check(masks.turn>0. and masks.mask==1 and is_equal_approx(r.direct(masks,true,1,{}),1.25),"mask turn vulnerability")
	var sedan:=await enter(16,3.5)
	multi(sedan)
	r._cast(sedan,0)
	tick(76)
	hero.position=r.ground(sedan.pos+Y.cross(sedan.face)*1.72)+Y*.04
	hit(sedan,.11,5)
	check(sedan.fall_pose=="tip" and sedan.stun>=1.59,"flank stops march")
	var tailor:=await enter(17)
	r._cast(tailor,2)
	tick(91)
	check(tailor.false_time>2. and c.flat(tailor.pos-tailor.decoy).length()>2.65,"empty dress holds original position")
	check(r.effects.live.has(tailor.id+"/gown"),"visible gown")
	await picture("substitute")
	hp=tailor.hp
	var player_hp:float=d.hp
	hit(find_part(tailor,"gown"))
	check(tailor.hp==hp and d.hp==player_hp and tailor.false_time>0.,"decoy harmless")
	hit(tailor)
	check(tailor.hp<hp and tailor.false_time==0.,"true body dispels gown")
	r._cast(tailor,3)
	for v in tailor.volumes:
		check(not Patterns.contains(v,v.p+v.axis*(v.reach-.1)) and Patterns.contains(v,v.p-v.axis*(v.reach-.1)),"common sleeve opening")
	tick(61)
	await picture("gowns")
	var twins:=await enter(18)
	r._cast(twins,0)
	var black:Vector3=twins.black
	var white:Vector3=twins.white
	tick(66)
	check(c.flat(twins.black-white).length()<.02 and c.flat(twins.white-black).length()<.02 and not twins.volumes[0].done,"swap before ruler")
	r.interrupt(twins,.01)
	twins.history={"black":[],"white":[]}
	for k in 3:hit(find_part(twins,"black"))
	check(twins.linked=="black" and twins.action_code==1803,"third direct hit starts link")
	tick(86)
	check(twins.white.distance_to(twins.black)<=3.01 and twins.linked=="black","link requires proximity")
	await picture("link")
	hit(find_part(twins,"white"))
	check(twins.stun>=1.64 and twins.linked=="" and twins.volumes.is_empty(),"switch breaks half seals")
	multi(twins)
	var lotus:=await enter(20,3.)
	lotus.hp=114.
	r._cast(lotus,2)
	tick(34)
	await picture("buds")
	hit(find_part(lotus,"bud0"))
	check(not lotus.buds[0].alive and lotus.hp==114.,"root independent of owner HP")
	tick(100)
	check(lotus.hp==124. and lotus.buds.is_empty(),"only two surviving buds heal")
	r._cast(lotus,2)
	hit(lotus,.1,5)
	check(lotus.buds.all(func(q):return not q.alive) and lotus.blooms==2,"two growth casts and heavy counter")
	r._cast(lotus,3)
	check(lotus.volumes.size()==8,"two bursts of four")
	tick(69)
	await picture("lotus-sectors")
	multi(lotus)
	var judge:=await enter(21,2.5)
	r._cast(judge,0)
	tick(63)
	check(judge.ink_time>3.89 and judge.ink_time<=4.,"ink lingers")
	r._cast(judge,1)
	tick(92)
	check(judge.ink_time==0. and not judge.has("ink"),"prison uses ink")
	var spot:Vector3=judge.pos
	for k in 20:
		var q:Vector3=r.ground(judge.pos+Vector3.BACK.rotated(Y,k*TAU/20.)*2.7)
		if r._wide(q,2.15):spot=q;break
	hero.position=spot+Y*.04
	r._cast(judge,2)
	hero.position=r.ground(judge.pos-judge.face*1.5)+Y*.04
	tick(74)
	check(is_instance_valid(r.barrier) and judge.stamp_time>1.9,"solid raised seal")
	await picture("stamp")
	tick(121)
	check(not is_instance_valid(r.barrier),"stamp expires")
	var boss:=await enter(22,4.5)
	tick(53)
	await picture("arrival-bell")
	c.state.opening=0.
	boss.wait=0.
	boss.hp=840.
	tick()
	check(boss.phase==2 and boss.mode=="phase","phase two")
	boss=await save_phase("transition")
	for frame in 240:
		tick()
		if boss.action_code==2204:break
	print("Phase II opener ",boss.action_code," range ",boss.pos.distance_to(hero.position)," mode ",boss.mode)
	check(boss.action_code==2204,"first lesson in phase two")
	tick(68)
	var old:Vector3=boss.memory.axis
	boss.face=old.rotated(Y,1.24)
	r._cast(boss,5)
	tick(32)
	check(boss.volumes[0].axis.is_equal_approx(old) and absf(boss.mirror.distance_to(boss.pos)-2.)<.04,"old bearing translated by two metres")
	check(r.effects.live.has(boss.id+"/echo"),"visible ghost")
	await picture("echo")
	boss=await save_phase("echo")
	tick(42)
	check(boss.volumes[0].done and boss.memory.axis.is_equal_approx(old),"copy has no recursion")
	boss.face=c.flat(hero.position-boss.pos).normalized()
	r._cast(boss,7)
	tick(85)
	check(boss.action_code==2207 and boss.volumes.size()==2,"two contract marks")
	var near:Vector3=boss.volumes[0].p
	check(c.flat(near-hero.position).length()<=5. and r.path_clear(r.ground(hero.position),near,.42),"walkable mark within 5m")
	await picture("contract")
	hero.position=near+Y*.041
	tick(12)
	boss=await save_phase("contract")
	tick(17)
	check(boss.porcelain>2.1 and boss.volumes.is_empty(),"same mark for .45 seconds")
	await picture("porcelain")
	var mirror:=find_part(boss,"mirror")
	check(is_equal_approx(r.direct(boss,true,1,{}),1.4),"1.4x vulnerability")
	hp=boss.hp
	hit(mirror)
	check(boss.hp<hp and d.kills==0,"mirror shares life without reward")
	multi(boss)
	tick(135)
	check(find_part(boss,"mirror").is_empty() and not r.effects.live.has(boss.id+"/porcelain"),"mirror vanishes")
	boss.hp=415.
	tick()
	tick(110)
	check(boss.phase==3 and boss.pos==boss.home,"tree rooted")
	r._cast(boss,10)
	tick(98)
	check(boss.scars.size()==1,"first channel")
	if not boss.scars.is_empty():
		var g:Dictionary=boss.scars[0]
		hero.position=r.ground(g.p+g.axis*2.2)+Y*.04
		check(r.in_channel(),"slow only in channel")
		hero.position=r.ground(boss.home-boss.face*3.4)+Y*.04
		check(not r.in_channel(),"dry exit resumes speed")
	tick(77)
	await picture("channels")
	boss.hp=179.
	tick(102)
	check(boss.action_code==2211 and boss.used_once,"tide after current recovery")
	tick(51)
	boss=await save_phase("tide")
	tick(290)
	check(boss.used_once and boss.exposed>0. and boss.scars.is_empty(),"final recovery still vulnerable")
	tick(201)
	check(boss.action_code!=2211,"one finale")
	c._damage_enemy(boss,9999.)
	tick(190)
	check(d.boss_dead and not d.locked and d.kills==1 and r.effects.live.is_empty(),"defeat cleanup")
	check(is_equal_approx(app.world._landscape.purity,1.),"silver moon")
	await picture("cleared")
	hero.position=r.ground(Vector3.ZERO)+Y*.05
	app.world.tick(.5,hero)
	tick(8)
	await picture("clear-water")
	check(app.save(),"cleared save")
	await close_game()
	await boot()
	app.start_crimson(354)
	await frames(5)
	bind_game()
	check(d.boss_dead and app.world._landscape.purity==1.,"clear water on resume")
	await close_game()
	print("Crimson counter checks=",checks," failures=",failed)
	quit(int(failed>0))
