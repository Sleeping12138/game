extends SceneTree
## Run with --fixed-fps 60. AZURE_SHOTS optionally names a local screenshot folder.
## Dispatch real key and touch events through the live HUD and inspect its drawn labels.
const Main := preload("res://scenes/main.tscn")
const Forest := preload("res://scripts/ui/forest.gd")
var temp := DirAccess.create_temp("dusk_azure_chart")
var graphics := DisplayServer.get_name()!="headless"
var app
var checks := 0
var failed := 0

class Probe extends "res://scripts/ui/hud.gd":
	var labels:=PackedStringArray()
	func _draw():
		labels.clear()
		super()
	func tx(x,y,text,sz=20,color=PAPER,width=-1,center=false):
		labels.append(str(text))
		super(x,y,text,sz,color,width,center)
	func shows(s:String)->bool:
		return s in " ".join(labels)

func _initialize():
	verify.call_deferred()

func _process(dt:float)->bool:
	if graphics and not DisplayServer.window_can_draw():RenderingServer.force_draw(false,dt)
	return false

func check(ok:bool,description:String):
	checks+=1
	if not ok:
		failed+=1
		push_error(description)

func frames(n:=3):
	for i in n: await process_frame

func shot(name:String):
	var dir:=OS.get_environment("AZURE_SHOTS")
	if not graphics or dir.is_empty():return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK,"capture "+name)

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.pressed=down
		root.push_input(e,true)
	await frames()

func touch(command:String):
	var target:=Rect2()
	for pair in app.ui.actions:
		if pair[1]==command: target=pair[0]
	check(target.size.x>=48. and target.size.y>=48. and Rect2(Vector2.ZERO,app.ui.size).encloses(target),"touch bounds "+command)
	if target.has_area():
		for down in [true,false]:
			var e:=InputEventScreenTouch.new()
			e.pressed=down
			e.position=target.get_center()
			root.push_input(e,true)
	await frames()

func verify():
	if graphics: DisplayServer.window_set_input_event_callback(Callable())
	app=Main.instantiate()
	app.test_mode=true
	app.save_folder=temp.get_current_dir()
	root.add_child(app)
	await frames()
	app.ui.free()
	var h:=Probe.new()
	app.ui=h
	h.app=app
	app.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	app.start_azure(354)
	app.lasting=0.
	await frames(6)
	var d:Dictionary=app.run.d
	check(app.live and d.floor==2 and app.page()=="" and d.enemies.is_empty(),"azure fixture")
	check(Forest.destination(d)==d.layout.boss,"crystal landmark")
	check(h.shows("晶心") and h.shows("幽蓝晶窟") and h.shows("地下二层"),"HUD captions")
	check(not h.shows("祝福") and not h.shows("祭场"),"no old objective on second floor")
	for c in "幽蓝晶窟洞底高台浅滩深潭晶心已抵达":
		check(h.font.has_char(c.unicode_at(0)),"bundled font contains "+c)
	await shot("azure-hud-desktop")
	var seen:Dictionary=d.seen.duplicate()
	var known:=h._terrain.explored as int
	check(known>0 and known<100 and h.shows("探索 %d%%"%known),"initial fog and HUD progress")
	var visible:=0
	for site in d.objects.values():
		if app.world.visible_at(site.pos): visible+=1
	check(visible<d.objects.size() and h._charts[0].icons.size()==visible,"hidden sites stay hidden")
	var mini=h._charts[0].mesh
	await key(KEY_M)
	check(app.page()=="map" and d.seen==seen,"map opens without exploring")
	check(h.shows("晶心") and h.shows("幽蓝晶窟") and not h.shows("鹿神"),"map captions")
	for label in h.CAVERN_LABEL:check(h.shows(label),"legend "+label)
	check(h._charts[1].mesh==mini and h._charts[1].explored==known,"full and mini maps share revealed terrain")
	check(h.actions.size()==1 and h.actions[0][1]=="back","no HUD input through map")
	await shot("azure-map-desktop")
	await key(KEY_M)
	check(app.page()=="","M closes map")
	await key(KEY_ESCAPE)
	check(app.page()=="pause" and h.shows("地下二层"),"pause shows actual floor")
	app.action("help")
	await frames()
	check(h.shows("晶心") and not h.shows("鹿神"),"help describes terrain")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	check(app.page()=="","help and pause each close once")
	app.pad.mobile=true
	if graphics:root.size=Vector2i(1728,800)
	h.refresh_insets()
	await frames(5)
	await shot("azure-hud-touch")
	await touch("map")
	check(app.page()=="map" and d.seen==seen,"touch opens map")
	await shot("azure-map-touch")
	await touch("back")
	check(app.page()=="","touch returns")
	app.player.position=d.layout.boss
	app.player.velocity=Vector3.ZERO
	app.follow(0,true)
	await frames(8)
	check(h.shows("已抵达") and not d.locked and not d.boss_dead,"landmark reached without a battle")
	check(h._terrain.explored>known and h._charts[0].mesh!=mini,"new terrain and updated exploration")
	check(Forest.distance_text(d,3.)=="已抵达" and Forest.distance_text(d,3.1)!="已抵达","landmark radius")
	await shot("azure-goal-touch")
	# Visit one open cell of each still-hidden parcel in a private session.
	# Only World.tick reveals the map. Never write to seen or to the UI survey.
	for tile in d.layout.tiles:
		if tile.edge_only or d.seen.has(tile.id):continue
		for j in range(11,89):
			if j%10 in [0,9] or tile.rock[j]==255 or tile.depth[j]>0.:continue
			app.player.position=tile.pos+Vector3(j%10-4.5,tile.ground[j],floori(j/10.)-4.5)
			app.world.tick(.4,app.player)
			break
	app.player.position=d.layout.spawn
	app.world.tick(.4,app.player)
	app.follow(0,true)
	await frames(4)
	await touch("map")
	check(h._terrain.explored==100 and h.shows("100%"),"rock-only border not required for exploration")
	for tint in h.CAVERN_INK:check(tint in h._terrain.colors,"chart contains "+str(tint))
	var kinds:=[]
	for icon in h._charts[1].icons:kinds.append(icon[2])
	for id in ["master","shop","forge","chest"]:check(id in kinds,"revealed "+id)
	await shot("azure-map-visible-touch")
	await touch("back")
	app.pad.mobile=false
	if graphics:root.size=Vector2i(1280,720)
	h.refresh_insets()
	await frames(5)
	await key(KEY_M)
	check(h.shows("100%") and app.page()=="map","desktop retains exploration after resize")
	await shot("azure-map-visible-desktop")
	app.set_physics_process(false)
	app.sound.stop_all()
	if graphics:
		var end:=Time.get_ticks_msec()+380
		while Time.get_ticks_msec()<end: await process_frame
	app.free()
	await frames(1)
	print("Azure map checks=",checks," failures=",failed)
	quit(int(failed>0))
