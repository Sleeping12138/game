extends Node3D
## Standalone art viewer. No combat, input map, save system or game autoloads.
const Show=preload("res://scripts/showcase.gd")
const Stage=preload("res://scripts/stage.gd")
const Rig=preload("res://scripts/rig.gd")
const TINT="e5bf79"
const MUTED="9fb7b4"
const MINT="99ead0"
const LIGHT="f5f1df"
const SPEEDS=[.25,.5,1.,2.]
const METRICS=["","0.27 s 刃光","0.54 s 落地","0.23 s 命中","0.35 s 暴击","持续状态","0.16 s 起蚀","半径 2.05 m","0.80 s 预警","持续环境","品质色"]
var camera:=Rig.new()
var show:Node3D
var stage:Node3D
var overlay:=CanvasLayer.new()
var hud:=Control.new()
var font:=SystemFont.new()
var serif:=SystemFont.new()
var main_panel:Panel
var details:Panel
var bar:Panel
var fps:Label
var title:Label
var sub:Label
var extent:Label
var progress:ProgressBar
var timer:Label
var play:Button
var loop_button:Button
var single:Button
var variant_name:Label
var variants:Array[Button]=[]
var labels:Array[Button]=[]
var speeds:Array[Button]=[]
var envs:Array[Button]=[]
var qualities:Array[Button]=[]
var number:=2
var choice:=1
var room:=1
var q:=0 if OS.has_feature("mobile") else 1
var rate:=2
var amount:=1.
var paused:=false
var looped:=true
var ended:=false
var dragging:=false
var contacts:Dictionary={}
var auditing:bool="--audit" in OS.get_cmdline_user_args()
var t:=0.
var clock:=0.
var step:=0.
var width:=1440.
var height:=900.

func _ready():
	add_child(camera)
	camera.reset()
	add_child(overlay)
	overlay.add_child(hud)
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	font.font_names=PackedStringArray(["PingFang SC","Helvetica Neue","Hiragino Sans GB","Arial Unicode MS","Noto Sans CJK SC","Noto Sans SC","Droid Sans Fallback"])
	serif.font_names=PackedStringArray(["Baskerville","Times New Roman","Georgia"])
	_set_room(room)
	_ui()
	get_viewport().size_changed.connect(_layout)
	# Compile the default shaders in tiny temporary viewports, outside playback.
	var curtain:=ColorRect.new()
	curtain.color=Color("0c1a21")
	_put(hud,curtain,0,0,width,height)
	var status:=_label(curtain,"",0,roundi(height*.46),int(width),60,25,TINT)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	for i in [4,2,1,3,5,6,8,10]:
		status.text="D U S K K E E P     /     准备特效     %02d"%i
		await get_tree().process_frame
		Show.Vfx.warm_up("res://vfx/%02dB%d.vfx.json"%[i,q],self)
		await get_tree().process_frame
		# Warm-up uses UPDATE_ONCE. Give the viewport a visible draw.
	await RenderingServer.frame_post_draw
	curtain.free()
	_select(number)
	if auditing: _audit.call_deferred()

func _layout():
	var area:=get_viewport().get_visible_rect().size
	width=area.x
	height=area.y
	hud.size=area
	main_panel.position=Vector2(26,(height-846)*.5)
	details.position=Vector2(278+(width-278-1104)*.5,27)
	bar.position=Vector2(278+(width-278-1104)*.5,height-157)
	_position_camera()

func _position_camera():
	camera.h_offset=-camera.size*127./height if overlay.visible else 0.
	camera.v_offset=-camera.size*15./height if overlay.visible else 0.
	camera.update_view()

func _box(fill:String,border:String,rad:int=8)->StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=Color(fill)
	s.border_color=Color(border)
	s.set_border_width_all(1)
	s.set_corner_radius_all(rad)
	return s

func _put(parent:Node,widget:Control,x:float,y:float,w:float,h:float):
	parent.add_child(widget)
	widget.position=Vector2(x,y)
	widget.size=Vector2(w,h)

func _panel(w:int,h:int)->Panel:
	var a:=Panel.new()
	var skin:=_box("0c1a21f2","47605bcc",12)
	skin.shadow_color=Color("050c1345")
	skin.shadow_size=9
	a.add_theme_stylebox_override("panel",skin)
	_put(hud,a,0,0,w,h)
	return a

func _label(parent:Node,txt:String,x:int,y:int,w:int,h:int,sz:int,col:String,book:=false)->Label:
	var a:=Label.new()
	a.text=txt
	a.add_theme_font_override("font",serif if book else font)
	a.add_theme_font_size_override("font_size",sz)
	a.add_theme_color_override("font_color",Color(col))
	a.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_put(parent,a,x,y,w,h)
	return a

func _button(parent:Node,txt:String,x:int,y:int,w:int,h:int,callback:Callable,sz:=17)->Button:
	var a:=Button.new()
	a.text=txt
	a.add_theme_font_override("font",font)
	a.add_theme_font_size_override("font_size",sz)
	a.add_theme_stylebox_override("hover",_box("2e484a","85baaa"))
	a.add_theme_stylebox_override("pressed",_box("435c50","f4ce85"))
	a.add_theme_color_override("font_hover_color",Color(LIGHT))
	a.focus_mode=Control.FOCUS_NONE
	a.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	a.pressed.connect(callback)
	_mark(a,false)
	_put(parent,a,x,y,w,h)
	return a

func _mark(b:Button,on:bool):
	b.add_theme_stylebox_override("normal",_box("284b46","619f89") if on else _box("172930","2d4247"))
	b.add_theme_color_override("font_color",Color(MINT if on else "d4e0df"))

func _ui():
	main_panel=_panel(249,846)
	_label(main_panel,"D U S K K E E P",23,13,217,45,25,TINT,true)
	_label(main_panel,"特效工坊    /    VFX LAB",24,54,212,29,16,MUTED)
	_label(main_panel,"01    —    10      ·      特效目录",24,96,210,26,14,TINT)
	for i in range(1,11):
		var a:=_button(main_panel,"",12,134+60*(i-1),225,55,_select.bind(i))
		_label(a,"%02d"%i,12,6,32,43,21,TINT,true)
		_label(a,Show.CN[i],50,2,161,28,18,LIGHT)
		_label(a,Show.NAMES[i],50,28,171,21,13,MUTED)
		labels.append(a)
	_label(main_panel,"拖动旋转   ·   滚轮缩放",22,749,212,26,15,MUTED)
	_label(main_panel,"空格 暂停     R 重播",22,776,210,24,15,MUTED)
	_label(main_panel,"Tab 隐藏或恢复界面",22,803,212,24,15,MUTED)
	details=_panel(1104,108)
	title=_label(details,"",22,10,340,44,25,LIGHT)
	sub=_label(details,"",23,60,335,30,15,TINT)
	_label(details,"预览环境",385,10,130,26,14,MUTED)
	for i in 3:
		envs.append(_button(details,["深灰","幽暗森林","明亮"][i],384+101*i,45,95,41,_set_room.bind(i)))
	_label(details,"画质",722,10,108,26,14,MUTED)
	for i in 3:
		qualities.append(_button(details,["低","中","高"][i],720+58*i,45,52,41,_quality.bind(i)))
	fps=_label(details,"",917,12,178,38,23,MINT)
	_label(details,{"gl_compatibility":"Compatibility","mobile":"Mobile","forward_plus":"Forward+"}.get(RenderingServer.get_current_rendering_method(),"Godot"),918,54,177,28,17,MUTED)
	bar=_panel(1104,130)
	variant_name=_label(bar,"视觉方案",21,9,110,34,16,TINT)
	for i in 3: variants.append(_button(bar,"ABC"[i],111+i*75,10,69,34,_choose.bind(i),15))
	_label(bar,"尺寸",362,10,54,32,15,MUTED)
	_button(bar,"−",407,10,38,34,_resize.bind(-.1))
	extent=_label(bar,"1.0×",459,9,68,34,17,LIGHT)
	_button(bar,"+",518,10,38,34,_resize.bind(.1))
	_button(bar,"近景",589,10,75,34,_reset.bind(false),15)
	_button(bar,"游戏视角",670,10,100,34,_reset.bind(true),15)
	timer=_label(bar,"",784,9,196,34,16,MINT)
	timer.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	_button(bar,"隐藏",1003,10,78,34,_hide,15)
	progress=ProgressBar.new()
	progress.min_value=0.
	progress.max_value=1.
	progress.step=.0001
	progress.show_percentage=false
	progress.mouse_filter=Control.MOUSE_FILTER_IGNORE
	progress.add_theme_stylebox_override("background",_box("283b41","283b41",2))
	progress.add_theme_stylebox_override("fill",_box("d6b576","d6b576",2))
	_put(bar,progress,23,57,1057,4)
	_button(bar,"上一项",21,75,94,39,_next.bind(-1))
	_button(bar,"下一项",122,75,94,39,_next.bind(1))
	single=_button(bar,"单次",243,75,79,39,_once)
	loop_button=_button(bar,"循环",329,75,79,39,_cycle)
	play=_button(bar,"暂停",415,75,89,39,_pause)
	_button(bar,"重播",511,75,85,39,_restart)
	_label(bar,"播放速度",644,76,87,36,15,MUTED)
	for i in 4: speeds.append(_button(bar,["0.25×","0.5×","1×","2×"][i],735+i*88,75,81,39,_speed.bind(i)))
	_layout()

func _refresh():
	for row in [[labels,number-1],[envs,room],[variants,choice],[qualities,q],[speeds,rate]]:
		for i in row[0].size(): _mark(row[0][i],i==row[1])
	for i in variants.size():
		variants[i].visible=number in [1,2,6,10]
		variants[i].text=(["冰蓝","金色","紫晶"] if number==10 else ["A 简约","B 平衡","C 华丽"])[i]
	variant_name.text="掉落品质" if number==10 else ("视觉方案" if number in [1,2,6] else ("原生粒子" if number in [7,9] else "原创特效"))
	title.text="%02d    %s"%[number,Show.CN[number]]
	sub.text=Show.NAMES[number]+"    /    "+METRICS[number]
	_mark(single,not looped)
	_mark(loop_button,looped)
	play.text="播放" if ended else ("继续" if paused else "暂停")
	_mark(play,paused)
	extent.text="%.1f×"%amount
	Engine.time_scale=0. if paused else SPEEDS[rate]
	_display_time()

func _select(id:int):
	if id!=number: choice=1
	number=id
	if show: show.free()
	show=Show.new()
	add_child(show)
	show.amount=amount
	show.setup(number,q,choice)
	_restart()

func _quality(value:int):
	q=value
	_select(number)

func _choose(value:int):
	if number not in [1,2,6,10]: return
	choice=value
	_select(number)

func _set_room(value:int):
	room=value
	if stage: stage.free()
	stage=Stage.new()
	add_child(stage)
	stage.setup(room)
	stage.sample(clock)
	if show: _refresh()

func _restart():
	t=0.
	ended=false
	paused=false
	show.restart()
	_refresh()

func _cycle():
	looped=true
	_restart()

func _once():
	looped=false
	_restart()

func _pause():
	if ended: _restart()
	else:
		paused=not paused
		_refresh()

func _next(direction:int):
	_select(wrapi(number-1+direction,0,10)+1)

func _speed(index:int):
	rate=index
	_refresh()

func _resize(dx:float):
	amount=clampf(snappedf(amount+dx,.1),.4,2.2)
	show.amount=amount
	if paused: show.sample(t,0.,not looped)
	_refresh()

func _reset(game:bool):
	camera.reset(game)
	_position_camera()

func _hide():
	overlay.visible=not overlay.visible
	_position_camera()

func _display_time():
	var duration:float=Show.LENGTH[number]
	var visible_time:float=fposmod(t,duration) if looped and show.continuous else minf(t,duration)
	timer.text="%.2f   /   %.2f s"%[visible_time,duration]
	progress.value=visible_time/duration

func _process(delta:float):
	if auditing and not DisplayServer.window_can_draw(): RenderingServer.force_draw(false,delta)
	if not show: return
	fps.text="%d  FPS"%Engine.get_frames_per_second()
	if paused: return
	clock+=delta
	stage.sample(clock)
	var duration:float=Show.LENGTH[number]
	if looped and not show.continuous and t>=duration+.25:
		t=0.
		show.restart()
	var previous:=t
	t+=delta
	if not looped: t=minf(t,duration)
	if number==1:
		while previous+1./90.<t and previous<.48:
			previous+=1./90.
			show.sample(previous,1./90.)
	show.sample(t,delta,not looped)
	_display_time()
	if not looped and t>=duration:
		paused=true
		ended=true
		_refresh()

func _input(event:InputEvent):
	if not show: return
	if event is InputEventScreenTouch:
		if event.pressed:
			contacts[event.index]=event.position
			if event.double_tap and not overlay.visible: _hide()
		else: contacts.erase(event.index)
	elif event is InputEventScreenDrag and contacts.has(event.index):
		if contacts.size()==2:
			var other:Vector2=contacts[contacts.keys()[1] if contacts.keys()[0]==event.index else contacts.keys()[0]]
			var before:float=other.distance_to(contacts[event.index])
			var after:=other.distance_to(event.position)
			if minf(before,after)>8.:
				camera.size=clampf(camera.size*before/after,1.75,22.)
				_position_camera()
		contacts[event.index]=event.position
	if not overlay.visible and event is InputEventMouseButton and event.pressed and event.double_click:
		_hide()
		return
	if event is InputEventMouseButton and not event.pressed: dragging=false
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT: _next(-1)
			KEY_RIGHT: _next(1)
			KEY_SPACE: _pause()
			KEY_R: _restart()
			KEY_TAB: _hide()
			KEY_F: _reset(true)
			KEY_HOME: _reset(false)
			KEY_A: _choose(0)
			KEY_B: _choose(1)
			KEY_C: _choose(2)
			KEY_Q: _quality((q+1)%3)
			KEY_E: _set_room((room+1)%3)
			KEY_L: _once() if looped else _cycle()
			KEY_0: _select(10)
			_:
				if event.keycode>=KEY_1 and event.keycode<=KEY_9: _select(event.keycode-KEY_0)

func _unhandled_input(event:InputEvent):
	if not show: return
	if event is InputEventMagnifyGesture:
		camera.size=clampf(camera.size/event.factor,1.75,22.)
		_position_camera()
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT: dragging=true
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				camera.size=clampf(camera.size*(.89 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.124),1.75,22.)
				_position_camera()
	if event is InputEventMouseMotion and dragging and contacts.size()<2:
		camera.angle-=event.relative.x*.35
		camera.pitch=clampf(camera.pitch+event.relative.y*.26,12.,84.)
		_position_camera()

func _audit():
	# Only active when explicitly requested from the lab CLI.
	var tree:=get_tree()
	var dest:=OS.get_cmdline_user_args()[-1]
	for i in 4: await tree.process_frame
	_speed(1)
	_restart()
	while t<.694: await tree.process_frame
	_pause()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dest.path_join("Lab.png"))
	var held:=t
	for j in 4: await tree.process_frame
	assert(t==held)
	_pause()
	_speed(3)
	for e in 3:
		_set_room(e)
		_quality(e)
		for n in range(1,11):
			_select(n)
			if n in [1,2,6,10]:
				for pick in 3:
					_choose(pick)
					await tree.process_frame
			_resize(.1)
			_resize(-.1)
			_once()
			for k in 3: await tree.process_frame
			_cycle()
		_reset(true)
		assert(is_equal_approx(camera.size,16.8))
	_reset(false)
	_speed(0)
	_next(1)
	_next(-1)
	_speed(2)
	_hide()
	_hide()
	_select(3)
	_once()
	while not ended: await tree.process_frame
	print("UI_AUDIT_OK ",t," ",number," ",Engine.get_frames_per_second()," ",get_tree().get_node_count())
	tree.quit()


