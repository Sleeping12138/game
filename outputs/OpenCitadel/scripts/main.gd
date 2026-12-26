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
var lesson=preload("res://scripts/ui/master_lesson.gd").new()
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
var skill_drop := ""
var manual_uid := ""
var launch_seed=0
var _forest_worker := Thread.new()
var _forest_seed := -1
const FORMAL_SAVE = "user://citadel"
const PREVIEW_SAVE = "user://azure_preview"
var azure_combat_preview:=false
var ember_combat_preview:=false
const EMBER_PREVIEW_SAVE = "user://ember_preview"
const CRIMSON_PREVIEW_SAVE = "user://crimson_preview"
var save_folder=FORMAL_SAVE
var _preview_seed := -1
var _preview_floor := 0
var crimson_encounters:=true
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

# Resolve the save root before constructing Run. Menu settings, progress,
# history and checkpoints all belong to this one preview seed.
static func preview_from_args(args:PackedStringArray)->Dictionary:
	var crimson:="--crimson-preview" in args
	var ember:="--ember-preview" in args
	if not crimson and not ember and "--azure-preview" not in args: return {}
	var seed_value:=354
	for arg in args:
		var value:=arg.trim_prefix("--seed=")
		if arg.begins_with("--seed=") and value.is_valid_int() and value.to_int()>=0:
			seed_value=value.to_int()
	var floor_no:=4 if crimson else (3 if ember else 2)
	var base:String={2:PREVIEW_SAVE,3:EMBER_PREVIEW_SAVE,4:CRIMSON_PREVIEW_SAVE}[floor_no]
	var folder:=base.path_join("seed_%d"%seed_value)
	# The river shortcut can run alongside a saved preview with the old terrain.
	if floor_no==2:
		if "--hollows" in args:folder=folder.path_join("hollows")
		elif "--river-v2" in args:folder=folder.path_join("river_v2")
	return {"floor":floor_no,"seed":seed_value,"folder":folder}

func _ready():
	super()
	var args:=OS.get_cmdline_user_args()
	var preview:=preview_from_args(args) if not test_mode else {}
	if not preview.is_empty():
		_preview_floor=preview.floor
		_preview_seed=preview.seed
		save_folder=preview.folder
		# Keep legacy exploration checkpoints and the two map showcases separate.
		azure_combat_preview=preview.floor==2 and "--map-only" not in args and "--hollows" not in args and "--river-v2" not in args
		if azure_combat_preview:save_folder=save_folder.path_join("combat_v1")
		crimson_encounters="--map-only" not in args
		if preview.floor==4 and crimson_encounters:save_folder=save_folder.path_join("court_v1")
		ember_combat_preview=preview.floor==3 and "--map-only" not in args
		if ember_combat_preview:save_folder=save_folder.path_join("combat_v1")
	run=Run.new(save_folder)
	TranslationServer.set_locale(run.settings.language)
	if OS.has_feature("mobile"): Engine.max_fps=60
	sound=Music.new()
	add_child(sound)
	pad.bind(run.settings.keys)
	settings()
	texture.add_child(Combat.Effects.Numbers.new(self))
	ui=HUD.new()
	ui.app=self
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().auto_accept_quit=false
	get_tree().quit_on_go_back=false
	menu(true)
	ready_for_input=true
	# The title image covers the entire viewport. On a forest resume the
	# character-selection diorama is not needed to reach the first draw.
	if resumable and run.profile.active.get("floor")==1 and not _preview_floor:
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
		_prime_resume()
	else:
		warm_materials()
	# Opt-in desktop shortcut. A missing save always leaves the menu open.
	if _preview_seed>=0:
		_start_preview.call_deferred(_preview_seed,_preview_floor)
	elif resumable and not test_mode and "--continue" in args:
		action.call_deferred("continue")

func settings():
	AudioServer.set_bus_volume_db(0,linear_to_db(run.settings.volume))
	if not pad.mobile and not test_mode:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if run.settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

func menu(initial=false):
	lesson.close(self)
	sound.reset_cues()
	live=false
	resumable=run.can_continue()
	if not initial: reset_stage()
	# A clean title can overlap generation with the first title draw and
	# hero selection. Never speculate about a saved world or a preview.
	if not test_mode and not resumable and not _preview_floor and DisplayServer.get_name()!="headless" and not _forest_worker.is_started():
		_prepare_forest(randi_range(1000,2147483646))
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

# Explicit preview sessions are isolated from the playable campaign. Each
# seed gets a separate save and opens at the pause screen on subsequent visits.
func start_azure(seed_value:int):
	_start_preview(seed_value,2)

func start_ember(seed_value:int):
	_start_preview(seed_value,3)

func start_crimson(seed_value:int,encounters:=true):
	crimson_encounters=encounters
	_start_preview(seed_value,4)

func _start_preview(seed_value:int, floor_no:int):
	if live or save_folder==FORMAL_SAVE or run._store.folder==FORMAL_SAVE: return
	if _preview_floor and (_preview_floor!=floor_no or _preview_seed!=seed_value): return
	_preview_floor=floor_no
	_preview_seed=seed_value
	if resumable:
		start(0,true)
		return
	var started:=Time.get_ticks_usec()
	run.new_preview(seed_value,floor_no)
	var prepare:Callable={2:World.prepare_azure,3:World.prepare_ember,4:World.prepare_crimson}[floor_no]
	if floor_no==2 and azure_combat_preview:
		run.d.azure_trial=true
		prepare=World.prepare_azure_combat
	if floor_no==3 and ember_combat_preview:prepare=World.prepare_ember_combat
	if floor_no==4:prepare=World.prepare_crimson.bind(crimson_encounters)
	if not prepare.call(run.d):
		notify(HUD.Forest.exploration_name(floor_no)+"地图生成失败")
		return
	_mount_floor(false,started)

func _can_restore_crimson()->bool:
	var state:Dictionary=run.d
	if state.layout.get("biome")!="crimson":return false
	if _preview_floor==4:
		return not state.has("ember_clear") and (state.layout.get("procession")==1)==crimson_encounters
	if _preview_floor==2:
		return azure_combat_preview and state.get("azure_trial",false) and state.has("mine_clear") and state.get("ember_clear",{}).get("preview",false) and Run.valid_crimson_layout(state.layout)
	if _preview_floor==3 and not ember_combat_preview:return false
	return state.has("ember_clear") and state.ember_clear.get("preview",false)==(_preview_floor==3) \
			and Run.valid_crimson_layout(state.layout)

# The job owns a private preset and Plan. It never sees a scene node,
# the campaign dictionary, combat RNG or the save folder.
static func _build_forest(seed_value:int, preset:Resource) -> Dictionary:
	var plan:=World.Plan.new()
	var layout:=plan.generate(seed_value,preset,true,true)
	return {"layout":layout, "objects":plan.objects}

func _prepare_forest(seed_value:int) -> void:
	if _forest_worker.is_started(): return
	var preset=World.Plan.Settings.preset(int(ProjectSettings.get_setting("terrain/preset",4)))
	var chosen:int=preset.world_seed if preset.world_seed>0 else seed_value
	if _forest_worker.start(_build_forest.bind(chosen,preset))==OK:
		_forest_seed=chosen

func _take_forest() -> Dictionary:
	if not _forest_worker.is_started(): return {}
	var matched:bool=run.d.get("floor")==1 and run.d.get("seed")==_forest_seed and run.d.layout.is_empty() and run.d.get("nightmare",false)
	_forest_seed=-1
	var draft=_forest_worker.wait_to_finish()
	if matched and draft is Dictionary and not draft.get("layout",{}).is_empty(): return draft
	return {}

func start(seed_value:int,resume=false):
	_end_resume_pass()
	var started:=Time.get_ticks_usec()
	if resume:
		if not run.restore():
			resumable=false
			notify("没有可继续的存档")
			return
		var biome=run.d.layout.get("biome")
		var origin:int=3 if run.d.floor==4 and run.d.get("ember_clear",{}).get("preview",false) else run.d.floor
		if run.d.get("azure_trial",false):origin=2
		var wrong_preview:bool=_preview_floor!=0 and (origin!=_preview_floor or run.d.seed!=_preview_seed)
		if azure_combat_preview!=run.d.get("azure_trial",false):wrong_preview=true
		if azure_combat_preview:
			match run.d.floor:
				2:wrong_preview=wrong_preview or not run.d.layout.get("abyss",false)
				3:wrong_preview=wrong_preview or not run.d.has("mine_clear") or not run.d.layout.get("ember_encounters",false)
				4:pass # origin and roster checked by _can_restore_crimson
				_:wrong_preview=true
		if wrong_preview or (run.d.floor==2 and biome!="azure") \
				or (run.d.floor==3 and (biome!="ember" or (save_folder==FORMAL_SAVE and not run.d.layout.get("ember_encounters",false)))) \
				or (run.d.floor==4 and not _can_restore_crimson()):
			notify("无法恢复此楼层，请检查存档版本")
			return
		if (run.d.layout.get("ember_encounters",false) or run.d.layout.get("procession")==1) and not World.combat_ready(run.d.floor):
			notify("无法加载本层战斗，原存档已保留")
			return
		if run.d.floor==4 and not World.upgrade_crimson(run.d):
			notify("血泣神庭恢复失败，原存档已保留")
			return
		if run.d.floor==1: UpgradeForest.upgrade(run.d)
		if run.d.floor==3 and not World.upgrade_ember(run.d):
			notify("赤焰熔都恢复失败，原存档已保留")
			return
		if run.d.floor==2 and not World.upgrade_azure(run.d):
			notify("矿渊遭遇生成失败，原存档已保留")
			return
	else:
		if resumable and run.restore() and not run.end_run("restart"): return
		if _preview_seed>=0:
			resumable=false
			_start_preview(_preview_seed,_preview_floor)
			return
		var locked_seed=World.Plan.Settings.preset(int(ProjectSettings.get_setting("terrain/preset",4))).world_seed
		run.new_game(locked_seed if locked_seed>0 else seed_value)
	_mount_floor(resume,started)

func _mount_floor(resume:bool,started:int):
	lesson.close(self)
	resumable=false
	live=false
	sound.reset_cues()
	scene_lights.clear()
	reset_stage()
	world.setup(run,camera,player,_take_forest())
	if resume and run.d.floor==1: UpgradeForest.bind_guardians(run.d)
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
	if run.d.floor==1 and world.water_renderer and DisplayServer.get_name()!="headless":
		_warm_forest_passes()
	player.bind_combat(combat.state)
	player.pose(0,false,combat.swing,false)
	if combat.arts:combat.arts.restore()
	if player.in_water():
		# A saved land action or an old underwater cast must never resume.
		combat.enter_water()
		player.pose(0,false,-1.,false)
	live=true
	metrics=Meter.new()
	pages.clear()
	clear_actions()
	stop=0
	_clear_strike()
	danger=0
	last_cds=[0.,0.,0.,0.]
	skill_drop=""
	manual_uid=""
	source="bag"
	selected=-1
	current=""
	outcome=""
	nearby_page=0
	_chest_hint=""
	ui.skill_id=""
	ui.master_id="spin"
	toast=""
	find_nearby()
	if run.d.pending>0: push("level")
	if resume:
		push("pause")
		# The menu suspended 3D rendering. Show the restored world behind the pause panel.
		draw_once()
	else:
		if save():
			if run.d.floor==2: notify("地下二层  ·  紫晶矿渊" if run.d.layout.get("abyss",false) else "地下二层  ·  幽蓝晶窟")
			elif run.d.floor==3: notify("地下三层  ·  赤焰熔都")
			elif run.d.floor==4: notify("地下四层  ·  血泣神庭")
			else: notify("噩梦  ·  入口附近的武功大师可传授战技")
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
	ui.growth_focus=""
	ui.growth_finger=-1
	pad.clear()
	waiting=""
	conflict=""
	ui.actions.clear()
	lesson.sync(self)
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

func save(automatic := false):
	if live:
		timeout=0
		run.d.pos=player.position
		run.d.face=player.face
		run.d.motion=player.velocity
		run.d.jumps=player.jumps
		return run.save(automatic)
	return true

func _use_portal():
	if not live or current!="portal" or not run.can_exit_floor():return
	if not _in_reach(run.d.objects.portal):return
	if run.d.floor==4:
		finish("portal")
		return
	# Keep the old scene and prompt alive until both checkpoints are durable.
	var started:=Time.get_ticks_usec()
	if not save():return
	var entered:=false
	match run.d.floor:
		1:entered=run.descend_to_azure(World.prepare_azure)
		2:entered=run.descend_to_ember(World.prepare_ember_combat)
		3:entered=run.descend_to_crimson(World.prepare_crimson.bind(true),_preview_floor==3 or azure_combat_preview)
	if entered:_mount_floor(false,started)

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
	if _forest_worker.is_started(): _forest_worker.wait_to_finish()
	if run: run.flush_autosave()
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

# A touch can preview one upgrade. Dragging away cancels that contact.
func _growth_touch(event):
	var cmd:String=ui.pick(event.position)
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		if ui.growth_finger<0 and cmd.begins_with("level/"):
			ui.growth_finger=event.index
			ui.growth_focus=cmd.get_slice("/",1)
			ui.queue_redraw()
		return
	if event.index!=ui.growth_finger: return
	var same_tile:bool=cmd=="level/"+ui.growth_focus
	if event is InputEventScreenDrag and same_tile: return
	ui.growth_finger=-1
	ui.growth_focus=""
	ui.queue_redraw()
	if event is InputEventScreenTouch and same_tile and not event.canceled:
		action(cmd)

func _growth_key(key:Key):
	if key in [KEY_ENTER,KEY_KP_ENTER]:
		if ui.growth_focus!="" and not ui.actions.is_empty():
			action("level/"+ui.growth_focus)
		return
	if key not in [KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_TAB]: return
	var choices:Array=ui.GrowthTree.PATHS.keys()
	var step:= -1 if key in [KEY_LEFT,KEY_UP] else 1
	var old:int=choices.find(ui.growth_focus)
	ui.growth_focus=choices[0 if old<0 else posmod(old+step,choices.size())]
	ui.queue_redraw()

func _input(event):
	if not ready_for_input: return
	if page()=="master":
		lesson.input(self,event)
		get_viewport().set_input_as_handled()
		return
	if page()=="level":
		if event is InputEventScreenTouch or event is InputEventScreenDrag:
			_growth_touch(event)
			return
		if ui.growth_finger>=0: return
		if event is InputEventKey:
			if event.pressed and not event.echo: _growth_key(event.keycode)
			return
		if event is InputEventMouse: ui.growth_focus=""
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
			var code:int=pad.key_code(event)
			if code==KEY_ESCAPE: back()
			elif code not in [KEY_NONE,KEY_UNKNOWN]:
				conflict=""
				for a in pad.keys:
					if pad.keys[a]==code and a!=waiting: conflict=a
				if conflict=="": rebind(code)
			return
		var key=pad.keyboard(event)
		if key=="": return
		if key=="pause" or (page()=="statue" and key=="use") or (page()!="" and (page()==key or event.keycode==KEY_ESCAPE)):
			back()
		elif page()=="" and key in ["bag","map","stats","skills","use","hp","mp"]:
			action(key)
		elif key=="skills" and page() in ["bag","stats","master"] and not ui.pack.holding():
			action("skills")
		elif page()=="skills" and key in ["bag","map","stats"]:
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
		if page()=="skills" and lesson.blocks_upgrade(a): return
		if a=="":
			if live and pages.is_empty() and not combat.can_recover_weapon() and _over_chest(current,event.position):
				pad.touch(finger,"use",event.position)
				interact(current)
				return
			if finger>=0 and page()=="" and event.position.x<ui.size.x*.47 and not pad.fingers.values().has("move"):
				pad.touch(finger,"move",event.position)
			return
		if a in pad.COMBAT_BUTTONS and page()=="":
			pad.touch(finger,a,event.position)
		else: action(a)

func cancel_attack_touch(finger:int):
	pad.release(finger)
	if not pad.active("attack"):
		pad.presses.erase("attack")
		pad.jump_attack=false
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

func _water_passage(o:Dictionary) -> bool:
	# These two exits are reached by swimming. Keep traversal available.
	return o.kind=="court" and o.get("art") in ["veil","diving"]

func _in_reach(o:Dictionary) -> bool:
	var limit:=5.75
	if _water_passage(o):
		var delta:Vector3=player.position-o.pos
		return world.active(o) and world.visible_at(o.pos) and absf(delta.y)<2.65 and Vector2(delta.x,delta.z).length_squared()<limit
	if o.kind=="statue":
		# Measure from the base, not the centre of a broad statue.
		limit=pow(1.85+World.Plan.Statues.RADIUS[o.statue],2)
	return world.active(o) and player.position.distance_squared_to(o.pos)<limit and absf(player.position.y-o.pos.y)<1.7 and world.visible_at(o.pos)

func _over_chest(id:String,point:Vector2) -> bool:
	if player.in_water():return false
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
	if player.in_water() or combat.can_recover_weapon():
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
	var wet:bool=player.in_water()
	for id in d.objects:
		var o=d.objects[id]
		if wet and not _water_passage(o):continue
		if (o.kind in ["chest","court"] or o.kind in OBJECTS) and _in_reach(o):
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
	if player.in_water() and not _water_passage(run.d.objects[id]):return
	current=id
	var o=run.d.objects[id]
	if o.kind=="court" and world.is_crimson():
		if not _in_reach(o):return
		var feedback:String=World.CrimsonPaint.Secrets.use(self,id)
		if not feedback.is_empty():
			var cold:bool=o.art in ["lit","wick","diving","return","pale","veil","open_root","gate"]
			var hit:Vector3=o.pos if player.position.distance_to(o.pos)<4. else player.position
			world._landscape.echo(hit,run.d.elapsed,cold)
			if o.used or o.has("struck"):
				combat.fx.burst(hit+Vector3.UP*.73,Color("72eada" if cold else "ffb04a"),12)
			notify(feedback)
			lasting=4.
			find_nearby()
			save()
		return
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
	if o.kind=="statue":
		if not _in_reach(o): return
		ui.show_statue(o.statue)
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

func _select_skill(id: String) -> void:
	var learned: Dictionary = run._skill(id)
	if learned.is_empty() and run.d.skills:
		learned = run.d.skills[0]
	ui.skill_id = learned.get("id", "spin")
	ui.skill_branch = learned.get("branch", -1)
	if ui.skill_branch < 0: ui.skill_branch = 1 if ui.skill_id == "spin" else 0

func _open_skills(id := "", drop_id := "", uid := "") -> void:
	if not live: return
	skill_drop = drop_id
	manual_uid = uid
	var focus: String = id if id != "" else ui.skill_id
	if id == "" and page() == "master": focus = ui.master_id
	if id == "" and page() == "bag" and source == "skill" and selected >= 0 and selected < run.d.skills.size():
		focus = run.d.skills[selected].id
	if focus != ui.skill_id or run._skill(focus).is_empty(): _select_skill(focus)
	# A shortcut from a child page returns to its original board, never another copy.
	if pages.has("skills"):
		pages.resize(pages.find("skills")+1)
		clear_actions()
	else:
		push("skills")

func _ground_manual(id: String) -> bool:
	if skill_drop == "": return false
	var obj: Dictionary = run.d.objects.get(skill_drop, {})
	return obj.get("kind") == "loot" and not obj.used and run.matches_manual(obj.item, id) and _in_reach(obj)

func manual_count(id: String) -> int:
	return run.manual_count(id) + int(_ground_manual(id))

func _book_preview(it: Dictionary, drop_id := "") -> void:
	var id: String = it.get("id", "")
	if not run.matches_manual(it, id) or run._skill(id).is_empty():
		notify("请先向武功大师学会此招")
		return
	if drop_id != "":
		if not _in_reach(run.d.objects[drop_id]): return
		pages.pop_back()
	_open_skills(id, drop_id, it.uid)

func _show_master() -> void:
	if not run.d.objects.has("master") or not _in_reach(run.d.objects.master):
		notify("请前往地图「师」处，靠近武功大师后购买秘籍")
		push("map")
		return
	find_nearby()
	if "master" not in nearby: nearby.append("master")
	current = "master"
	ui.master_select(ui.skill_id)
	if pages.has("master"):
		pages.resize(pages.find("master")+1)
		clear_actions()
	else:
		push("master")

func _upgrade(cmd: String) -> bool:
	var parts := cmd.split("/")
	if parts.size() != 5 or parts[2] != ui.skill_id or parts[3] != str(ui.skill_branch) or not parts[4].is_valid_int():
		return false
	var drop_id := ""
	var index := -1
	if parts[1] == "book":
		if _ground_manual(ui.skill_id): drop_id = skill_drop
		elif manual_uid != "":
			index = run.d.bag.find_custom(func(it): return it.uid == manual_uid and run.matches_manual(it, ui.skill_id))
	if not run.upgrade_skill(ui.skill_id, ui.skill_branch, parts[1], int(parts[4]), drop_id, index):
		return false
	if parts[1] == "book":
		skill_drop = ""
		manual_uid = ""
		if source == "bag": selected = -1
	return true

# The contextual use target is stale immediately. The combat buttons
# stay at the same coordinates until the next HUD draw, even on a fast tap.
func _invalidate_items():
	if page()!="" or not live or player.in_water():
		ui.actions.clear()
		return
	for i in range(ui.actions.size()-1,-1,-1):
		if ui.actions[i][1] in ["use","hp","mp"]:ui.actions.remove_at(i)

func action(cmd):
	var a=cmd.get_slice("/",0)
	var arg=cmd.get_slice("/",1)
	var d=run.d
	var was=page()
	if live and a in ["hp","mp","drink"] and player.in_water():return
	if a=="level" and (not live or was!="level" or arg not in run.GROWTH or d.pending<=0): return
	if a=="growth_view" and (not live or was!="stats"): return
	if a in ["skill_select","branch","skill_master","upgrade","passives"] and (not live or was!="skills"): return
	if a=="skills" and (not live or was not in ["","master","stats","bag"]): return
	if a in ["master_select","master_learn","master_book"]:
		if was!="master" or current not in nearby or not d.objects.has(current):return
		if d.objects[current].kind!="master" or not _in_reach(d.objects[current]):return
		if arg not in Run.Def.SKILLS:return
		if a!="master_select" and ui.master_id!=arg:return
	if a=="court_reforge":
		if not live or was!="forge" or current not in nearby or not d.objects.has(current): return
		if d.objects[current].kind!="forge" or not _in_reach(d.objects[current]): return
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
	if was=="skills" and a in ["bag","stats","map"] and pages.has(a):
		pages.resize(pages.find(a)+1)
		clear_actions()
		return
	var ok=false
	match a:
		"skills": _open_skills()
		"skill_master": _show_master()
		"passives": push("passives")
		"skill_select":
			if not run._skill(arg).is_empty(): _select_skill(arg)
		"branch":
			if arg in ["0","1","2"] and run._skill(ui.skill_id).get("branch",-1)<0:
				ui.skill_branch=int(arg)
		"upgrade": ok=_upgrade(cmd)
		"back","pause": back()
		"metrics":
			readings=metrics.report()
			push("metrics")
		"choose","settings","history","map","stats","help","bestiary": push(a)
		"field_note":
			if was=="bestiary":
				if run.d.layout.get("procession",0)==1:
					if ui.Forest.Enemies.Crimson.has("crimson_%02d"%int(arg)):ui.field_note=int(arg)
				else:ui.field_note=clampi(int(arg),1,24 if run.d.layout.get("ember_encounters",false) else ui.Forest.Book.MODELS.size()-1)
		"new":
			launch_seed=_forest_seed if _forest_seed>=0 else randi_range(1000,2147483646)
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
		"growth_view": push("growth_view")
		"level":
			ok=run.choose(arg)
			# The next bright tile moves after a choice. Never reuse stale hit boxes.
			ui.actions.clear()
			if ok and d.pending==0:
				back_level()
				if d.skill_points>0:
					var next := "点击「技能」加点" if pad.mobile else "按 %s 打开技能加点"%pad.key_title("skills")
					if d.skills.is_empty(): next = "向武功大师学招后可用"
					run.message += "    ·    %d 技能点，%s"%[d.skill_points,next]
		"hp","mp": ok=run.drink(a)
		"bag":
			selected=-1
			source="bag"
			push("bag")
		"use":
			if not live or was!="": return
			if run.disarmed() and Combat.HitReaction.locked(d.combat): return
			find_nearby()
			if player.in_water() and nearby.is_empty():return
			if combat.recover_weapon():
				_held_chest=""
				ok=true
				_invalidate_items()
			elif can_pick_up_current():
				# One press, one item. Leave movement and held attack inputs intact.
				ok=run.pickup(current)
				_invalidate_items()
			elif nearby.size()>1:
				nearby_page=0
				push("nearby")
			elif current!="": interact(current)
			elif combat.abyss and combat.abyss.use_mimic():
				_held_chest=""
				_invalidate_items()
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
			ok=run.unequip(item().slot, int(arg) if cmd.contains("/") and arg.is_valid_int() else -1)
		"sort":
			if was!="bag": return
			ok=run.sort_bag()
		"drink":
			if was!="bag" or source!="bag" or item().get("kind")!="potion": return
			ok=run.drink(item().id,selected)
		"source": source=arg; selected=0
		"portal": _use_portal()
		"pickup": ok=run.pickup(current)
		"wear":
			var it=d.objects[current].item
			if d.bag.size()>=Run.Def.BAG_SIZE and d.gear.has(it.slot): push("replace")
			else: ok=run.wear_drop(current)
		"replace":
			ok=run.wear_drop(current,true)
			if ok: back()
		"master_select":
			ui.master_select(arg)
			lesson.present(arg)
		"master_learn": ok=run.study(arg)
		"master_book":
			if cmd.get_slice("/",2)!=str(run.manual_count(arg)): return
			ok=run.buy_manual(arg)
			if ok: _open_skills(arg)
		"study": _book_preview(d.objects[current].item,current)
		"altar": ok=run.accept(current)
		"angel": ok=run.bless(current)
		"letter": ok=run.read_letter(current)
		"equip": ok=run.equip(selected)
		"learn": _book_preview(item())
		"discard": push("discard")
		"drop": ok=run.discard(selected)
		"court_reforge":
			ok=run.court_reforge(current)
			if ok:
				source="bag"
				selected=d.bag.size()-1
			ui.actions.clear()
		"forge": ok=run.forge(item())
		"refresh": ok=run.refresh(); selected=0
		"buy": ok=run.buy(selected)
		"sell": ok=run.sell(selected)
	if ok:
		if a in ["master_book","master_learn"]: lesson.paid(arg)
		if a in ["buy","sell"]: world.trade_completed(current)
		if a in ["pickup","wear","replace","altar","angel","letter","drop"]: back()
		if (was=="bag" and a!="move_slot") or a=="drop":
			selected=-1
			source="bag"
		elif a not in ["upgrade","master_book"]:
			selected=clampi(selected,0,maxi(0,list_items().size()-1))
		player.outfit(d.gear)
		find_nearby()
		save()
		sound.fx("pickup")
	if was in ["bag","skills"] or was!=page() or a in ["master_select","master_learn","master_book","refresh","buy","sell","forge","source","select","equip","learn","key","swap","paginate","field_note"]: ui.actions.clear()
	elif a in ["hp","mp"]:_invalidate_items()
	ui.queue_redraw()

func back_level():
	pages.pop_back()
	clear_actions()

func notify(msg):
	toast=msg
	lasting=2.5
	ui.queue_redraw()

# Camera recoil is transient. Physics continues to use the original stop clock.
const StrikeResponse=preload("res://scripts/combat/strike_response.gd")
var strike_impulse := Vector2.ZERO
var strike_age := 0.
var strike_duration := 0.
var _strike_peak := false
func _clear_strike():
	_strike_peak=false
	strike_duration=0.
	camera.h_offset=0.
	camera.v_offset=0.

func _kick(id:int, power:float):
	# Use the current orbit and facing, including the aerial and charged hits.
	var axis:=StrikeResponse.axis(camera.global_basis,player.face,id)
	var force:=power*1.62
	if id==5:force*=lerpf(.67,1.,combat.warrior.s.ratio)
	strike_impulse=axis*minf(force,camera.size*(.0085 if id in [4,5] else .0055))
	strike_duration=[0.,.078,.088,.086,.126,.162,.079][id]
	strike_age=0.
	_strike_peak=true
	_pulse(0.)

func _pulse(dt:float):
	if strike_duration<=0.:return
	if not live or not run.settings.shake or not pages.is_empty():
		_clear_strike()
		return
	strike_age+=dt
	# Give a contact its peak on the first drawn frame, including at 30 Hz.
	var f:=0. if _strike_peak and strike_age<strike_duration else minf(strike_age/strike_duration,1.)
	if dt>0.:_strike_peak=false
	var impulse:=strike_impulse*(-cos(2.15*PI*f)*(1.-f)*(1.-f))
	camera.h_offset=impulse.x
	camera.v_offset=impulse.y
	if f>=1.:_clear_strike()

func skill_cue(kind:String,pitch:float):
	sound.fx(kind,pitch)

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
	_strike_peak=true
	_pulse(0.)

func feedback(kind):
	if kind=="clash":
		sound.fx("deflect",.93)
		stop=maxf(stop,.065)
		if run.settings.shake:_kick(4,.067)
		return
	if kind=="blade_air" and combat.warrior:
		var id:int=combat.warrior.s.action
		sound.fx(kind,[1.,1.08,.94,1.42,.80,1.,1.18][id])
		return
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
			_kick(combat.warrior.s.action,combat.warrior.hit_shake)
	elif kind in ["hit","hurt","ult"]:
		stop=maxf(stop,.038 if kind=="hit" else .058)
		if run.settings.shake: shake=.09 if kind=="hit" else .14

func _process(dt):
	# Surface background errors on the game thread and retry in three seconds.
	if not run.poll_autosave() and live: timeout=maxf(timeout,9.)
	lesson.advance(self,dt)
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
		if page()=="master":
			lesson.notice=run.message
			lesson.notice_time=1.68
		else: notify(run.message)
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
	# Unlike meshes, native particles have their own clocks during a menu or hit stop.
	if live and is_instance_valid(combat) and combat.arts:
		combat.arts.fx.hold(not pages.is_empty() or stop>0.)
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
		if _advance_chest(dt) and not save(true): timeout=9.
		return
	var d=run.d
	var kills=d.kills
	var gold=d.gold
	var pending=d.pending
	var object_count=d.objects.size()
	var weapon_before=d.combat.get("dropped_weapon")
	var bridge_before=d.get("ember_drawbridge",false)
	var energy=d.energy
	danger=maxf(0,danger-dt)
	var v=pad.move()
	var sheet=run.tick(dt)
	var move_speed:float=sheet.speed*(.75 if combat.state.get("web",0.)>0. else 1.)
	if combat.abyss:move_speed*=combat.abyss.speed_scale()
	var halted:bool=combat.procession and combat.rules.controlled("stun")
	var rooted:bool=combat.procession and (halted or combat.rules.controlled("bind"))
	if rooted:
		move_speed=0.
		v=Vector3.ZERO
	elif combat.procession and combat.rules.in_channel():move_speed*=.8
	# Stage edges only on live simulation steps. Hit stop preserves the chord.
	var locked:bool=Combat.HitReaction.locked(combat.state) or player.in_water() or combat.state.dash>0.
	if pad.wants_roll(dt):
		if rooted or locked or (combat.procession and combat.rules.controlled("roll")):
			pad.clear_roll()
		elif combat.arts and combat.arts.id:
			# Keep aging the existing short buffer. A live cast cannot be cut.
			pad.presses.erase("roll")
		else:
			pad.presses.roll=true
	pad.stage_jump(dt,rooted or locked,combat.warrior!=null and combat.warrior.s.landing>0.)
	var slots:Array[int]=pad.skill_slots()
	var slot:int=slots.front() if not halted and not slots.is_empty() else -1
	var ult:bool=pad.presses.has("ult") and not halted
	if combat.arts:combat.arts.track_buttons(pad,halted,rooted or locked)
	if combat.warrior and not locked and not halted:
		combat.warrior.stage_chord(pad,ult or slot>=0)
	var casting:=not halted and bool(combat.prepare_skill(dt,slot,ult,v,pad.presses.has("attack"),pad.presses.has("roll"),slots))
	var driver=combat.warrior if combat.warrior!=null else player
	if not casting:
		if driver.drive(dt,pad,move_speed,run.double_jump(),combat.state.dash<=0. and not rooted):
			pad.clear_jump()
			pad.clear_roll()
			sound.fx("roll")
		elif player.jumped_this_step:
			if pad.jump_attack and combat.warrior:combat.warrior.pressed=true
			pad.clear_jump()
			pad.clear_roll()
	elif combat.arts.t<=0.:
		if pad.presses.has("jump"):combat.arts.jump_with_cast(dt,run.double_jump())
		pad.clear_jump()
		pad.clear_roll()
	d.roll_cd=player.roll_cooldown
	var prev_hp=d.hp
	world.tick(dt,player)
	if d.hp<prev_hp:
		if combat.arts:combat.arts.clear()
		combat.state.cause="lava" if world.is_ember() else "fall"
		feedback("hurt")
	d.pos=player.position
	d.face=player.face
	if d.hp>0:
		var down=(pad.active("attack") and not pad.jump_attack) or (not combat.warrior and pad.presses.has("attack"))
		combat.tick(dt,down and not halted,slot,ult)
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
	if bridge_before!=d.get("ember_drawbridge",false) or timeout>=12 or kills!=d.kills or gold!=d.gold or pending!=d.pending or object_count!=d.objects.size() or weapon_before!=d.combat.get("dropped_weapon"):
		if not save(true): timeout=9.

# Use the existing, covered 3D viewport once. A temporary lens and light
# keep the selection camera, title environment and saved character untouched.
var _resume_pass:Node3D
func _prime_resume():
	if DisplayServer.get_name()=="headless" or "--continue" in OS.get_cmdline_user_args():return
	_resume_pass=Node3D.new()
	viewport.add_child(_resume_pass)
	arena.hide()
	_sun.hide()
	var lens:=Camera3D.new()
	lens.environment=Environment.new()
	lens.environment.fog_enabled=true
	lens.environment.fog_mode=Environment.FOG_MODE_DEPTH
	lens.position.z=ALPINE_DISTANCE
	lens.fov=15.
	_resume_pass.add_child(lens)
	lens.make_current()
	var high:=EnvironmentQuality.read(run.settings)==EnvironmentQuality.HIGH
	var sun:=DirectionalLight3D.new()
	sun.rotation=_sun.rotation
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance=48.+ALPINE_DISTANCE-BASIN_DISTANCE
	sun.shadow_enabled=high
	_resume_pass.add_child(sun)
	if high and not pad.mobile:viewport.msaa_3d=Viewport.MSAA_2X
	preload("res://forest_skills/prime.gd").woodland(_resume_pass)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	_end_resume_pass()

func _end_resume_pass():
	if not _resume_pass:return
	camera.make_current()
	_resume_pass.free()
	_resume_pass=null
	arena.show()
	_sun.show()
	viewport.msaa_3d=Viewport.MSAA_DISABLED

## Warm up shared prop and spark effects behind the opaque title panel.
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
	sample.begin()
	sample.burst(Vector3.UP,Color.WHITE,3)
	sample.end(1./60.)
	await RenderingServer.frame_post_draw
	if is_instance_valid(warm): warm.queue_free()

# First forest draw only. The title lacks the gameplay fog and water mirror.
# Prime the health quad, the skill stroke and the instanced needle tips with
# their real vertex formats. No actors, simulation ticks or readbacks.
func _warm_forest_passes():
	const Pine=preload("res://scripts/environment/tree_instance.gd")
	var warm:=Node3D.new()
	warm.name="ForestPrewarm"
	arena.add_child(warm)
	preload("res://forest_skills/prime.gd").prepare(warm,combat)
	var sprigs:=Pine.sprigs(Pine.COUNTS[0])
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*.00001
	var health:=ShaderMaterial.new()
	health.shader=preload("res://forest_skills/health.gdshader")
	# Sample the lamp and each side beyond its 6.4 m reach at subpixel size.
	for distance in [0.,7.,-7.]:
		var strip:=MeshInstance3D.new()
		strip.mesh=quad
		strip.material_override=health
		strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		warm.add_child(strip)
		strip.global_position=player.global_position+Vector3.UP+Vector3.RIGHT*distance
		var ink:=preload("res://forest_skills/ink.gd").new()
		strip.add_child(ink)
		ink.begin_frame()
		ink.tri(Vector3.ZERO,Vector3.RIGHT*.001,Vector3.UP*.001,Color.TRANSPARENT)
		ink.finish_frame()
		var tips:=MultiMeshInstance3D.new()
		tips.multimesh=sprigs
		tips.material_override=world._landscape.trees.sprig_material
		tips.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tips.scale=Vector3.ONE*.0001
		strip.add_child(tips)
	await RenderingServer.frame_post_draw
	if is_instance_valid(warm):warm.queue_free()
