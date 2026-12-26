extends RefCounted
## Inventory view and pointer gestures. All item mutations go through main.action.
const Preview = preload("res://scripts/ui/bag_preview.gd")
const Icons = preload("res://scripts/ui/bag_icons.gd")
const ARMOR = ["head","chest","legs","feet","weapon","hands","neck","ring"]
const EMPTY = ["helm","plate","legs","boots","sword","gloves","neck","ring"]
const DARK = Color("202433")
const INK = Color("333745")
const LIGHT = Color("f9f9f4")
const SILVER = Color("c7cad0")
const SHADE = Color("808592")
const SLATE = Color("343a4a")
const FAINT = Color("c0ccdd")
const AMBER = Color("ffcd68")
const NONE = -99
var h
var preview: SubViewport
var origin: Vector2
var portrait: Rect2
var cells: Array[Rect2] = []
var slots: Dictionary = {}
var finger := NONE
var start: Vector2
var pointer: Vector2
var dragging := false
var grabbed := ""
var expanded_uid := ""
var tip := ""
var tint := LIGHT

func tick(hud,dt):
	if hud.app.page() != "bag":
		expanded_uid = ""
		if preview:
			preview.queue_free()
			preview = null
			hud.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		return
	if not preview:
		preview = Preview.new()
		hud.add_child(preview)
		hud.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hud.queue_redraw()
	var gaze := Vector2.ZERO
	if not hud.app.pad.mobile:
		gaze = ((hud.get_local_mouse_position()-portrait.get_center()) / Vector2(240,180)).clamp(-Vector2.ONE,Vector2.ONE)
	preview.present(dt,hud.app.run.d.gear,gaze,hud.app.run.disarmed())

func holding() -> bool:
	return finger != NONE

func cancel_drag():
	finger = NONE
	grabbed = ""
	dragging = false

func handle(hud,event) -> bool:
	var app = hud.app
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		if not holding(): return false
		if finger == (-1 if event is InputEventMouseMotion else event.index):
			pointer = event.position
			if start.distance_to(pointer) > 8: dragging = true
			hud.queue_redraw()
		return true
	if not (event is InputEventMouseButton or event is InputEventScreenTouch): return false
	var mouse = event is InputEventMouseButton
	if mouse and event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]: return false
	if holding():
		if not event.pressed and finger == (-1 if mouse else event.index):
			if not event.canceled and dragging and app.item().get("uid","") == grabbed:
				_release(app,event.position)
			cancel_drag()
			hud.queue_redraw()
		return true
	if not event.pressed: return false
	var cmd: String = hud.pick(event.position)
	if cmd == "details":
		if not mouse or event.button_index == MOUSE_BUTTON_LEFT:
			expanded_uid = "" if expanded_uid != "" else app.item().uid
			hud.queue_redraw()
		return true
	if not (cmd.begins_with("select/") or cmd.begins_with("worn/")): return false
	expanded_uid = ""
	app.action(cmd)
	var item = app.item()
	if item.is_empty(): return true
	if mouse and (event.button_index == MOUSE_BUTTON_RIGHT or event.double_click):
		if item.kind == "trophy": return true
		if app.source == "gear":
			app.action("unequip")
		else:
			app.action({"gear":"equip","potion":"drink","book":"learn"}[item.kind])
		return true
	finger = -1 if mouse else event.index
	start = event.position
	pointer = start
	grabbed = item.uid
	return true

func _release(app,pos):
	for i in cells.size():
		if cells[i].has_point(pos):
			app.action(("unequip/" if app.source=="gear" else "move_slot/")+str(i))
			return
	if app.source != "bag": return
	var item = app.item()
	for slot in slots:
		if not slots[slot].has_point(pos): continue
		if slot == item.slot: app.action("equip")
		else: app.notify("装备部位不符")
		return
	if portrait.has_point(pos) and item.kind=="gear": app.action("equip")

func _rect(x,y,w,height) -> Rect2:
	return Rect2(origin+Vector2(x,y),Vector2(w,height))

func _fill(r,c):
	h.draw_rect(r,c)

func _text(x,y,s,sz=18,c=INK,width=-1,center=false):
	h.tx(origin.x+x,origin.y+y,s,sz,c,width,center)

func _bevel(r:Rect2,fill,top,bottom,b=3):
	_fill(r,bottom)
	_fill(Rect2(r.position,r.size-Vector2(b,b)),top)
	_fill(r.grow(-b),fill)

func _recess(r:Rect2,c):
	_bevel(r,c,Color("454956"),Color("f6f6f2"))

func _icon(id,c:Vector2,w=40,col=Color.WHITE):
	var r = Rect2((c-Vector2.ONE*w/2.0).round(),Vector2(w,w))
	h.draw_texture_rect(Icons.icon(id),r,false,col)

func _control(r:Rect2,caption,cmd,main=false,on=true):
	var color = AMBER if main else SILVER
	if on:
		var hit=r
		if h.pad.mobile and cmd in ["details","equip","unequip"]:
			var inset:=maxf(0.,(h.Style.TOUCH_MIN-r.size.y)*.5)
			hit=r.grow_individual(0.,inset,0.,inset)
		h.actions.append([hit,cmd])
		if r.has_point(h.hovered): color=color.lightened(.25)
	else:
		color=Color("9198a3")
	_fill(r,DARK)
	_bevel(r.grow(-2),color,color.lightened(.58),color.darkened(.32))
	if cmd=="back":
		for i in range(-2,3):
			for dy in [-i,i]:
				_fill(Rect2(r.get_center()+Vector2(i,dy)*4-Vector2(2,2),Vector2(4,4)),DARK)
	else:
		h.tx(r.position.x,r.get_center().y,caption,17,DARK if on else Color("4d5260"),r.size.x,true)

func _rim(r:Rect2,c):
	h.draw_rect(r.grow(-1.5),c,false,3)
	h.draw_rect(r.grow(-3.5),DARK,false,1)

func _slot(r:Rect2,it:Dictionary,cmd:String,empty="",slot=""):
	var over = r.has_point(pointer if dragging else h.hovered)
	var selected = not it.is_empty() and h.app.source!="skill" and h.app.item().get("uid") == it.uid
	var match_gear = dragging and slot!="" and h.app.source=="bag" and h.app.item().slot==slot
	_recess(r,Color("a7acb6") if over else Color("828894") if empty=="" else Color("717886"))
	if it.is_empty():
		if empty!="":
			_icon(empty,r.get_center(),40,Color("18203988"))
			if over: tip=h.run.SLOTS[slot]
	else:
		var color = h.QUALITY[it.quality]
		_icon(it.id,r.get_center(),40,Color("ffffff66") if dragging and selected else Color.WHITE)
		if it.quality>0:
			var strip=Rect2(r.get_center().x-15,r.end.y-8,30,4)
			_fill(strip.grow(1),SLATE)
			_fill(strip,color)
		if it.kind=="trophy":
			var n=str(it.count)
			var p=r.end-Vector2(8,17)
			h.tx(p.x-25,p.y+1,n,16,DARK,28,true)
			h.tx(p.x-26,p.y,n,16,LIGHT,28,true)
		if it.level>0:
			h.tx(r.position.x+6,r.position.y+13,"+"+str(it.level),14,LIGHT)
		if over:
			tip=h.run.name_of(it)
			tint=color
		if slot=="weapon" and h.run.disarmed():
			_fill(r.grow(-3),Color("0c1323cb"))
			h.tx(r.position.x,r.get_center().y,"脱手",15,AMBER,r.size.x,true)
			if over: tip="靠近地上的武器拾回"
	if selected or match_gear: _rim(r,AMBER)
	elif over: _rim(r,LIGHT)
	h.actions.append([r,cmd])

func _body():
	portrait=_rect(98,68,224,232)
	_recess(portrait.grow(4),Color("232838"))
	_fill(_rect(98,257,224,43),Color("2c3345"))
	_fill(_rect(98,257,224,3),Color("3c4559"))
	var feet=preview.shadow_center() if preview else Vector2(124,209)
	for dy in range(-6,7,3):
		var width=84-abs(dy)*5
		_fill(_rect(98+roundi(feet.x)-width/2,68+roundi(feet.y)+dy,width,3),Color("151929"))
	if preview: h.draw_texture_rect(preview.get_texture(),portrait,false)
	if dragging and portrait.has_point(pointer) and h.app.item().kind=="gear": _rim(portrait,AMBER)
	h.actions.append([portrait,"select/-1"])
	for i in ARMOR.size():
		var k=ARMOR[i]
		var r=_rect(30 if i<4 else 330,64+60*(i%4),60,60)
		slots[k]=r
		_slot(r,h.d.gear.get(k,{}),"worn/"+k if h.d.gear.has(k) else "select/-1",EMPTY[i],k)

func _bar(y,title,amount,cap,c):
	_text(423,y,title,16,FAINT)
	var r=_rect(466,y-10,262,21)
	_fill(r,DARK)
	r=r.grow(-2)
	r.size.x=round(r.size.x*clampf(amount/cap,0,1))
	if r.size.x>0:
		_fill(r,c)
		_fill(Rect2(r.position,Vector2(r.size.x,3)),c.lightened(.32))
	var label="%d / %d" % [ceili(amount),ceili(cap)]
	_text(467,y+1,label,15,DARK,262,true)
	_text(466,y,label,15,LIGHT,262,true)

func _stats():
	var d=h.d
	var stats=h.run.stats()
	_text(423,93,h.run.Def.HEROES[d.hero].title,23,LIGHT)
	_text(636,93,"Lv.  %d"%d.level,20,AMBER,92,true)
	_bar(133,"生命",d.hp,stats.hp,Color("cd4853"))
	_bar(165,"魔法",d.mp,stats.mp,Color("387ec9"))
	_fill(_rect(423,188,304,2),Color("51586a"))
	var labels = ["攻击","防御","移速","攻速","暴击率","幸运"]
	var keys = ["atk","def","speed","haste","crit","luck"]
	for i in keys.size():
		var x=423+162*(i%2)
		var y=211+32*floori(i/2.0)
		_text(x,y,labels[i],17,FAINT)
		var key=keys[i]
		_text(x+67,y,h.run.fmt(key,snappedf(stats[key],.01)),18,LIGHT,80)

const STAT_LABELS={"hp":"生命","mp":"魔法","atk":"攻击","def":"防御","speed":"移速","haste":"攻速","crit":"暴击","mult":"暴伤","luck":"幸运","reach":"攻距"}

# Keep the three rolled affixes separate from the base stats and the fixed trait.
func _unique_details(it,run):
	var attrs=run.describe(it).split("\n")
	_text(423,123,attrs[0],14,FAINT,308)
	_text(423,143,attrs[1],14,LIGHT,308)
	var affs:PackedStringArray=[]
	for k in it.affixes:affs.append(STAT_LABELS[k]+"+"+run.fmt(k,it.affixes[k]))
	_text(423,163,"词条  "+"   ".join(affs),14,AMBER,308)
	var lines=run.EQUIPMENT[it.id].desc.split("\n")
	for i in lines.size():_text(423,186+i*19,lines[i],14,LIGHT,308)

func _gear(it,worn):
	var run=h.run
	var old=h.d.gear.get(it.slot,{}) if not worn else {}
	var current=run.item_stats(old)
	var values=run.item_stats(it)
	if run.EQUIPMENT[it.id].has("reach"):
		values.reach=run.EQUIPMENT[it.id].reach
		if not old.is_empty(): current.reach=run.EQUIPMENT[old.id].reach
	var list=values.keys()
	for key in current:
		if not key in list: list.append(key)
	var compare=not old.is_empty()
	var sub=run.QUALITY[it.quality]+" · "+run.SLOTS[it.slot]
	if compare: sub+="    对比 "+run.name_of(old)
	elif worn: sub+="    已穿戴"
	if it.get("white",false) and not compare:sub+="    白焰"
	_text(423,122,sub,16,FAINT,312)
	var step=19 if list.size()>8 else 23
	for i in list.size():
		var k=list[i]
		var n=values.get(k,0.)
		var delta=n-current.get(k,0.)
		var x=423+156*(i%2)
		var y=150+floori(i/2.0)*step
		var num=run.fmt(k,n)
		_text(x,y,STAT_LABELS[k],15,FAINT)
		_text(x+36,y,num,15,LIGHT)
		if compare and abs(delta)>.00001:
			var diff=("+" if delta>0 else "")+run.fmt(k,delta)
			var left=x+41+h.font.get_string_size(num,0,-1,15).x
			_text(left,y,diff,14,h.GREEN if delta>0 else h.RED)
	if list.size()<=6:
		var data:Dictionary=run.EQUIPMENT[it.id]
		_text(423,222,data.get("summary",data.desc),15,FAINT,312)

func _details():
	var app=h.app
	var run=h.run
	if app.source=="skill":
		if app.selected < 0 or app.selected >= h.d.skills.size():
			_stats()
			return
		var s=h.d.skills[app.selected]
		var info=run.SKILLS[s.id]
		_icon("skill_"+s.id,origin+Vector2(444,100))
		_text(478,99,info.title+"   Lv. %d"%s.level,21,AMBER)
		var cap:int=run.skill_cap(s)
		var timer="剩余 %.1f 秒"%s.cd
		if cap>1: timer="充能 %d / %d"%[s.get("charges",cap),cap]
		_text(423,136,"耗魔 %d     冷却 %.1f 秒     "%[info.mp,run.cooldown(s)]+timer,16,FAINT)
		h.para(origin.x+423,origin.y+166,h.Master.skill_text(h.font,info.desc,308,16),308,16,LIGHT)
		_control(_rect(422,246,144,43),"角色属性","select/-1")
		h.panel_action(_rect(574,244,156,48),"技能加点","skills",true)
		return
	var it=app.item()
	if it.is_empty():
		expanded_uid=""
		_stats()
		return
	var worn=app.source=="gear"
	_text(423,92,run.name_of(it),18 if it.kind=="gear" and run.name_of(it).length()>6 else 21,h.QUALITY[it.quality],308)
	if it.kind=="gear":
		var expanded=it.uid==expanded_uid
		_control(_rect(651,74,79,36),"收起" if expanded else "详情","details")
		if expanded and run.EQUIPMENT[it.id].has("summary"):
			_unique_details(it,run)
		elif expanded: h.para(origin.x+423,origin.y+124,run.describe(it),308,15,LIGHT)
		else: _gear(it,worn)
	else: h.para(origin.x+423,origin.y+126,run.describe(it),308,16,LIGHT)
	if worn:
		_control(_rect(422,246,144,43),"角色属性","select/-1")
		_control(_rect(574,246,156,43),"只能替换" if it.slot=="weapon" else "卸下","unequip",true,it.slot!="weapon")
	else:
		_control(_rect(422,246,114,43),"丢弃","discard")
		if it.kind=="trophy":
			_text(553,267,"可向商人出售",16,AMBER,174)
			return
		var label={"gear":"穿戴","book":"技能升级","potion":"饮用"}[it.kind]
		var cmd={"gear":"equip","book":"learn","potion":"drink"}[it.kind]
		var wet:bool=cmd=="drink" and h.app.player.in_water()
		_control(_rect(545,246,185,43),"上岸后饮用" if wet else label,cmd,true,not wet)

func _shortcuts():
	var skills=h.d.skills
	var wet:bool=h.app.player.in_water()
	for i in 6:
		var key=["s1","s2","s3","s4","hp","mp"][i]
		var r=_rect(30+i*58+(10 if i>=4 else 0),520,58,64)
		var over=r.has_point(h.hovered)
		_recess(r,SHADE if over else Color("636b7a"))
		var center=r.get_center()
		var active=i<skills.size()
		var label=h.pad.key_title(key) if not h.pad.mobile else ["一","二","三","四","红","蓝"][i]
		if i<4:
			if active:
				_icon("skill_"+skills[i].id,center+Vector2(5,0))
				h.actions.append([r,"skill_info/"+str(i)])
				if over: tip=h.run.SKILLS[skills[i].id].title
				if h.app.source=="skill" and h.app.selected==i: _rim(r,AMBER)
			elif over: tip="在武功大师处学习后解锁"
		else:
			var count=h.run.potion_count(key)
			_icon(key,center,40,Color.WHITE if count and not wet else Color("ffffff55"))
			var cd:float=h.d.get("potion_cd",0.) if key=="hp" else 0.
			if cd>0.:
				h.draw_circle(center,18,Color("100e19d8"))
				h.tx(center.x-21,center.y,"%.1f"%(ceilf(cd*10.)*.1),16,LIGHT,42,true)
			h.tx(r.end.x-18,r.end.y-12,count,17,DARK)
			h.tx(r.end.x-19,r.end.y-14,count,17,LIGHT)
			if count and not wet: h.actions.append([r,key])
			if over: tip=h.run.Def.POTIONS[key].title+(" · 上岸后饮用" if wet else (" · 冷却中" if cd>0. else (" · 点击饮用" if count else " · 暂无")))
		if label.length()>4: label=label.left(3)+"…"
		var w=maxf(19,h.font.get_string_size(label,0,-1,13).x+6)
		_fill(Rect2(r.position+Vector2(3,3),Vector2(w,19)),SLATE)
		h.tx(r.position.x+3,r.position.y+12,label,13,LIGHT,w,true)
	_text(405,536,"点击查看   ·   拖动换位或穿戴",18,INK)
	var hint="点击药水饮用，点击角色查看属性" if h.pad.mobile else "右键快速使用   ·   "+h.pad.key_title("bag")+" 关闭背包"
	if wet:hint="上岸后可饮用药水"
	_text(405,568,hint,16,Color("535867"),339)

func _header():
	# A stepped metal rim with a small satchel clasp.
	var box=_rect(0,0,780,610)
	_fill(Rect2(box.position+Vector2(4,8),box.size),Color("07091388"))
	for i in [0,5,11]:
		var r=box.grow(-i)
		var cut=12-i
		var c=DARK if i==0 else LIGHT if i==5 else SILVER
		_fill(r.grow_individual(-cut,0,-cut,0),c)
		_fill(r.grow_individual(0,-cut,0,-cut),c)
	_fill(_rect(11,599,758,6),SHADE)
	_fill(_rect(769,11,6,588),SHADE)
	_fill(_rect(39,21,16,8),DARK)
	_fill(_rect(42,24,10,5),SILVER)
	_fill(_rect(31,27,32,23),DARK)
	_fill(_rect(34,30,26,17),Color("955132"))
	_fill(_rect(34,30,26,7),Color("dc9051"))
	_fill(_rect(43,35,8,9),DARK)
	_fill(_rect(45,37,4,5),AMBER)
	_text(75,36,"背包",24)
	_text(142,37,"%d / %d"%[h.d.bag.size(),h.run.Def.BAG_SIZE],18,INK)
	var amount=str(h.d.gold)
	var left=682-h.font.get_string_size(amount,0,-1,20).x
	_icon("coin",origin+Vector2(left-24,36),30)
	_text(left,36,amount,20,DARK)
	_control(_rect(710,16,40,40),"","back")

func paint(hud):
	h=hud
	tip=""
	tint=LIGHT
	origin=Vector2(h.cx-390,h.cy-307).round()
	_header()
	_body()
	_recess(_rect(402,64,348,240),SLATE)
	_details()
	_text(31,331,"物品栏",20)
	_fill(_rect(113,329,523,2),Color("a1a6b0"))
	_fill(_rect(113,331,523,2),Color("e5e6e8"))
	_control(_rect(650,312,100,38),"整理","sort",false,h.d.bag.size()>0)
	cells.clear()
	var grid=h.run.bag_grid()
	for i in grid.size():
		var r=_rect(30+(i%10)*72,358+floori(i/10.0)*72,72,72)
		cells.append(r)
		var idx=grid[i]
		_slot(r,h.d.bag[idx] if idx!=-1 else {},"select/"+str(idx))
	_shortcuts()
	if dragging and h.app.item().get("uid","")==grabbed:
		_icon(h.app.item().id,pointer,60)
	elif tip!="" and not holding():
		var w=h.font.get_string_size(tip,0,-1,17).x+32
		var pos=(h.hovered+Vector2(18,-48)).clamp(Vector2(6,6),h.size-Vector2(w+6,48))
		var r=Rect2(pos,Vector2(w,40))
		_fill(r.grow(3),DARK)
		h.frame(r,Color("191528f9"),Color("a090c7"))
		h.tx(pos.x+16,pos.y+19,tip,17,tint)
