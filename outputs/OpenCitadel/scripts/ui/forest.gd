extends RefCounted
## The guide, map and boss strip share the VFX book's one-based numbering.
const Book=preload("res://forest_skills/book.gd")
const Skills=preload("res://data/forest_actions.gd").SKILLS
const Enemies=preload("res://data/enemies.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Texts=preload("res://i18n/zh_cn.gd")

static func cause_name(cause:String) -> String:
	return Enemies.TYPES.get(cause,{}).get("name",Texts.CAUSES.get(cause,"环境"))

static func destination(d:Dictionary) -> Vector3:
	return d.objects.portal.pos if d.boss_dead else d.layout.boss

static func marker(h,p:Vector2,big:bool):
	if h.d.boss_dead:
		h.diamond(p,14 if big else 7,h.INK)
		h.diamond(p,12 if big else 6,h.GREEN)
		h.diamond(p,6 if big else 3,h.INK)
		return
	var r:=13. if big else 8.
	h.draw_circle(p,r+1.,h.INK)
	h.draw_arc(p,r,0.,TAU,24,h.RED,1.5,true)
	for side in [-1.,1.]:
		var joint:=p+Vector2(.53*side,-.09)*r
		h.draw_line(p+Vector2.DOWN*.37*r,joint,h.RED,2.2,true)
		h.draw_line(joint,p+Vector2(.69*side,-.56)*r,h.RED,2.2,true)
		h.draw_line(p+Vector2(.30*side,.14)*r,p+Vector2(.24*side,-.56)*r,h.RED,1.8,true)
	h.diamond(p+Vector2.DOWN*.38*r,r*.31,h.PAPER)

static func compass(h):
	var d:Dictionary=h.d
	var p:=Vector2(h.margin+24,42)
	var tint:Color=h.GREEN if d.boss_dead else h.RED
	h.frame(Rect2(h.margin,20,211,44))
	if d.locked:
		marker(h,p,true)
		h.tx(p.x+24,p.y,"祭场封锁  ·  "+("无伤" if d.flawless else "已受伤"),17,h.GOLD if d.flawless else h.PAPER)
		return
	var delta:Vector2=h.pad.view_xy(destination(d)-d.pos)
	var v:=delta.normalized()
	h.draw_arc(p,14,0.,TAU,32,h.EDGE,1.4,true)
	if delta.length()>.5:
		var a:=p-v*6.
		var b:=v.orthogonal()*6.
		h.draw_colored_polygon(PackedVector2Array([p+v*11.,a+b,p-v*3.,a-b]),tint)
	else:
		h.diamond(p,5,tint)
	h.tx(p.x+23,p.y,"传送门" if d.boss_dead else "鹿神祭场",18,tint)
	h.tx(p.x+101,p.y,"%d 米"%roundi(delta.length()),17,h.PAPER,78,true)

static func effects(h):
	var state:Dictionary=h.d.combat
	var y:=72.
	if h.d.get("nightmare",false):
		var left_buffs:=Nightmare.remaining(h.d)
		h.frame(Rect2(h.margin,y,211,35))
		h.tx(h.margin+13,y+17,"噩梦",16,Color("ff986b"))
		h.tx(h.margin+63,y+17,"鹿神祝福  %d/4"%left_buffs if not h.d.boss_dead else "鹿神已击败",16,h.GOLD if left_buffs else h.GREEN)
		y+=40.
		if state.get("mist_time",0.)>0.:
			h.frame(Rect2(h.margin,y,211,35))
			h.tx(h.margin+13,y+17,"毒雾   尽快离开绿圈",16,Color("c1fa77"))
			y+=40.
	var count:int=state.get("poison",0)
	if count>0:
		var tint:=Color("c1fa77")
		h.frame(Rect2(h.margin,y,211,35))
		h.tx(h.margin+13,y+17,"林毒   剩余 %d 次"%count,16,tint)
		for i in count:
			var p:=Vector2(h.margin+147+20*i,y+17)
			h.draw_colored_polygon(PackedVector2Array([p+Vector2(-5,7),p+Vector2(-4,-3),p+Vector2(5,-7),p+Vector2(4,3)]),tint)
			h.draw_line(p+Vector2(-5,7),p+Vector2(1,-2),h.INK,1.,true)
		y+=40.
	for effect in ["web","mark"]:
		var left:float=state.get(effect,0.)
		if left<=0.: continue
		var web:bool=effect=="web"
		h.frame(Rect2(h.margin,y,211,35))
		h.tx(h.margin+13,y+17,"黏网   翻滚挣脱" if web else "鸦印   离开原地",16,h.PAPER if web else Color("dcbaff"))
		h.tx(h.margin+136,y+17,"%.1f 秒"%(ceilf(left*10.)*.1),16,h.PAPER,67,true)
		y+=40.

static func boss_cue(e:Dictionary,casts:Array) -> String:
	if e.get("nightmare_cue","")!="": return e.nightmare_cue
	if e.mode=="phase": return "鹿铃响起   ·   仍可攻击"
	# The root wave outlives the hoof strike. Keep its jump cue until the
	# moving hitbox ends, and count the two follow-ups from the saved cast.
	if e.mode in ["act","recover"] and e.skill in [35,37,38]:
		for a in casts:
			if a.uid!=e.cast or a.done: continue
			var elapsed:float=a.t-a.wind
			if a.id==35: return "万根潮生   /   "+Texts.BOSS_TIPS[35]
			if a.id==37 and elapsed<1.10:
				return "枯荣双角    第二击 %.1f 秒   /   绕到背后"%(ceilf((1.10-elapsed)*10.)*.1)
			if a.id==38 and elapsed>=a.flight:
				var delay:float=a.flight+Skills[38].wind-elapsed
				if delay>0.:
					return "鹿影归途    折返 %.1f 秒   /   留在蹄印侧面"%(ceilf(delay*10.)*.1)
				return "鹿影归途   /   等鹿影经过，攻击终点的真身"
	if e.mode=="recover": return "收招中    %.1f 秒"%(ceilf(e.time*10.)*.1)
	if e.mode not in ["wind","act"] or not Texts.BOSS_TIPS.has(e.skill): return ""
	var name:String=Skills[e.skill].name
	var cue:String=Texts.BOSS_TIPS[e.skill]
	var stage:="起手 %.1f 秒"%(ceilf(e.time*10.)*.1) if e.mode=="wind" else "出招"
	return "%s    %s   /   %s"%[name,stage,cue]

static func boss(h,e:Dictionary):
	# Keep the right-side pause and portrait controls and the toast at y=126 clear.
	var right:float=h.size.x-h.margin-280.
	var w:=minf(548.,right-h.margin-223.)
	var x:=minf(h.cx-w*.5,right-w)
	var phase:int=clampi(e.phase,1,4)
	var fraction:=clampf(float(e.hp)/maxf(1.,e.max_hp),0.,1.)
	var cue:=boss_cue(e,h.d.combat.get("casts",[]))
	h.frame(Rect2(x,15,w,81 if cue!="" else 57),h.GHOST,Color("977750"))
	h.tx(x+15,35,Enemies.TYPES.morgas.name,20,h.GOLD)
	h.tx(x+w*.43,35,Texts.PHASES[phase],17,h.PAPER)
	h.tx(x+w-122,35,"%d / %d"%[ceili(e.hp),e.max_hp],17,h.PAPER,116,true)
	var width:=w-32.
	h.draw_rect(Rect2(x+16,52,width,10),Color("40252c"))
	h.draw_rect(Rect2(x+16,52,width*fraction,10),Color("bd3843"))
	h.draw_rect(Rect2(x+16,52,width*fraction,3),h.RED)
	for threshold in (Nightmare.BOSS_PHASES if h.d.get("nightmare",false) else [.30,.60]):
		h.draw_rect(Rect2(x+15+width*threshold,50,2,14),h.GOLD)
	if cue!="":
		h.tx(x,78,cue,17,h.GREEN if e.mode=="recover" and e.skill!=35 else h.PAPER,w,true)

const NIGHTMARE_COUNTERS={
	5:"避开正面孢子，击杀蘑菇后立即离开残留的毒雾。",
	11:"弓手会提前瞄准移动方向。看到箭线后变向。",
	22:"生命降至四成后会二次冲锋，诱导它撞树。",
	26:"狂暴时同时产下两枚蛛卵，分开击破。",
	28:"狂暴时踏震两次，跳过第二圈后趁破甲反击。",
	32:"生命降至四成时召唤护卫，击败圣母可驱散。",
	19:"横移避开黑羽，被标记后尽快拉开与敌群的距离。",
	31:"用普攻打断摇铃，阻止圣母给精英回血和加盾。",
	34:"横移躲开冲锋，留意紧接着的回身横扫。",
	35:"两道根浪先后到达，分别在波峰到脚边时起跳。",
	36:"荆棘会持续伤人，沿两列之间的空隙移动。",
	38:"避开交叉的两条银线，随后准备连跳两道根浪。"
}

static func bestiary(h,index:int):
	var hard:bool=h.d.get("nightmare",false)
	var o:Vector2=h.window_box("噩梦  ·  幽暗森林   /   怪物图鉴" if hard else "幽暗森林   /   怪物图鉴",1080,640)
	var x:=o.x+27.
	# Keep the original entry numbers. Fit five rows of ordinary enemies
	# and two of elites without shrinking the touch targets.
	var column:=144.
	var y0:=o.y+119.
	for rank in 3:
		var roster:=[]
		for i in range(1,Book.MODELS.size()):
			if Enemies.TYPES[Book.MODELS[i]].rank==rank: roster.append(i)
		h.tx(x,y0-20.,["林间怪物","精英","首领"][rank],17,h.MUTED)
		for slot in roster.size():
			var i:int=roster[slot]
			var at:=x+(slot%3)*column
			var y:=y0+floori(slot/3.)*49.
			h.btn(at,y,423 if rank==2 else 135,43,Book.NAMES[i],"field_note/%d"%i,index==i,true,17)
		y0+=ceilf(roster.size()/3.)*49.+33.
	h.draw_line(o+Vector2(464,100),o+Vector2(464,588),h.EDGE,1.)
	x=o.x+486.
	var kind:String=Book.MODELS[index]
	var info:Dictionary=Enemies.TYPES[kind]
	var health:float=Nightmare.health(info.hp,info.rank) if hard else info.hp
	var armor:float=Nightmare.boss_armor(h.d) if hard and info.rank==2 else info.armor
	h.tx(x,o.y+117,info.name,26,h.GOLD)
	h.tx(x+259,o.y+117,["普通","精英","首领"][info.rank]+"    生命 %d    护甲 %d"%[ceili(health),armor],18,h.GREEN)
	h.draw_line(Vector2(x,o.y+156),o+Vector2(1048,156),h.EDGE,1.)
	var first:int=Book.FIRST[index]
	for id in Book.actions(index):
		var action:Dictionary=Skills[id]
		var y:float=o.y+191.+(id-first)*(64. if index==15 else 71. if info.rank==1 else 90.)
		h.tx(x,y,action.name,19,h.GOLD)
		h.tx(x,y+26,("折返 %.2f 秒" if id==38 else "起手 %.2f 秒")%action.wind,15,h.MUTED)
		h.tx(x+114,y,Book.ROWS[id][7],16,h.MUTED,452)
		var advice:String=NIGHTMARE_COUNTERS.get(id,Texts.COUNTERS[id]) if hard else Texts.COUNTERS[id]
		h.tx(x+114,y+26,advice,18,h.PAPER,452)
	if index==15:
		var bells:="70% 召狼，35% 荆棘收拢，15% 连避三道鹿影，进金圈躲根浪。" if hard else "鹿铃在开战时、生命降至 60% 和 30% 时响起。"
		h.tx(x,o.y+589,bells,17,h.GREEN)
	else:
		h.draw_line(Vector2(x,o.y+448),o+Vector2(1048,448),h.EDGE,1.)
		h.tx(x,o.y+481,"林毒    每秒凋落一枚绿叶并扣血。再次中毒只补足三枚。",17,Color("c1fa77"))
		h.tx(x,o.y+523,"黏网    移速降低 25%，翻滚结束时挣脱。",17,h.PAPER)
		h.tx(x,o.y+565,"鸦印    黑羽记下旧位置。离开后，等乌鸦回掠结束。",17,Color("dcbaff"))
