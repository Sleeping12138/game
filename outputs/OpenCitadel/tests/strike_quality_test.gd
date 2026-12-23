extends "res://tests/strike_field_test.gd"
## Exercise both render budgets, Bloodlust, cooldown and recycling on the main scene.
func play():
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_input_event_callback(Callable())
	Engine.physics_ticks_per_second=rate
	app.start(354)
	connect_app()
	await frames(6)
	var fx=s.fx.forge
	for tier in [0,2,0,2]:
		await prepare()
		app.run.settings.environment_quality=tier
		d.blood=5. if tier==0 else 0.
		var reduced=tier==0 or OS.has_feature("mobile")
		var draw=DisplayServer.get_name()!="headless"
		key(KEY_J,true)
		await frames(rate)
		check(fx.reduced==reduced and fx.light.light_energy>0.,"tier %s charge light"%tier)
		check(fx.amber==Color("ff342c" if d.blood>0. else "ff9314"),"blood and gold forge colors")
		check(fx.overlay.visible==(draw and not reduced),"selective bloom pass")
		key(KEY_J,false)
		for i in rate:
			await physics_frame
			if c.warrior.s.slam_step==1:break
		check(fx.shake_waves.size()==1,"one partial wave")
		tap(KEY_U)
		var spent=0.
		var peak=0
		var count=0
		for i in rate:
			await physics_frame
			if s.id==9:
				spent=maxf(spent,50.-d.mp)
				count=maxi(count,fx.ghost_idx)
				peak=maxi(peak,fx.ghosts.size())
		var expected=2 if reduced else 3
		check(count==expected and peak==(expected if draw else 0),"afterimage budget %s, active %s"%[expected,peak])
		check(s.ctx.hits==1 and is_equal_approx(spent,5.) and d.skills[0].charges==1,"one thrust, spent %s mana, hit %s"%[spent,s.ctx.hits])
		await frames(rate/2)
		check(not fx.changed and fx.ghosts.is_empty() and fx.idle_ghosts.size()<=3,"idle pool bounded by three")
		for g in fx.idle_ghosts:check(not g.obj.visible,"recycled ghost hidden")
		for layer in fx.layers:check(layer.get_surface_count()==0,"no residual meshes")
	completed=true
