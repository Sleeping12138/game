extends RefCounted
## Full catalogue stays visible on both desktop and touchscreen. A selection
## previews the action; only the separate gold button can spend money.
const B=preload("res://scripts/warrior_skills/book.gd")
const Icons=preload("res://scripts/ui/warrior_icons.gd")

static func draw(h):
	var o:Vector2=h.window_box("武功大师    /    第 %d 层"%h.d.floor,1128,630)
	var slots:Array=h.d.skills
	var learned:={}
	for i in slots.size(): learned[slots[i].id]=i
	h.tx(o.x+616,o.y+37,"已学  %d / %d"%[slots.size(),h.run.Def.MAX_SKILLS],19,h.GREEN)
	h.tx(o.x+801,o.y+37,"持有  %d 金"%h.d.gold,19,h.GOLD)
	for i in h.run.Def.MAX_SKILLS:
		var x:float=o.x+26+i*272
		var filled:bool=i<slots.size()
		var key:String="第 %d 槽"%(i+1) if h.pad.mobile else h.pad.key_title("s"+str(i+1))
		h.frame(Rect2(x,o.y+94,260,53),h.GHOST,h.GREEN if filled else h.EDGE)
		h.tx(x+5,o.y+120,key,17,h.GOLD,80,true)
		h.draw_line(Vector2(x+86,o.y+105),Vector2(x+86,o.y+136),h.EDGE)
		h.tx(x+90,o.y+120,h.run.SKILLS[slots[i].id].title if filled else "未学习",19,h.PAPER if filled else h.MUTED,162,true)
	for i in range(1,B.U):
		var point:=o+Vector2(26+((i-1)%3)*235,173+floori((i-1)/3.)*76)
		var cell:=Rect2(point,Vector2(224,65))
		var id:String=B.IDS[i]
		var info:Dictionary=h.run.SKILLS[id]
		var active:bool=h.master_id==id
		var hover:bool=cell.has_point(h.hovered)
		h.frame(cell,Color("20434b") if active else (Color("2a394f") if hover else h.GHOST),h.GOLD if active or hover else h.EDGE)
		if active: h.draw_rect(Rect2(point,Vector2(4,65)),h.GOLD)
		Icons.draw(h,id,Rect2(point+Vector2(14,10),Vector2(45,45)))
		h.tx(point.x+69,point.y+22,info.title,19,h.PAPER)
		var tag:String="地空" if i in B.AIR else "地面"
		h.tx(point.x+69,point.y+46,B.TYPES[i]+"  ·  "+tag,15,h.MUTED)
		var cost:String="已学" if learned.has(id) else "%d 金"%info.price
		h.tx(point.x+151,point.y+42,cost,16,h.GREEN if learned.has(id) else h.GOLD,66,true)
		h.actions.append([cell,"master_select/"+id])
	details(h,o+Vector2(742,173),learned)
	h.tx(o.x+26,o.y+580,"每局最多学四招，学后不可替换。用同名技能书升级。",18,h.MUTED)
	h.tx(o.x+744,o.y+580,"狂刃风暴为专属大招，不占技能槽。",18,h.GREEN)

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

static func details(h,p:Vector2,learned:Dictionary):
	var id:String=h.master_id
	var info:Dictionary=h.run.SKILLS[id]
	var slot:int=learned.get(id,-1)
	var filled:=slot>=0
	var full:bool=learned.size()>=h.run.Def.MAX_SKILLS
	var cd:float=h.run.cooldown(h.d.skills[slot]) if filled else info.cd
	h.frame(Rect2(p,Vector2(360,369)),h.GHOST,Color("907751"))
	Icons.draw(h,id,Rect2(p+Vector2(19,16),Vector2(62,62)))
	h.tx(p.x+96,p.y+31,info.title+("  Lv.%d"%h.d.skills[slot].level if filled else ""),23,h.GOLD)
	h.tx(p.x+96,p.y+64,"耗魔 %d     冷却 %s 秒"%[info.mp,str(snappedf(cd,.1))],17,h.GREEN)
	h.draw_line(p+Vector2(22,93),p+Vector2(338,93),h.EDGE)
	h.para(p.x+22,p.y+118,skill_text(h.font,info.desc,316,18),316,18,h.PAPER)
	var bonus:String="每级缩短 10% 冷却" if id in ["blood","step"] else "每级提升 10% 伤害"
	if info.cap>1: bonus="可储存 %d 次     "%info.cap+bonus
	h.tx(p.x+22,p.y+225,bonus,16,h.MUTED)
	var shortfall:int=info.price-h.d.gold
	var enabled:bool=not filled and not full and shortfall<=0
	var status:String="学后余额    %d 金"%(-shortfall)
	var label:String="交付 %d 金学习"%info.price
	if filled:
		status="已装备在第 %d 槽"%(slot+1)
		label="已学会"
	elif full:
		status="四个技能槽均已使用"
		label="本局无法替换"
	elif shortfall>0:
		status="还需 %d 金"%shortfall
		label="金币不足"
	h.tx(p.x+22,p.y+268,status,18,h.GREEN if filled else h.GOLD)
	h.btn(p.x+22,p.y+295,316,52,label,"master_learn/"+id,enabled,enabled)
