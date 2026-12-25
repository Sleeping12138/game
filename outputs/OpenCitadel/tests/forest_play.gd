extends "res://tests/forest_duels.gd"
## Main scene, two runs on the same seed. Skip travel and the second run's
## field grind. Both boss fights use the controller and real combat clock.
## FOREST_SHOTS may point to a directory for captures with a graphical driver.
var app
var snaps:={}
var folder:=OS.get_environment("FOREST_SHOTS")
var paused_once:=false
var attacks:={}

func snap(label:String):
	if folder=="" or snaps.has(label) or DisplayServer.get_name()=="headless": return
	snaps[label]=true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,"截图 "+label)

func connect_game():
	hero=app.player
	r=app.run
	d=r.d
	c=app.combat
	map={"boss_at":d.layout.boss}

func drive(e:Dictionary):
	var pad=app.pad
	if app.stop>0.: return
	for finger in [2,3,4,5]: pad.release(finger)
	stick.presses.clear()
	var v:=_walk(e)
	# The test knight observes the boss telegraphs rather than holding an
	# attack through both hits of a double sweep or either root wave.
	var toward:=Combat.flat(e.pos-hero.position)
	var attack_safe:=true
	var evade:=false
	var release_heavy:bool=pad.active("attack") and c.warrior.hold>=.63
	if e.rank==2 and d.level>1:
		var a:Dictionary=c.rules.active(e)
		if a and a.id in [33,37]:
			var remaining:float=a.wind-a.t
			if a.id==37 and remaining<0.: remaining+=1.1
			var front:float=-toward.normalized().dot(a.face)
			if front<-.05:
				v=toward.normalized()
			elif remaining>0. and remaining<.24 and hero.roll_cooldown<=0.:
				v=toward.normalized()
				evade=true
			elif remaining>0. and remaining<.5: attack_safe=false
			elif release_heavy or c.state.v3.action==5:
				# Stop circling at release. The narrower slam locks direction in
				# its opening frames. The dodge window above still takes priority.
				v=toward.normalized()
		if e.phase==4 and e.mode=="phase" and e.exposed<=0.:
			# Move between the three diameters. Enter the gold circle after
			# the last shade passes, then close in during the armour break.
			var center:Vector3=map.boss_at
			var target:=center
			for shade in c.state.casts:
				if shade.get("omen")!="cross" or shade.t>2.1: continue
				var flank:=UP.cross(shade.face)
				if (hero.position-center).dot(flank)<0.: flank=-flank
				target+=flank*2.5
				break
			var move:=Combat.flat(target-hero.position)
			v=move.normalized() if move.length()>.22 else Vector3.ZERO
		for wave in c.state.casts:
			if wave.id!=35 or wave.done or wave.get("omen")=="last_wave": continue
			var wave_time:float=wave.wind-wave.t+Combat.flat(hero.position-wave.origin).length()/8.
			if wave_time<.86 and wave_time>0.:
				attack_safe=false
				if wave_time<.30 and hero.is_on_floor():
					stick.presses.jump=true
					if c.state.v3.action and hero.roll_cooldown<=0.:
						evade=true
						v=toward.normalized()
	if r.disarmed():
		pad.release(1)
		if c.can_recover_weapon():
			app.action("use")
		else:
			v=Combat.flat(c.state.dropped_weapon-hero.position).normalized()
			attack_safe=false
	if not v.is_zero_approx():
		if not pad.active("move"): pad.touch(0,"move",Vector2.ZERO)
		pad.drag(0,pad.view_xy(v)*70.)
	else: pad.release(0)
	if evade: pad.touch(5,"roll",Vector2.ZERO)
	elif stick.presses.has("jump"): pad.touch(2,"jump",Vector2.ZERO)

	# One persistent finger for holding and releasing a heavy strike. A light
	# strike is a down/up pair, with one buffered tap per legal chain window.
	var state:Dictionary=c.state.v3
	if state.action: attacks[state.action]=true
	if pad.active("attack"):
		if not c.warrior.held or release_heavy:
			pad.release(1)
		return
	if not attack_safe or evade: return
	if not hero.is_on_floor() or stick.presses.has("jump") or (e.mode=="phase" and e.exposed<=0.): return
	if toward.length()>1.32+Stats.TYPES[e.kind].r or hero.face.dot(toward.normalized())<.65: return
	if not v.is_zero_approx() and v.dot(toward.normalized())<.8: return
	if state.action==0:
		pad.touch(1,"attack",Vector2.ZERO)
		if not (e.rank==2 and d.level>1 and state.combo==4 and not attacks.has(5)):
			pad.release(1)
	elif state.action<=4 and state.phase>=.56 and c.warrior.buffered<=0.:
		if state.action==4 and d.level>1 and not attacks.has(5): return
		pad.touch(1,"attack",Vector2.ZERO)
		pad.release(1)

func prepare_knight():
	# Equivalent to nineteen more field enemies. Keep the starting sword and
	# all four guardian blessings. No combat stats or timers are overwritten.
	r.give_xp(19*Run.Def.XP[0])
	for i in 5: check(r.choose("atk"),"分配升级点")
	for id in ["gloves","legs","helm","plate","boots"]:
		check(r.wear_drop(r.drop(r.make_gear(id,0),hero.position)),"穿戴普通护具 "+id)
	hero.outfit(d.gear)
	# The same preparation budget as the extra field fights above.
	d.gold+=r.SKILLS.spin.price
	check(r.study("spin"),"向大师学习旋风斩")
	for i in 2: check(r.pickup(r.drop(r.potion("hp"),hero.position)),"拾取生命药水")
	check(d.level==6 and d.pending==0 and d.gear.weapon.id=="rust" and r.potion_count("hp")==2,"保留初始铁剑备战")

func challenge(prepared:bool):
	attacks.clear()
	app.start(354)
	connect_game()
	for i in 8: await physics_frame
	check(d.nightmare and d.enemies.size()==World.Plan.Forest.FIELD_COUNT+1 and d.level==1 and d.gear.weapon.id=="rust","主场景默认噩梦原野开局")
	check(r.Nightmare.remaining(d)==4 and d.enemies.morgas.hp==r.Nightmare.BOSS_HP,"鹿神满血且拥有四重祝福")
	await snap("start")
	var slime:Dictionary=d.enemies.forest_00
	print("Starter ",slime.kind," relative to spawn ",slime.pos-hero.position)
	for i in 560:
		await physics_frame
		if slime.dead or d.hp<=0.: break
		drive(slime)
		if slime.mode=="wind" and slime.age>.27: await snap("slime")
	check(slime.dead and d.kills==1 and d.xp==10,"从出生点步行接战并获得经验")
	app.pad.clear()
	if prepared: prepare_knight()
	hero.position=d.layout.boss-Z*7.2
	hero.velocity=Vector3.ZERO
	app.world.tick(DT,hero)
	app.follow(0.,true)
	ranged=true
	observed.clear()
	phases.clear()
	var spun:=false
	var empowered:=false
	for i in 5100:
		await physics_frame
		if d.boss_dead or d.hp<=0.: break
		var boss:Dictionary=d.enemies.morgas
		phases[boss.phase]=true
		var a:Dictionary=c.rules.active(boss)
		if prepared and a and a.t>.43:
			if not paused_once:
				app.back()
				var saved:Dictionary=d.combat.duplicate(true)
				for j in 5: await physics_frame
				check(app.page()=="pause" and saved==d.combat,"战斗暂停时冻结施法")
				app.start(0,true)
				connect_game()
				check(app.page()=="pause" and saved==d.combat and d.nightmare and d.locked and d.kills==1 and r.Nightmare.remaining(d)==4,"主场景续玩恢复首领前摇、祝福及战利品")
				app.back()
				paused_once=true
				continue
			if a.t>a.wind*.82 and a.t<a.wind: await snap("wind%d"%a.id)
			if a.id==38 and a.t>a.wind+a.flight+1.55: await snap("return")
			if a.id==35 and a.t>a.wind+.53: await snap("wave")
		drive(boss)
		if prepared:
			spun=spun or d.skills[0].cd>0.
			empowered=empowered or d.ult>0.
			if d.hp<=r.stats().hp-r.potion_amount("hp") and d.potion_cd==0. and r.potion_count("hp")>0:
				app.action("hp")
			if d.energy==Run.Def.MAX_ENERGY: app.pad.touch(3,"ult",Vector2.ZERO)
			if not r.disarmed() and d.skills[0].cd==0. and d.mp>=r.SKILLS.spin.mp and hero.position.distance_to(boss.pos)<2.5:
				app.pad.touch(4,"s1",Vector2.ZERO)
	app.pad.clear()
	print("Real arena prepared=",prepared," attacks=",attacks.keys()," skills=",observed.keys()," hero_hp=",d.hp," boss_hp=",d.enemies.morgas.hp," time=",d.elapsed)
	if not prepared:
		check(d.hp==0 and not d.boss_dead and d.enemies.morgas.hp>0 and d.enemies.morgas.hp<r.Nightmare.BOSS_HP
			and d.kills==1 and d.level==1 and d.skills.is_empty(),"一级铁剑仅靠普攻与走位，伤及鹿神后阵亡")
		check(app.page()=="result" and app.outcome=="death" and not r.can_continue(),"阵亡结算后无法续玩")
		return
	check(spun and empowered and r.potion_count("hp")<2,"实战使用旋风斩、狂刃风暴和生命药水")
	check(d.boss_dead and d.hp>0 and d.kills==2 and phases.keys()==[1,2,3,4] and paused_once and d.gear.weapon.id=="rust","实景四阶段铁剑击杀")
	check(observed.has(34) and observed.has(33) and observed.has(35) and observed.has(38),"实战经历冲锋、回击、根浪与交叉鹿影")

func test():
	app=load("res://scenes/main.tscn").instantiate()
	app.test_mode=true
	app.save_folder=temp
	root.add_child(app)
	await process_frame
	app.action("choose")
	await challenge(false)
	app.action("next")
	await challenge(true)
	if d.boss_dead:
		while app.page()=="level": app.action("level/atk")
		for i in 270:
			await physics_frame
			var delta:=Combat.flat(d.objects.portal.pos-hero.position)
			app.pad.clear()
			if delta.length()<1.3: break
			var v:=delta.normalized()
			app.pad.touch(0,"move",Vector2.ZERO)
			app.pad.drag(0,app.pad.view_xy(v)*70.)
		app.find_nearby()
		check(app.world.active(d.objects.portal) and r.can_exit_floor() and "portal" in app.nearby,"走到已解锁的传送门")
		await snap("victory")
		for i in 6:
			if not app.can_pick_up_current(): break
			app.action("use")
		app.action("use")
		if app.page()=="nearby": app.action("object/portal")
		if app.page()=="portal": app.action("portal")
		check(app.page()=="" and app.live and r.d.floor==2 and r.can_continue(),"通过传送门抵达可续玩的二层")
		check(r.d.run_id==d.run_id and r.d.level==d.level and r.d.kills==2 and r.d.skills==d.skills,"通关保留本局成长")
		check(r.d.layout.get("biome")=="azure" and r.d.enemies.has("abyss_boss") and not r.d.enemies.has("morgas") and app.combat.aggro_count==0,"紫晶矿渊已部署，入口安全")
		var history:Array=r.profile.history
		check(history.size()==1 and history[0].nightmare and history[0].reason=="death" and not r.profile.ended.has(d.run_id),"上一局阵亡独立记录，换层不结算当前局")
	app.sound.stop_all()
	if DisplayServer.get_name()!="headless":
		var deadline:=Time.get_ticks_msec()+330
		while Time.get_ticks_msec()<deadline: await process_frame
	app.free()
	for i in 4: await process_frame
	print("Forest main scene checks=",checks," failures=",failures)
	quit(1 if failures else 0)
