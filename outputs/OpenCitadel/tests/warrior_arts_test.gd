extends "res://tests/movement_test.gd"
## Real main loop and forest actors. All fixtures and saves use the inherited private directory.
const B=preload("res://scripts/warrior_skills/book.gd")
const KEYS=[KEY_U,KEY_I,KEY_O,KEY_P]
var c
var d
var p
var s
var foe
var shots=OS.get_environment("ART_SHOTS")
var rate=int(OS.get_environment("ART_HZ")) if OS.has_environment("ART_HZ") else 60
func connect_app():
	c=app.combat
	p=app.player
	d=app.run.d
	s=c.arts
	foe=d.enemies.get("arts_qa")
func shot(tag):
	if shots=="" or DisplayServer.get_name()=="headless":return
	RenderingServer.force_draw(false,1./rate)
	root.get_texture().get_image().save_png(shots.path_join(tag+".png"))
func reset(skills,spawn=true,facing:=Vector3.BACK):
	s.clear()
	c.warrior.cancel()
	c.warrior.ignore_hold=false
	app.clear_actions()
	app.stop=0.
	p.position=Vector3.UP*.018
	p.face=facing
	p.velocity=Vector3.ZERO
	p.roll_cooldown=0.
	d.hp=d.base.hp
	d.base.crit=0.
	d.blood=0.
	d.ult=0.
	d.energy=100
	d.mp=50.
	d.gold=500
	d.skills.clear()
	c.state.knock=Vector3.ZERO
	c.state.erase("reaction")
	for sid in skills:check(app.run.study(B.IDS[sid]),"learn "+B.NAMES[sid])
	c._retire("arts_qa")
	d.enemies.erase("arts_qa")
	if spawn:
		foe=c.spawn_enemy("arts_qa","goblin_guard",facing*1.59)
		foe.max_hp=2000.
		foe.hp=2000.
		foe.wait=70.
	await frames(6)
func read_back():
	var stamp=[s.id,s.chain,s.stage,s.t,s.ctx.hits,d.mp,d.energy,foe.hp]
	app.action("pause")
	await frames(3)
	check(s.t==stamp[3],"freeze time")
	app.start(0,true)
	connect_app()
	check(stamp==[s.id,s.chain,s.stage,s.t,s.ctx.hits,d.mp,d.energy,foe.hp],"resume "+str(stamp))
	app.back()
func trial(sid,slot):
	var skills=[1,2,3,4]
	if sid!=16:
		var old=skills.find(sid)
		if old>=0:skills[old]=5
		skills[slot]=sid
	await reset(skills)
	tap(KEY_SPACE if sid==16 else KEYS[slot])
	await physics_frame
	check(s.id==sid and is_equal_approx(d.mp,50.-B.COST[sid]),"cast %d hotkey %d cost"%[sid,slot])
	if s.id!=sid:return
	var reloaded=false
	var captured=false
	var peak=0.
	var far=0.
	var tick=0
	var step=0.
	var forward_reach=0.
	var apex=0.
	var immune=false
	while s.id or s.jobs:
		if tick>=rate*8:break
		if sid==15 and s.chain<3 and not s.pending and s.duration-s.t<.089:tap(KEYS[slot])
		if sid==11 and not immune and s.t>.28:
			immune=true
			c.hurt(20.,Vector3.RIGHT,"qa",true)
			check(not p.body.visible and is_equal_approx(d.hp,d.base.hp),"dance invulnerability")
		if sid==16 and s.t>1.1 and not reloaded:
			c.hurt(21.,Vector3.RIGHT,"qa",true)
			check(is_equal_approx(d.hp,d.base.hp-4.) and not app.Combat.HitReaction.locked(c.state) and not app.run.disarmed(),"storm resistance + super armor")
			tap(KEY_L)
			tap(KEY_J)
			tap(KEY_K)
			tap(KEY_SPACE)
		if not reloaded and s.t>({1:.58,7:.72,10:.20,11:.39,15:1.,16:1.1}.get(sid,99.) if sid!=15 else .18) and (sid!=15 or s.chain==3):
			reloaded=true
			await read_back()
		if s.id==16 and s.t>.25:
			check_once_storm()
		if not captured and s.t>({1:.51,4:.435,11:.67,16:2.23,15:.5}.get(sid,.22)) and (sid!=15 or s.chain==3):
			captured=true
			shot("cast_%02d"%sid)
		peak=maxf(peak,foe.lift)
		far=maxf(far,p.position.distance_to(Vector3.ZERO))
		if s.id:
			var tip=p.blade_frame()*(Vector3.UP*p.avatar.blade_reach)-p.position
			step=minf(step,tip.z)
			if sid==9 and s.t>=.12 and s.t<=.21:forward_reach=maxf(forward_reach,tip.dot(s.axis))
			apex=maxf(apex,tip.y)
		await physics_frame
		tick+=1
	print("ART ",sid,"  hits ",s.ctx.hits," total ",s.ctx.total," enemy lift ",peak," hero travel ",far," arc ",step," height ",apex," ticks ",tick," per ",s.ctx.per)
	check(s.id==0 and not s.jobs and p.body.visible and p.body.scale==Vector3.ONE,"clean end "+str(sid))
	check(s.ctx.hits==0 if sid in [2,12] else s.ctx.hits>0,"contact "+str(sid))
	if sid in [1,4,14]:check(peak>.7,"launch %d"%sid)
	if sid in [7,8,9]:check(far>2.9,"travel %d"%sid)
	if sid==9:check(forward_reach>1.72,"single hand straight thrust")
	if sid in [3,4,13]:check(step< -1.04,"full swing "+str(sid))
	if sid==2:check(d.blood>9.8 and d.skills[slot].cd==0.,"blood starts on release")
	if sid==3:check(s.ctx.hits==10,"ten cuts")
	if sid==4:check(apex>2.3,"overhead")
	if sid==10:check(d.skills[slot].charges==2,"one wave per press")
	if sid==11:check(s.ctx.hits==5 and not c.state.art_invincible,"dance five cuts")
	if sid==12:check(far>0.2 and far<1.4,"step stops at body")
	if sid==15:check(s.perfect==2 and s.ctx.hits==3 and d.skills[slot].cd>11.,"three perfect beats and cooldown")
	if sid==16:check(s.ctx.hits==12 and d.ult==0. and d.energy==0. and p.jumps==0 and not c.warrior.s.action,"12 hits, no second action")
var storm_checked=false
func check_once_storm():
	if storm_checked:return
	storm_checked=true
	check(p.body.scale==Vector3.ONE and not c.warrior.s.action,"storm keeps hero scale")
func chains():
	await reset([13,1,3,8])
	var path=[]
	var impacts=[]
	var event=-1
	for i in range(4):
		var previous_cast=s.ctx
		tap(KEYS[i])
		await physics_frame
		if i==3:
			# The press at 1.39 s must not cut off flurry's 1.423 s hit.
			check(s.id==3 and s.queue==8,"gravity accepted before flurry's last contact")
			for tick in ceili(rate*.067):
				if s.id!=3:break
				await physics_frame
			impacts[2]=previous_cast.hits
		if s.id!=[13,1,3,8][i]:break
		path.append(s.id)
		event=s.id
		for tick in range(3*rate):
			if not s.id or (s.id==1 and s.t>.78) or (s.id==3 and s.t>1.39):break
			await physics_frame
		impacts.append(s.ctx.hits)
	print("CHAIN ",path," hits ",impacts," mana ",d.mp)
	check(path==[13,1,3,8] and event==8 and not s.id and s.land>=0.,"gather, spin, air flurry, rolling slam")
	check(impacts.size()==4 and impacts[1]==5 and impacts[2]==10,"airborne pursuit stays in range")
	await reset([15,10,9,3])
	key(KEY_U,true)
	await frames(rate)
	key(KEY_U,false)
	check(not s.id and s.ctx.hits==1 and d.skills[0].cd>10.,"holding does not repeat triple")
	var mana=d.mp
	tap(KEY_U)
	await physics_frame
	check(not s.id and d.mp>=mana,"reject without cost")
	for i in 3:
		tap(KEY_I)
		await frames(ceili(rate*.42))
		check(s.wave==i+1 and d.skills[1].charges==2-i,"wave charge "+str(i))
	tap(KEY_I)
	await frames(2)
	check(not s.id and not d.skills[1].charges,"empty arc rejected")
	await frames(rate*2)
	check(d.skills[1].charges==1 and d.skills[1].cd>0.,"sequential recharge")
	await reset([15,2,4,10])
	tap(KEY_U)
	await frames(6)
	c.hurt(4.,Vector3.RIGHT,"qa",true)
	check(not s.id and d.skills[0].cd==12. and d.mp<37.,"knockdown cancels triple and starts cooldown")
	if app.run.disarmed():
		await frames(ceili(rate*1.9))
		p.position=c.state.dropped_weapon
		var energy=d.energy
		tap(KEY_SPACE)
		await physics_frame
		check(not s.id and d.energy==energy,"disarmed storm does not spend rage")
		tap(KEY_E)
		check(not app.run.disarmed(),"re-arm with E after knockdown")
	await reset([3,2,1,15])
	tap(KEY_I)
	await frames(ceili(rate*.72))
	tap(KEY_SPACE)
	await frames(rate*2)
	check(s.id==16 and d.blood>7. and s.fx.red and d.hp<d.base.hp and d.ult>3.,"blood remains active in storm")
	await frames(ceili(rate*3.6))
	check(not s.id and s.ctx.hits==12 and d.ult==0. and d.blood>0.,"blood storm lands 12 strikes")
	await reset([3,2,4,10])
	app.run.d.skills[0].level=3
	tap(KEY_U)
	await frames(ceili(rate*1.6))
	check(is_equal_approx(s.ctx.total,10.*8.*.38*1.2*100./106.),"upgraded skill armor and ten-hit damage")
	await reset([9,12,4,10])
	var wall=StaticBody3D.new()
	var col=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=Vector3(5.,4.,.14)
	col.shape=shape
	wall.add_child(col)
	app.arena.add_child(wall)
	wall.position=Vector3(0,1,.92)
	await frames(2)
	tap(KEY_U)
	await frames(ceili(rate*.43))
	check(p.position.z<.64 and s.ctx.hits==0,"blink and hits blocked by thin wall")
	tap(KEY_P)
	await frames(rate)
	check(s.ctx.hits==0 and not s.jobs,"wave cannot hit through a wall")
	wall.free()
	await reset([13,2,4,10])
	foe.hp=.1
	var before=d.kills
	var gold=d.gold
	tap(KEY_U)
	await frames(rate+3)
	check(foe.dead and d.kills==before+1 and d.gold>gold,"multi-hit kill resolved once")
func play():
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	if shots!="":app.set_zoom(.68)
	await frames(6)
	for sid in range(1,17):
		await trial(sid,(sid-1)%4)
	await chains()
	completed=true
