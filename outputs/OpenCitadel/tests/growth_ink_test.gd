extends "res://tests/warrior_arts_test.gd"
## Optional ART_SHOTS writes actual forest viewport frames. Set ART_ROUTES to
## space-separated NNBR numbers (skill, zero-based route, rank) for spot checks.
const Routes=preload("res://scripts/warrior_skills/route_colors.gd")
const Growth=preload("res://scripts/warrior_skills/growth.gd")
const AT=[0.,.53,.46,.43,.436,.49,.77,.37,.82,.18,.33,.46,.13,.84,.86,.37]
const LOW=preload("res://scripts/environment/quality.gd").LOW
var seen={}
var maximum=0
var clip:=OS.has_environment("ART_CLIP")
var selection:=OS.get_environment("ART_ROUTES").split(" ",false)
var capture:=DisplayServer.get_name()!="headless" and shots!=""
var fixture:Vector3
var on_bridge:=false

func stage_scene(sid:int):
	var bridge=sid in [6,7,8,9,10,12,14]
	if on_bridge==bridge:return
	app.orbit_camera(Vector2(-104. if bridge else 104.,0.))
	on_bridge=bridge
	fixture=Vector3(2.,0.,10.65) if bridge else Vector3(5.,0.,-7.)
	fixture.y=app.world.ground(fixture)

func save_frame(name:String):
	RenderingServer.force_draw(false,1./rate)
	var image=app.viewport.get_texture().get_image()
	if clip:
		image.save_jpg(shots.path_join(name+".jpg"),.95)
	else:
		image.save_png(shots.path_join(name+".png"))
		if OS.has_environment("ART_HUD"):root.get_texture().get_image().save_png(shots.path_join(name+"-hud.png"))

func example(sid:int,b:int,level:int):
	var code="%02d%d%d"%[sid,b,level]
	if selection and code not in selection:return
	var name=Growth.PATHS[B.IDS[sid]][b][0]+" Lv."+str(level)
	for key_name in ["hunt_crit","wind_until","roar_until","roar_shield","shield_burst"]:
		c.state.erase(key_name)
	if capture and not OS.has_environment("ART_ORIGIN"):stage_scene(sid)
	await reset([sid],true,app.pad.view_axes.x)
	var skill=d.skills[0]
	skill.level=level
	skill.branch=b
	if sid==2 and b==1:d.hp=d.base.hp*.22
	if sid==11 and b==2:foe.hp=300.
	if sid==10:
		if b==0:s.wave=2
		s.wave_clock=2.
	var gap:float={6:3.,7:4.1,8:5.5,9:3.4,10:3.75,12:4.9,14:3.85}.get(sid,1.71)
	var forward:Vector3=app.pad.view_axes.x
	p.position=fixture+Vector3.UP*.023
	p.face=forward
	p.velocity=Vector3.ZERO
	foe.pos=fixture+forward*gap
	foe.pos.y=app.world.ground(foe.pos)
	foe.home=foe.pos
	app.follow(0.,true)
	app.lasting=0.
	await frames(3)
	if sid==8 and b==0:p.position.y+=3.8
	if sid==3 and b==2:
		p.position.y+=1.2
		foe.lift=1.
	var peak:=0
	var beat:=false
	var clean:=true
	var key_held=sid==10 and b==2
	if key_held:key(KEY_U,true)
	else:tap(KEY_U)
	var when:float=AT[sid]
	if key_held:when=1.14
	if sid==8:when=.0
	if sid==3:when=.403 if b!=2 else .417
	if sid==2:when=.533
	if sid==6:when=.682
	if sid==13 and b==0:when=.804
	if sid==7 and b==2:when=.57
	if sid==7 and b<2:when=.234
	if sid==13 and b==1:when=.805
	if sid==15:when=.0
	if sid==1 and b==0 and level==3:when=1.47
	if sid==11 and b==0 and level==3:when=1.155
	if sid==8 and b==1 and level==3:
		# The lightning chain uses real, separate targets.
		for i in 2:
			var unit=c.spawn_enemy("bolt_qa"+str(i),foe.kind,foe.pos+forward*(1.72+i*1.47))
			unit.pos.y=app.world.ground(unit.pos)
			unit.hp=2000.
			unit.max_hp=2000.
			unit.wait=70.
	var snaps:=0
	var metrics:PackedInt32Array=[]
	var time:=0.
	var captured:=false
	var fx=s.fx.paths
	for tick in range(5*rate):
		await physics_frame
		if tick==0:check(s.id==sid and s.ctx.rank==level and s.ctx.branch==b,name+" cast "+str(app.pages)+" "+app.toast)
		time+=1./rate
		if sid==15 and s.id and s.chain<s.chain_limit() and not s.pending and s.duration-s.t<.092:tap(KEY_U)
		if sid==15 and s.chain==s.chain_limit() and s.stage==s.chain and when==0.:when=time+.068
		if sid==8 and s.land>=0. and when==0.:when=time+(.14 if b==1 and level==3 else .076)
		if key_held and time>=1.015:
			key(KEY_U,false)
			key_held=false
		for e in fx.stamps:
			if e.id==sid and not e.has("kind"):
				beat=true
				clean=clean and e.m==(level==3) and e.b==b
		var vertices:int=0
		if fx.active:
			for n in fx.counts:vertices+=n
			peak=maxi(peak,vertices)
		metrics.append(vertices)
		if capture:
			if clip:
				if tick%maxi(1,roundi(rate/24.))==0:
					save_frame(code+"_%04d"%snaps)
					snaps+=1
					captured=true
			elif not captured and when>0. and time>=when:
				save_frame(code)
				captured=true
		if not s.id and time>maxf(when+.07,B.DURATION[sid]+.29) and not s.jobs:break
	if sid==8 and b==1 and level==3:
		for i in 2:
			var uid="bolt_qa"+str(i)
			c._retire(uid)
			d.enemies.erase(uid)
	maximum=maxi(maximum,peak)
	check(beat and clean and peak>18,name+" route stamp and visible geometry")
	if capture:check(captured,name+" capture")
	if level==2:seen[sid*3+b]=metrics
	elif seen.has(sid*3+b):check(seen[sid*3+b]!=metrics,name+" mastery changes silhouette timeline")
	s.clear()
	check(fx.stamps.is_empty() and not fx.active and not fx.layers.any(func(mesh):return mesh.get_surface_count()>0),name+" clears batches")

func play():
	if DisplayServer.get_name()!="headless":DisplayServer.window_set_input_event_callback(Callable())
	Engine.physics_ticks_per_second=rate
	check(Routes.BRANCHES.size()==Growth.PATHS.size(),"all route palettes registered")
	app.start(354)
	connect_app()
	s.fx.paths.enabled=true
	await frames(8)
	for enemy in d.enemies.values():
		enemy.wait=900.
	if OS.has_environment("ART_LOW"):app.run.settings.environment_quality=LOW
	if capture:
		app.set_zoom(.55)
		app.orbit_camera(Vector2(float(OS.get_environment("ART_YAW")),-46.))
		fixture=Vector3(5.,0.,-7.)
		if OS.has_environment("ART_ORIGIN"):
			var coord=OS.get_environment("ART_ORIGIN").split(",")
			fixture=Vector3(float(coord[0]),0.,float(coord[1]))
		fixture.y=app.world.ground(fixture)
		app.follow(0.,true)
	if not selection:
		await reset([1],false)
		tap(KEY_U)
		await frames(ceili(rate*.23))
		check(s.id==1 and not s.fx.paths.active and s.fx.paths.stamps.is_empty(),"rank one keeps the original effects")
		s.clear()
	for sid in range(1,16):
		for b in 3:
			for level in [2,3]:await example(sid,b,level)
	if not selection:
		await reset([10],false)
		d.skills[0].merge({"branch":2,"level":3},true)
		key(KEY_U,true)
		await frames(ceili(rate*.44))
		var age=s.fx.paths.clock
		check(s.id==10 and s.ctx.has("charge"),"hold crescent for pause test")
		if not s.ctx.has("charge"):return
		var charge=s.ctx.charge
		app.action("pause")
		await frames(5)
		check(s.fx.paths.clock==age and s.ctx.charge==charge,"pause freezes charge and live layer clock together")
		app.back()
		key(KEY_U,false)
		await frames(ceili(rate*1.45))
		check(not s.fx.paths.active and not s.jobs,"released missile and mesh layers both retire")
	print("Peak branch vertices ",maximum)
	completed=true
