extends SceneTree
## Godot --headless --fixed-fps 60 -s tests/forest_ui_test.gd
## A private empty map lets us test the UI without simulating a fight or
## exposing an unexplored tile. The game uses these same drawing functions.
const Music=preload("res://scripts/music.gd")
const Forest=preload("res://scripts/ui/forest.gd")
const Book=Forest.Book
var checks:=0
var failures:=0

class Fixture extends Node:
	const Texts=preload("res://i18n/zh_cn.gd")
	const Run=preload("res://scripts/run/run.gd")
	const ROLL_COOLDOWN=.9
	var run=Run.new("user://tests/forest_ui_%d"%Time.get_ticks_usec())
	var pad=preload("res://scripts/controls.gd").new()
	var ui_font=preload("res://assets/font/Vigil.ttf")
	var player=self
	const CHEST_HOLD_SECONDS=1.3
	var combat=self
	var arts
	var dropped_weapon
	func can_recover_weapon(): return false
	var danger=0.
	var current=""
	var nearby=[]
	var sprinting=false
	var roll_cooldown=0.
	var lasting=0.
	var panel=""
	func page(): return panel
	func in_water(): return false

class Probe extends "res://scripts/ui/hud.gd":
	var labels:=[]
	var clipped:=[]
	func _draw():
		labels.clear()
		super()
	func tx(x,y,text,sz=20,color=PAPER,width=-1,center=false):
		labels.append(str(text))
		if app.page()=="bestiary" and width>0 and font.get_string_size(str(text),0,-1,sz).x>width:
			clipped.append(text)
		super(x,y,text,sz,color,width,center)
	func shows(value:String)->bool:
		for label in labels:
			if value in label: return true
		return false

func check(valid:bool,label:String):
	checks+=1
	if not valid:
		failures+=1
		push_error(label)

func _initialize(): verify.call_deferred()

func redraw(h,panel=""):
	h.app.panel=panel
	if panel=="": h.refresh_play()
	else: h.queue_redraw()
	await process_frame
	await process_frame

func verify():
	var fixture=Fixture.new()
	root.add_child(fixture)
	fixture.pad.bind({})
	fixture.run.new_game(354)
	var h=Probe.new()
	h.app=fixture
	fixture.add_child(h)
	h.size=Vector2(1280,720)
	var d=fixture.run.d
	var target=Vector3(-50,0,50)
	d.layout={"open_field":true,"spawn":Vector3.ZERO,"boss":target,"tiles":[
		{"id":0,"pos":Vector3.ZERO,"kind":"entry","size":Vector2(8,8)},
		{"id":1,"pos":target,"kind":"boss","size":Vector2(8,8)}]}
	d.objects={"portal":{"pos":target+Vector3.BACK*3.4,"kind":"portal","used":false}}
	d.seen={0:true}
	d.combat={"poison":0,"web":0.,"mark":0.}
	await redraw(h)
	check(h.shows("鹿神祭场") and not h.shows("传送门"),"first objective")
	check(Forest.destination(d)==target and h.map_xy(target).normalized().is_equal_approx(Vector2.UP),"bearing matches controls")
	check(h.pick(Vector2(1180,80))=="map","minimap still opens full map")
	var mesh=h._charts[0].mesh
	await redraw(h,"map")
	check(h.shows("红色鹿角") and h.shows("71 米") and d.seen.size()==1,"unexplored goal and distance")
	for mobile in [false,true]:
		fixture.pad.mobile=mobile
		h.queue_redraw()
		await redraw(h)
		check(not h.shows("右键转视角") and not h.shows("同向双击") and not h.shows("同向连推"),"no movement hints in play")
		check(not h.shows("Esc") and h.shows("暂停")==mobile,"only touch play needs a pause button")
		var corner=Vector2(h.size.x-h.margin-225,40)
		check(h.pick(corner)==("pause" if mobile else ""),"top corner reserved for touch pause")
		var retired:=Rect2(h.size.x-h.margin-268,73 if mobile else 20,91,100)
		check(not h.shows("属性"),"no floating hero attributes label")
		for button in h.actions:
			check(not retired.intersects(button[0]),"former portrait area clear of "+button[1])
		d.skill_points=2
		fixture.roll_cooldown=.4
		await redraw(h)
		check(h.shows("技能") and h.shows("· 2"),"skill points remain visible during roll recovery")
		d.skill_points=0
		fixture.roll_cooldown=0.
		await redraw(h,"help")
		check(h.shows("怪物图鉴") and h.shows("鸦印"),"guide and statuses")
		await redraw(h,"pause")
		check(h.shows("怪物图鉴"),"pause shortcut")
		for i in range(1,Book.MODELS.size()):
			h.field_note=i
			await redraw(h,"bestiary")
			check(h.actions.size()==Book.MODELS.size() and h.shows(Book.NAMES[i]),"roster %d"%i)
			for button in h.actions:
				check(h.pick(button[0].get_center())==button[1],"field note button "+button[1])
			for id in Book.actions(i):
				var counter:String=Forest.NIGHTMARE_COUNTERS.get(id,fixture.Texts.COUNTERS[id])
				check(h.shows(Book.ROWS[id][0]) and h.shows(counter),"skill %d"%id)
	d.nightmare=true
	d.layout.guardians={"stone_giant":"rock"}
	for i in range(1,Book.MODELS.size()):
		h.field_note=i
		await redraw(h,"bestiary")
	h.field_note=15
	await redraw(h,"bestiary")
	check(h.shows("生命 1150") and h.shows("护甲 26") and h.shows("70%") and h.shows("35%") and h.shows("15%") and h.shows("交叉"),"nightmare guide")
	d.defeated.rock=true
	await redraw(h,"bestiary")
	check(h.shows("护甲 20"),"guide reflects broken stone blessing")
	d.layout.erase("guardians")
	d.defeated.erase("rock")
	check(h.clipped.is_empty(),"guide clipped "+str(h.clipped))
	d.combat={"poison":3,"web":1.8,"mark":3.}
	await redraw(h)
	check(h.shows("剩余 3 次") and h.shows("翻滚挣脱") and h.shows("离开原地"),"three status cues")
	d.combat.poison=2
	d.combat.web=0.
	d.combat.mark=1.33
	await redraw(h)
	check(h.shows("剩余 2 次") and not h.shows("黏网") and h.shows("1.4 秒"),"stationary countdown")
	d.combat={"poison":0,"web":0.,"mark":0.}
	d.locked=true
	d.flawless=true
	d.pos=target
	var boss={"mode":"phase","phase":1,"hp":390.,"max_hp":390.,"skill":0,"time":.9}
	d.enemies={"morgas":boss}
	await redraw(h)
	check(h.shows("莫尔加斯") and h.shows("无伤") and h.shows("鹿铃") and not h.shows("林毒"),"arena entry")
	for id in range(33,39):
		boss.phase=1+floori((id-33)/2.)
		boss.mode="wind"
		boss.skill=id
		boss.time=.79
		boss.hp=390.-(boss.phase-1)*150.
		await redraw(h)
		check(h.shows(Book.ROWS[id][0]) and h.shows("起手 0.8 秒") and h.shows(fixture.Texts.PHASES[boss.phase]),"windup %d"%id)
		boss.mode="act"
		await redraw(h)
		check(h.shows("出招") and not h.shows("起手"),"release %d"%id)
	var cast={"uid":1,"id":35,"wind":1.,"t":1.62,"flight":1.35,"done":false}
	boss.cast=cast.uid
	boss.skill=35
	boss.mode="recover"
	d.combat.casts=[cast]
	await redraw(h)
	check(h.shows("等根浪到脚边再跳") and not h.shows("收招中"),"wave during recovery")
	boss.mode="act"
	cast.id=37
	boss.skill=37
	await redraw(h)
	check(h.shows("第二击 0.5 秒"),"double sweep")
	cast.id=38
	boss.skill=38
	cast.flight=.55
	await redraw(h)
	check(h.shows("折返 1.2 秒"),"spectral charge delay")
	cast.t=2.9
	boss.time=.62
	await redraw(h)
	check(h.shows("攻击终点的真身"),"spectral return")
	d.flawless=false
	boss.mode="recover"
	cast.done=true
	boss.hp=89.3
	await redraw(h)
	check(h.shows("收招中") and h.shows("90 / 390") and h.shows("已受伤"),"boss health and recovery")
	d.boss_dead=true
	d.locked=false
	await redraw(h)
	check(h.shows("传送门") and not h.shows("莫尔加斯") and Forest.destination(d)==d.objects.portal.pos,"portal transition")
	check(mesh==h._charts[0].mesh,"HUD updates reuse terrain")
	for i in range(1,Book.MODELS.size()):
		check(Forest.cause_name(Book.MODELS[i])==Book.NAMES[i],"death source %d"%i)
	check(Forest.cause_name("poison")=="林毒","poison death source")
	fixture.free()
	await verify_audio()
	print("Forest UI and audio checks=",checks," failures=",failures)
	quit(int(failures>0))

func verify_audio():
	var sound=Music.new()
	root.add_child(sound)
	if not sound.cue_thread.is_started() and sound.cues.is_empty():
		check(sound.cue_thread.start(Music._make_cues)==OK,"start synthesis")
	sound._finish_cues()
	var bank=sound.cues
	check(bank.size()==61,"56 warnings, spiderling and four bells")
	for id in range(1,Forest.Skills.size()):
		var sample:AudioStreamWAV=bank["wind/%d"%id]
		var data:=sample.data
		var level:=0.
		for byte in range(0,data.size(),16): level+=pow(data.decode_s16(byte),2)
		var rms:=sqrt(level*16/data.size())
		check(sample.get_length()<=Forest.Skills[id].wind and rms>900. and rms<6600.,"warning %d"%id)
	for id in [4,19,22,34]:
		var sample:AudioStreamWAV=bank["wind/%d"%id]
		var gap=roundi((Music.NOTES[id][2]+Music.NOTES[id][3])*.5*Music.RATE)
		var second=roundi(Music.NOTES[id][3]*Music.RATE)
		check(sample.data.decode_s16(gap*2)==0 and sample.data.decode_s16((second+85)*2)!=0,"two clear pulses %d"%id)
	check(bank["bell/1"].data!=bank["bell/2"].data and bank["bell/2"].data!=bank["bell/3"].data,"distinct bells")
	for voice in sound.cue_voices:
		voice.stream=bank["bell/1"]
		voice.play()
	sound.pause_cues(true)
	for voice in sound.cue_voices: check(voice.stream_paused,"pause warning")
	sound.reset_cues()
	check(not sound.cues_paused,"clear warnings")
	# The mixer drains in wall time even with --fixed-fps.
	var until:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<until:
		OS.delay_msec(8)
		await process_frame
	sound.free()
