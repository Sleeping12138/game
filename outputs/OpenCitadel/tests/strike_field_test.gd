extends "res://tests/warrior_arts_test.gd"
## ART_HZ=60 godot --headless --fixed-fps 60 --script tests/strike_field_test.gd
## Repeat at 30 Hz. Same isolated save folder and real input as movement_test.
## Set ART_SHOTS to a directory and omit --headless for optional captures.
## Goblins retain armor, physical bodies, stun, recoil and defeat handling.

const F=Vector3.BACK
const SECOND="strike_qa_far"
var base_hit=0.

func connect_app():
	super.connect_app()
	if shots!="":app.set_zoom(.68)

func prepare(facing:=F):
	if d.enemies.has(SECOND):
		c._retire(SECOND)
		d.enemies.erase(SECOND)
	await reset([9],true,facing)
	# The fixture's instant study prompt obscures the crest of the swing.
	if shots!="":
		app.lasting=0.
		app.ui.queue_redraw()
	d.energy=0
	base_hit=app.run.stats().atk*100./(100.+c.Stats.TYPES[foe.kind].armor)

func second(at):
	var other=c.spawn_enemy(SECOND,foe.kind,at)
	other.wait=70.
	other.hp=foe.max_hp
	other.max_hp=foe.max_hp
	return other

func damage(e):
	return (e.max_hp-e.hp)/base_hit

func wind_up(seconds=1.5):
	key(KEY_J,true)
	await frames(roundi(seconds*rate))
	check(c.warrior.s.charging and c.warrior.s.action==0 and damage(foe)==0.,"J holds without damage")
	if seconds>=1.5:
		var g=p.blade_frame()
		check(is_equal_approx(c.warrior.s.ratio,1.) and g.basis.y.dot(p.face)<-.90,"fully forged behind shoulder")
	key(KEY_J,false)

func timing():
	await prepare()
	await wind_up()
	var w=c.warrior.s
	var fx=s.fx.forge
	shot("strike_windup")
	check(fx.changed and fx.light.light_energy>0. and fx.counts[0]>3 and fx.counts[2]>3,"charge blade, light and sparks rendered")
	var hits=[]
	var last=0.
	var start=-1
	var stop_count=0
	var highest=-1.
	for i in range(1,rate+1):
		await physics_frame
		if w.action!=5:break
		var dy=p.blade_frame().basis.y.y
		if highest<.86 and dy>=.86:shot("strike_overhead")
		highest=maxf(highest,dy)
		if w.phase>=.1 and start<0:start=i
		if app.stop>0.:stop_count+=1
		var now=damage(foe)
		if now>last:
			hits.append([i,now-last])
			last=now
			check(w.slam_step==hits.size(),"impact follows blade stage %d"%hits.size())
			check(fx.shake_waves.size()==hits.size(),"slam wave follows damage %d"%hits.size())
			if hits.size()==1:
				check(fx.trail.size()>=3,"heavy trail sampled before impact")
				shot("strike_landing")
			if hits.size()==2:shot("strike_earth")
			if hits.size()==3:shot("strike_last")
	shot("strike_fracture")
	print("FIELD HEAVY ",rate," Hz | hit ticks and attack multipliers ",hits," stop ticks ",stop_count)
	check(hits.size()==3,"three distinct slam events")
	if hits.size()==3:
		check(absf((hits[0][0]-start)/float(rate)-.1512)<=1./rate,"swing lasts approximately 150 ms")
		for n in 3:check(absf(hits[n][1]-[1.4,.4,.4][n])<.001,"armor-adjusted multiplier %d"%n)
	check(highest>.86 and absf(last-2.2)<.001,"overhead swing deals 220%")
	check(absf(stop_count/float(rate)-.09)<=1./rate,"a single hit stop")
	check(d.energy==app.run.Def.ENERGY_GAIN,"one rage gain")
	check(not w.action and w.slam_step==0 and d.mp==50.,"clean recovery without mana cost")
	await prepare()
	await wind_up(.80)
	var count=0
	for i in rate:
		await physics_frame
		count=maxi(count,c.warrior.s.slam_step)
	check(count==1 and absf(damage(foe)-(1.4+.8*(.80-.35)/1.15))<.001,"partial charge has one scaled contact")
	await prepare()
	key(KEY_J,true)
	await frames(rate)
	tap(KEY_L)
	await frames(2)
	key(KEY_J,false)
	check(p.roll_cooldown>0. and not c.warrior.s.charging,"roll cancels charge")
	await frames(rate)
	check(damage(foe)==0. and not c.warrior.s.action,"cancel cannot release later")

func slam_resume():
	await prepare()
	await wind_up()
	for i in rate:
		await physics_frame
		if c.warrior.s.slam_step==1:break
	check(absf(damage(foe)-1.4)<.001,"save after main hit")
	var phase=c.warrior.s.phase
	var position=p.position
	app.action("pause")
	await frames(2)
	app.start(0,true)
	connect_app()
	check(c.warrior.s.slam_step==1 and c.warrior.s.action==5 and is_equal_approx(phase,c.warrior.s.phase),"reload pending tremors and animation phase")
	check(position.distance_to(p.position)<.001 and absf(damage(foe)-1.4)<.001,"resume preserves impact position and HP")
	app.back()
	await frames(rate)
	check(absf(damage(foe)-2.2)<.001 and d.energy==app.run.Def.ENERGY_GAIN,"only two remaining tremors after load")

func legacy_slam():
	await prepare()
	await wind_up()
	for i in rate:
		await physics_frame
		if c.warrior.s.slam_step==1:break
	# Simulate a pre-upgrade save whose single 220% contact was already paid.
	var w=c.warrior.s
	w.erase("slam_step")
	c.state.period=.76
	w.elapsed=w.phase*c.state.period
	foe.hp=foe.max_hp-base_hit*2.2
	app.action("pause")
	app.start(0,true)
	connect_app()
	check(c.warrior.s.slam_step==3,"old resolved slam migrates to final recovery")
	app.back()
	await frames(rate)
	check(not c.warrior.s.action and absf(damage(foe)-2.2)<.001,"legacy hit never repeats")

func audio_check(k):
	if DisplayServer.get_name()=="headless":return
	var engine=app.sound
	if k=="forge_end":
		for v in engine.voices:
			if v.stream==engine.clips.forge and v.playing:
				check(false,"charge cue ends on release")
				return
		check(true,"charge cue ends on release")
		return
	var voice=engine.voices[engine.current]
	check(voice.stream==engine.clips[k] and voice.playing,"voice started "+k)

func combo():
	await prepare()
	var cues=[]
	c.feedback.connect(func(k):
		if k in ["forge","forge_end","cleave","quake"]:
			cues.append(k)
			audio_check(k))
	c.skill_cue.connect(func(k,_pitch):
		if k=="pierce":
			cues.append(k)
			audio_check(k))
	await wind_up()
	for i in rate:
		await physics_frame
		if c.warrior.s.slam_step==1:break
	check(app.stop>0.,"opening hit stop")
	tap(KEY_U)
	var entered=0.
	for i in rate:
		entered=c.warrior.s.phase
		await physics_frame
		if s.id==9:break
	check(s.id==9 and entered>=.68 and entered<.90,"U buffers during hit stop and cancels only recovery")
	check(absf(damage(foe)-2.2)<.001,"buffer preserves both tremors")
	await frames(ceili(.18*rate))
	var fx=s.fx.forge
	check(fx.ghost_blades.size()==1 and fx.ghost_blades[0].valid and fx.shake_waves.size()==3 and fx.light.light_energy>0.,"golden thrust, residual tremors and light")
	if DisplayServer.get_name()!="headless":check(fx.ghosts.size()>=1,"animated body afterimages")
	shot("strike_followup")
	await frames(rate)
	check(not fx.changed and fx.trail.is_empty() and fx.ghosts.is_empty() and fx.ghost_blades.is_empty() and fx.shake_waves.is_empty() and not fx.overlay.visible and fx.light.light_energy==0.,"thrust and slam effects expire")
	check(s.ctx.hits==1 and absf(damage(foe)-3.2)<.001 and d.skills[0].charges==1,"heavy then one thrust")
	check(cues==["forge","forge_end","cleave","quake","pierce"],"charge loop, release, impact and thrust sound order %s"%[cues])

func thrust_resume():
	await prepare()
	var other=second(F*4.32)
	var skill=d.skills[0]
	var samples=[]
	tap(KEY_U)
	await physics_frame
	check(s.id==9 and is_equal_approx(d.mp,45.) and skill.charges==1 and is_equal_approx(skill.cd,5.),"first thrust consumes five mana and one charge")
	var restored=false
	var forward=false
	var prev_tip=0.
	for i in rate:
		if s.id!=9:break
		check(s.tip>=prev_tip-.001 and s.tip<=5.001,"tip advances within five metres")
		prev_tip=s.tip
		if s.ctx.hits>samples.size():
			samples.append([s.t,s.traveled,s.tip])
			var hit=foe if samples.size()==1 else other
			check(s.traveled<hit.home.z-.25 and s.tip>=hit.home.z-.43,"sword reaches target before body")
		if s.ctx.hits==1 and not restored:
			restored=true
			var stamp=[s.tip,s.traveled,s.axis,s.origin,p.position,skill.cd]
			await read_back()
			other=d.enemies[SECOND]
			skill=d.skills[0]
			check(stamp==[s.tip,s.traveled,s.axis,s.origin,p.position,skill.cd] and skill.charges==1,"preserve tip, distance, direction, cooldown and charge")
		if s.t>=.13 and not forward:
			forward=p.blade_frame().basis.y.normalized().dot(F)>.97
			shot("strike_spear")
		await physics_frame
	print("FIELD THRUST ",rate," Hz | [time, body, tip] ",samples," landing ",p.position)
	check(forward and restored,"Spear points forward after reload")
	check(samples.size()==2 and s.ctx.hits==2 and absf(damage(foe)-1.)<.001 and absf(damage(other)-1.)<.001,"each goblin hit once across save boundary")
	check(absf(s.traveled-5.)<.01 and p.position.z>other.home.z,"pierces both enemies")

func turn():
	# The return stroke follows D + S. Put the first thrust and target
	# on the opposite axis so this is still an exact 180-degree reversal.
	var outward:Vector3=-(app.pad.view_axes.x+app.pad.view_axes.z).normalized()
	await prepare(outward)
	tap(KEY_U)
	await physics_frame
	key(KEY_D,true)
	key(KEY_S,true)
	await frames(roundi(rate*.21))
	check(s.id==9 and s.axis.dot(outward)>.999,"direction remains locked during travel")
	tap(KEY_U)
	await physics_frame
	check(s.queue==9,"second thrust buffered")
	for i in rate:
		if s.id==9 and s.axis.dot(outward)<-.999:break
		await physics_frame
	key(KEY_D,false)
	key(KEY_S,false)
	check(s.id==9 and s.axis.dot(outward)<-.999,"second thrust turns around")
	check(d.skills[0].charges==0 and d.mp>=40. and d.mp<41. and d.skills[0].cd<4.9,"second charge spent without restarting cooldown")
	await frames(ceili(.4*rate))
	check(absf(damage(foe)-2.)<.001 and s.traveled>4.99 and absf(p.position.dot(outward))<.1,"out and back, two total contacts")
	var mana=d.mp
	tap(KEY_U)
	await frames(2)
	check(not s.id and d.mp>=mana,"third press rejected at zero charges")
	await frames(ceili(d.skills[0].cd*rate)+1)
	check(d.skills[0].charges==1 and d.skills[0].cd>4.8,"sequential recharge")

func wall_and_air():
	await prepare()
	var wall=StaticBody3D.new()
	var col=CollisionShape3D.new()
	col.shape=BoxShape3D.new()
	col.shape.size=Vector3(5.,4.,.14)
	wall.add_child(col)
	app.arena.add_child(wall)
	wall.position=Vector3(0,1,.97)
	await frames(2)
	await wind_up()
	await frames(rate)
	check(damage(foe)==0.,"wall blocks all three heavy events")
	tap(KEY_U)
	await frames(rate)
	check(s.blocked and s.tip<=.91 and p.position.z<.67 and damage(foe)==0.,"wall stops both tip and hero")
	wall.free()
	await prepare()
	tap(KEY_K)
	await frames(ceili(rate*.14))
	check(p.jumps==1 and not p.is_on_floor(),"takeoff before thrust")
	tap(KEY_U)
	await frames(ceili(rate*.35))
	check(s.airborne and p.jumps==1 and s.traveled>4.97,"air thrust preserves jump count")

func button_center(action):
	for pair in app.ui.actions:
		if pair[1]==action:return pair[0].get_center()
	return Vector2.ZERO

func touch_chain():
	await prepare()
	app.pad.mobile=true
	app.ui.queue_redraw()
	await frames(5)
	var strike=button_center("attack")
	var first=button_center("s1")
	check(strike!=Vector2.ZERO and app.ui.pick(strike)=="attack","touch attack control")
	check(first!=Vector2.ZERO and app.ui.pick(first)=="s1","touch thrust control")
	finger(1,strike,true)
	await frames(ceili(1.55*rate))
	check(c.warrior.s.charging and c.warrior.s.ratio==1.,"touch hold reaches full charge")
	finger(1,strike,false)
	for i in rate:
		await physics_frame
		if c.warrior.s.slam_step==1:break
	finger(2,first,true)
	finger(2,first,false)
	await frames(rate)
	check(absf(damage(foe)-3.2)<.001 and d.skills[0].charges==1,"touch release into buffered thrust")
	app.pad.mobile=false

func play():
	# A user key reaching a live test window could turn the warrior or open a menu.
	# Only the injected events go through the viewport during this isolated run.
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_input_event_callback(Callable())
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	await frames(6)
	await timing()
	await slam_resume()
	await legacy_slam()
	await combo()
	await thrust_resume()
	await turn()
	await wall_and_air()
	await frames(rate)
	await touch_chain()
	completed=true
