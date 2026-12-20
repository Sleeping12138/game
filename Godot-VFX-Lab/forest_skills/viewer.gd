extends Node3D
const Book=preload("res://forest_skills/book.gd")
const Theatre=preload("res://forest_skills/theatre.gd")
const PALE="f3eedb"
const MUTED="a0b6b6"
const GOLD="efc77d"
const JADE="92ead3"
const GLASS="101e25ef"
const SPEEDS=[.25,.5,1.,2.]
var stage=Theatre.new()
var font:=SystemFont.new()
var hud:=Control.new()
var species:Array[Button]=[]
var skills:Array[Button]=[]
var range_label:Label
var timer:Label
var readout:Label
var title:Label
var hint:Label
var pause_button:Button
var speed_button:Button
var mode_button:Button
var back_button:Button
var quality_button:Button
var distance_button:Button
var scrub:=HSlider.new()
var variant:Button
var time:=0.
var paused:=false
var dragging:=false
var resume:=false
var step:=2
var cycle:=false
var idx:=38
var duration:=0.
var frozen:=false
var canvas:Control

func _ready():
	get_window().title="幽暗森林   /   15 种怪物 · 38 招"
	font.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC","Droid Sans Fallback"])
	stage.quality=0 if OS.has_feature("mobile") else 2
	stage.ui=true
	add_child(stage)
	var layer:=CanvasLayer.new()
	add_child(layer)
	canvas=Control.new()
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	layer.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(hud)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud.size=Vector2(1440,900)
	_build()
	canvas.resized.connect(_fit)
	_fit()
	_choose(idx)
	if "--forest-ui" in OS.get_cmdline_user_args(): _smoke()

func _fit():
	var ratio:=minf(canvas.size.x/1440.,canvas.size.y/900.)
	hud.position=(canvas.size-hud.size*ratio)*.5
	hud.scale=Vector2.ONE*ratio

func _style(c:String,r:int=8)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(c)
	s.set_corner_radius_all(r)
	if r==3:
		s.content_margin_top=3
		s.content_margin_bottom=3
	return s

func _panel(x:int,y:int,w:int,h:int,c:String,r:int=12):
	var p:=Panel.new()
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.add_theme_stylebox_override("panel",_style(c,r))
	hud.add_child(p)
	return p

func _text(x:int,y:int,w:int,h:int,value:String,col:String,fs:int)->Label:
	var l:=Label.new()
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.text=value
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",fs)
	l.add_theme_color_override("font_color",Color(col))
	hud.add_child(l)
	return l

func _select_color(b:Button,on:bool):
	b.add_theme_stylebox_override("normal",_style("26594f" if on else "1b3139"))
	b.add_theme_color_override("font_color",Color(JADE if on else PALE))

func _btn(x:int,y:int,w:int,h:int,value:String,click:Callable,fs:int=18)->Button:
	var b:=Button.new()
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.text=value
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",fs)
	b.add_theme_stylebox_override("hover",_style("38635e"))
	b.add_theme_stylebox_override("pressed",_style("47756c"))
	b.add_theme_color_override("font_hover_color",Color("ffffff"))
	b.pressed.connect(click)
	_select_color(b,false)
	hud.add_child(b)
	return b

func _build():
	_panel(20,20,268,860,GLASS)
	_text(42,35,220,42,"幽暗森林",PALE,30)
	_text(42,81,229,27,"怪物技能     /     15 种   38 招",GOLD,16)
	var y:=117
	for i in range(1,16):
		if i in [1,11,15]:
			_text(43,y,212,26,"普通怪物" if i==1 else ("精英怪物" if i==11 else "首领  ·  三阶段"),MUTED,15)
			y+=31
		var b:=_btn(33,y,242,38,"   %02d      %s"%[i,Book.NAMES[i]],_choose.bind(Book.FIRST[i]),17)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		species.append(b)
		y+=43
	_panel(306,20,1114,109,GLASS)
	title=_text(328,32,341,33,"",PALE,22)
	range_label=_text(735,34,230,29,"",GOLD,17)
	back_button=_btn(970,31,124,34,"",_environment,16)
	quality_button=_btn(1102,31,101,34,"",_quality,16)
	distance_button=_btn(1211,31,102,34,"",_distance,16)
	_btn(1321,31,80,34,"隐藏",_hide,16)
	for i in 6:
		skills.append(_btn(328+i*180,75,171,41,"",_switch.bind(i),18))
	variant=_btn(1205,141,196,43,"",_alternate,17)
	_panel(306,751,1114,129,GLASS)
	hint=_text(328,763,630,32,"",PALE,19)
	readout=_text(980,764,175,32,"",JADE,18)
	timer=_text(1191,764,206,32,"",GOLD,18)
	timer.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	scrub.position=Vector2(326,799)
	scrub.size=Vector2(1074,23)
	scrub.focus_mode=Control.FOCUS_NONE
	scrub.step=.001
	scrub.add_theme_stylebox_override("slider",_style("34515a",3))
	scrub.add_theme_stylebox_override("grabber_area",_style("e9be74",3))
	scrub.add_theme_stylebox_override("grabber_area_highlight",_style("ffdc93",3))
	scrub.drag_started.connect(_begin_seek)
	scrub.drag_ended.connect(_end_seek)
	scrub.value_changed.connect(_seek)
	hud.add_child(scrub)
	_btn(326,827,88,38,"上一招",_move.bind(-1),17)
	pause_button=_btn(422,827,88,38,"暂停",_pause,17)
	_btn(518,827,88,38,"下一招",_move.bind(1),17)
	_btn(614,827,84,38,"重播",_restart,17)
	speed_button=_btn(706,827,88,38,"1×",_speed,17)
	mode_button=_btn(802,827,116,38,"单招循环",_cycle,17)
	_text(950,827,457,38,"拖动旋转    滚轮缩放    空格暂停    Tab 隐藏界面",MUTED,16)

func _choose(next:int):
	idx=wrapi(next,1,39)
	stage.select(idx)
	var s:int=Book.species(idx)
	for i in 15: _select_color(species[i],s==i+1)
	for j in 6:
		var k:int=Book.FIRST[s]+j
		var b:=skills[j]
		b.visible=k<Book.FIRST[s+1]
		if b.visible:
			b.text="%02d    %s"%[k,Book.ROWS[k][0]]
			_select_color(b,k==idx)
	title.text=Book.NAMES[s]+"   ·   "+Book.ROWS[idx][0]
	range_label.text=("奔角 1.10 s   折返 1.20 s" if idx==38 else "前摇   %.2f s"%Book.ROWS[idx][1])
	hint.text=Book.ROWS[idx][7]
	duration=stage.demo.spec.duration
	scrub.max_value=duration
	_modes()
	_restart()

func _alternate():
	if not variant.visible: return
	stage.demo.alternate=not stage.demo.alternate
	_restart()

func _modes():
	variant.visible=stage.demo.ALTERNATE.has(idx)
	if variant.visible:
		variant.text="还原演示  V" if stage.demo.alternate else stage.demo.ALTERNATE[idx]+"  V"
		_select_color(variant,stage.demo.alternate)
	back_button.text=["深灰背景","林间空地","明亮背景"][stage.mode]
	quality_button.text=["低画质","中画质","高画质"][stage.quality]
	distance_button.text="近景" if stage.game_view else "游戏距离"
	mode_button.text="顺序播放" if cycle else "单招循环"
	pause_button.text="播放" if paused else "暂停"
	speed_button.text=str(SPEEDS[step])+"×"

func _switch(j:int):
	var s:=Book.species(idx)
	if Book.FIRST[s]+j<Book.FIRST[s+1]: _choose(Book.FIRST[s]+j)

func _move(d:int):
	_choose(idx+d)

func _pause():
	paused=not paused
	_modes()

func _restart():
	paused=false
	_modes()
	_seek(0.)

func _cycle():
	cycle=not cycle
	_modes()

func _environment():
	stage.environment((stage.mode+1)%3)
	_modes()
	_seek(time)

func _quality():
	stage.quality=(stage.quality+1)%3
	_modes()
	_seek(time)

func _distance():
	stage.game_view=not stage.game_view
	stage.zoom=1.
	stage.angle=135. if stage.game_view else 50.
	stage.pitch=38.
	stage.camera()
	_modes()
	_seek(time)

func _speed():
	step=(step+1)%4
	_modes()

func _hide():
	hud.visible=not hud.visible
	stage.ui=hud.visible
	stage.camera()
	_seek(time)

func _begin_seek():
	resume=not paused
	paused=true

func _end_seek(_changed:bool):
	paused=not resume
	_modes()

func _seek(seconds:float):
	time=clampf(seconds,0.,duration)
	stage.sample(time)
	scrub.set_value_no_signal(time)
	timer.text="%.2f    /    %.2f  s"%[time,duration]
	var f=stage.demo.cast
	var u:float=time-f.wind
	var show:="蓄力" if u<0. else "释放"
	if u>f.flight+.21: show="收招"
	if idx==12 and time<.38: show="后撤"
	if idx==38 and u>=.88: show="蹄印反转" if u<2.08 else ("鹿影折返" if u<3.08 else "真身喘息")
	if idx==37 and u>=.18: show="右角蓄力" if u<1.10 else ("右角上挑" if u<1.28 else "收招")
	if idx==26 and u>=0.: show="等待孵化" if u<2.50 else "幼蛛破壳"
	if idx==31 and u>=0.: show="护盾" if u<5. else "消散"
	if idx==25 and u>=0.: show="蛛网" if u<4. else "收回"
	if idx in [5,6,8,17,24] and u>=f.flight+.21 and u<f.flight+3.: show="林毒"
	if idx==28 and u>=f.flight: show="岩心外露"
	if idx==19 and u>=f.flight: show="鸦印"
	if idx==7 and u>=f.flight: show="黏网" if u<f.flight+1.80 else "挣脱"
	if stage.demo.alternate:
		if stage.demo.BREAK_AT.has(idx) and u>=stage.demo.BREAK_AT[idx]: show=stage.demo.ALTERNATE[idx]
		if idx in [16,28,35] and stage.demo.subject.position.y>.06: show="越过波面"
	readout.text=show

func _process(delta:float):
	if paused or frozen: return
	var next:float=time+delta*SPEEDS[step]
	if next>=duration:
		if cycle: _move(1)
		else: _seek(0.)
	else: _seek(next)

func _unhandled_input(e:InputEvent):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_LEFT: _move(-1)
			KEY_RIGHT: _move(1)
			KEY_SPACE: _pause()
			KEY_R: _restart()
			KEY_E: _environment()
			KEY_Q: _quality()
			KEY_F: _distance()
			KEY_L: _cycle()
			KEY_V: _alternate()
			KEY_S: _speed()
			KEY_TAB: _hide()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _switch(e.keycode-KEY_1)
	if e is InputEventMouseButton:
		if e.double_click and not hud.visible: _hide()
		if e.button_index==MOUSE_BUTTON_LEFT: dragging=e.pressed
		if e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			stage.zoom=clampf(stage.zoom*(.91 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.1),.58,2.45)
			stage.camera()
			_seek(time)
	if e is InputEventMouseMotion and dragging and e.button_mask&MOUSE_BUTTON_MASK_LEFT:
		_rotate(e.relative)
	if e is InputEventScreenDrag: _rotate(e.relative)
	if e is InputEventScreenTouch and e.double_tap and not hud.visible: _hide()

func _rotate(d:Vector2):
	stage.angle-=d.x*.34
	stage.pitch=clampf(stage.pitch+d.y*.25,13.,81.)
	stage.camera()
	_seek(time)

func _smoke():
	frozen=true
	for i in 15:
		species[i].pressed.emit()
		if Book.species(idx)!=i+1: get_tree().quit(1)
		for b in skills:
			if b.visible:
				b.pressed.emit()
				_seek(stage.demo.spec.peak)
				await RenderingServer.frame_post_draw
				if variant.visible:
					variant.pressed.emit()
					_seek(stage.demo.spec.wind+float(stage.demo.BREAK_AT.get(idx,.75))+.16)
					await RenderingServer.frame_post_draw
	_pause()
	var before:=time
	frozen=false
	_process(1.)
	frozen=true
	assert(time==before)
	_speed()
	_distance()
	_distance()
	_hide()
	_hide()
	_choose(38)
	step=2
	_modes()
	_seek(3.64)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_cmdline_user_args()[-1])
	print("VIEWER OK 15 species / 38 skills")
	get_tree().quit()
