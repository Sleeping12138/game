extends RefCounted
## Opening landscape, menu and live knight preview. The HUD owns input and safe margins.
const Style = preload("res://scripts/ui/ui_style.gd")
const FOREST = preload("res://assets/ui/title/moonlit_forest.png")
const KEEP = preload("res://assets/ui/title/keep.svg")
const ICONS = preload("res://assets/ui/title/actions.svg")
const SERIF = preload("res://assets/font/DuskSerif.ttf")
const LINKS = [["战绩","history"],["操作指南","help"],["设置","settings"],["退出","quit"]]
const GOLD = Style.NUMBER
const IVORY = Color("fff0cd")
const SHADE = Color("030e14")

static func _wash(h, x0:float, x1:float, start:Color, end:Color):
	var y:float = h.size.y
	h.draw_polygon(PackedVector2Array([Vector2(x0,0),Vector2(x1,0),Vector2(x1,y),Vector2(x0,y)]),
		PackedColorArray([start,end,end,start]))

# Protect the bridge on tablets. On ultrawide screens extend the shaded
# menu side once a tighter vertical crop would cut off the shrine.
static func forest_rect(size:Vector2) -> Rect2:
	var scale := minf(maxf(size.x/FOREST.get_width(),size.y/FOREST.get_height()),size.y*1.27/FOREST.get_height())
	var art := (FOREST.get_size()*scale).ceil()
	var offset := size-art
	var x := maxf(offset.x*.68, size.x*.45-art.x*.5) if offset.x<0 else offset.x
	return Rect2(Vector2(x,offset.y*.32).floor(),art)

static func landscape(h) -> Rect2:
	var rect := forest_rect(h.size)
	h.draw_rect(Rect2(Vector2.ZERO,h.size),SHADE)
	h.draw_texture_rect(FOREST,rect,false)
	if rect.position.x>0:
		_wash(h,rect.position.x,rect.position.x+rect.size.x*.15,SHADE,Color(SHADE,0.))
	return rect

# Anchor the sparks to the two braziers in the painting, including when cropped.
static func _glimmers(h, rect:Rect2):
	var t:float = h.app.scene_time
	for source in [Vector2(.381,.37),Vector2(.819,.33)]:
		var flame:Vector2 = rect.position+rect.size*source
		for i in 8:
			var age:=fposmod(t*(.41+i*.016)+i*.37,1.)
			var drift:=sin(t*1.9+i)*7.+sin(i*2.4)*14.
			var p:=flame+Vector2(drift*age,-age*54.)
			h.draw_circle(p,1.3,Color(GOLD,.85*sin(age*PI)),true,-1.,true)
	_fireflies(h,rect)

static func _fireflies(h, rect:Rect2):
	var t:float = h.app.scene_time
	for i in 22:
		var phase := t*(.61+.086*(i%7))+i*3.4
		var p := rect.position+rect.size*Vector2(.31+fmod(i*.379,.68),.24+fmod(i*.183,.76))
		p+=Vector2(sin(phase*.57)*18.,cos(phase*.9)*12.)
		var alpha := .24+.24*sin(phase)
		var r := .85+(i%4)*.23
		h.draw_circle(p,r*3.2,Color(GOLD,alpha*.16))
		h.draw_circle(p,r,Color(GOLD,alpha),true,-1.,true)

static func _label(h, center:Vector2, value:String, sz:int, tint:Color):
	var text:String = h.tr(value)
	var width := SERIF.get_string_size(text,0,-1,sz).x
	var at := (center+Vector2(-width*.5,sz*.36)).round()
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
	var box := Rect2(center-Vector2(width*.5,29),Vector2(width,58))
	var hit := Style.hit_rect(box,h.pad.mobile)
	var focus:bool = enabled and hit.has_point(h.hovered)
	var edge := Style.action_edge(primary,enabled,focus)
	var fill := Style.action_fill(primary,enabled)
	if focus: fill=fill.lightened(.09)
	var left := box.position.x
	var right := box.end.x
	var top := box.position.y
	var base := box.end.y
	var shape := PackedVector2Array([
		Vector2(left+9,top),Vector2(right-9,top),Vector2(right,top+9),Vector2(right,base-9),
		Vector2(right-9,base),Vector2(left+9,base),Vector2(left,base-9),Vector2(left,top+9)])
	h.draw_colored_polygon(shape,Color(fill,.96 if enabled else .77))
	shape.append(shape[0])
	h.draw_polyline(shape,edge,2. if focus else Style.STROKE,true)
	if primary:
		for side in [-1,1]:
			var at:Vector2 = center+Vector2((width*.5-29)*side,0)
			h.diamond(at,5.,edge)
			h.draw_line(at-Vector2(side*10,0),at-Vector2(side*37,0),Color(edge,.62),1.)
	var ink := Style.FOCUS if primary or focus else Style.TEXT
	# The title font is a small subset containing only campaign labels.
	if command=="new" and h.app._preview_floor:
		h.tx(box.position.x,center.y,text,24,ink,width,true)
	else:
		_label(h,center,text,24 if primary else 22,ink if enabled else Style.SUBTLE)
	if enabled: h.actions.append([hit,command])

static func _links(h, center:Vector2):
	var tile := ICONS.get_height()
	for i in LINKS.size():
		var at := center+Vector2((i-1.5)*92.,0)
		var hit := Rect2(at-Vector2(46,40),Vector2(92,80))
		var focus:bool = hit.has_point(h.hovered)
		var p := at+Vector2(0,-19 if focus else -16)
		if i:
			h.draw_line(at+Vector2(-46,-19),at+Vector2(-46,19),Color(Style.LINE,.75),1.)
		h.draw_texture_rect_region(ICONS,Rect2(p-Vector2(15,15),Vector2(30,30)),
			Rect2(i*tile,0,tile,tile),Style.FOCUS if focus else Style.ACCENT)
		h.tx(at.x-46,at.y+20,LINKS[i][0],17,Style.ACCENT if focus else Style.TEXT,92,true)
		h.actions.append([hit,LINKS[i][1]])

static func menu(h):
	var rect := landscape(h)
	_glimmers(h,rect)
	var x := roundf(maxf(h.margin+190.,h.size.x*.199))
	var anchor := Vector2(x,h.cy)
	_wash(h,0,x+96,Color(SHADE,.89),Color(SHADE,.79))
	_wash(h,x+96,x+302,Color(SHADE,.79),Color(SHADE,0.))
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
	_fireflies(h,Rect2(Vector2.ZERO,h.size))
	_heading(h,anchor+Vector2(0,-183),"见习骑士","战 士")
	var x := anchor.x-174
	h.tx(x,h.cy-58,"初始武器",20,GOLD)
	h.tx(x+102,h.cy-58,"生锈铁剑",18,IVORY)
	h.tx(x,h.cy-24,"不屈",20,GOLD)
	h.tx(x+102,h.cy-24,"生命越低，攻击越高",18,IVORY)
	h.tx(x,h.cy+10,"狂刃风暴",20,GOLD)
	h.tx(x+102,h.cy+10,"满怒后可移动连斩",18,IVORY)
	h.tx(x,h.cy+40,"风暴期间减伤 80%，最后一击震飞敌群",17,h.MUTED)
	var ember:=Color("ffab7a")
	var banner:=anchor+Vector2(0,88)
	for side in [-1.,1.]:
		h.draw_line(banner+Vector2(side*70,0),banner+Vector2(side*174,0),Color(ember,.52),1.,true)
		h.diamond(banner+Vector2(side*62,0),4,ember)
	var destination:="幽暗森林"
	if h.app._preview_floor:
		var floor_no:int=h.app._preview_floor
		destination=h.Forest.exploration_name(floor_no)
		h.tx(x,banner.y,{2:"地下二层",3:"地下三层",4:"地下四层"}[floor_no],22,ember,348,true)
		h.tx(x,banner.y+37,"探索地图  ·  种子 %d"%h.app._preview_seed,17,IVORY,348,true)
	else:
		h.tx(x,banner.y,"噩梦难度",22,ember,348,true)
		h.tx(x,banner.y+37,"击败四名守卫，逐一解除鹿神的祝福",17,IVORY,348,true)
	_button(h,anchor+Vector2(0,190),"进入"+destination,"new",true)
	_button(h,anchor+Vector2(0,264),"返回","back")
	var knight:float = h.app.camera.unproject_position(Vector3.ZERO).x*h.size.x/h.app.viewport.size.x
	var turn_x := clampf(knight,anchor.x+310,h.size.x-h.margin-112)
	_button(h,Vector2(roundf(turn_x),h.cy+maxf(252,h.cy*.59)),"转身查看","turn",false,true,208.)
