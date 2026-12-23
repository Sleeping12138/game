extends "res://tests/warrior_arts_test.gd"
## Exercise real skill contacts in the main scene, with private saves.
## ART_HZ=30 godot --headless --fixed-fps 30 -s tests/warrior_skill_impacts_test.gd
var beats:=0
var finishers:=0

func on_beat(_strength:float,finisher:bool):
	beats+=1
	if finisher:finishers+=1

func recoil()->float:
	return Vector2(app.camera.h_offset,app.camera.v_offset).length()

func trial_contact(id:int,enabled:bool,spawn:bool,crowd:=false)->float:
	await reset([] if id==16 else [id],spawn)
	app.run.settings.shake=enabled
	if crowd:
		foe.pos=Vector3(-.47,0,1.43)
		var other=c.spawn_enemy("impact_pair","goblin_guard",Vector3(.47,0,1.43))
		other.wait=70.
		other.hp=2000.
		other.max_hp=2000.
	beats=0
	finishers=0
	var peak:=0.
	var frozen:=0.
	var pulses:=0
	var active:=false
	tap(KEY_SPACE if id==16 else KEY_U)
	for frame in ceili((B.DURATION[id]+.24)*rate):
		await physics_frame
		peak=maxf(peak,recoil()/app.camera.size)
		frozen=maxf(frozen,app.stop)
		if not active and app.strike_duration>0.:pulses+=1
		active=app.strike_duration>0.
	print("Skill ",id," rate ",rate," hits ",s.ctx.hits," beats ",beats," pulses ",pulses," peak ",peak)
	check(recoil()==0. and not active and app.shake==0.,"skill leaves no residual camera motion")
	check(peak==0. if not enabled or not spawn else peak>0.,"recoil needs shake enabled and a hit")
	check(pulses==(beats if enabled else 0),"one pulse per audible contact")
	if id==3:
		check(s.ctx.hits==(10 if spawn else 0) and beats==s.ctx.hits,"ten flurry hits or clean miss")
		check(frozen==0.,"normal skill contact has no hit stop")
	if crowd:
		check(s.ctx.hits==2 and beats==1 and not finishers,"one beat across two bodies")
		c._retire("impact_pair")
		d.enemies.erase("impact_pair")
	if id==16:
		check(s.ctx.hits==12 and finishers==1 and is_equal_approx(frozen,.045),"only the storm finisher freezes time")
	return peak

func play():
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	c.skill_impact.connect(on_beat)
	await frames(6)
	await trial_contact(3,true,false)
	await trial_contact(3,false,true)
	var light:float=await trial_contact(3,true,true)
	var heavy:float=await trial_contact(5,true,true,true)
	check(light>.001 and light<=.001701 and heavy>light*2. and heavy<=.005001,"light and heavy amplitudes capped by view height")
	await trial_contact(16,true,true)
	await trial_contact(16,false,true)
	app.run.settings.shake=true
	app.skill_impact(.132,false)
	var first:=recoil()
	app.skill_impact(.019,false)
	check(first>0. and is_equal_approx(recoil(),first),"simultaneous light hit cannot overwrite the heavy contact")
	app.push("pause")
	await frames(2)
	check(recoil()==0. and app.strike_duration==0.,"pause clears recoil")
	app.back()
	app.skill_impact(.019,false)
	app.run.settings.shake=false
	await frames(2)
	check(recoil()==0. and app.strike_duration==0.,"shake switch clears an active pulse")
	completed=true
