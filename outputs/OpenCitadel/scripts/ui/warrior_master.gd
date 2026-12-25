extends RefCounted
## The ring leaves the centre clear for the lesson. Only the displayed
## transaction is registered, and the run revalidates it on activation.
const S = preload("res://scripts/ui/ui_style.gd")
const A = preload("res://scripts/ui/skill_board_icons.gd")
const B = preload("res://scripts/warrior_skills/book.gd")
const STEP = TAU / (B.U - 1)
const R = 248.
static var _paper_grain: Texture2D

static func pivot(view: Vector2) -> Vector2:
	return Vector2(390 + maxf(0,view.x-1280)*.30, view.y*.5+1).round()

static func make_veil() -> ColorRect:
	var veil := ColorRect.new()
	veil.visible = false
	veil.show_behind_parent = true
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/master_veil.gdshader")
	veil.material = mat
	return veil

static func draw(h):
	var seal := pivot(h.size)
	var paper := Vector2(776+(h.size.x-1280)*.70, h.cy-247).round()
	paper.x = minf(paper.x, h.size.x-h.margin-451)
	h.master_veil.material.set_shader_parameter("hub", seal)
	h.master_veil.material.set_shader_parameter("canvas_size", h.size)
	_compass(h, seal)
	_nav(h)
	_scroll(h, paper)
	_slots(h, seal, paper)

static func _bind(h, r: Rect2, cmd: String) -> bool:
	if cmd.is_empty(): return false
	var area := S.hit_rect(r, h.pad.mobile)
	h.actions.append([area, cmd])
	return area.has_point(h.hovered) or h.app.lesson.focus_command == cmd

static func _plate(h,box:Rect2,cut:float,fill:Color,edge:Color=Color.TRANSPARENT,stroke:float=1.):
	var a=box.position
	var b=box.end
	var pts=PackedVector2Array([
		a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),b-Vector2(0,cut),
		b-Vector2(cut,0),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a+Vector2(0,cut)
	])
	h.draw_colored_polygon(pts,fill)
	if edge.a>0.:
		pts.append(pts[0])
		h.draw_polyline(pts,edge,stroke,true)

static func _nav(h):
	var x=maxf(h.margin,40+int((h.size.x-1280)*.10))
	A.draw(h,"skills",Vector2(x+16,43),S.ICON_SIZE)
	h.tx(x+46,42,"武功大师",27,S.FOCUS)
	h.draw_rect(Rect2(x+169,33,1,20),S.LINE)
	h.tx(x+187,43,"第一层" if h.d.floor==1 else "第 %d 层"%h.d.floor,17,S.SUBTLE)
	var end=h.size.x-x
	var points:=str(h.d.skill_points)
	var count_width:=maxf(39.,ceilf(h.font.get_string_size(points,0,-1,18).x)+12)
	var box=Rect2(end-245-count_width,22,129+count_width,S.TOUCH_MIN)
	var hot=_bind(h,box,"skills")
	_plate(h,box,5,Color("172323ee"),S.FOCUS if hot else S.LINE)
	var c=box.position+Vector2(84,24)
	A.draw(h,"point",c-Vector2(60,0),20)
	h.tx(c.x-38,c.y,"技能加点",17,S.TEXT)
	h.draw_rect(Rect2(c.x+42,c.y-12,1,24),S.LINE)
	h.tx(c.x+44,c.y,points,18,S.ACCENT,count_width,true)
	box=Rect2(end-102,22,102,48)
	c=box.get_center()
	hot=_bind(h,box,"back")
	_plate(h,box,5,Color("172323ee"),S.FOCUS if hot else S.LINE)
	h.draw_polyline(PackedVector2Array([c+Vector2(-21,-8),c+Vector2(-29,0),c+Vector2(-21,8)]),S.SUBTLE,2.6,true)
	h.tx(c.x-10,c.y,"返回",18,S.TEXT)

static func _compass(h, seal: Vector2):
	h.draw_arc(seal,R,0,TAU,200,Color("0c2222bd"),65,true)
	for r in [R-34,R+34,R+39,R-44]:
		h.draw_arc(seal,r,0,TAU,236,Color("81b699ad") if r==R+34 else Color("83b69a72"),1.25,true)
	for j in range((B.U-1)*8):
		var v=Vector2.from_angle((j+.5)*STEP/8)
		var major=j%8==3
		h.draw_line(seal+v*288,seal+v*(297 if major else 291),Color("dbcf9e") if major else Color("abc2ab77"),1.,true)
	for j in range(B.U-1):
		var a=(j-2)*STEP
		var mark=(seal+Vector2.from_angle(a+STEP*.5)*R).round()
		if j%5==2:
			h.draw_line(mark-Vector2(0,6),mark+Vector2(0,6),S.NUMBER,1.)
			h.draw_line(mark-Vector2(6,0),mark+Vector2(6,0),S.NUMBER,1.)
		h.diamond(mark,3,Color("c0a97a") if j%5==2 else Color("669778"))
		var id=B.IDS[j+1]
		var active=id==h.master_id
		var owns=not h.run._skill(id).is_empty()
		var p=(seal+Vector2.from_angle(a)*R).round()
		var cmd="master_select/"+id
		var hot=_bind(h,Rect2(p-Vector2.ONE*33,Vector2.ONE*66),cmd)
		var radius=41 if active else 32
		var rect=Rect2(p-Vector2.ONE*radius,Vector2.ONE*radius*2)
		var edge=S.FOCUS if active or hot else (S.ACCENT if owns else Color("759284"))
		if active:
			h.draw_arc(seal,R+44,a-STEP*.44,a+STEP*.44,24,S.ACCENT,3.,true)
			h.draw_arc(seal,R-47,a-STEP*.41,a+STEP*.41,24,S.ACCENT,2.,true)
			h.draw_colored_polygon(PackedVector2Array([seal+Vector2.from_angle(a-.04)*(R-48),seal+Vector2.from_angle(a+.04)*(R-48),seal+Vector2.from_angle(a)*(R-60)]),S.ACCENT)
		_plate(h,rect,13 if active else 10,Color("0b1618"),edge,2.4 if active or hot else 1.)
		_plate(h,rect.grow(-5),10 if active else 8,Color("244c3c") if active else (S.SELECTED if owns or hot else Color("182525")),S.ACCENT if active else Color.TRANSPARENT)
		A.base(h,id,p+(Vector2.DOWN*2 if h.app.lesson.press_target==cmd else Vector2.ZERO),48 if active else 38)
		if owns:
			var q=p+Vector2(22,-23)
			h.diamond(q,13,S.ACCENT)
			h.diamond(q,12,Color("142d29"))
			h.draw_polyline(PackedVector2Array([q+Vector2(-6,0),q+Vector2(-2,4),q+Vector2(6,-5)]),S.ACCENT,2,true)
		if hot and active: h.diamond(seal+Vector2.from_angle(a)*(R+44),5,S.FOCUS)
	_replay(h, seal+Vector2(0,145))

static func _replay(h, mid: Vector2):
	var hit=Rect2(mid-Vector2(71,24),Vector2(142,48))
	var highlight=_bind(h,hit,"replay")
	var playing=h.app.lesson.move!=0 and h.app.lesson.performance_length>0.
	_plate(h,hit.grow_individual(0,-5,0,-5),6,Color("101f1fed"),S.FOCUS if highlight else Color("6b9082"))
	var q=mid+Vector2(-47,0)
	h.draw_arc(q,7,-1.25,3.38,18,S.ACCENT,1.8,true)
	h.draw_colored_polygon(PackedVector2Array([q+Vector2(-11,-4),q+Vector2(-4,-1),q+Vector2(-6,4)]),S.ACCENT)
	h.tx(mid.x-29,mid.y,"重新演示" if playing else "再看一次",16,S.FOCUS)
	if playing: h.draw_rect(Rect2(mid.x-64,mid.y+17,128*clampf(h.app.lesson.t/h.app.lesson.performance_length,0,1),2),S.ACCENT)

static func _slots(h, seal: Vector2, paper: Vector2):
	var x=seal.x-301
	var y=h.cy+319
	h.tx(x,y,"已学",16,S.SUBTLE)
	h.tx(x+45,y,"%d / %d"%[h.d.skills.size(),h.run.Def.MAX_SKILLS],18,S.ACCENT)
	for n in h.run.Def.MAX_SKILLS:
		var px=x+109+n*138
		var filled=n<h.d.skills.size()
		var key=str(n+1) if h.pad.mobile else h.pad.key_title("s"+str(n+1))
		var width=26 if key.length()==1 else 32
		var long_label=h.font.get_string_size(key,0,-1,S.NOTE_SIZE).x>width
		if long_label: width=124
		var key_y=y-12 if long_label else y
		var label_y=y+14 if long_label else y
		h.draw_rect(Rect2(px,key_y-12,width,24),Color("101a1add"))
		h.draw_rect(Rect2(px,key_y-12,width,24),S.LINE,false,1.)
		h.tx(px,key_y,key,S.NOTE_SIZE,S.NUMBER if filled else S.SUBTLE,width,true)
		var label_x=px if long_label else px+width
		if filled:
			var id=h.d.skills[n].id
			A.base(h,id,Vector2(label_x+19,label_y),22)
			h.tx(label_x+36,label_y,h.run.SKILLS[id].title,16,S.TEXT)
		else: h.tx(label_x+10,label_y,"空位",16,Color("94aba1"))
	var tip="点选招式，观看大师演示" if h.pad.mobile else "方向键选招    ·    空格重看"
	h.tx(paper.x,y,tip,16,S.SUBTLE,438,true)

# Break between complete clauses so decimal timings and their units stay together.
static func skill_text(font:Font,description:String,width:float,size:int)->String:
	var lines:=PackedStringArray()
	var current:=""
	var clause:=""
	for ch in description:
		clause+=ch
		if ch not in ["，","。","！","？"]: continue
		if current!="" and font.get_string_size(current+clause,0,-1,size).x>width:
			lines.append(current)
			current=""
		current+=clause
		clause=""
	lines.append(current+clause)
	return "\n".join(lines)

# The quoted count also prevents a stale pointer event from buying another book.
static func quote(h) -> String:
	if h.app.page() != "master": return ""
	var run = h.app.run
	var id: String = h.master_id
	if not run.SKILLS.has(id) or run.SKILLS[id].hero != run.d.hero: return ""
	if not run._skill(id).is_empty():
		if run.manual_block(id) != "": return ""
		return "master_book/%s/%d" % [id,run.manual_count(id)]
	if run.d.skills.size() >= run.Def.MAX_SKILLS or run.d.gold < run.SKILLS[id].price:
		return ""
	return "master_learn/" + id

# Cache the texture so the animated HUD only needs one grain draw per frame.
static func _paper(h, paper: Vector2):
	if _paper_grain == null:
		var grain := Image.create(438,468,false,Image.FORMAT_RGBA8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 56182
		for i in 1120:
			grain.set_pixel(rng.randi_range(15,423),rng.randi_range(9,460),Color("b4c8af0b"))
		_paper_grain = ImageTexture.create_from_image(grain)
	h.draw_texture(_paper_grain, paper)

static func _right(h, end: Vector2, value: String, size: int, ink: Color):
	h.tx(end.x-h.font.get_string_size(value,0,-1,size).x,end.y,value,size,ink)

static func _scroll(h, paper: Vector2):
	var x=paper.x
	var y=paper.y
	var w=438.
	var pts=PackedVector2Array([
		paper,paper+Vector2(w,0),paper+Vector2(w,468),paper+Vector2(259,468),
		paper+Vector2(219,483),paper+Vector2(179,468),paper+Vector2(0,468)
	])
	h.draw_rect(Rect2(x+8,y+11,w,474),Color("030d0d69"))
	h.draw_colored_polygon(pts,S.PANEL)
	pts.append(pts[0])
	h.draw_polyline(pts,Color("657f73"),1,true)
	for dx in [8,w-9]:h.draw_rect(Rect2(x+dx,y+4,1,456),Color("324f42"))
	_paper(h, paper)
	h.draw_rect(Rect2(x-13,y-3,w+26,8),Color("243831"))
	h.draw_rect(Rect2(x-13,y-3,w+26,2),Color("87a895"))
	h.draw_rect(Rect2(x-13,y+4,w+26,1),Color("777456"))
	for px in [x-13,x+w+7]:
		h.draw_rect(Rect2(px,y-6,7,15),Color("b49860"))
		h.draw_rect(Rect2(px,y-5,7,3),Color("efd693"))
		h.draw_rect(Rect2(px,y+7,7,2),Color("634e33"))
	for px in [x+28,x+w-46]:
		h.draw_rect(Rect2(px,y-8,18,19),Color("345847"))
		h.draw_rect(Rect2(px,y-8,18,2),Color("789485"))
		h.draw_rect(Rect2(px+2,y-6,2,15),Color("557c64"))
	for px in [x+38,x+w-146]:
		h.draw_rect(Rect2(px+5,y+50,98,1),Color("739183"))
		for z in [px,px+108]: h.diamond(Vector2(z,y+50),2.8,Color("91beaa"))
	for level in [116,177,312]:h.draw_rect(Rect2(x+36,y+level,w-72,1),S.DIVIDER)
	_details(h, x, y, w)

static func _details(h, x: float, y: float, w: float):
	var id=h.master_id
	var info=h.run.SKILLS[id]
	var index=B.IDS.find(id)
	var skill=h.run._skill(id)
	var owned=not skill.is_empty()
	var full=h.d.skills.size()>=h.run.Def.MAX_SKILLS
	var level_cap=owned and skill.level>=h.run.Def.MAX_SKILL_LEVEL
	var cd=h.run.cooldown(skill) if owned else info.cd
	var cap=h.run.skill_cap(skill) if owned else info.cap
	h.tx(x,y+50,info.title,29,S.FOCUS,w,true)
	var status="未学    ·    使用第 %d 槽"%(h.d.skills.size()+1) if not full else "未学    ·    四个技能槽已满"
	if owned:status="已学  Lv.%d    ·    %s秘籍 ×%d"%[skill.level,info.title,h.run.manual_count(id)]
	h.tx(x,y+88,status,17,S.ACCENT if owned or not full else S.UNAVAILABLE,w,true)
	h.tx(x+40,y+146,B.TYPES[index]+("   ·   地空" if index in B.AIR else "   ·   地面"),17,S.SUBTLE)
	h.tx(x+131,y+146,"耗魔  %d"%info.mp,17,S.TEXT,132,true)
	_right(h,Vector2(x+w-39,y+146),"冷却  %s 秒"%String.num(snappedf(cd,.1),1).trim_suffix(".0"),17,S.TEXT)
	var lines=skill_text(h.font,info.desc,360,19).split("\n")
	var fs=19
	for s in lines:
		if h.font.get_string_size(s,0,-1,fs).x>360: fs=18
	if fs!=19:lines=skill_text(h.font,info.desc,360,fs).split("\n")
	for i in lines.size():
		h.tx(x+40,y+(200+i*26 if lines.size()>2 else 211+i*33),lines[i],fs,S.TEXT)
	var bonus="每级缩短 10% 冷却" if id in ["blood","step"] else "每级提升 10% 伤害"
	if level_cap:
		var gain=str((skill.level-1)*10)+"%"
		bonus=("冷却缩短 " if id in ["blood","step"] else "伤害提升 ")+gain
	if cap>1:bonus="可储存 %d 次    "%cap+bonus
	h.tx(x+40,y+286,bonus,16,S.SUBTLE)
	_checkout(h,x,y,w,owned,level_cap)

static func _checkout(h, x: float, y: float, w: float, owned: bool, level_cap: bool):
	var id=h.master_id
	var info=h.run.SKILLS[id]
	var cost=h.run.manual_price(id) if owned else info.price
	A.draw(h,"coin",Vector2(x+52,y+342),20)
	h.tx(x+74,y+342,"%d 金"%h.d.gold,19,S.NUMBER)
	var reason:=""
	if owned: reason=h.run.manual_block(id)
	elif h.d.skills.size()>=h.run.Def.MAX_SKILLS: reason="本局无法替换"
	elif h.d.gold<cost: reason="还缺 %d 金币"%(cost-h.d.gold)
	var balance=("购后" if owned else "学后")+"余额  %d 金"%(h.d.gold-cost)
	_right(h,Vector2(x+w-38,y+342),reason if reason!="" else balance,17,S.UNAVAILABLE if reason!="" else S.NUMBER)
	var cmd=quote(h)
	var enabled=cmd!=""
	var box=Rect2(x+35,y+368,w-70,54)
	var hover=_bind(h,box,cmd)
	var label="购买%s秘籍"%info.title if owned else "学习"+info.title
	var press=2 if enabled and h.app.lesson.press_target==cmd else 0
	_plate(h,box,5,S.action_fill(true,enabled).lightened(.06 if hover else 0.),S.action_edge(true,enabled,hover))
	if level_cap:
		h.tx(x,y+395,"已满级",19,S.ACCENT,w,true)
	else:
		var icon="lock" if not enabled else (id if owned else "skills")
		A.draw(h,icon,Vector2(x+63,y+395+press),24)
		h.tx(x+67,y+395+press,label,18,S.TEXT if enabled else S.SUBTLE,218,true)
		h.draw_rect(Rect2(x+299,y+380,1,30),Color("86ac9c") if enabled else S.DIVIDER)
		h.tx(x+300,y+395+press,"%d 金"%cost,18,S.NUMBER if enabled else S.SUBTLE,102,true)
	var caption="购买后进入技能加点，选定分支再使用。" if owned else "每局最多学四招，学后不可替换。"
	if level_cap: caption="此招已练至最高等级。"
	if h.app.lesson.notice_time>0 and h.app.lesson.notice!="":caption=h.app.lesson.notice
	h.tx(x,y+447,caption,15,S.ACCENT if caption==h.app.lesson.notice else S.SUBTLE,w,true)
