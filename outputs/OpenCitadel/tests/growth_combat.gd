extends "res://tests/warrior_arts_test.gd"
## ART_HZ=60 godot --headless --fixed-fps 60 -s tests/growth_combat.gd
## Uses the official scene, cast input, purchases, enemies and private save.
const Growth=preload("res://scripts/warrior_skills/growth.gd")

func learn_path(sid:int,path:int,rank:=3,spawn:=true):
	await reset([sid],spawn)
	for key in ["hunt_crit","wind_until","roar_until","roar_shield","shield_burst"]:
		c.state.erase(key)
	var skill=d.skills[0]
	d.skill_points=1
	check(app.run.upgrade_skill(skill.id,path,"points",1),"choose "+Growth.PATHS[skill.id][path][0])
	if rank==3:
		d.bag.append(app.run.book(skill.id))
		check(app.run.upgrade_skill(skill.id,path,"book",2),"master "+skill.id)

func settle_cast():
	for tick in range(5*rate):
		if not s.id:return
		await physics_frame
	check(false,"cast timeout "+str(s.id))

func cast_paths():
	for sid in range(1,16):
		for path in 3:
			await learn_path(sid,path)
			var name=Growth.PATHS[B.IDS[sid]][path][0]
			if sid==5:d.energy=0
			if sid==8:
				foe.pos=Vector3.BACK*5.5
				if path==0:p.position.y=4.
			if sid==11 and path==2:foe.hp=300.
			if sid==12 and path==2:c.state.web=3.
			var jobs=0
			var invincible=false
			var guarded=true
			var effects=[]
			tap(KEY_U)
			for tick in range(5*rate):
				await physics_frame
				if tick==0:check(s.id==sid and s.ctx.rank==3 and s.ctx.branch==path,name+" skill snapshot")
				jobs=maxi(jobs,s.jobs.size())
				invincible=invincible or c.state.art_invincible
				for field in s.fields:
					if field.kind not in effects:effects.append(field.kind)
				if s.id==15 and s.chain<s.chain_limit() and not s.pending and s.duration-s.t<(.149 if path==1 else .097):tap(KEY_U)
				if s.id==7 and s.back==0. and path==0:guarded=guarded and c.state.charge_guard
				if not s.id and not s.jobs:break
			check(not s.id and not s.jobs and not c.state.art_invincible and not c.state.charge_guard,name+" clean exit")
			check(d.skills[0].cd>0. or sid==2,name+" cooldown")
			match sid:
				1:
					if path==0:check("whirlwind" in effects,name)
					if path==1:check(jobs>=3 and s.stage==7,name)
					if path==2:check(s.peak>3.6 and p.jumps==1,name)
				2:
					check(d.blood>9.9,name+" activated")
					d.hp=20.
					if path==0:
						app.run.blood_leech(500.,false,d.base.hp)
						app.run.blood_leech(500.,true,d.base.hp)
						check(is_equal_approx(d.hp,20.+d.base.hp*.06),name+" cap")
					if path==1:
						d.hp=10.
						check(app.run.armored() and app.run.stats().atk>d.base.atk*1.5,name+" guard")
					if path==2:
						d.mp=5.
						for i in 6:app.run.skill_kill()
						check(d.mp==23. and d.blood>14.9 and d.blood<=15.,name+" duration cap")
				3:
					if path==0:check(s.stage==14 and jobs>=3,name)
					if path==1:check(s.ctx.hits==30,name)
				4:
					if path==0:check(p.position.y>1. and s.ctx.hits==4,name)
					if path==1:check("slam" in effects,name)
					if path==2:check(foe.get("break_ratio",0.)==.25,name)
				5:
					if path==0:check(d.energy==5 and c.state.roar_until>d.elapsed,name)
					if path==1:check(c.state.get("roar_shield",0.)==d.base.hp*.2 and app.run.armored(),name)
					if path==2:check("gravity" in effects,name)
				6:
					if path==0:check(jobs==3,name)
					if path==1:check("magma" in effects,name)
					if path==2:check("rock" in effects,name)
				7:
					if path==0:check(guarded,name+" guarded while advancing")
					if path==1:
						check(s.follow_up(7),name+" granted")
						d.mp=0.
						tap(KEY_U)
						await physics_frame
						check(s.id==7 and s.ctx.again,name+" free recast")
						await settle_cast()
						check(s.stage==4 and not s.follow_up(7),name+" single heavy follow-up")
					if path==2:check("echo" in effects,name)
				8:
					if path==0:check(s.ctx.drop>4. and "meteor" in effects,name)
					if path==1:check("bolt" in effects,name)
					if path==2:check("cracks" in effects,name)
				9:
					if path==0:
						check(d.skills[0].charges==2,name+" capacity")
						app.run.skill_kill()
						check(d.skills[0].charges==3 and not d.skills[0].cd,name+" restored")
					if path==1:check("rift" in effects,name)
				10:
					if path==0:check(jobs==3,name)
					if path==1:check(s.ctx.hits==2,name)
				11:
					check(invincible and p.body.visible,name+" invulnerability")
					if path==0:check(s.stage==8 and "blade" in effects,name)
					if path==1:check("formation" in effects,name)
					if path==2:check(s.ctx.target==foe.id and s.ctx.total>70.,name)
				12:
					if path==0:
						check(s.follow_up(12) and invincible and p.position.z>5.,name+" pass-through")
						d.mp=0.
						tap(KEY_U)
						await physics_frame
						await settle_cast()
						check(s.ctx.again and not s.follow_up(12) and p.position.z<.5,name+" return")
					if path==1:check(c.state.get("hunt_crit",false),name)
					if path==2:check(d.skills[0].charges==1 and c.state.wind_until>d.elapsed and c.state.get("web",0.)<=0.,name)
				13:
					if path==0:check("vortex" in effects,name)
					if path==1:check("cross" in effects,name)
					if path==2:check(foe.get("bleed_left",0)==4,name)
				14:
					if path==0:check("outer" in effects,name)
					if path==1:
						check(s.follow_up(14) and p.position.y>1.,name+" bounce")
						d.mp=0.
						tap(KEY_U)
						await physics_frame
						check(s.id==14 and s.ctx.again,name+" free air cast")
						await settle_cast()
						check(not s.follow_up(14),name+" no third cast")
					if path==2:check(foe.get("break_ratio",0.)==.30,name)
				15:
					if path==0:check(s.chain==5 and s.perfect==4 and s.ctx.hits==5,name)
					if path==1:check(s.perfect==2 and jobs==1,name)
					if path==2:check(s.perfect==2 and d.skills[0].cd<=6. and d.mp>42.,name)

func charging():
	await learn_path(10,2)
	key(KEY_U,true)
	await frames(ceili(rate*.62))
	check(s.id==10 and not s.jobs and s.ctx.charge>.45 and s.stage==0,"hold crescent")
	await frames(ceili(rate*.48))
	key(KEY_U,false)
	check(s.jobs.size()==1 and s.jobs[0].moon and s.jobs[0].w>3.,"full crescent")
	await settle_cast()
	check(d.skills[0].charges==2,"charge spends once")
	await learn_path(10,0)
	for i in 3:
		tap(KEY_U)
		await frames(ceili(rate*.25))
		if i==2:check(s.jobs.filter(func(j):return j.instance.serial==s.serial).size()==5 and s.wave==3,"fan of five")
		await settle_cast()

func touch_charge():
	await learn_path(10,2)
	app.pad.mobile=true
	app.ui.queue_redraw()
	await frames(5)
	var slot=Vector2.ZERO
	for action in app.ui.actions:
		if action[1]=="s1":slot=action[0].get_center()
	check(slot!=Vector2.ZERO and app.ui.pick(slot)=="s1","touch skill slot")
	finger(2,slot,true)
	await frames(ceili(rate*.47))
	check(s.id==10 and not s.jobs and s.ctx.charge>.34,"hold crescent by touch")
	finger(2,slot,false)
	await frames(ceili(rate*.12))
	check(s.jobs.size()==1 and not s.jobs[0].moon and s.jobs[0].w>1.25,"partial crescent on release")
	app.pad.mobile=false
	await settle_cast()

func motion_links():
	await learn_path(7,0)
	var wall=StaticBody3D.new()
	var col=CollisionShape3D.new()
	var shape=BoxShape3D.new()
	shape.size=Vector3(5.,4.,.14)
	col.shape=shape
	wall.add_child(col)
	app.arena.add_child(wall)
	wall.position=Vector3(0,1,4.)
	await frames(2)
	tap(KEY_U)
	await frames(ceili(.58*rate))
	check(s.ctx.per.has(19) and foe.stun>.2 and foe.pos.z<4.,"iron charge pins target against wall")
	wall.free()
	await learn_path(9,2)
	key(KEY_J,true)
	await frames(ceili(rate*.6))
	key(KEY_J,false)
	await frames(ceili(rate*.4))
	tap(KEY_U)
	await frames(ceili(rate*.15))
	check(s.id==9 and s.ctx.get("draw_cut",false),"buffered heavy into enhanced draw")
	for gravity in [false,true]:
		await learn_path(4,0)
		check(app.run.study("flurry") and app.run.study("gravity"),"acquire air combo")
		d.skills[1].branch=2
		d.skills[1].level=3
		tap(KEY_U)
		await frames(ceili(.55*rate))
		var uppercut=s.ctx
		tap(KEY_I)
		await frames(ceili(.2*rate))
		check(s.id==3 and uppercut.hits==4,"all three rising cuts land before queued skill")
		var cuts=s.ctx
		for i in 2*rate:
			if not s.id or s.t>=1.35:break
			await physics_frame
		check(s.id==3 and s.air_hold>.2 and s.duration>1.5,"extended aerial rest")
		if gravity:tap(KEY_O)
		await frames(ceili(.51*rate))
		if gravity:check(s.id==8 and cuts.hits==10,"gravity cancels aerial finisher only")
		else:check(s.id==0 and cuts.hits==11,"automatic aerial finisher")
	await learn_path(15,0,2)
	tap(KEY_U)
	await physics_frame
	for tick in 4*rate:
		if not s.id:break
		if s.chain<s.chain_limit() and not s.pending and s.duration-s.t<.095:tap(KEY_U)
		await physics_frame
	check(s.chain==4 and s.ctx.hits==4,"four cuts at rank 2")

func persistence():
	await learn_path(1,1)
	tap(KEY_U)
	await frames(ceili(rate*.49))
	var pending_count=s.jobs.size()
	check(pending_count>1,"several blade waves in flight")
	await read_back()
	check(s.ctx.branch==1 and s.ctx.rank==3 and s.jobs.size()==pending_count,"restore in-flight mastery")
	await frames(2*rate)
	check(not s.jobs and s.stage==7,"resumed exact spin count")
	await learn_path(12,0)
	tap(KEY_U)
	await frames(ceili(rate*.3))
	await read_back()
	check(s.follow_up(12),"restore shadow window without active skill")
	await frames(2*rate)
	check(not s.follow_up(12),"expire shadow window")

func play():
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	await frames(6)
	await cast_paths()
	await charging()
	await touch_charge()
	await motion_links()
	await persistence()
	completed=true
