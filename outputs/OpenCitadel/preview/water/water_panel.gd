extends Control
## Small, independent preview controls. Labels are drawn at window resolution.
const FONT = preload("res://assets/font/Vigil.ttf")
const PAPER := Color("e0f3e6")
const INK := Color("08171de6")
const GOLD := Color("f7cf83")
const WATER := Color("82dbc3")
const DIM := Color("9aacae")
const TITLES := ["跟随","全景","湖岸","倒影","浅水","河流"]
var mobile := false
var _items: Array = []
var _title: String
var _stats: String
var _fps: String
var _bar: Rect2

func update_stats(manager, view: int):
	var s: Dictionary = manager.stats()
	var live: bool = manager.visible
	_items = [
		["新水体" if live else "原水体", live],
		["画质 " + ["低","中","高"][manager.quality],true],
		["反射",live and manager.reflections],
		["泡沫",live and manager.foam],
		["交互",live and manager.interactions],
	]
	_title = "幽暗森林    /    "+TITLES[view]
	_fps = "%d FPS" % Engine.get_frames_per_second()
	var draws := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	_stats = "%d draws" % draws
	if live:
		_stats += "    %d 块" % s.visible_tiles
		if s.sim_size: _stats += "    %d² · %d Hz" % [s.sim_size,s.sim_hz]
		if s.reflection_width: _stats += "    %d px" % s.reflection_width
	queue_redraw()

func pick(at: Vector2) -> int:
	if not visible or not _bar.has_point(at): return 0
	return 1 + floori((at.x-_bar.position.x)*5./_bar.size.x)

func _slab(rect: Rect2):
	draw_rect(rect,INK)
	draw_rect(rect,Color("73878688"),false,1.)

func _label(text: String, pos: Vector2, pt: int, tint: Color):
	draw_string(FONT,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1.,pt,tint)

func _draw():
	if _items.is_empty(): return
	var scale_factor := minf(1.,size.x/760.)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*scale_factor)
	var extent := size/scale_factor
	_slab(Rect2(18,18,206,39))
	# Pixel-cut water mark.
	for i in 3:
		var y := 31.+i*6.
		draw_rect(Rect2(31.+i%2*4.,y,11.,2.),WATER)
		draw_rect(Rect2(42.+i%2*4.,y-2.,8.,2.),WATER)
	_label(_title,Vector2(65,44),17,PAPER)
	var w := ceilf(FONT.get_string_size(_stats,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x)+121.
	var left := extent.x-18.-w
	_slab(Rect2(left,18.,w,39.))
	_label(_fps,Vector2(left+13.,44.),17,GOLD)
	_label(_stats,Vector2(left+97.,43.),14,PAPER)
	var width := 610. if not mobile else 680.
	var base := Vector2(floorf((extent.x-width)*.5),extent.y-88.)
	var row := Rect2(base,Vector2(width,46.))
	_bar = Rect2(base*scale_factor,row.size*scale_factor)
	_slab(row)
	for i in 5:
		var p := base+Vector2(i*width/5.,0.)
		if i > 0: draw_rect(Rect2(p+Vector2(0.,11.),Vector2(1.,24.)),Color("33434a"))
		var color := WATER if _items[i][1] else DIM
		draw_rect(Rect2(p+Vector2(14.,12.),Vector2(29.,22.)),Color("22383e"))
		_label("F%d"%(i+1),p+Vector2(20.,28.),14,GOLD)
		_label(_items[i][0],p+Vector2(52.,30.),16,color)
		if i >= 2:
			draw_rect(Rect2(p+Vector2(95.,20.),Vector2(7.,7.)),color,_items[i][1])
	var hint := "WASD 移动    双击奔跑    K 跳跃    右键旋转    0–5 视角    R 返回    H 隐藏"
	if mobile: hint = "左侧拖动    同向双推奔跑    右侧点击跳跃"
	var half := FONT.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x*.5
	var pos := Vector2(floorf(extent.x*.5-half),extent.y-19.)
	draw_rect(Rect2(pos-Vector2(12.,17.),Vector2(2.*half+24.,24.)),INK)
	_label(hint,pos,14,PAPER)
