extends RefCounted
## The full-screen board is shared by the mandatory level-up and the read-only
## view from C. Coordinates are tile centres, relative to the 3 x 3 level hub.
const Style = preload("res://scripts/ui/ui_style.gd")
const Art = preload("res://scripts/ui/attribute_icons.gd")
const Def = preload("res://data/adventure.gd")
const BACK := Color("0b1619")
const MINT := Color("41efc3")
# Clockwise, beginning at the sword. Only describe turns, not individual ranks.
const PATHS := {
	"atk": [Vector2i(1,-2),Vector2i(1,-4),Vector2i(3,-4),Vector2i(3,-5),Vector2i(5,-5),Vector2i(5,-6),Vector2i(9,-6)],
	"haste": [Vector2i(2,-1),Vector2i(4,-1),Vector2i(4,-2),Vector2i(9,-2),Vector2i(9,-3),Vector2i(10,-3),Vector2i(10,-4),Vector2i(14,-4)],
	"crit": [Vector2i(2,1),Vector2i(8,1),Vector2i(8,3),Vector2i(9,3),Vector2i(9,4),Vector2i(12,4)],
	"mult": [Vector2i(1,2),Vector2i(1,5),Vector2i(4,5),Vector2i(4,6),Vector2i(10,6)],
	"luck": [Vector2i(-1,2),Vector2i(-1,5),Vector2i(-5,5),Vector2i(-5,6),Vector2i(-10,6)],
	"mp": [Vector2i(-2,1),Vector2i(-5,1),Vector2i(-5,2),Vector2i(-9,2),Vector2i(-9,4),Vector2i(-12,4)],
	"def": [Vector2i(-2,-1),Vector2i(-4,-1),Vector2i(-4,-2),Vector2i(-9,-2),Vector2i(-9,-3),Vector2i(-10,-3),Vector2i(-10,-4),Vector2i(-14,-4)],
	"hp": [Vector2i(-1,-2),Vector2i(-1,-4),Vector2i(-7,-4),Vector2i(-7,-6),Vector2i(-9,-6)]
}
# Tile face, value ink, label anchor.
const LOOK := {
	"hp": ["ae4046","ff888e",Vector2(-8.5,-7.08)],
	"def": ["486c9a","82caff",Vector2(-12.5,-5.22)],
	"atk": ["b4661e","ffb44b",Vector2(7,-7.08)],
	"haste": ["b99516","ffe970",Vector2(13,-5.22)],
	"mp": ["2c83a6","74dcff",Vector2(-13.1,1.22)],
	"luck": ["28864c","82eba1",Vector2(-12.7,7.05)],
	"crit": ["7944aa","d799ff",Vector2(13.3,1.22)],
	"mult": ["a73860","ff90b4",Vector2(13,7.05)]
}

static func _unit(size:Vector2, margin:float) -> int:
	# Expand stretch keeps at least 1280 x 720 logical pixels, even on tablets.
	return clampi(floori(minf((size.x-2.*margin)/34.,(size.y-4.)/19.8)),32,48)

static func _origin(size:Vector2, unit:int) -> Vector2:
	return (size*.5-Vector2(0,unit*.4)).round()

static func cells(key:String, size:Vector2, margin:float=24.) -> PackedVector2Array:
	var unit := _unit(size,margin)
	var origin := _origin(size,unit)
	var route:Array = PATHS[key]
	var p:Vector2i = route[0]
	var result := PackedVector2Array([origin+Vector2(p*unit)])
	for i in range(1,route.size()):
		var next:Vector2i = route[i]
		var delta := (next-p).sign()
		while p!=next:
			p+=delta
			result.append(origin+Vector2(p*unit))
	return result

static func _target(key:String, p:Vector2, unit:int, first:bool, touch:bool) -> Rect2:
	var visual := Rect2(p-Vector2.ONE*unit*.5, Vector2.ONE*unit)
	var hit := Style.hit_rect(visual,touch)
	if touch and first:
		# At the eight inner corners grow each hit box away from its neighbour.
		var dir:Vector2i = PATHS[key][0]
		var axis := dir.sign()*(dir.abs()*2-Vector2i(3,3))
		hit.position += Vector2(axis)*(hit.size.x-unit)*.5
	return hit

static func _corner_marks(h, box:Rect2, ink:Color, length:int, stroke:int):
	for p in [Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
		var point:Vector2 = (box.position+box.size*p).round()
		var sign_v:Vector2 = Vector2.ONE-p*2.
		h.draw_rect(Rect2(point,Vector2(length,stroke)*sign_v).abs(),ink)
		h.draw_rect(Rect2(point,Vector2(stroke,length)*sign_v).abs(),ink)

static func _grid(h, origin:Vector2, unit:int):
	var size:Vector2 = h.size
	h.draw_rect(Rect2(Vector2.ZERO,size),BACK)
	var start := (origin-Vector2.ONE*unit*.5).posmod(unit).floor()
	var lines := PackedVector2Array()
	for x in range(int(start.x),int(size.x),unit):
		lines.append(Vector2(x,0))
		lines.append(Vector2(x,size.y))
	for y in range(int(start.y),int(size.y),unit):
		lines.append(Vector2(0,y))
		lines.append(Vector2(size.x,y))
	h.draw_multiline(lines,Color("203135"))
	var notches := PackedVector2Array()
	for y in range(int(start.y),int(size.y),unit):
		for x in range(int(start.x),int(size.x),unit):
			notches.append(Vector2(x-2,y))
			notches.append(Vector2(x+2,y))
			notches.append(Vector2(x,y-2))
			notches.append(Vector2(x,y+2))
	h.draw_multiline(notches,Color("405959"))
	var stone := int(unit*1.23)
	var edge := floorf(h.cx/unit)-1.
	for offset in [Vector2(-1,-7.5),Vector2(0,-7.5),Vector2(1,-7.5),
			Vector2(-edge,-6),Vector2(-edge+1,-5),Vector2(edge,-1),
			Vector2(edge-1,0),Vector2(-edge,8),Vector2(-edge+1,8),
			Vector2(edge-1,8),Vector2(edge,7)]:
		Art.stamp(h,"stone",origin+offset*unit,stone,Color("afbcbf"))
	for offset in [Vector2(1.4,-7.76),Vector2(-edge+.63,-5.6),
			Vector2(edge-.38,-.91),Vector2(-edge+.54,7.69),Vector2(edge-.48,7.62)]:
		Art.stamp(h,"moss",origin+offset*unit,unit,Color("9ac1aa"))

static func _hub(h, center:Vector2, unit:int):
	var r := Rect2(center-Vector2.ONE*unit*1.5,Vector2.ONE*unit*3).grow(-2)
	h.draw_rect(r,Color("0d2120"))
	h.draw_rect(r,Style.ACCENT,false,2)
	h.draw_rect(r.grow(-5),Style.LINE,false,1)
	_corner_marks(h,r.grow(-5),Style.ACCENT,8,2)
	h.tx(r.position.x,center.y-unit*.63,"等级",22,Style.TEXT,r.size.x,true)
	var number := str(h.d.level)
	var font_size := mini(48,roundi(unit*1.32))
	while font_size>16 and h.font.get_string_size(number,0,-1,font_size).x>r.size.x-16: font_size-=1
	h.tx(r.position.x,center.y+unit*.36,number,font_size,MINT,r.size.x,true)

static func _tile(h, key:String, p:Vector2, unit:int, filled:bool, current:bool, focus:bool):
	var face := Color(LOOK[key][0])
	if current: face=face.lightened(.15)
	elif not filled: face=face.lerp(BACK,.43)
	var rect := Rect2(p-Vector2.ONE*unit*.5,Vector2.ONE*unit).grow(-1)
	h.draw_rect(rect.grow(1),Color("060e12"))
	h.draw_rect(rect,face)
	h.draw_rect(rect,face.darkened(.36),false,1)
	h.draw_rect(Rect2(rect.position+Vector2(1,0),Vector2(rect.size.x-2,2)),face.lightened(.29))
	h.draw_rect(Rect2(rect.position+Vector2(1,rect.size.y-2),Vector2(rect.size.x-2,2)),face.darkened(.26))
	var tint := Color.WHITE if filled or current else Color(.82,.84,.87,.86)
	Art.stamp(h,key,p,mini(Style.ICON_SIZE,unit-2),tint)
	if current:
		if focus:
			h.draw_rect(rect.grow(3),Color("061912"),false,5)
			h.draw_rect(rect.grow(3),MINT,false,3)
		else:
			_corner_marks(h,rect.grow(4),Color("041211"),10,5)
			_corner_marks(h,rect.grow(3),Style.FOCUS,8,3)

static func _amount(key:String,value:float) -> String:
	# Keep +3%, +10 and +0.05 readable without floating point artifacts.
	var scaled := value*100. if key=="crit" else value
	var text := String.num(scaled,3).trim_suffix(".0")
	return text+"%" if key=="crit" else text

static func _caption(h,key:String,at:Vector2,unit:int,focus:bool):
	var label:String = h.tr(Def.STATS[key])
	var inc:float = Def.GROWTH[key]
	var amount := "+"+_amount(key,inc)
	var sz := mini(25,roundi(unit*.65))
	var w:float = h.font.get_string_size(label,0,-1,sz).x
	var n:float = h.font.get_string_size(amount,0,-1,sz).x
	var x := roundf(at.x-(w+n+9.)*.5)
	h.tx(x,at.y,label,sz,Style.ACCENT if focus else Style.TEXT)
	h.tx(x+w+9.,at.y,amount,sz,Color(LOOK[key][1]))

static func _header(h,read_only:bool):
	var height := Style.HEADER_HEIGHT+16
	var bar := Rect2(0,0,h.size.x,height)
	h.draw_rect(bar,Style.HEADER)
	h.draw_rect(bar,Style.LINE,false,1)
	var edge := maxf(28.,h.margin)
	Art.stamp(h,"sprout",Vector2(edge+16,height*.5),36)
	h.tx(edge+42,height*.5,"属性成长",26,Color("fff2d2"))
	var right:float = h.size.x-edge
	if read_only:
		h.panel_action(Rect2(right-88,5,88,height-10),"返回","back")
		right-=112
	var count := str(h.d.pending)
	var width:float = h.font.get_string_size(count,0,-1,26).x
	h.tx(right-width,height*.5,count,26,MINT)
	h.tx(right-width-130,height*.5,"可用属性点",22,Style.TEXT)
	var frame := Rect2(Vector2.ONE*5,h.size-Vector2.ONE*10)
	h.draw_rect(frame,Style.LINE,false,1)
	_corner_marks(h,frame,Style.ACCENT,14,2)
	_corner_marks(h,frame.grow(-5),Style.ACCENT,5,1)

static func _hint(h,key:String,read_only:bool):
	var text := "选择一个亮起的方格提升属性"
	if read_only: text="亮起的方格表示已投入的属性点"
	elif h.app.pad.mobile: text="按住亮格预览，松开加点，滑出取消"
	if key!="":
		var base:float = h.d.base[key]
		var rank:int = h.run.growth_rank(key)
		var stat:String = h.tr(Def.STATS[key])
		text="%s  %s    →    %s     ·     已投入 %d 点"%[stat,_amount(key,base),_amount(key,base+Def.GROWTH[key]),rank]
		match key:
			"hp": text+="     ·     提升上限不回复生命"
			"mp": text+="     ·     提升上限不回复魔法"
			"luck": text+="     ·     只影响装备品质"
			"crit": text+="     ·     实际上限 100%"
	var y:float = h.size.y-38.
	var half:float = ceilf(h.font.get_string_size(text,0,-1,19).x*.5)
	h.center_line(y,text,19,Color("c1d9cc"))
	for sign_x in [-1.,1.]:
		var p := Vector2(h.cx+sign_x*(half+22),y)
		h.diamond(p,6.,Style.ACCENT)
		h.diamond(p,3.,BACK)
		h.draw_line(p+Vector2(sign_x*13,0),p+Vector2(sign_x*39,0),Style.ACCENT,1.)

static func draw(h,read_only:bool):
	var unit := _unit(h.size,h.margin)
	var origin := _origin(h.size,unit)
	_grid(h,origin,unit)
	_hub(h,origin,unit)
	var preview := ""
	for key in PATHS:
		var route := cells(key,h.size,h.margin)
		var count:int = h.run.growth_rank(key)
		# The path length is visual only. The outer tile can always take another point.
		var next := mini(count,route.size()-1)
		var active:bool = not read_only and h.d.pending>0
		var hit := _target(key,route[next],unit,next==0,h.pad.mobile)
		var focused:bool = active and (h.growth_focus==key or (h.growth_focus=="" and hit.has_point(h.hovered)))
		for i in route.size():
			_tile(h,key,route[i],unit,i<count,active and i==next,focused and i==next)
		if active: h.actions.append([hit,"level/"+key])
		if focused: preview=key
		_caption(h,key,(origin+LOOK[key][2]*unit).round(),unit,focused)
		if count>=route.size():
			var where := route[route.size()-2]
			var rank := str(count)
			var text_size := 15 if rank.length()<=3 else 12
			h.draw_rect(Rect2(where-Vector2(16,12),Vector2(32,24)),Style.PANEL)
			h.tx(where.x-16,where.y,rank,text_size,Style.NUMBER,32,true)
	_header(h,read_only)
	_hint(h,preview,read_only)
