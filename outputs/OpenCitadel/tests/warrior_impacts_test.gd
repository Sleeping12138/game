extends "res://tests/warrior_v3_test.gd"
## Use --fixed-fps 60. A graphical driver with --audio-driver Dummy also
## checks the exact voices selected by the real scene on each contact.
var hit_count:=0
var sounds:Array[String]=[]
var pulses:=0.
var video:=DisplayServer.get_name()!="headless"

func record_contact(kind):
	if kind!="hit":return
	hit_count+=1
	if video:
		var sound=app.sound
		var stream=sound.voices[sound.current].stream
		sounds.append(stream.resource_path.get_file() if stream else "")

func sample_strike():
	hit_count=0
	pulses=0.
	sounds.clear()
	tap(KEY_J)
	for i in range(40):
		await physics_frame
		pulses=maxf(pulses,Vector2(app.camera.h_offset,app.camera.v_offset).length())

func play():
	seed(354)
	app.start(354)
	connect_game()
	app.ui.hide()
	await frames(7)
	d.base.crit=0.
	c.feedback.connect(record_contact)
	await reset()
	app.run.settings.shake=true
	await sample_strike()
	check(pulses==0. and hit_count==0 and c.warrior.vfx.flare_age>1./10.,"no impact on a miss")
	await reset()
	app.run.settings.shake=false
	target()
	await sample_strike()
	check(hit_count==1 and pulses==0. and foe.hp<MAX_HP,"shake switch leaves damage intact")
	if video:check(sounds==["impact1.wav"],"shake switch leaves sound intact")
	await reset()
	app.run.settings.shake=true
	p.face=Vector3.BACK.rotated(Vector3.UP,.46)
	target("goblin_guard",p.face*1.58)
	foe.face=-p.face
	sounds.clear()
	var queued:=-1
	var rear_hits:=[false,false,false]
	var phases:=[]
	tap(KEY_J)
	for tick in range(1,110):
		await physics_frame
		if s.action in [1,2,3] and s.phase>=.58 and s.serial!=queued:
			queued=s.serial
			tap(KEY_J)
		if s.action in [1,2,4] and s.phase>=.62 and s.phase<=.71:
			var grip:Transform3D=p.blade_frame()
			var hand:Vector3=grip.origin-p.global_position
			var tip:Vector3=hand+grip.basis.y*1.20916
			if hand.dot(p.face)<-.12 and tip.dot(p.face)<-.8:
				if s.action==4:
					if tip.y>1.55 and hand.y>1.2 and tip.dot(p.face)<-1.15:rear_hits[2]=true
				else:rear_hits[s.action-1]=true
		if app.stop>0. and not phases.has(s.action):phases.append(s.action)
	check(rear_hits==[true,true,true],"both cuts clear the back and launcher reaches behind the head")
	check(phases==[1,2,3,4],"one contact interval per combo stage")
	if video:check(sounds==["impact1.wav","impact2.wav","impact3.wav","impact4.wav"],"four distinct impact samples")
	await reset()
	target("goblin_guard",Vector3(.34,0,1.43))
	var other=c.spawn_enemy("other_dummy","goblin_guard",Vector3(-.49,0,1.42))
	other.wait=70.
	var hp=other.hp
	await sample_strike()
	check(foe.hp<MAX_HP and other.hp<hp,"one swing hits two bodies")
	check(pulses>0. and hit_count==1,"one impact cue for two targets")
	if video:check(sounds==["impact1.wav"],"single contact sound in a crowd")
	check(app.camera.h_offset==0. and app.camera.v_offset==0. and c.warrior.vfx.flare_age>=c.warrior.vfx.FLARE_LIFE,"pulse and flash drain")
	if video:
		for k in range(5):app.sound.fx("swing")
		check(is_equal_approx(app.sound.voices[app.sound.current].volume_db,-6.),"pooled voice restores volume")
	completed=true
