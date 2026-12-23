extends "res://scripts/view.gd"
const Run = preload("res://scripts/run/run.gd")
const UpgradeForest = preload("res://scripts/run/upgrade_forest.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const HUD = preload("res://scripts/ui/hud.gd")
const Music = preload("res://scripts/music.gd")
const Texts=preload("res://i18n/zh_cn.gd")
const OBJECTS=Texts.OBJECTS
const CHEST_HOLD_SECONDS:=1.3
const EnvironmentQuality = preload("res://scripts/environment/quality.gd")
const Meter=preload("res://scripts/metrics.gd")
var metrics=Meter.new()
var readings=[]
var run
var combat
var ui
var sound
var live=false
var pages=[]
var nearby=[]
var current=""
var _held_chest:=""
var _chest_time:=0.
var _chest_pointer:=false
var _chest_hint:=""
var toast=""
var lasting=0.0
var stop=0.0
var timeout=0.0
var resumable=false
var waiting=""
var conflict=""
var selected=0
var nearby_page=0
var source="bag"
var launch_seed=0
var save_folder="user://citadel"
var scene_time=0.0
var facing=0.0
var danger=0.0
var outcome=""
var test_mode=false
var ready_for_input=false
var scene_lights=[]
var controller_time=0.0
var leaving=false
var last_cds=[0.,0.,0.,0.]
var _orbit_origin:=Vector2.INF

func _ready():
	super()
	run=Run.new(save_folder)
	TranslationServer.set_locale(run.settings.language)
	if OS.has_feature("mobile"): Engine.max_fps=60
	sound=Music.new()
	add_child(sound)
	pad.bind(run.settings.keys)
	settings()
	ui=HUD.new()
	ui.app=self
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	menu(true)
	ready_for_input=true
	warm_materials()
	# Opt-in desktop shortcut. A missing save always leaves the menu open.
	if resumable and not test_mode and "--continue" in OS.get_cmdline_user_args():
		action.call_deferred("continue")

func settings():
	AudioServer.set_bus_volume_db(0,linear_to_db(run.settings.volume))
	if not pad.mobile and not test_mode:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if run.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func menu(initial=false):
	sound.reset_cues()
	live=false
	resumable=run.can_continue()
	if not initial: reset_stage()
	var masonry=preload("res://scripts/world/masonry.gd").new(world)
	var layout=preload("res://scripts/world/castle.gd")
	var rng=RandomNumberGenerator.new()
	rng.seed=56
	layout.floor_tile(masonry,rng,8)
	layout.seal(masonry,Vector3.ZERO,1.88)
	for i in 9:
		for h in 7:
			var pos=pad.FORWARD*3.8+pad.RIGHT*(i-4+.47*(h%2))+Vector3.UP*(.3+h*.6)
			masonry.box(pos,Vector3(.963,.564,.53),"23283a" if (i+2*h)%3 else "323448",Vector3.UP*(-PI/4))
	for sign_x in [-1,1]:
		var pos=pad.FORWARD*3.1+pad.RIGHT*(sign_x*1.06)+Vector3.UP*1.9
		masonry.box(pos,Vector3(.69,2.45,.08),"7c283f",Vector3.UP*(-PI/4))
		for height in [-1.,-.88,.75]:
			masonry.box(pos+Vector3.UP*height-pad.FORWARD*.08,Vector3(.67,.06,.04),"e1a958",Vector3.UP*(-PI/4))
	scene_lights.clear()
	for side in [-1,1]:
		var p=pad.RIGHT*side*1.85+pad.FORWARD*1.85
		for i in 5: masonry.box(p+Vector3.UP*(.3+i*.6),Vector3(.73,.56,.73),"424059" if i%2 else "625567")
		masonry.box(p+Vector3.UP*3,Vector3(1,.19,1),"d69b53")
		var origin=p-pad.FORWARD*.62+Vector3.UP*1.41
		player.piece(world,origin-Vector3.UP*.32,Vector3(.29,.4,.29),"6d4936",6)
		var flame=player.piece(world,origin,Vector3(.21,.51,.21),"ffb043",6,.05)
		flame.mesh.material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var fire=OmniLight3D.new()
		world.add_child(fire)
		fire.position=origin-pad.FORWARD*.21
		fire.light_color=Color("ff8540")
		fire.omni_range=4.5
		scene_lights.append(fire)
	for i in 9:
		var angle=PI/8*i
		var p=pad.RIGHT*cos(angle)*1.86+pad.FORWARD*1.85+Vector3.UP*(3+sin(angle)*1.7)
		masonry.box(p,Vector3(.83,.8,.93),"64617a",Vector3.UP*PI/4)
	masonry.finish()
	camera.size=4.1 if player.avatar else 4.8
	var shift=pad.RIGHT*camera.size*.348
	camera.position=Vector3(9,4.85,-9)-shift
	camera.look_at(Vector3.UP*(.90 if player.avatar else .97)-shift)
	facing=-.54 if player.avatar else -.42
	pages=["menu"]
	clear_actions()
	toast=""
	sound.theme("explore")

func start(seed_value:int,resume=false):
	var started=Time.get_ticks_usec()
	if resume:
		if not run.restore():
			resumable=false
			notify("没有可继续的存档")
			return
		UpgradeForest.upgrade(run.d)
	else:
		if resumable and run.restore() and not run.end_run("restart"): return
		var locked_seed=World.Plan.Settings.preset(int(ProjectSettings.get_setting("terrain/preset",4))).world_seed
		run.new_game(locked_seed if locked_seed>0 else seed_value)
	resumable=false
	sound.reset_cues()
	scene_lights.clear()
	reset_stage()
	world.setup(run,camera,player)
	if resume: UpgradeForest.bind_guardians(run.d)
	if world._landscape: player.bind_water(world._landscape.water)
	if world.water_renderer:
		player.shadow.layers=2
		if player.swim: player.swim.wake.layers=4
	player.auto_step_height=world.relief.get("auto_step_height",.38)
	player.floor_snap_length=player.auto_step_height+.025
	player.position=run.d.pos
	player.face=run.d.face
	player.velocity=run.d.get("motion",Vector3.ZERO)
	player.jumps=run.d.get("jumps",0)
	player.roll_period=run.Motion.cooldown(run.d)
	player.roll_cooldown=run.d.get("roll_cd",0.)
	if player.in_water():
		player.stop_land_actions(pad)
		# Old saves could have an active underwater jump. Keep downward motion.
		if player.jumps>0 and player.velocity.y>0.:
			player.velocity.y=0.
			run.d.motion=player.velocity
		run.d.roll_cd=player.roll_cooldown
	player.outfit(run.d.gear)
	camera.size=16 if run.d.layout.get("open_field",false) else 14
	follow(0,true)
	combat=Combat.new()
	arena.add_child(combat)
	combat.feedback.connect(feedback)
	combat.skill_cue.connect(skill_cue)
	combat.skill_impact.connect(skill_impact)
	if world.water_renderer:
		combat.child_entered_tree.connect(world.water_renderer.track_enemy)
	combat.setup(run,world,player)
	player.bind_combat(combat.state)
	player.pose(0,false,combat.swing,false)
	if combat.arts:combat.arts.restore()
	live=true
	metrics=Meter.new()
	pages.clear()
	clear_actions()
	stop=0
	_clear_strike()
	danger=0
	last_cds=[0.,0.,0.,0.]
	toast=""
	find_nearby()
	if run.d.pending>0: push("level")
	if resume:
		push("pause")
		# The menu suspended 3D rendering. Show the restored world behind the pause panel.
		draw_once()
	else:
		save()
		notify("噩梦  ·  入口附近的武功大师可传授战技")
	sound.theme("explore")
	if DisplayServer.get_name()!="headless":
		measure_entry(started,metrics)

func measure_entry(started,meter):
	await RenderingServer.frame_post_draw
	meter.entry_ms=(Time.get_ticks_usec()-started)/1000.

func clear_actions():
	if live and is_instance_valid(combat) and combat.warrior:
		combat.warrior.cancel_input()
		combat.arts.clear_queue()
	_end_orbit()
	_held_chest=""
	ui.pack.cancel_drag()
	pad.clear()
	waiting=""
	conflict=""
	ui.actions.clear()
	ui.queue_redraw()

func page():
	return pages.back() if not pages.is_empty() else ""

func push(panel):
	pages.append(panel)
	clear_actions()

func back():
	if waiting!="":
		clear_actions()
		return
	if page()=="level": return
	if page()=="menu": return
	if page()=="result":
		menu()
		return
	if pages.is_empty():
		push("pause")
		save()
	else:
		pages.pop_back()
		clear_actions()
		if live: find_nearby()

func save():
	if live:
		timeout=0
		run.d.pos=player.position
		run.d.face=player.face
		run.d.motion=player.velocity
		run.d.jumps=player.jumps
		return run.save()
	return true

func finish(reason):
	if not live: return
	if reason=="death" and combat.arts:combat.arts.clear()
	if not run.end_run(reason):
		push("pause")
		return
	live=false
	sound.reset_cues()
	outcome=reason
	if reason=="death" and player.reaction:
		# Commit the result immediately, then finish only the visual animation.
		player.reaction.death_time=0.
	pages=["result"]
	clear_actions()
	sound.theme("explore")

func _notification(what):
	if not ready_for_input: return
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_WM_WINDOW_FOCUS_IN,NOTIFICATION_APPLICATION_RESUMED]:
		ui.refresh_insets()
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		if save(): shutdown()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST: back()
	elif what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and not test_mode:
		clear_actions()
		if live and pages.is_empty(): push("pause")
		save()

func shutdown():
	if leaving: return
	leaving=true
	_end_orbit()
	pad.clear()
	set_physics_process(false)
	set_process_input(false)
	sound.stop_all()
	await get_tree().create_timer(.26,true,false,true).timeout
	get_tree().quit()

func _end_orbit():
	if _orbit_origin==Vector2.INF: return
	var origin:=_orbit_origin
	_orbit_origin=Vector2.INF
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if get_window().has_focus(): get_viewport().warp_mouse(origin)

func _exit_tree():
	_end_orbit()

func _camera_button(event:InputEventMouseButton):
	if not event.pressed or event.canceled:
		if event.button_index==MOUSE_BUTTON_RIGHT: _end_orbit()
		return
	if _orbit_origin==Vector2.INF and ui.pick(event.position)!="": return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_orbit_origin=event.position
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		MOUSE_BUTTON_MIDDLE:
			reset_camera()
			ui.queue_redraw()
		MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
			var steps:=event.factor if event.button_index==MOUSE_BUTTON_WHEEL_UP else -event.factor
			set_zoom(_zoom*pow(.88,steps))

func _input(event):
	if not ready_for_input: return
	if page()=="bag" and ui.pack.handle(ui,event): return
	if event is InputEventMouseMotion and not pad.mobile:
		if pad.fingers.get(-1)=="use" and not _over_chest(_held_chest,event.position):
			pad.release(-1)
		if _orbit_origin!=Vector2.INF:
			if event.button_mask&MOUSE_BUTTON_MASK_RIGHT: orbit_camera(event.relative)
			else: _end_orbit()
		ui.queue_redraw()
		return
	if event is InputEventMouseButton and not pad.mobile and live and pages.is_empty():
		if event.button_index!=MOUSE_BUTTON_LEFT:
			_camera_button(event)
			return
		if _orbit_origin!=Vector2.INF and event.pressed: return
	if event is InputEventKey:
		ui.queue_redraw()
		if event.echo: return
		if waiting!="" and event.pressed:
			if event.keycode==KEY_ESCAPE: back()
			elif event.keycode!=0:
				conflict=""
				for a in pad.keys:
					if pad.keys[a]==event.keycode and a!=waiting: conflict=a
				if conflict=="": rebind(event.keycode)
			return
		var key=pad.keyboard(event)
		if key=="": return
		if key=="pause" or (page()!="" and (page()==key or event.keycode==KEY_ESCAPE)):
			back()
		elif page()=="" and key in ["bag","map","stats","use","hp","mp"]:
			action(key)
		elif page()=="bag" and key in ["hp","mp"] and not ui.pack.holding():
			action(key)
		elif page()!="": pad.clear()
	elif event is InputEventScreenDrag:
		if pad.fingers.get(event.index)=="attack" and ui.pick(event.position)!="attack":
			cancel_attack_touch(event.index)
		elif pad.fingers.get(event.index)=="use" and not _over_chest(_held_chest,event.position):
			pad.release(event.index)
		else: pad.drag(event.index,event.position)
	elif event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
		var finger=-1 if event is InputEventMouseButton else event.index
		if not event.pressed or event.canceled:
			if event.canceled and pad.fingers.get(finger)=="attack":
				cancel_attack_touch(finger)
			else:pad.release(finger)
			return
		var a=ui.pick(event.position)
		if a=="":
			if live and pages.is_empty() and not combat.can_recover_weapon() and _over_chest(current,event.position):
				pad.touch(finger,"use",event.position)
				interact(current)
				return
			if finger>=0 and page()=="" and event.position.x<ui.size.x*.47 and not pad.fingers.values().has("move"):
				pad.touch(finger,"move",event.position)
			return
		if a in ["attack","jump","roll","s1","s2","s3","s4","ult"] and page()=="":
			pad.touch(finger,a,event.position)
		else: action(a)

func cancel_attack_touch(finger:int):
	pad.release(finger)
	if not pad.active("attack"):
		pad.presses.erase("attack")
		if live and combat.warrior:
			combat.warrior.cancel_input()
			if combat.arts.queue==combat.arts.B.BASIC:combat.arts.clear_queue()

func rebind(code):
	var k=pad.keys.duplicate()
	if conflict!="": k[conflict]=k[waiting]
	k[waiting]=code
	run.settings.keys=k
	if not run.save_settings(): notify("设置写入失败，请检查存储空间")
	pad.bind(k)
	clear_actions()

func _in_reach(o:Dictionary) -> bool:
	return world.active(o) and player.position.distance_squared_to(o.pos)<5.75 and absf(player.position.y-o.pos.y)<1.7 and world.visible_at(o.pos)

func _over_chest(id:String,point:Vector2) -> bool:
	var o:Dictionary=run.d.objects.get(id,{})
	if o.get("kind")!="chest" or not _in_reach(o): return false
	# The scene is drawn through a dynamically scaled viewport.
	var center:Vector2=camera.unproject_position(o.pos+Vector3.UP*.5)*ui.size/Vector2(viewport.size)
	return point.distance_to(center)<=maxf(36.,ui.size.y/camera.size)

func _chest_feedback(text:String):
	_chest_hint=text
	notify(text)

func _advance_chest(dt:float) -> bool:
	if _held_chest=="": return false
	if combat.can_recover_weapon():
		_held_chest=""
		return false
	var id:=_held_chest
	if not run.d.objects.has(id) or not _in_reach(run.d.objects[id]):
		_held_chest=""
		_chest_feedback("开箱中断，请靠近宝箱再试")
		return false
	if not pad.active("use"):
		_held_chest=""
		var gesture:="按住宝箱" if _chest_pointer else "按住 "+str(pad.key_title("use"))
		_chest_feedback("%s %.1f 秒即可开箱"%[gesture,CHEST_HOLD_SECONDS])
		return false
	_chest_time+=dt
	if _chest_time+0.000001<CHEST_HOLD_SECONDS: return false
	_held_chest=""
	if not run.open_chest(id): return false
	find_nearby()
	ui.queue_redraw()
	return true

func find_nearby():
	nearby.clear()
	var d=run.d
	for id in d.objects:
		var o=d.objects[id]
		if (o.kind=="chest" or o.kind in OBJECTS) and _in_reach(o):
			nearby.append(id)
	nearby.sort_custom(func(a,b): return d.objects[a].pos.distance_squared_to(player.position)<d.objects[b].pos.distance_squared_to(player.position))
	# Preserve the target of an open shop, altar or replacement prompt.
	if page()!="" and current in nearby: return
	current=nearby.front() if nearby else ""
	for id in nearby:
		if run.can_pickup(id):
			current=id
			break
	if current!="" and d.objects[current].kind=="loot" and not run.can_pickup(current):
		# A full pack cannot collect the drop, but the chest pays out on the ground.
		for id in nearby:
			var chest:Dictionary=d.objects[id]
			if chest.kind=="chest" and run.Nightmare.guards_left(d,chest)==0:
				current=id
				break
	# Chests never open a selection panel, even beside a letter or another chest.
	if nearby.size()>1:
		if d.objects[current].kind=="chest": nearby=[current]
		else: nearby=nearby.filter(func(id): return d.objects[id].kind!="chest")

func can_pick_up_current()->bool:
	return current!="" and run.can_pickup(current)

func interact(id):
	if id not in nearby: return
	current=id
	var o=run.d.objects[id]
	if o.kind=="chest":
		var guards:int=run.Nightmare.guards_left(run.d,o)
		if guards>0:
			_held_chest=""
			_chest_feedback("宝箱上锁，先击败营地剩余的 %d 名守军"%guards)
			return
		# Clear only our own hint on retry, leaving unrelated messages alone.
		if _chest_hint!="" and toast==_chest_hint:
			toast=""
			lasting=0.
		_chest_time=0.
		_chest_pointer=pad.fingers.values().has("use")
		_held_chest=id if pad.active("use") else ""
		return
	if o.kind=="altar":
		run.offer(id)
		save()
	if o.kind=="shop": source="stock"
	if o.kind=="forge": source="gear"
	selected=0
	push(o.kind)

func list_items():
	match source:
		"stock": return run.d.stock
		"gear": return run.d.gear.values()
	return run.d.bag

func item():
	var arr=list_items()
	return arr[selected] if selected>=0 and selected<arr.size() else {}

func action(cmd):
	var a=cmd.get_slice("/",0)
	var arg=cmd.get_slice("/",1)
	var d=run.d
	var was=page()
	if a in ["master_select","master_learn"]:
		if was!="master" or current not in nearby or not d.objects.has(current):return
		if d.objects[current].kind!="master" or not _in_reach(d.objects[current]):return
		if arg not in Run.Def.SKILLS:return
		if a=="master_learn" and ui.master_id!=arg:return
	if a in ["buy","sell","refresh","forge"]:
		if page()!=("forge" if a=="forge" else "shop"): return
		if a=="buy" and source!="stock": return
		if a=="sell" and source!="bag": return
		if current not in nearby or not d.objects.has(current) or d.objects[current].kind!=page(): return
	if a in ["pickup","wear","study","altar","letter","angel","portal","replace"]:
		if current not in nearby or not d.objects.has(current) or not world.active(d.objects[current]): return
		if a in ["pickup","wear","study"] and was!="loot": return
		if a not in ["pickup","wear","study"] and was!=a: return
	if a in ["equip","learn","discard"] and (was!="bag" or source!="bag" or item().is_empty()): return
	if a=="drop" and (was!="discard" or source!="bag"): return
	var ok=false
	match a:
		"back","pause": back()
		"metrics":
			readings=metrics.report()
			push("metrics")
		"choose","settings","history","map","stats","help","bestiary": push(a)
		"field_note":
			if was=="bestiary": ui.field_note=clampi(int(arg),1,ui.Forest.Book.MODELS.size()-1)
		"new":
			launch_seed=randi_range(1000,2147483646)
			if resumable: push("overwrite")
			else: start(launch_seed)
		"overwrite": start(launch_seed)
		"continue": start(0,true)
		"home":
			if save(): menu()
		"restart": push("restart")
		"confirm_restart":
			if run.end_run("restart"):
				menu()
				push("choose")
		"next": menu(); push("choose")
		"turn": facing+=PI*.5
		"quit":
			if save(): shutdown()
		"key": waiting=arg
		"swap": rebind(pad.keys[conflict])
		"defaults":
			run.settings.keys={}
			if not run.save_settings(): notify("设置写入失败，请检查存储空间")
			pad.bind({})
		"environment_quality":
			if was!="settings": return
			var tier:=(EnvironmentQuality.read(run.settings)+1)%EnvironmentQuality.LABELS.size()
			run.settings.environment_quality=tier
			world.set_environment_quality(tier)
			if live: draw_once()
			if not run.save_settings(): notify("设置写入失败，请检查存储空间")
		"shake","fullscreen","vol":
			if a=="vol": run.settings.volume=clampf(run.settings.volume+float(arg),0,1)
			else: run.settings[a]=not run.settings[a]
			settings()
			if not run.save_settings(): notify("设置写入失败，请检查存储空间")
		"level":
			ok=run.choose(arg)
			if d.pending==0: back_level()
		"hp","mp": ok=run.drink(a)
		"bag":
			selected=-1
			source="bag"
			push("bag")
		"use":
			if not live or was!="": return
			if run.disarmed() and Combat.HitReaction.locked(d.combat): return
			find_nearby()
			if combat.recover_weapon():
				_held_chest=""
				ok=true
				ui.actions.clear()
			elif can_pick_up_current():
				# One press, one item. Leave movement and held attack inputs intact.
				ok=run.pickup(current)
				ui.actions.clear()
			elif nearby.size()>1:
				nearby_page=0
				push("nearby")
			elif current!="": interact(current)
			elif run.disarmed(): notify("起身后靠近箭头，拾回武器")
			else: notify("请靠近可互动物品")
		"object":
			if was!="nearby" or arg not in nearby: return
			back()
			interact(arg)
		"paginate": nearby_page=int(arg)
		"select":
			if was=="bag": source="bag"
			selected=int(arg)
		"worn":
			if was!="bag" or not d.gear.has(arg): return
			source="gear"
			selected=d.gear.keys().find(arg)
		"skill_info":
			if was!="bag" or int(arg)<0 or int(arg)>=d.skills.size(): return
			source="skill"
			selected=int(arg)
		"move_slot":
			if was!="bag" or source!="bag": return
			ok=run.move_slot(selected,int(arg))
		"unequip":
			if was!="bag" or source!="gear" or item().is_empty(): return
			ok=run.unequip(item().slot, -1 if arg=="" else int(arg))
		"sort":
			if was!="bag": return
			ok=run.sort_bag()
		"drink":
			if was!="bag" or source!="bag" or item().get("kind")!="potion": return
			ok=run.drink(item().id,selected)
		"source": source=arg; selected=0
		"portal": finish("portal")
		"pickup": ok=run.pickup(current)
		"wear":
			var it=d.objects[current].item
			if d.bag.size()>=Run.Def.BAG_SIZE and d.gear.has(it.slot): push("replace")
			else: ok=run.wear_drop(current)
		"replace":
			ok=run.wear_drop(current,true)
			if ok: back()
		"master_select": ui.master_select(arg)
		"master_learn": ok=run.study(arg)
		"study": ok=run.learn_drop(current)
		"altar": ok=run.accept(current)
		"angel": ok=run.bless(current)
		"letter": ok=run.read_letter(current)
		"equip": ok=run.equip(selected)
		"learn": ok=run.learn(selected)
		"discard": push("discard")
		"drop": ok=run.discard(selected)
		"forge": ok=run.forge(item())
		"refresh": ok=run.refresh(); selected=0
		"buy": ok=run.buy(selected)
		"sell": ok=run.sell(selected)
	if ok:
		if a in ["pickup","wear","replace","study","altar","angel","letter","drop"]: back()
		if (was=="bag" and a!="move_slot") or a=="drop":
			selected=-1
			source="bag"
		else:
			selected=clampi(selected,0,maxi(0,list_items().size()-1))
		player.outfit(d.gear)
		find_nearby()
		save()
		sound.fx("pickup")
	if was=="bag" or was!=page() or a in ["master_select","master_learn","refresh","buy","sell","forge","source","select","equip","learn","key","swap","paginate","hp","mp","field_note"]: ui.actions.clear()
	ui.queue_redraw()

func back_level():
	pages.pop_back()
	clear_actions()

func notify(msg):
	toast=msg
	lasting=2.5
	ui.queue_redraw()

# Camera recoil is transient. Physics continues to use the original stop clock.
var strike_impulse := Vector2.ZERO
var strike_age := 0.
var strike_duration := 0.
var _skill_peak := false
func _clear_strike():
	_skill_peak=false
	strike_duration=0.
	camera.h_offset=0.
	camera.v_offset=0.

func _kick(id:int, power:float):
	_skill_peak=false
	# Two opposing downstrokes, a forward jab, then a rising finish.
	var axes := [Vector2.ZERO,Vector2(.84,-.56),Vector2(-.74,-.68),Vector2(.97,.23),Vector2(.18,.98)]
	strike_duration=[0.,.091,.104,.091,.147][id]
	strike_age=0.
	strike_impulse=axes[id]*minf(power*1.32,camera.size*.012)
	_pulse(0.)

func _pulse(dt:float):
	if strike_duration<=0.:return
	if not live or not run.settings.shake or not pages.is_empty():
		_clear_strike()
		return
	strike_age+=dt
	# Give a skill contact its peak on the first drawn frame, including at 30 Hz.
	var f:=0. if _skill_peak and strike_age<strike_duration else minf(strike_age/strike_duration,1.)
	if dt>0.:_skill_peak=false
	var impulse:=strike_impulse*(-cos(2.15*PI*f)*(1.-f)*(1.-f))
	camera.h_offset=impulse.x
	camera.v_offset=impulse.y
	if f>=1.:_clear_strike()

func skill_cue(kind:String,pitch:float):
	sound.fx(kind)
	if pitch!=1. and DisplayServer.get_name()!="headless":
		sound.voices[sound.current].pitch_scale=pitch

func skill_impact(strength:float,finisher:bool):
	if finisher:stop=maxf(stop,.045)
	if not run.settings.shake or not live or not pages.is_empty() or strength<=0.:return
	# Each skill beat emits once across all targets. Share the melee envelope
	# so simultaneous hits never add up or bury a heavier strike.
	var heavy:=strength>.1
	var power:=minf(strength*1.36,camera.size*(.005 if heavy else .0017))
	if strike_duration>0. and not heavy and (strike_age<.05 or strike_impulse.length()>power):return
	strike_impulse=(Vector2(.28,.96) if heavy else Vector2(.8,-.6))*power
	strike_age=0.
	strike_duration=.125 if heavy else .08
	_skill_peak=true
	_pulse(0.)

func feedback(kind):
	var strike:=0
	if kind=="hit" and combat.warrior and combat.warrior.hit_stop>0.:
		strike=int(combat.warrior.s.action)
		if strike>4:strike=0
	# The dedicated ground impact already contains the blade and debris.
	if not (kind=="hit" and combat.warrior and combat.warrior.s.action==5):
		sound.fx("impact%d"%strike if strike else kind)
	if kind=="hurt":
		player.flash=.18
		danger=.28
	if kind=="hit" and combat.warrior and combat.warrior.hit_stop>0.:
		stop=maxf(stop,combat.warrior.hit_stop)
		if run.settings.shake:
			if strike:_kick(strike,combat.warrior.hit_shake)
			else:shake=maxf(shake,combat.warrior.hit_shake)
	elif kind in ["hit","hurt","ult"]:
		stop=maxf(stop,.038 if kind=="hit" else .058)
		if run.settings.shake: shake=.09 if kind=="hit" else .14

func _process(dt):
	_pulse(dt)
	sound.pause_cues(not pages.is_empty() or not live)
	var group=-1
	if live and pages.is_empty():
		group=2 if run.d.locked else 3 if combat.aggro_count>=3 else 1 if combat.fighting else 0
	metrics.track(group)
	if pad.mobile: adjust_resolution(metrics.last_ms,group>=0)
	# The landscape covers the stage until the live knight preview is opened.
	var animated=group>=0 or pages.has("choose") or showing_defeat()
	var updating=viewport.render_target_update_mode==SubViewport.UPDATE_ALWAYS
	if animated and not updating:
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	elif not animated and updating:
		draw_once()
	if lasting>0 and lasting<=dt: ui.queue_redraw()
	scene_time+=dt
	lasting-=dt
	if run.message!="":
		notify(run.message)
		run.message=""
	if not live and page()!="result":
		# Title showcases the supplied axe. Selection and gameplay show actual loadout.
		if player.avatar:
			if pages.has("choose"):
				if player.avatar.last_blade!="rust": player.outfit({})
			elif player.avatar.last_blade!="axe": player.outfit({"weapon":{"id":"axe"}})
		player.face=Vector3(.65,0,-.76).rotated(Vector3.UP,facing)
		player.pose(dt,false,-1,false)
		for light in scene_lights: light.light_energy=3.7+sin(scene_time*7)*.4
	if page() in ["menu","choose"]: ui.queue_redraw()
	elif group>=0: ui.refresh_play()

func showing_defeat() -> bool:
	return page()=="result" and outcome=="death" and player.reaction!=null and player.reaction.death_time < Hero.HurtMotion.DEFEAT_END

func _physics_process(dt):
	if leaving: return
	if showing_defeat():
		player.reaction.death_time+=dt
		# An airborne fatal hit must still land after the simulation has stopped.
		if not player.is_on_floor():
			player.velocity.y=minf(0.,player.velocity.y)
			player.move_step(dt,Vector3.ZERO,false,0.,false)
		player.pose(dt,false,-1.,false)
		combat.fx.begin()
		combat.fx.end(dt)
		if not showing_defeat(): ui.queue_redraw()
		return
	if not live or not pages.is_empty(): return
	pad.advance(dt)
	if stop>0:
		stop-=dt
		# Hit stop freezes combat, but the interaction key is still held.
		if _advance_chest(dt): save()
		return
	var d=run.d
	var kills=d.kills
	var gold=d.gold
	var pending=d.pending
	var object_count=d.objects.size()
	var weapon_before=d.combat.get("dropped_weapon")
	var energy=d.energy
	danger=maxf(0,danger-dt)
	var v=pad.move()
	var sheet=run.tick(dt)
	var move_speed:float=sheet.speed*(.75 if combat.state.get("web",0.)>0. else 1.)
	var slot=-1
	for i in 4:
		if pad.presses.has("s"+str(i+1)):slot=i
	var casting:=bool(combat.prepare_skill(dt,slot,pad.presses.has("ult"),v,pad.presses.has("attack"),pad.presses.has("roll")))
	var driver=combat.warrior if combat.warrior!=null else player
	if not casting and driver.drive(dt,pad,move_speed,run.double_jump(),combat.state.dash<=0.):
		sound.fx("roll")
	d.roll_cd=player.roll_cooldown
	var prev_hp=d.hp
	world.tick(dt,player)
	if d.hp<prev_hp:
		if combat.arts:combat.arts.clear()
		combat.state.cause="fall"
		feedback("hurt")
	d.pos=player.position
	d.face=player.face
	if d.hp>0:
		var down=pad.active("attack") or (not combat.warrior and pad.presses.has("attack"))
		combat.tick(dt,down,slot,pad.presses.has("ult"))
	pad.presses.clear()
	d.pos=player.position
	if d.hp<=0:
		finish("death")
		return
	for i in d.skills.size():
		if last_cds[i]>0 and d.skills[i].cd==0: sound.fx("ready")
		last_cds[i]=d.skills[i].cd
	if d.energy==100 and energy!=100:
		sound.fx("charged")
		notify("怒气已满  ·  狂刃风暴可用")
	if d.pending>0: push("level"); sound.fx("level")
	_advance_chest(dt)
	sound.theme("battle" if combat.fighting else "explore")
	if not combat.warrior:player.pose(dt,v.length_squared()>.01,combat.swing,d.ult>0)
	follow(dt)
	timeout+=dt
	controller_time+=dt
	if controller_time>.1 or d.objects.size()!=object_count:
		controller_time=0
		find_nearby()
	if timeout>=12 or kills!=d.kills or gold!=d.gold or pending!=d.pending or object_count!=d.objects.size() or weapon_before!=d.combat.get("dropped_weapon"): save()

## Warm up shared prop and damage effects behind the opaque title panel.
func warm_materials():
	if DisplayServer.get_name()=="headless": return
	# Prepare both passes in the first draw. The first menu tap must not wait
	# behind a second loading pass when the driver compiles shaders slowly.
	var warm=Node3D.new()
	camera.add_child(warm)
	warm.position=Vector3(-camera.size*.36,0,-11.9)
	warm.scale=Vector3.ONE*.03
	var props=preload("res://scripts/world/masonry.gd").new(warm)
	props.add("*box",Vector3.UP,Vector3.ONE,"ff913d")
	props.finish()
	var sample=Combat.Effects.new()
	warm.add_child(sample)
	sample.damage(Vector3.ZERO,1234567890,Color.WHITE,true)
	sample.begin()
	sample.burst(Vector3.UP,Color.WHITE,3)
	sample.end(1./60.)
	await RenderingServer.frame_post_draw
	if is_instance_valid(warm): warm.queue_free()
