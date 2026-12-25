extends RefCounted
## Skill growth overlay. Selection only changes the preview. Each payment
## includes the observed level so a queued second click cannot buy two ranks.
const S = preload("res://scripts/ui/ui_style.gd")
const Art = preload("res://scripts/ui/skill_board_icons.gd")
const Paths = preload("res://scripts/warrior_skills/growth.gd")
const TABS = ["bag", "stats", "skills", "passives", "map"]
const TITLES = ["背包", "属性", "技能加点", "被动", "地图"]
const HEIGHT := 456
const ROSTER := 256
const DETAIL := 324
const LINK := Color("9caaa9")
const SLOT := Color("0d141a")
const HEADER_LINE := Color("829b93")

static func draw(h):
	h.draw_rect(Rect2(Vector2.ZERO,h.size), Color("0510143c"))
	_navigation(h)
	var width := minf(1160, h.size.x - maxf(184, h.margin * 2))
	var tree_width := width - ROSTER - DETAIL - 2 * S.GAP
	var pos := Vector2(roundf(h.cx - width * .5), roundf(h.cy - HEIGHT * .5 + 8))
	var learned: Dictionary = h.run._skill(h.skill_id)
	if learned.is_empty() and not h.d.skills.is_empty():
		learned = h.d.skills[0]
	# Still show a sample tree and explain where to start before the first lesson.
	var id: String = learned.get("id", "spin")
	var rank: int = learned.get("level", 0)
	var fixed: int = learned.get("branch", -1)
	var route: int = fixed if fixed >= 0 else clampi(h.skill_branch, 0, 2)
	_roster(h, pos, id)
	pos.x += ROSTER + S.GAP
	_tree(h, pos, tree_width, id, rank, route, fixed)
	pos.x += tree_width + S.GAP
	_detail(h, pos, id, rank, route, rank >= 2 and fixed < 0)

static func _action(h, box: Rect2, cmd: String) -> bool:
	var hit := S.hit_rect(box,h.pad.mobile)
	h.actions.append([hit,cmd])
	return hit.has_point(h.hovered)

static func _navigation(h):
	h.draw_rect(Rect2(0,0,h.size.x,58), Color("0f191cf7"))
	var show_labels: bool = h.pad.mobile or Rect2(h.cx-245,0,490,93).has_point(h.hovered)
	for i in TABS.size():
		var p := Vector2(roundf(h.cx)+(i-2)*98,29)
		var active := i == 2
		var hit := Rect2(p.x-48,0,96,93 if show_labels else 58)
		var focus := not active and _action(h,hit,TABS[i])
		if i > 0: h.draw_circle(p-Vector2(49,0),1.8,HEADER_LINE)
		h.diamond(p,26,S.ACCENT if active else (S.FOCUS if focus else S.LINE))
		h.diamond(p,24,S.SELECTED if active else S.SECONDARY)
		Art.draw(h, TABS[i], p, 26, Color.WHITE if active or focus else Color("bebfbf"))
		if active: h.draw_rect(Rect2(p.x-18,53,36,1),S.ACCENT)
		if active or show_labels:
			var half := 48 if show_labels else 106
			var label := Rect2(p.x-half,58,half*2,35)
			h.draw_rect(label,S.PANEL)
			h.draw_rect(label,S.LINE,false,S.STROKE)
			h.tx(label.position.x,75,TITLES[i],S.BODY_SIZE,S.TEXT if active or focus else S.SUBTLE,label.size.x,true)
	var close := Vector2(roundf(h.size.x-maxf(28,h.margin+2)),29)
	var hover := _action(h,Rect2(close-Vector2(24,24),Vector2(48,48)),"back")
	for dx in [-6,6]:
		h.draw_line(close+Vector2(dx,6),close-Vector2(dx,6),S.FOCUS if hover else S.SUBTLE,2.5,true)

static func _panel(h, p: Vector2, width: float, title: String, right: String = ""):
	var outer := Rect2(p,Vector2(width,HEIGHT))
	h.draw_rect(outer.grow(3),Color("09111599"))
	h.draw_rect(outer,S.PANEL)
	h.draw_rect(Rect2(p,Vector2(width,S.HEADER_HEIGHT)),S.HEADER)
	h.draw_rect(outer,HEADER_LINE,false,S.STROKE)
	h.draw_rect(Rect2(p.x,p.y+S.HEADER_HEIGHT,width,1),HEADER_LINE)
	for dx in [0,width]:
		var direction := 1 if dx == 0 else -1
		for dy in [0,S.HEADER_HEIGHT,HEIGHT]:
			var c := p+Vector2(dx,dy)
			var sy := 1 if dy == 0 else -1
			h.draw_line(c+Vector2(8*direction,0),c+Vector2(8*direction,5*sy),S.ACCENT,S.STROKE)
			h.draw_line(c+Vector2(0,5*sy),c+Vector2(8*direction,5*sy),S.ACCENT,S.STROKE)
			h.draw_rect(Rect2(c+Vector2(4*direction,5*sy)-Vector2.ONE,Vector2(2,2)),S.FOCUS)
	h.tx(p.x+26,p.y+17,title,S.TITLE_SIZE,S.TEXT)
	if not right.is_empty():
		_right(h,p+Vector2(width-21,17),right,S.BODY_SIZE,S.NUMBER)

static func _right(h, end: Vector2, value: String, size: int, ink: Color):
	h.tx(end.x-h.font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x,end.y,value,size,ink)

static func _divider(h, p: Vector2, width: float):
	h.draw_rect(Rect2(p,Vector2(width,1)),HEADER_LINE)

static func _roster(h, pos: Vector2, id: String):
	_panel(h,pos,ROSTER,"已学技能","%d/%d" % [h.d.skills.size(),h.run.Def.MAX_SKILLS])
	for i in h.run.Def.MAX_SKILLS:
		var p := pos+Vector2(S.PAD,76+i*50)
		var box := Rect2(p-Vector2(2,24),Vector2(ROSTER-28,48))
		var skill: Dictionary = h.d.skills[i] if i<h.d.skills.size() else {}
		var picked: bool = skill.get("id","") == id
		var focus := not skill.is_empty() and _action(h,box,"skill_select/"+skill.id)
		if picked: h.draw_rect(box,S.SELECTED)
		if focus or picked:
			var ink := S.FOCUS if focus else S.ACCENT
			for y in [box.position.y,box.end.y]:
				h.draw_rect(Rect2(box.position.x,y,box.size.x,1),ink)
		else:
			h.draw_rect(Rect2(box.position.x,box.end.y,box.size.x,1),S.LINE)
		var frame := Rect2(p+Vector2(5,-20),Vector2(40,40))
		h.draw_rect(frame,SLOT)
		h.draw_rect(frame,S.ACCENT if picked else S.LINE,false,S.STROKE)
		if skill.is_empty():
			h.tx(p.x+61,p.y,"未学习",S.NOTE_SIZE,S.SUBTLE)
			continue
		Art.base(h,skill.id,frame.get_center(),S.ICON_SIZE)
		h.tx(p.x+61,p.y,h.run.SKILLS[skill.id].title,S.BODY_SIZE,S.TEXT)
		_right(h,p+Vector2(ROSTER-38,0),"Lv.%d" % skill.level,S.BODY_SIZE,S.NUMBER)
	_divider(h,pos+Vector2(20,289),ROSTER-40)
	var values := ["Lv.%d" % h.d.level,str(h.d.skill_points),str(h.d.gold)]
	for i in 3:
		var p := pos+Vector2(38,314+31*i)
		Art.draw(h,["sword","point","coin"][i],p,20)
		h.tx(p.x+23,p.y,["战士","技能点","金币"][i],S.BODY_SIZE,S.TEXT)
		_right(h,p+Vector2(ROSTER-62,0),values[i],S.BODY_SIZE,S.NUMBER)
	_divider(h,pos+Vector2(20,398),ROSTER-40)
	h.tx(pos.x+31,pos.y+424,"Lv.%d 获得 1 技能点" % h.run.next_skill_level(),S.NOTE_SIZE,S.TEXT)

static func _rank(rank: int, legacy: bool) -> String:
	if legacy: return "Lv.%d  待选路线" % rank
	if rank == 0: return "未学习"
	if rank == 3: return "Lv.3  已满级"
	return "Lv.%d → Lv.%d" % [rank,rank+1]

static func _tree(h, p: Vector2, width: float, id: String, rank: int, route: int, fixed: int):
	var title: String = h.run.SKILLS[id].title
	var legacy := rank >= 2 and fixed < 0
	_panel(h,p,width,title,_rank(rank,legacy))
	var grid := Rect2(p+Vector2(12,46),Vector2(width-24,HEIGHT-60))
	for x in range(0,int(grid.size.x),21):
		h.draw_rect(Rect2(grid.position+Vector2(x,0),Vector2(1,grid.size.y)),Color("89c5ad0e"))
	for y in range(0,int(grid.size.y),21):
		h.draw_rect(Rect2(grid.position+Vector2(0,y),Vector2(grid.size.x,1)),Color("89c5ad0e"))
	var root := p+Vector2(roundf(width*.178),248)
	var mid := p+Vector2(roundf(width*.53),248)
	var last := p+Vector2(roundf(width*.826),248)
	var cols := [root.x,mid.x,last.x]
	for i in 3:
		var active: bool = i == mini(rank,2) and rank > 0
		h.tx(cols[i]-55,p.y+67,["初学","进阶","精通"][i],S.BODY_SIZE,S.ACCENT if active else S.SUBTLE,110,true)
	var dy := 96
	var fork := root+Vector2(roundf((mid.x-root.x)*.48),0)
	var path_ink := S.ACCENT if rank else LINK
	h.draw_line(root,fork,path_ink,2)
	h.draw_line(fork-Vector2(0,dy),fork+Vector2(0,dy),LINK,1)
	if route != 1:
		h.draw_line(fork,fork+Vector2(0,(route-1)*dy),path_ink,2)
	for i in 3:
		var offset := Vector2(0,(i-1)*dy)
		var chosen := route == i
		var locked := fixed >= 0 and not chosen
		var ink := path_ink if chosen else (S.LINE if locked else LINK)
		var second := path_ink if chosen and fixed >= 0 else (S.LINE if locked else LINK)
		h.draw_line(fork+offset,mid+offset,ink,2 if chosen else 1)
		h.draw_line(mid+offset,last+offset,second,2 if chosen and fixed >= 0 else 1)
		_pin(h, fork+offset+Vector2(26,0),ink)
		_pin(h, ((mid+last)*.5).round()+offset,second)
		var node := mid+offset
		var focus := fixed < 0 and _action(h,Rect2(node-Vector2(60,34),Vector2(120,86)),"branch/%d" % i)
		var advanced := chosen and fixed >= 0
		var label: String = Paths.PATHS[id][i][0]
		_node(h,node,id,i,false,chosen and not advanced,locked,focus,label)
		_node(h,last+offset,id,i,true,advanced,not advanced,false,"")
	h.draw_rect(Rect2(fork-Vector2(3,3),Vector2(6,6)),path_ink)
	_node(h,root,id,-1,false,false,false,false,title)
	var note := ""
	if rank == 0: note = "成长示例  ·  向武功大师学习后解锁"
	elif rank == 1 or legacy: note = "选定进阶路线后，本局不可更改"
	if note != "": h.tx(p.x,p.y+426,note,S.NOTE_SIZE,S.SUBTLE,width,true)

static func _pin(h,p: Vector2,ink: Color):
	h.draw_rect(Rect2(p-Vector2(4,4),Vector2(8,8)),SLOT)
	h.draw_rect(Rect2(p-Vector2(3,3),Vector2(6,6)),ink)
	h.draw_rect(Rect2(p-Vector2.ONE,Vector2(2,2)),SLOT)

static func _node(h, p: Vector2, id: String, branch: int, mastery: bool, active: bool, locked: bool, focus: bool, label: String):
	var side := S.NODE_SIZE if mastery else S.NODE_SIZE+4
	var box := Rect2(p-Vector2.ONE*side*.5,Vector2.ONE*side)
	h.draw_rect(box.grow(2),SLOT)
	h.draw_rect(box,S.SELECTED if active else SLOT)
	var ink := S.FOCUS if focus else (S.ACCENT if active else (S.LINE if locked else HEADER_LINE))
	h.draw_rect(box,ink,false,S.STROKE)
	if branch == -1:
		Art.base(h,id,p,40)
	else:
		Art.branch(h,id,branch,p,36,mastery,locked)
	if locked: Art.draw(h,"lock",box.end-Vector2(6,6),17)
	if active:
		for sx in [-1,1]:
			for sy in [-1,1]:
				var tip := p+Vector2(sx,sy)*(side*.5+4)
				h.draw_line(tip,tip-Vector2(sx*10,0),S.FOCUS,3)
				h.draw_line(tip,tip-Vector2(0,sy*10),S.FOCUS,3)
	if label != "":
		h.tx(p.x-72,p.y+42,label,S.NOTE_SIZE,S.ACCENT if active else (S.SUBTLE if locked else S.TEXT),144,true)

static func _detail(h, p: Vector2, id: String, rank: int, branch: int, legacy: bool):
	_panel(h,p,DETAIL,"选择路线" if legacy else ("技能详情" if rank==3 else "升级预览"))
	var effect: Array = Paths.PATHS[id][branch]
	var icon := Rect2(p+Vector2(28,57),Vector2(56,56))
	h.draw_rect(icon,SLOT)
	h.draw_rect(icon,HEADER_LINE,false,S.STROKE)
	Art.branch(h,id,branch,icon.get_center(),40,rank>=2 and not legacy,false)
	h.tx(p.x+101,p.y+70,effect[0],S.BODY_SIZE,S.TEXT)
	h.tx(p.x+101,p.y+96,_rank(rank,legacy),S.NOTE_SIZE,S.NUMBER)
	_divider(h,p+Vector2(23,126),DETAIL-46)
	h.diamond(p+Vector2(35,145),4,S.ACCENT)
	h.tx(p.x+51,p.y+145,"进阶" if rank<2 or legacy else "已进阶",S.NOTE_SIZE,S.ACCENT)
	h.tx(p.x+51,p.y+168,effect[1],S.NOTE_SIZE,S.TEXT)
	_right(h,p+Vector2(DETAIL-26,168),effect[2],S.NOTE_SIZE,S.NUMBER)
	if rank<2: Art.draw(h,"lock",p+Vector2(35,196),14)
	else: h.diamond(p+Vector2(35,196),4,S.ACCENT)
	h.tx(p.x+51,p.y+196,"精通" if rank<3 or legacy else "已精通",S.NOTE_SIZE,S.SUBTLE if rank<2 else S.ACCENT)
	h.tx(p.x+51,p.y+219,effect[3],S.NOTE_SIZE,S.TEXT)
	_divider(h,p+Vector2(23,246),DETAIL-46)
	if legacy:
		h.tx(p.x,p.y+299,"保留原有等级，免费补选一次",S.NOTE_SIZE,S.SUBTLE,DETAIL,true)
		_button(h,p+Vector2(18,334),"选定路线","免费补选","upgrade/legacy/%s/%d/%d" % [id,branch,rank],true,true)
	elif rank == 0:
		h.tx(p.x,p.y+301,"还没有学会招式",S.BODY_SIZE,S.TEXT,DETAIL,true)
		h.tx(p.x,p.y+336,"在地图上寻找标有「师」的地点",S.NOTE_SIZE,S.SUBTLE,DETAIL,true)
	elif rank == 3:
		h.diamond(p+Vector2(DETAIL*.5,306),9,S.ACCENT)
		h.diamond(p+Vector2(DETAIL*.5,306),5,S.HEADER)
		h.tx(p.x,p.y+341,"已掌握%s的精通效果" % effect[0],S.BODY_SIZE,S.ACCENT,DETAIL,true)
	else:
		_payment(h,p,id,branch,rank)
	var link := Rect2(p+Vector2(DETAIL-212,405),Vector2(196,48))
	var hover := _action(h,link,"skill_master")
	var text := "武功大师 · 购买秘籍" if rank in [1,2] else "武功大师 · 学习招式"
	var ink := S.ACCENT if hover else S.TEXT
	var end := p+Vector2(DETAIL-26,427)
	_right(h,end,text,S.NOTE_SIZE,ink)
	var line: float = h.font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,S.NOTE_SIZE).x
	h.draw_rect(Rect2(end.x-line,end.y+12,line+10,1),ink)
	for y in [-5,5]: h.draw_line(end+Vector2(5,y),end+Vector2(10,0),ink,1.5,true)

static func _payment(h, p: Vector2, id: String, branch: int, rank: int):
	var amount: int = h.app.manual_count(id)
	var cost: int = h.run.skill_cost(id)
	Art.draw(h,id,p+Vector2(47,275),36)
	h.tx(p.x+79,p.y+275,h.run.SKILLS[id].title+"秘籍",S.BODY_SIZE,S.TEXT)
	_right(h,p+Vector2(DETAIL-27,275),"× %d" % amount,S.BODY_SIZE,S.TEXT if amount>0 else S.UNAVAILABLE)
	var lacks := PackedStringArray()
	if h.d.skill_points < 1: lacks.append("1 技能点")
	if h.d.gold < cost: lacks.append("%d 金币" % (cost-h.d.gold))
	var price := "1 技能点 + %d 金币" % cost
	if not lacks.is_empty(): price = "缺 " + " + ".join(lacks)
	var target := "/%s/%d/%d" % [id,branch,rank]
	_button(h,p+Vector2(18,305),"技能点升级",price,"upgrade/points"+target,true,lacks.is_empty())
	_button(h,p+Vector2(18,356),"秘籍直升","消耗 1 本秘籍" if amount else "缺 1 本秘籍","upgrade/book"+target,false,amount>0)

static func _button(h,p: Vector2,label: String,price: String,cmd: String,primary: bool,enabled: bool):
	var box := Rect2(p,Vector2(DETAIL-36,40))
	var focus := enabled and _action(h,box,cmd)
	var edge := S.action_edge(primary,enabled,focus)
	h.draw_rect(box,S.action_fill(primary,enabled))
	h.draw_rect(box,edge,false,S.STROKE)
	h.draw_rect(Rect2(p.x+118,p.y+9,1,22),edge)
	h.tx(p.x,p.y+20,label,S.BODY_SIZE,S.TEXT if enabled else S.SUBTLE,118,true)
	var ink := (S.NUMBER if primary else S.TEXT) if enabled else S.UNAVAILABLE
	h.tx(p.x+119,p.y+20,price,S.NOTE_SIZE,ink,box.size.x-119,true)
