extends "res://tests/ember_reel.gd"
## Disposable close-up shots. Same attacks and equipment functions as gameplay.
## Only staging, labels, skill loadout, target health and decision pauses are fixtures.
const Icons=preload("res://scripts/ui/bag_icons.gd")
var heading:Label
var subtitle:Label
var badge:TextureRect
var last_cut:=0
var active:Dictionary
func tag():
	var layer:=CanvasLayer.new()
	layer.layer=100
	root.add_child(layer)
	var bg=ColorRect.new()
	bg.position=Vector2(25,139)
	bg.size=Vector2(380,83)
	bg.color=Color("121724f0")
	layer.add_child(bg)
	var edge=ColorRect.new()
	edge.color=Color("f3b561")
	edge.position=bg.position
	edge.size=Vector2(3,83)
	layer.add_child(edge)
	badge=TextureRect.new()
	badge.size=Vector2(60,60)
	badge.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	badge.position=Vector2(38,149)
	layer.add_child(badge)
	heading=Label.new()
	subtitle=Label.new()
	for title in [heading,subtitle]:
		title.add_theme_font_override("font",app.ui.font)
		title.add_theme_font_size_override("font_size",21 if title==heading else 16)
		title.modulate=Color("ffd087") if title==heading else Color("e1e6ee")
		title.position=Vector2(110,147 if title==heading else 183)
		layer.add_child(title)

func gear(id:String,white:=false):
	var it=app.run.make_gear(id,3)
	it.affixes.clear()
	if id=="phoenix_sword":it.white=white
	app.run.wear_drop(app.run.drop(it,app.player.position))
	app.player.outfit(d.gear)

func prepare(e:Dictionary,offset:Vector3,id:String,title:String,detail:String,white:=false):
	gear(id,white)
	active=e
	c.warrior.cancel()
	c.warrior.ignore_hold=false
	app.stop=0.
	app.player.velocity=Vector3.ZERO
	e.hp=640.
	e.max_hp=640.
	e.wait=90.
	e.mode="recover"
	# Find a strip with level ground on both sides of the target so the
	# fourth step is not interrupted by a drop off a ledge.
	var best:=-INF
	var loc:Vector3=e.home
	var axis:Vector3=offset.normalized()
	for ax in range(-4,5):
		for az in range(-4,5):
			var center:Vector3=c.rules.ground(e.home+Vector3(ax,0,az))
			if not kiln.dry(center):continue
			for k in range(8):
				var dir:=Vector3.LEFT.rotated(Vector3.UP,k*PI*.25)
				var score:float=dir.dot(Vector3(-.95,0,-.31))-.1*(ax*ax+az*az)
				if score<=best:continue
				var good:=true
				for t in [-2.5,-1.5,-.5,.62,1.,1.46,2.,3.]:
					var p:Vector3=c.rules.ground(center+dir*t)
					if not is_equal_approx(p.y,center.y) or not kiln.dry(p) or not kiln.sight(center,p):good=false;break
				if good:
					best=score
					loc=center
					axis=dir
	e.home=loc
	e.pos=e.home
	offset=axis*offset.length()
	app.player.position=c.rules.ground(e.home+offset)+Vector3.UP*.015
	app.player.velocity=Vector3.ZERO

	badge.texture=Icons.icon(id)
	heading.text=title
	subtitle.text=detail
	await scene(e,offset,.55)
	app.toast=""
	app.run.message=""
	d.hp=app.run.stats().hp
	await record(25)

func tap(cmd:String):
	pad.touch(1,cmd,Vector2.ZERO)
	pad.release(1)

func record(steps:int,combo:=false,air:=false):
	var s:Dictionary=c.warrior.s
	var queued:=-1
	var jumped:=false
	var best:=0
	var volleys:=0
	var severed:=false
	var ward:=false
	for j in steps:
		if combo:
			if j==0:tap("attack")
			if s.action in [1,2,3] and s.phase>=.57 and queued!=s.serial:
				queued=s.serial
				tap("attack")
			if air and s.chase>0. and s.chase<.27 and not jumped:
				jumped=true
				tap("jump")
			elif air and jumped and not app.player.is_on_floor() and s.action==0 and not s.used:tap("attack")
		app._physics_process(1./60.)
		if s.action!=last_cut:
			last_cut=s.action
			print("CUT ",last_cut," hp=",active.hp," chase=",s.chase," dist=",app.player.position.distance_to(active.pos))

		best=maxi(best,d.gear.weapon.get("plumes",0))
		if c.state.has("ember_volley"):volleys=maxi(volleys,c.state.ember_volley[0].shots.size())
		if c.state.has("chain_cut"):severed=true
		if app.run.Traits.barrier(d)>0.:ward=true
		if j%2:continue
		app.ui.refresh_play()
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out.path_join("%05d.jpg"%recorded),.966)!=OK:quit(1)
		recorded+=1
	print("FRAME ",recorded," ",active.kind," ",d.gear.weapon.id," hp ",active.hp," plumes ",best," volleys ",volleys," chain ",severed," barrier ",ward)
	if combo and not air:check(volleys==3,"phoenix fire")
	if air:check(severed,"chain echo")
	if steps==95:check(volleys==1,"flying sword")
func verify():
	if not graphics or out.is_empty() or not DirAccess.dir_exists_absolute(out) or not DirAccess.get_files_at(out).is_empty():
		quit(1)
		return
	DisplayServer.window_set_input_event_callback(Callable())
	await boot()
	pad=app.pad
	tag()
	gear("whale_plate")
	gear("maw_helm")
	gear("forge_gloves")
	gear("boots")
	d.gold=240
	app.run.study("wave")
	d.energy=99
	await prepare(d.enemies.kiln_06,Vector3(1.52,0,.02),"chain_blade","断锁重剑   /   吞火面甲","挑飞后接空中风火轮，满怒获得护盾")
	await record(192,true,true)
	await prepare(d.enemies.kiln_05,Vector3(1.7,0,-1.3),"return_sword","回锋剑   /   开炉护手","剑气斩接普攻，飞剑折返后蓄力重击")
	tap("s1")
	await record(63)
	tap("attack")
	await record(95)
	pad.touch(1,"attack",Vector2.ZERO)
	await record(78)
	pad.release(1)
	await record(60)
	await prepare(d.enemies.kiln_04,Vector3(1.57,0,.03),"phoenix_sword","烬翎剑   /   三羽归炉","前三段各点亮一羽，第四段放出火羽")
	await record(147,true)
	await prepare(d.enemies.kiln_14,Vector3(1.47,0,-.47),"phoenix_sword","烬翎剑   /   白焰","限时斩断三根尾羽后获胜，解锁外观",true)
	await record(146,true)
	print("REEL frames=",recorded," checks=",checks," failures=",failed)
	app.sound.stop_all()
	await frames(8)
	app.free()
	await frames()
	quit(int(failed>0))
