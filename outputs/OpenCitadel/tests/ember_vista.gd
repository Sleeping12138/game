extends "res://tests/ember_city.gd"
## Reproducible gameplay camera and real attack wind-ups on a throwaway profile.
func picture(label:String):
	app.lasting=0.
	app.follow(0.,true)
	app.ui.queue_redraw()
	app.draw_once()
	await frames(6)
	if graphics:
		await shot(label)
		print("Shot ",label," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," triangles ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func pose(at:Vector3):
	app.player.face=-Kit.NEAR
	visit(c.rules.ground(at))
	d.elapsed=16.22
	app.world._landscape.tick(d.elapsed,app.player.global_position)
	await frames(2)

func warning(e:Dictionary,n:int,dir:Vector3,label:String):
	kiln.clear_field()
	kiln.cast(e,n,dir)
	e.move_data.age=e.move_data.wind*.59
	c.fx.begin()
	kiln.warnings.begin(c.world,app.player.position)
	kiln.resolve(e)
	c.fx.end(1./60.)
	kiln.warnings.flush()
	c._present(e)
	await picture(label)

func verify():
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	check(d.layout.ember_encounters and d.enemies.size()==49,"combat arena")
	var city=app.world._landscape.city
	await pose(d.layout.spawn)
	await picture("entry")
	var paint=app.world._landscape
	paint.tick(1.86,app.player.position)
	var lift:float=city.iron.get_shader_parameter("press")
	paint.tick(2.86,app.player.position)
	var low:float=city.iron.get_shader_parameter("press")
	check(lift-low>1.7 and city.strike>.98 and city.iron.get_shader_parameter("impact_time")<.001,"anvil impact at bottom of stroke")
	paint.tick(d.elapsed,app.player.position)
	var stopped=city.iron.get_shader_parameter("press")
	var start_clock:float=d.elapsed
	app.push("pause")
	await advance(8)
	check(d.elapsed==start_clock and city.iron.get_shader_parameter("clock")==start_clock and city.iron.get_shader_parameter("press")==stopped and paint.sparks.get_shader_parameter("elapsed")==start_clock,"pause freezes machines and ash")
	app.back()
	await advance(2)
	check(d.elapsed>start_clock and city.iron.get_shader_parameter("clock")>start_clock,"resume restarts the clock")
	paint.set_quality(1)
	check(city.gas_node.visible and paint.cinders.visible,"medium smoke and ash")
	paint.set_quality(2)
	for hub in ["forge","master","shop","cache_c","altar","depot","shaft"]:
		await pose(city.pos(hub)+Kit.NEAR*4.4)
		await picture(hub)
	var bank:Vector3=d.objects.cache_b.pos
	await pose(bank+Vector3.BACK*Bridge.PLATE_Z)
	await advance(102)
	await picture("bridge")
	var whale:Dictionary=d.enemies.kiln_18
	await pose(whale.home+Kit.NEAR*2.45)
	await warning(whale,1,Kit.NEAR,"whale")
	var center:Vector3=d.layout.boss
	await pose(center+Kit.NEAR*10.6-Kit.R*5.46)
	await picture("approach")
	await pose(center+Kit.NEAR*3.3)
	var bird:Dictionary=d.enemies.ember_boss
	bird.pos=center
	d.elapsed+=.6
	paint.tick(d.elapsed,app.player.position)
	check(city.focus>.99 and city.furnace==0.,"background dims when sealed")
	await warning(bird,1,Kit.NEAR,"swing")
	await warning(bird,2,Kit.NEAR,"fan")
	await warning(bird,5,Kit.NEAR,"rush")
	bird.phase=3
	d.elapsed+=.1
	paint.tick(d.elapsed,app.player.position)
	check(city.furnace==1.,"furnace responds to boss phase")
	await warning(bird,9,Kit.NEAR,"safe")
	bird.phase=1
	paint.tick(d.elapsed,app.player.position)
	app.pad.mobile=true
	app.ui.refresh_insets()
	app.world._landscape.set_quality(0)
	check(not city.gas_node.visible and not paint.cinders.visible,"low graphics skips smoke and particles")
	await warning(bird,1,Kit.NEAR,"touch")
	if graphics:check(kiln.warnings.surface.get_surface_count()==1,"low graphics retains the hit mesh")
	d.boss_dead=true
	paint.tick(d.elapsed,app.player.position)
	check(city.furnace==-1.,"furnace cools on victory")
	paint=null
	city=null
	await close_scene()
	await frames(8)
	print("Vista checks=",checks," failed=",failed)
	quit(int(failed>0))
