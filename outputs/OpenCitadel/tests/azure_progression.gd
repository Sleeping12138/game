extends "res://tests/azure_map_test.gd"
## godot --headless --fixed-fps 60 -s tests/azure_progression.gd
## Campaign, UI and progression only. Force lethal damage to isolate settlement
## from encounter difficulty. The only save files written are temporary ones.
const Run := preload("res://scripts/run/run.gd")
const World := preload("res://scripts/world/world.gd")
const Stats := preload("res://data/enemies.gd")
const Roster := preload("res://scripts/combat/abyss/roster.gd")

class Inspector extends Probe:
	var clipped:=[]
	var missing:={}
	func tx(x,y,text,sz=20,color=PAPER,width=-1,center=false):
		if app.page()=="bestiary" and width>0 and (font.get_string_size(str(text),0,-1,sz).x>width or text=="。"):
			clipped.append(text)
		for c in str(text):
			if c.unicode_at(0)>=0x3000 and not font.has_char(c.unicode_at(0)):missing[c]=true
		super(x,y,text,sz,color,width,center)

func ledger():
	var dir:=DirAccess.create_temp("dusk_abyss_loot")
	var r:=Run.new(dir.get_current_dir())
	r.new_azure_preview(354)
	var d:Dictionary=r.d
	d.layout={"biome":"azure"}
	check(not r.kill("sham","abyss_09",0,Vector3.ZERO) and not r.kill("stray","morgas",2,Vector3.ZERO),"no rewards in preview")
	d.layout={"biome":"azure","abyss":true,"abyss_exit":Vector3.BACK*3.4,"abyss_angel":Vector3(-4.2,0,-4.2)}
	d.enemies.bud={"dead":true,"owner":"abyss_boss","kind":"abyss_01","rank":0}
	check(not r.kill("bud","abyss_01",0,Vector3.ZERO),"summoned crystal cannot pay out")
	check(not r.kill("old","morgas",2,Vector3.ZERO),"wrong floor actor refused")
	d.enemies.clear()
	for id in Roster.IDS:
		var kind:="abyss_%02d"%id
		var key:="abyss_boss" if id==23 else "mine_%d"%id
		var info:=Stats.stats(kind)
		d.enemies[key]={"kind":kind,"rank":info.rank,"dead":false,"owner":""}
		check(not r.kill(key,kind,info.rank,Vector3.ZERO),"live actor cannot pay out "+key)
		d.enemies[key].dead=true
		var gold:int=d.gold
		var kills:int=d.kills
		if id==23:
			d.flawless=true
			d.locked=true
		check(not r.kill(key,kind,(info.rank+1)%3,Vector3.ZERO),"reject rank mismatch "+key)
		check(r.kill(key,kind,info.rank,Vector3.ZERO,1.),"kill "+key)
		check(d.kills==kills+1 and d.gold-gold>=Run.Def.COINS[info.rank][0] and r.profile.catalog.has(kind),"rewards "+key)
		var paid:=[d.gold,d.kills,d.objects.size(),r._loot.state]
		check(not r.kill(key,kind,info.rank,Vector3.ZERO) and [d.gold,d.kills,d.objects.size(),r._loot.state]==paid,"one payment "+key)
		check(Forest.cause_name(kind)==info.name,"death cause "+kind)
	check(d.boss_dead and not d.locked and d.objects.portal.pos==d.layout.abyss_exit,"victory spawns gate")
	check(d.pending>0 and not r.can_exit_floor(),"level choice before ending")
	while d.pending>0:r.choose("hp")
	check(d.angel and d.objects.angel.pos==d.layout.abyss_angel and r.bless("angel") and not r.bless("angel"),"one flawless blessing")
	check(r.can_exit_floor() and not r.advance_floor() and d.floor==2,"no entry into preview maps")
	check(r.save() and r.restore() and r.can_exit_floor(),"open gate persists")
	check(not r.kill("abyss_boss","abyss_23",2,Vector3.ZERO),"boss payment persists")

func redraw():
	app.ui.queue_redraw()
	await frames(2)

func jump_to(at:Vector3):
	app.player.position=at
	app.player.velocity=Vector3.ZERO
	app.run.d.pos=at
	app.world.tick(.4,app.player)
	app.follow(0,true)
	app.find_nearby()
	app.draw_once()
	await frames(2)

func boot():
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir()
	root.add_child(app)
	await frames()
	app.ui.free()
	var h:=Inspector.new()
	app.ui=h
	h.app=app
	app.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.start(0,true)
	app.set_physics_process(false)
	check(app.page()=="pause","suspended campaign")
	app.back()
	app.lasting=0.
	await redraw()

func close_game():
	app.sound.stop_all()
	if graphics:
		# Allow the final audio mix to release its playback references before
		# the entire game tree is replaced, as in the campaign transition test.
		var until:=Time.get_ticks_msec()+350
		while Time.get_ticks_msec()<until:await process_frame
	app.free()
	await frames(2)

func guide():
	var h=app.ui
	for mobile in [false,true]:
		app.pad.mobile=mobile
		if graphics:root.size=Vector2i(1728,800) if mobile else Vector2i(1280,720)
		h.refresh_insets()
		await redraw()
		app.action("map")
		await redraw()
		check(h.shows("紫晶矿渊") and h.shows("奥瑞斯") and not h.shows("鹿神"),"mine map")
		await shot("mine-map-"+("touch" if mobile else "desktop"))
		app.back()
		app.action("pause")
		app.action("help")
		await redraw()
		check(h.shows("奥瑞斯") and h.shows("赤焰熔都") and not h.shows("结算本局"),"mine help")
		app.action("bestiary")
		for i in Roster.IDS.size():
			app.action("field_note/%d"%(i+1))
			await redraw()
			var info:=Stats.stats("abyss_%02d"%Roster.IDS[i])
			check(h.actions.size()==23 and h.shows(info.name) and h.shows(info.site),"guide "+info.name)
			for move in info.moves:check(h.shows(move),"guide move "+move)
			if mobile:
				for command in h.actions:
					var box:Rect2=command[0]
					check(box.size.x>=48 and box.size.y>=48 and Rect2(Vector2.ZERO,h.size).encloses(box) and h.pick(box.get_center())==command[1],"touch "+command[1])
		await shot("mine-guide-"+("touch" if mobile else "desktop"))
		app.back()
		check(app.page()=="help","guide returns")
		app.back()
		app.back()
		check(app.page()=="","resume")
	check(h.clipped.is_empty(),"clipped text "+str(h.clipped))
	app.pad.mobile=false
	if graphics:root.size=Vector2i(1280,720)
	h.refresh_insets()
	await redraw()

func verify():
	ledger()
	if graphics:DisplayServer.window_set_input_event_callback(Callable())
	var r:=Run.new(temp.get_current_dir())
	r.new_game(354)
	r.d.objects.portal={"kind":"portal","pos":Vector3.ZERO,"used":false}
	check(r.kill("morgas","morgas",2,Vector3.ZERO),"forest ledger")
	while r.d.pending>0:r.choose("hp")
	check(r.save(),"save prior floor")
	check(not r.descend_to_azure(func(s):
		s.layout={"biome":"azure","tiles":[{}]}
		return true),"empty cave cannot replace campaign")
	if not r.descend_to_azure(World.prepare_azure):
		check(false,"formal descent failed")
		quit(1)
		return
	await boot()
	var d:Dictionary=app.run.d
	check(d.floor==2 and d.enemies.has("abyss_boss") and d.enemies.size()==d.layout.spawns.size(),"campaign actors")
	check(app.ui.shows("紫晶矿渊") and app.ui.shows("奥瑞斯") and not app.ui.shows("鹿神"),"combat HUD")
	await guide()
	var mimic:Dictionary=d.enemies.values().filter(func(e):return e.kind=="abyss_09").front()
	await jump_to(mimic.pos+Vector3.RIGHT*1.45)
	app.combat.tick(1./60.,false)
	await redraw()
	check(app.combat.abyss.mimic_near() and app.ui.shows("调查旧宝箱"),"mimic has a use prompt")
	await shot("mine-mimic-desktop")
	var previous:=[d.kills,d.hp,d.gold,d.objects.size(),d.choices.duplicate()]
	app.action("use")
	await redraw()
	check(mimic.revealed and not app.ui.shows("调查旧宝箱") and [d.kills,d.hp,d.gold,d.objects.size(),d.choices]==previous,"mimic interaction has no chest or instant damage")
	app.combat._damage_enemy(mimic,5000.)
	check(mimic.dead and d.defeated.has(mimic.id),"mimic death")
	while d.pending>0:app.run.choose("hp")
	var paid:=[d.kills,d.gold]
	await jump_to(d.layout.boss+Vector3.BACK*5.)
	app.lasting=0.
	for i in 40:app.combat.tick(1./60.,false)
	await redraw()
	check(d.locked and not d.objects.has("portal") and not app.run.can_exit_floor(),"sealed chamber")
	check(app.ui.shows("矿脉之心") and app.ui.shows("苏醒") and not app.ui.shows("鹿神"),"boss HUD")
	await shot("mine-heart-desktop")
	app.pad.mobile=true
	if graphics:root.size=Vector2i(1728,800)
	app.ui.refresh_insets()
	await redraw()
	await shot("mine-heart-touch")
	check(app.ui.missing.is_empty(),"glyphs "+str(app.ui.missing))
	check(app.save(),"save during boss")
	await close_game()
	if graphics:root.size=Vector2i(1280,720)
	await boot()
	d=app.run.d
	check(d.locked and [d.kills,d.gold]==paid and d.defeated.has(mimic.id) and d.enemies.get(mimic.id,{}).get("dead",true),"resume sealed chamber without repeat payment")
	var boss:Dictionary=d.enemies.abyss_boss
	app.combat.tick(1./60.,false)
	app.combat._damage_enemy(boss,50000.)
	check(boss.dead and d.boss_dead and not d.locked and d.objects.has("portal"),"boss death opens portal")
	if not d.objects.has("portal"):
		await close_game()
		quit(1)
		return
	check(d.kills==paid[0]+1 and d.gold>paid[1] and not app.run.kill(boss.id,boss.kind,2,boss.pos),"no second boss payment")
	while d.pending>0:app.run.choose("hp")
	await jump_to(d.objects.portal.pos)
	app.lasting=0.
	for i in 120:app.combat.tick(1./60.,false)
	await redraw()
	check(app.run.can_exit_floor() and app.world.active(d.objects.portal) and app.ui.shows("传送门") and not app.ui.shows("矿脉之心"),"gate unlock on HUD and in world")
	await shot("mine-open-desktop")
	app.interact("portal")
	await redraw()
	check(app.page()=="portal" and app.ui.shows("进入赤焰熔都"),"third floor requires confirmation")
	await shot("mine-portal-desktop")
	app.back()
	check(app.live and app.page()=="" and app.save(),"cancel and save")
	await close_game()
	await boot()
	check(app.run.can_exit_floor() and app.run.d.objects.portal.pos==d.objects.portal.pos,"gate resumes")
	app.interact("portal")
	app.player.position+=Vector3.BACK*9.
	app.action("portal")
	check(app.live and app.page()=="portal","refuse confirmation out of reach")
	app.player.position=d.objects.portal.pos
	app.action("portal")
	await redraw()
	check(app.live and app.run.d.floor==3 and app.run.d.layout.get("ember_encounters",false),"campaign continues after the mine")
	check(app.ui.missing.is_empty(),"portal glyphs "+str(app.ui.missing))
	await shot("mine-exit-desktop")
	app.action("portal")
	check(app.live and app.run.d.floor==3 and app.run.d.run_id==d.run_id,"no second transition")
	var replay:=Run.new(temp.get_current_dir())
	check(replay.can_continue() and replay.profile.history.is_empty() and replay.restore(),"persist one active campaign")
	if not replay.d.is_empty():
		check(replay.d.floor==3 and replay.d.run_id==d.run_id and replay.d.get("mine_clear",{}).get("kills",-1)==d.kills and replay.d.forest_clear.kills==1,"restore after both cleared floors")
	await close_game()
	print("Mine progression checks=",checks," failures=",failed)
	quit(int(failed>0))
