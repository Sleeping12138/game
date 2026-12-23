extends RefCounted
## Opening landscape, menu and live knight preview. The HUD owns input and safe margins.
const DUSK = preload("res://assets/ui/title/dusk.png")
const KEEP = preload("res://assets/ui/title/keep.svg")
const ICONS = preload("res://assets/ui/title/actions.svg")
const RIBBONS = preload("res://assets/ui/title/ribbons.svg")
const SERIF = preload("res://assets/font/DuskSerif.ttf")
const LINKS = [["战绩","history"],["操作指南","help"],["设置","settings"],["退出","quit"]]
const GOLD = Color("f9ce85")
const IVORY = Color("fff0cd")
const SHADE = Color("030e14")

static func _wash(h, x0:float, x1:float, start:Color, end:Color):
	var y:float = h.size.y
	h.draw_polygon(PackedVector2Array([Vector2(x0,0),Vector2(x1,0),Vector2(x1,y),Vector2(x0,y)]),
		PackedColorArray([start,end,end,start]))

static func landscape(h):
	# Keep the flag and boots in view on wide phones. Extra space extends the tree's shadow.
	var size:Vector2 = h.size
	var scale := minf(maxf(size.x/DUSK.get_width(),size.y/DUSK.get_height()),size.y*1.12/DUSK.get_height())
	var art := (DUSK.get_size()*scale).ceil()
	var offset := size-art
	var pos := Vector2(offset.x if offset.x>0 else offset.x*.62,offset.y*.45).floor()
	h.draw_rect(Rect2(Vector2.ZERO,size),SHADE)
	h.draw_texture_rect(DUSK,Rect2(pos,art),false)
	if pos.x>0: _wash(h,pos.x,pos.x+art.x*.15,SHADE,Color(SHADE,0.))

static func _embers(h):
	var t:float = h.app.scene_time
	for i in 46:
		var phase := t*(.6+.13*(i%7))+i*3.4
		var p := Vector2(fposmod(i*379.+sin(phase*.57)*20.,h.size.x),
			h.size.y-fposmod(i*83.+t*(9.+i%13),h.size.y))
		var alpha := .32+.3*sin(phase)
		var r := .8+(i%4)*.38
		h.draw_circle(p,r*2.6,Color(GOLD,alpha*.13))
		h.draw_circle(p,r,Color(GOLD,alpha),true,-1.,true)

static func _label(h, center:Vector2, value:String, sz:int, tint:Color, shadow:=true):
	var text:String = h.tr(value)
	var width := SERIF.get_string_size(text,0,-1,sz).x
	var at := (center+Vector2(-width*.5,sz*.36)).round()
	if shadow:
		h.draw_string(SERIF,at+Vector2(0,2),text,0,-1,sz,Color("080f13e8"))
	h.draw_string(SERIF,at,text,0,-1,sz,tint)

static func _heading(h, center:Vector2, title:String, subtitle:String):
	h.draw_texture_rect(KEEP,Rect2(center-Vector2(66,128),Vector2(132,64)),false)
	_label(h,center,title,83,IVORY)
	var sub := center+Vector2(0,74)
	_label(h,sub,subtitle,18,GOLD)
	for side in [-1,1]:
		var p:Vector2 = sub+Vector2(side*91,0)
		h.diamond(p,3.,GOLD)
		h.draw_line(p+Vector2(side*7,0),p+Vector2(side*71,0),Color(GOLD,.66),1.,true)

static func _button(h, center:Vector2, text:String, command:String, primary:=false, enabled:=true, width:=354.):
	var hit := Rect2(center-Vector2(width*.5,31),Vector2(width,62))
	var focus:bool = enabled and hit.has_point(h.hovered)
	var box := hit.grow_individual(4,2,4,2)
	var tint := Color.WHITE if enabled else Color("abb9b9ad")
	if focus:
		box = box.grow(2)
		tint = Color(1.14,1.14,1.14)
	var row := RIBBONS.get_height()*.5
	var region := Rect2(0,0 if primary else row,RIBBONS.get_width(),row)
	h.draw_texture_rect_region(RIBBONS,box,region,tint)
	var ink := Color("432512") if primary else IVORY
	if not enabled: ink = Color("9ba7a8")
	if focus and not primary: ink = Color.WHITE
	_label(h,center,text,24 if primary else 22,ink,not primary)
	if enabled: h.actions.append([hit,command])

static func _links(h, center:Vector2):
	var tile := ICONS.get_height()
	for i in LINKS.size():
		var at := center+Vector2((i-1.5)*92.,0)
		var hit := Rect2(at-Vector2(46,40),Vector2(92,80))
		var focus:bool = hit.has_point(h.hovered)
		var p := at+Vector2(0,-19 if focus else -16)
		if i:
			h.draw_line(at+Vector2(-46,-19),at+Vector2(-46,19),Color(GOLD,.35),1.)
		h.draw_texture_rect_region(ICONS,Rect2(p-Vector2(15,15),Vector2(30,30)),
			Rect2(i*tile,0,tile,tile),Color.WHITE if focus else GOLD)
		h.tx(at.x-46,at.y+20,LINKS[i][0],18,GOLD if focus else IVORY,92,true)
		h.actions.append([hit,LINKS[i][1]])

static func menu(h):
	landscape(h)
	var x := roundf(maxf(h.margin+190.,h.size.x*.212))
	var anchor := Vector2(x,h.cy)
	_wash(h,0,x+89,Color(SHADE,.18),Color(SHADE,.69))
	_wash(h,x+89,x+384,Color(SHADE,.69),Color(SHADE,0.))
	_embers(h)
	_heading(h,anchor+Vector2(0,-168),"暮堡换岗","D U S K K E E P")
	_label(h,anchor+Vector2(0,-43),h.app.Texts.STORY.prologue,18,Color("e9ddc2"))
	if h.app.resumable:
		_button(h,anchor+Vector2(0,36),"继续游戏","continue",true)
		_button(h,anchor+Vector2(0,115),"新的冒险","choose")
	else:
		_button(h,anchor+Vector2(0,36),"新的冒险","choose",true)
		_button(h,anchor+Vector2(0,115),"暂无存档","continue",false,false)
	_links(h,anchor+Vector2(0,219))
	_label(h,Vector2(h.size.x-h.margin-106,h.size.y-37),"城堡原野   ·   独立试玩",16,Color("ecdbb7"))

static func choose(h):
	var anchor := Vector2(roundf(maxf(h.margin+190.,h.size.x*.223)),h.cy)
	var edge := anchor.x+193
	h.draw_rect(Rect2(0,0,edge,h.size.y),Color(SHADE,.97))
	_wash(h,edge,edge+238,Color(SHADE,.97),Color(SHADE,0.))
	_embers(h)
	_heading(h,anchor+Vector2(0,-183),"见习骑士","战 士")
	var x := anchor.x-174
	h.tx(x,h.cy-58,"初始武器",20,GOLD)
	h.tx(x+102,h.cy-58,"生锈铁剑",18,IVORY)
	h.tx(x,h.cy-24,"不屈",20,GOLD)
	h.tx(x+102,h.cy-24,"生命越低，攻击越高",18,IVORY)
	h.tx(x,h.cy+10,"战神降临",20,GOLD)
	h.tx(x+102,h.cy+10,"满能量变身 10 秒",18,IVORY)
	h.tx(x,h.cy+40,"提升攻击、攻速、移速和范围，减伤 30%",17,h.MUTED)
	var ember:=Color("ffab7a")
	var banner:=anchor+Vector2(0,88)
	for side in [-1.,1.]:
		h.draw_line(banner+Vector2(side*70,0),banner+Vector2(side*174,0),Color(ember,.52),1.,true)
		h.diamond(banner+Vector2(side*62,0),4,ember)
	h.tx(x,banner.y,"噩梦难度",22,ember,348,true)
	h.tx(x,banner.y+37,"击败四名守卫，逐一解除鹿神的祝福",17,IVORY,348,true)
	_button(h,anchor+Vector2(0,190),"进入幽暗森林","new",true)
	_button(h,anchor+Vector2(0,264),"返回","back")
	var knight:float = h.app.camera.unproject_position(Vector3.ZERO).x*h.size.x/h.app.viewport.size.x
	var turn_x := clampf(knight,anchor.x+310,h.size.x-h.margin-112)
	_button(h,Vector2(roundf(turn_x),h.cy+maxf(252,h.cy*.59)),"转身查看","turn",false,true,208.)
