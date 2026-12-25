extends "res://tests/crimson_combat.gd"
## Exercise release, recovery, collision response and despawn on all rigs.
## Every check uses a temporary save. Positions are the generated anchors.
func verify():
	await boot()
	app.start_crimson(354)
	await frames(7)
	bind_game()
	var count:=0
	var events:=0
	var goal:int=d.kills
	for key in Roster.ROWS:
		var row:Dictionary=Roster.ROWS[key]
		var e:Dictionary=d.enemies["crimson_boss" if row.rank==2 else key]
		await visit(e,1.95)
		var base:Vector3=hero.position
		var model=c.actors[e.id].model
		for j in row.moves.size():
			var note:String=e.kind+" "+row.moves[j]
			d.hp=app.run.stats().hp
			hero.position=base
			c.rules.place(e,e.home)
			e.aggro=true
			if row.rank==2:
				e.phase=1+floori(j/4.)
				e.hp=[1200.,800.,380.][e.phase-1]
			e.face=c.flat(hero.position-e.pos).normalized()
			if e.face.is_zero_approx():e.face=Vector3.BACK
			c.rules._reset_move(e)
			if e.court_id==9:
				e.tear=e.pos
				e.tear_time=5.
				e.holding=j==1
			if e.court_id==7:c.state.motion_time=.07
			c.rules._cast(e,j)
			var pending:Array=e.volumes
			check(pending.size()>=1 and e.finish>e.prepare and e.prepare>0.,note+" timeline")
			var duration:float=e.finish
			# The recovery for these attacks depends on whether they missed.
			if e.action_code in [102,1002,1201]:duration=e.release_end+(1. if e.action_code==102 else 1.2)
			var before:float=d.hp
			for frame in ceili(duration*60.)+2:
				c.fx.begin()
				if e.mode in ["wind","recover"]:c.rules._step_cast(e,DT)
				if frame%5==0:
					c._present(e)
					c.rules.effects.sync(c.rules)
				c.fx.end(DT)
				if e.age<e.prepare-.001 and e.mode=="wind" and d.hp<before:
					check(false,note+" early damage")
					break
				if frame%20==0:await process_frame
			if e.action_code in [102,1002,1201] and e.phase_hits==0:check(is_equal_approx(e.finish,duration),note+" miss recovery")
			check(e.mode=="idle" and e.volumes.is_empty(),note+" recovered")
			check(pending.all(func(v):return v.done) or (e.action_code==2207 and e.exposed>0.),note+" releases")
			check(e.pos.is_finite() and e.pos.y> -4.5,note+" bounds")
			events+=pending.size()
			count+=1
		d.hp=app.run.stats().hp
		c._damage_enemy(e,e.max_hp*2.)
		check(e.dead and model.clip=="death" and d.defeated.has(e.id),key+" death")
		for frame in 68:
			c.fx.begin()
			c.rules.begin(DT)
			c.fx.end(DT)
		await frames(2)
		check(c.rules.fading.is_empty() and not c.actors.has(e.id),key+" removed")
		goal+=1
		check(d.kills==goal,key+" recorded once")
	check(d.boss_dead and not d.locked and d.kills==21 and count==78,"all species and moves completed")
	# The 21 additional enemies share rigs but own separate kill, XP and loot records.
	for row in d.layout.spawns:
		if not row.id.begins_with("court_road_"):continue
		var extra:Dictionary=d.enemies[row.id]
		check(not extra.dead and d.defeated.has(extra.kind),"survives original unit "+row.id)
		await visit(extra,2.)
		check(c.actors.has(row.id) and c.actors[row.id].body.visible,"mounted "+row.id)
		if extra.court_id in [5,12]:
			var drop:Vector3=c.rules.shore_drop(extra)
			check(c.rules.dry(drop) and drop.distance_to(extra.home)<4.4,"dry shore "+row.id)
		d.hp=app.run.stats().hp
		var cash:int=d.earned
		c._damage_enemy(extra,extra.max_hp*2.)
		goal+=1
		check(d.defeated.has(row.id) and d.kills==goal and d.earned>cash,"separate payout "+row.id)
		check(not app.run.kill(extra.id,extra.kind,0,extra.pos),"no repeat "+row.id)
		tick(70)
	check(d.kills==42 and d.defeated.size()==42,"all encounters completed")
	check(app.save(),"save cleared trial")
	await close_game()
	await boot()
	app.start_crimson(354)
	await frames(5)
	bind_game()
	check(d.boss_dead and not d.locked and d.kills==42 and c.actors.is_empty() and d.defeated.size()==42,"no respawn on load")
	await close_game()
	print("Crimson release checks=",checks," failures=",failed," moves=",count," volumes=",events)
	quit(int(failed>0))
