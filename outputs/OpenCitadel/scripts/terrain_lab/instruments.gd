extends CanvasLayer
## The inspector is not bound to the game HUD or player input actions.
const Settings := preload("res://scripts/world/terrain_settings.gd")
const INK := Color("142237")
const LIGHT := Color("e6f2ef")
const MUTED := Color("a3b6c8")
const GOLD := Color("f3c177")
const MINT := Color("78dcc0")
var lab
var preset := OptionButton.new()
var number := LineEdit.new()
var layers: Array[Button] = []
var readings: Label
var message: Label
var help: Label
var _root := Control.new()

func _style(color: Color, pad:=11) -> StyleBoxFlat:
	var box:=StyleBoxFlat.new()
	box.bg_color=color
	box.set_corner_radius_all(6)
	box.content_margin_left=pad
	box.content_margin_right=pad
	box.content_margin_top=8
	box.content_margin_bottom=8
	return box

func _strip(at_bottom: bool) -> HBoxContainer:
	var bar:=PanelContainer.new()
	_root.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if at_bottom else Control.PRESET_TOP_WIDE)
	bar.offset_left=16
	bar.offset_right=-16
	bar.offset_top=-70 if at_bottom else 16
	bar.offset_bottom=-16 if at_bottom else 70
	bar.add_theme_stylebox_override("panel",_style(Color("0d1728f4"),14))
	var row:=HBoxContainer.new()
	bar.add_child(row)
	row.add_theme_constant_override("separation",10)
	return row

func _text(row: Container, label: String, color:=LIGHT, size:=16) -> Label:
	var item:=Label.new()
	item.text=label
	item.add_theme_color_override("font_color",color)
	item.add_theme_font_size_override("font_size",size)
	row.add_child(item)
	return item

func _button(row: Container, label: String, color:=LIGHT) -> Button:
	var item:=Button.new()
	item.text=label
	item.focus_mode=Control.FOCUS_NONE
	item.add_theme_color_override("font_color",color)
	row.add_child(item)
	return item

func _gap(row: Container):
	var spring:=Control.new()
	row.add_child(spring)
	spring.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func attach(owner_lab):
	lab=owner_lab
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var theme:=Theme.new()
	var face:=SystemFont.new()
	face.font_names=PackedStringArray(["PingFang SC","Microsoft YaHei","Noto Sans CJK SC"])
	face.fallbacks=[preload("res://assets/font/Vigil.ttf")]
	theme.default_font=face
	theme.default_font_size=16
	for type in ["Button","OptionButton","LineEdit"]:
		theme.set_stylebox("normal",type,_style(Color("22344b")))
		theme.set_stylebox("hover",type,_style(Color("365370")))
		theme.set_stylebox("focus",type,_style(Color("406182")))
		theme.set_stylebox("pressed",type,_style(Color("216353")))
		theme.set_color("font_color",type,LIGHT)
	_root.theme=theme
	var row:=_strip(false)
	_text(row,"原野地形",GOLD,21)
	for i in 4: preset.add_item("%02d    %s"%[i+1,Settings.NAMES[i]])
	preset.selected=lab.preset_id-1
	preset.custom_minimum_size.x=188
	preset.item_selected.connect(func(_i): _request())
	row.add_child(preset)
	_text(row,"种子",MUTED)
	number.text=str(lab.map_seed)
	number.max_length=10
	number.custom_minimum_size.x=135
	number.text_submitted.connect(func(_text): _request())
	row.add_child(number)
	_button(row,"生成",MINT).pressed.connect(_request)
	_button(row,"随机").pressed.connect(func():
		var rng:=RandomNumberGenerator.new()
		rng.randomize()
		number.text=str(rng.randi_range(1,2147483646))
		_request())
	_gap(row)
	for i in 3:
		var item:=_button(row,["C   分块","P   碰撞","N   导航"][i],lab.Overlay.PALETTE[i])
		item.toggle_mode=true
		item.toggled.connect(_toggle.bind(i))
		layers.append(item)
	message=_text(row,"",GOLD)
	row=_strip(true)
	readings=_text(row,"",LIGHT)
	_gap(row)
	_button(row,"B   鸟瞰").pressed.connect(lab.overview)
	_button(row,"M   山顶").pressed.connect(lab.summit)
	_button(row,"L   最低点").pressed.connect(lab.lowest)
	_button(row,"F   出生点").pressed.connect(lab.origin)
	var instructions:=PanelContainer.new()
	_root.add_child(instructions)
	instructions.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	instructions.offset_top=-112
	instructions.offset_bottom=-78
	instructions.grow_horizontal=Control.GROW_DIRECTION_BOTH
	instructions.add_theme_stylebox_override("panel",_style(Color("0d1728df")))
	help=_text(instructions,"",MUTED,14)
	_help_text()

func _help_text():
	help.text="V 视角    WASD 平移    Q / E 升降    Shift 加速    右键旋转    滚轮缩放    R 重建    H 隐藏"
	if layers[2].button_pressed:
		help.text+="      |      绿色  守卫通路    红色  受阻方向"

func _toggle(on:bool, i:int):
	_help_text()
	lab.overlay.show_layer(i,on)

func _request():
	number.release_focus()
	preset.release_focus()
	if not number.text.is_valid_int() or int(number.text)<0 or int(number.text)>2147483646:
		message.text="种子超限"
		number.tooltip_text="请输入 0 到 2147483646 之间的整数"
		if lab.field: preset.selected=lab.preset_id-1
		return
	number.tooltip_text=""
	message.text=""
	lab.generate(preset.selected+1,int(number.text))

func refresh():
	var field=lab.field
	if field==null: return
	var calls:=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var fps:=Engine.get_frames_per_second()
	readings.text="最高 %.2f    最低 %.2f    高差 %.2f m      /      %s FPS     %s Draw Calls     %d 地表三角形"%[
		field.high_point.y,field.low_point.y,field.high_point.y-field.low_point.y,
		str(roundi(fps)) if fps>1 else "—",str(calls) if calls else "—",field.triangles]
