extends RefCounted
## The guide, map and boss strip share the VFX book's one-based numbering.
const Book=preload("res://forest_skills/book.gd")
const Kiln=preload("res://scripts/combat/ember/roster.gd")
const KilnLoot=preload("res://data/ember_loot.gd")
const MineLoot=preload("res://data/abyss_loot.gd")
const Def=preload("res://data/adventure.gd")
const Mine=preload("res://scripts/combat/abyss/roster.gd")
const MINE_PHASES=["","一 · 苏醒","二 · 裂变","三 · 共振"]
const Skills=preload("res://data/forest_actions.gd").SKILLS
const Enemies=preload("res://data/enemies.gd")
const Nightmare=preload("res://data/nightmare.gd")
const Texts=preload("res://i18n/zh_cn.gd")

static func cause_name(cause:String) -> String:
	return Enemies.stats(cause).get("name",Texts.CAUSES.get(cause,"环境"))

const CRYSTAL := Color("c3b6fc")
const FLAME := Color("ff9c54")
const BELL := Color("ffce82")
const REACHED := 3.

static func in_cavern(d:Dictionary) -> bool:
	return d.get("layout",{}).get("biome","")=="azure"

static func in_abyss(d:Dictionary) -> bool:
	return d.get("layout",{}).get("abyss",false)

static func area_name(d:Dictionary) -> String:
	if in_crimson(d):
		var room:String=d.get("choices",{}).get("court_room","")
		if room!="":return preload("res://scripts/world/crimson/secrets.gd").ROOMS[room][0]
		return preload("res://scripts/world/crimson/regions.gd").title(d)
	return "紫晶矿渊" if in_abyss(d) else exploration_name(d.floor)

static func in_ember(d:Dictionary) -> bool:
	return d.get("layout",{}).get("biome","")=="ember"

static func exploration_name(floor_no:int) -> String:
	return {2:"幽蓝晶窟",3:"赤焰熔都",4:"血泣神庭"}[floor_no]

static func in_crimson(d:Dictionary) -> bool:
	return d.get("layout",{}).get("biome","")=="crimson"

static func exploring(d:Dictionary) -> bool:
	return in_cavern(d) or in_ember(d) or in_crimson(d)

static func portal_open(d:Dictionary) -> bool:
	return d.get("boss_dead",false) and d.get("objects",{}).has("portal")

static func destination(d:Dictionary) -> Vector3:
	return d.objects.portal.pos if portal_open(d) else d.layout.boss

static func landmark(d:Dictionary) -> String:
	if in_ember(d): return "传送门" if d.boss_dead else "熔炉之心"
	if in_crimson(d): return "传送门" if portal_open(d) else "月下钟楼"
	if in_abyss(d): return "传送门" if d.boss_dead else "奥瑞斯"
	if in_cavern(d): return "晶心"
	return "传送门" if d.boss_dead else "鹿神祭场"

static func bearing_color(h) -> Color:
	if in_ember(h.d): return h.GREEN if h.d.boss_dead else FLAME
	if in_crimson(h.d): return h.GREEN if portal_open(h.d) else BELL
	if in_abyss(h.d) and h.d.boss_dead: return h.GREEN
	if in_cavern(h.d): return CRYSTAL
	return h.GREEN if h.d.boss_dead else h.RED

static func distance_text(d:Dictionary,metres:float) -> String:
	if exploring(d) and metres<=REACHED: return "已抵达"
	return "%d 米"%roundi(metres)

static func marker(h,p:Vector2,big:bool):
	if in_ember(h.d) and not h.d.boss_dead:
		h.draw_set_transform(p.round(),0.,Vector2.ONE*(1. if big else .64))
		h.draw_circle(Vector2.ZERO,14,h.INK)
		h.draw_colored_polygon(PackedVector2Array([Vector2(-8,4),Vector2(-7,-5),Vector2(-4,-2),
			Vector2(0,-12),Vector2(4,-4),Vector2(7,-7),Vector2(9,3),Vector2(4,9),Vector2(-4,9)]),FLAME)
		h.diamond(Vector2(0,4),5,Color("fff0ac"))
		h.draw_set_transform(Vector2.ZERO)
		return
	if in_crimson(h.d) and not portal_open(h.d):
		# A small stepped bell silhouette, distinct from the diamond loot pins.
		h.draw_set_transform(p.round(),0.,Vector2.ONE*(1. if big else .6))
		h.draw_circle(Vector2.ZERO,14,h.INK)
		h.draw_rect(Rect2(-2,-11,4,4),BELL)
		h.draw_rect(Rect2(-5,-8,10,3),BELL)
		h.draw_rect(Rect2(-7,-5,14,9),BELL)
		h.draw_rect(Rect2(3,-5,4,9),Color("c47a41"))
		h.draw_rect(Rect2(-5,-5,2,6),Color("fff5c8"))
		h.draw_rect(Rect2(-10,4,20,3),BELL)
		h.draw_rect(Rect2(-2,8,4,3),BELL)
		h.draw_set_transform(Vector2.ZERO)
		return
	if in_cavern(h.d) and not (in_abyss(h.d) and h.d.boss_dead):
		var scale:=1. if big else .6
		h.draw_set_transform(p.round(),0.,Vector2.ONE*scale)
		h.diamond(Vector2.ZERO,15,h.INK)
		h.diamond(Vector2.ZERO,12,CRYSTAL)
		h.draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(12,0),Vector2(0,12),Vector2(4,0)]),Color("8778d3"))
		h.draw_colored_polygon(PackedVector2Array([Vector2(0,-12),Vector2(-12,0),Vector2(-5,0)]),Color("ecf9ff"))
		h.draw_set_transform(Vector2.ZERO)
		return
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
	var tint:=bearing_color(h)
	h.frame(Rect2(h.margin,20,211,44))
	if d.locked:
		marker(h,p,true)
		var location:="晶核封锁" if in_abyss(d) else ("钟楼封锁" if in_crimson(d) else "祭场封锁")
		if in_ember(d):location="熔炉封锁"
		h.tx(p.x+24,p.y,location+"  ·  "+("无伤" if d.flawless else "已受伤"),17,h.GOLD if d.flawless else h.PAPER)
		return
	var chamber:String=d.get("choices",{}).get("court_room","")
	var indoor:=not chamber.is_empty()
	var goal:Vector3=d.objects["exit_"+chamber].pos if indoor else destination(d)
	var delta:Vector2=h.pad.view_xy(goal-d.pos)
	if indoor:tint=h.GREEN
	var v:=delta.normalized()
	h.draw_arc(p,14,0.,TAU,32,h.EDGE,1.4,true)
	if delta.length()>(2.38 if indoor else (REACHED if exploring(d) else .5)):
		var a:=p-v*6.
		var b:=v.orthogonal()*6.
		h.draw_colored_polygon(PackedVector2Array([p+v*11.,a+b,p-v*3.,a-b]),tint)
	else:
		h.diamond(p,5,tint)
	h.tx(p.x+23,p.y,"返回神庭" if indoor else landmark(d),18,tint)
	var text:=distance_text(d,delta.length())
	if indoor and delta.length()>2.38:text="%d 米"%roundi(delta.length())
	h.tx(p.x+101,p.y,text,17,h.PAPER,78,true)

static func effects(h,explored:int):
	var state:Dictionary=h.d.combat
	var y:=72.
	if exploring(h.d):
		var court:=in_crimson(h.d)
		var lead:=89 if court else 0
		h.frame(Rect2(h.margin,y,211+lead,35))
		marker(h,Vector2(h.margin+24,y+17),false)
		var title:=("血泣神庭 · " if court else "")+area_name(h.d)
		h.tx(h.margin+47,y+17,title,16,h.Style.TEXT)
		h.tx(h.margin+125+lead,y+17,"探索 %d%%"%explored,15,h.Style.SUBTLE,78,true)
		y+=40.
		if in_abyss(h.d) and h.app.combat.abyss:
			var runtime=h.app.combat.abyss
			if runtime.speed_scale()<1. and runtime.field.slow<1.:
				h.frame(Rect2(h.margin,y,211,35))
				h.tx(h.margin+13,y+17,"黏液   移速降低 %d%%"%roundi((1.-runtime.field.slow)*100.),16,h.Style.UNAVAILABLE)
				y+=40.
			if runtime.speed_scale()<1. and runtime.snare>0.:
				h.frame(Rect2(h.margin,y,211,35))
				h.tx(h.margin+13,y+17,"钳制   移动受限",16,h.Style.UNAVAILABLE)
				y+=40.
	elif h.d.get("nightmare",false):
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

	var buffs := PackedStringArray()
	if state.get("roar_shield",0.)>0.: buffs.append("护盾 %d"%ceili(state.roar_shield))
	if state.get("hunt_crit",false): buffs.append("追猎必暴")
	for key in ["roar_until","wind_until"]:
		var time: float = state.get(key,0.)-h.d.elapsed
		if time>0.: buffs.append(("咆哮" if key=="roar_until" else "疾风")+" %d 秒"%ceili(time))
	for i in range(0,buffs.size(),2):
		h.draw_rect(Rect2(h.margin,y,211,33),h.Style.PANEL)
		h.tx(h.margin+13,y+16,"    ".join(buffs.slice(i,i+2)),h.Style.NOTE_SIZE,h.Style.ACCENT)
		y+=37.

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

static func mine_cue(e:Dictionary)->String:
	# Expose attack names only, never the internal hit state or a recovery timer.
	var label:String=e.get("special","")
	return label if e.mode=="act" and label in Enemies.stats("abyss_23").moves else ""

static func boss(h,e:Dictionary):
	# Keep the right-side pause button, minimap and the toast at y=126 clear.
	var right:float=h.size.x-h.margin-280.
	var w:=minf(548.,right-h.margin-223.)
	var x:=minf(h.cx-w*.5,right-w)
	var abyss:=in_abyss(h.d)
	var phase:int=clampi(e.phase,1,3 if abyss else 4)
	var fraction:=clampf(float(e.hp)/maxf(1.,e.max_hp),0.,1.)
	var cue:String=mine_cue(e) if abyss else boss_cue(e,h.d.combat.get("casts",[]))
	var exposed:bool=not abyss and e.mode=="recover" and e.skill!=35
	var phases:Array=MINE_PHASES if abyss else Texts.PHASES
	var marks:Array=[Mine.PHASE_2,Mine.PHASE_3] if abyss else (Nightmare.BOSS_PHASES if h.d.get("nightmare",false) else [.30,.60])
	var name:String=Enemies.stats("abyss_23").name if abyss else Enemies.TYPES.morgas.name
	if in_crimson(h.d):
		name=Enemies.stats(e.kind).name
		phases=["","迎亲","怨嫁","血月降临"]
		marks=[.35,.7]
		exposed=e.exposed>0.
		cue=e.get("special","") if e.mode=="wind" else ("破甲" if exposed else "")
	if in_ember(h.d):
		var row:=Enemies.stats(e.kind)
		name=row.name
		phases=["","封印苏醒","焚天展翼","涅槃之火"]
		marks=[.30,.70]
		var move:int=e.get("move_data",{}).get("n",0)
		cue=row.moves[move-1] if move>0 else ""
		exposed=false
		if e.get("egg",false):
			cue="浴火重生  ·  击碎三根供火尾羽" if e.hatch>12. else "击碎供火尾羽    剩余 %d 根    %.1f 秒"%[e.get("remaining",3),ceilf(e.hatch*10.)*.1]
	h.frame(Rect2(x,15,w,81 if cue!="" else 57),h.GHOST,Color("977750"))
	h.tx(x+15,35,name,20,h.GOLD)
	h.tx(x+w*.43,35,phases[phase],17,h.PAPER)
	h.tx(x+w-122,35,"%d / %d"%[ceili(e.hp),e.max_hp],17,h.PAPER,116,true)
	var width:=w-32.
	h.draw_rect(Rect2(x+16,52,width,10),Color("40252c"))
	h.draw_rect(Rect2(x+16,52,width*fraction,10),Color("bd3843"))
	h.draw_rect(Rect2(x+16,52,width*fraction,3),h.RED)
	for threshold in marks:
		h.draw_rect(Rect2(x+15+width*threshold,50,2,14),h.GOLD)
	if cue!="":
		h.tx(x,78,cue,17,h.GREEN if exposed else h.PAPER,w,true)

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
	var abyss:=in_abyss(h.d)
	var ember:bool=h.d.layout.get("ember_encounters",false)
	var court:bool=in_crimson(h.d) and h.d.layout.get("procession",0)==1
	var place:="赤焰熔都" if ember else ("紫晶矿渊" if abyss else "幽暗森林")
	if court:place="血泣神庭"
	var o:Vector2=h.window_box(("噩梦  ·  " if hard else "")+place+"   /   怪物图鉴",1080,640)
	var kinds:=[""] if abyss or ember or court else Book.MODELS
	if court:
		kinds.resize(23)
		for key in Enemies.Crimson:kinds[Enemies.Crimson[key].id]=key
		if index<1 or index>=kinds.size() or not kinds[index]:index=1
	if ember:
		for i in range(1,25):kinds.append(Kiln.slug(i))
	if abyss:
		# Selection is one-based and contiguous. Design number 18 was retired.
		for serial in Mine.IDS: kinds.append("abyss_%02d"%serial)
	var x:=o.x+27.
	# Keep the original entry numbers. Fit five rows of ordinary enemies
	# and two of elites without shrinking the touch targets.
	var cols:=4 if ember else 3
	var column:=108. if ember else 144.
	var y0:=o.y+119.
	for rank in 3:
		var roster:=[]
		for i in range(1,kinds.size()):
			if kinds[i] and Enemies.stats(kinds[i]).rank==rank: roster.append(i)
		h.tx(x,y0-20.,["熔都怪物" if ember else ("矿渊怪物" if abyss else ("神庭怪物" if court else "林间怪物")),"精英","首领"][rank],17,h.MUTED)
		for slot in roster.size():
			var i:int=roster[slot]
			var at:=x+(slot%cols)*column
			var y:=y0+floori(float(slot)/cols)*49.
			var name:String=Enemies.stats(kinds[i]).name
			if ember and i==23:name="赤焰双生子"
			h.btn(at,y,423 if rank==2 else column-7.,h.Style.TOUCH_MIN if (abyss or ember or court) and h.pad.mobile else 43,name,"field_note/%d"%i,index==i,true,16 if ember else 17)
		y0+=ceilf(float(roster.size())/cols)*49.+33.
	h.draw_line(o+Vector2(464,100),o+Vector2(464,588),h.EDGE,1.)
	x=o.x+486.
	index=clampi(index,1,kinds.size()-1)
	var kind:String=kinds[index]
	var info:Dictionary=Enemies.stats(kind)
	if ember:
		_ember_note(h,o,x,info)
		return
	if court:
		preload("res://scripts/combat/crimson/field_notes.gd").draw(h,o,x,info)
		return
	if abyss:
		_mine_note(h,o,x,info)
		return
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

static func _ember_note(h,o:Vector2,x:float,info:Dictionary):
	var health:=Enemies.health(info.slug,3,h.d.get("nightmare",false))
	var stats:="生命 %d    护甲 %d"%[ceili(health),info.armor]
	if info.id==23:
		stats="盾兄 %d    刃弟 %d    共同结算"%[ceili(health),ceili(Enemies.health(Kiln.slug(25),3,h.d.get("nightmare",false)))]
	h.tx(x,o.y+117,"赤焰双生子" if info.id==23 else info.name,25,h.GOLD)
	h.tx(x+247,o.y+117,stats,17,h.GREEN)
	h.draw_line(Vector2(x,o.y+156),o+Vector2(1048,156),h.EDGE,1.)
	h.tx(x,o.y+191,"出没",18,h.GOLD)
	h.tx(x+99,o.y+191,info.zone,18,h.PAPER)
	h.tx(x,o.y+239,"辨认",18,h.GOLD)
	h.para(x+99,o.y+239,info.features,460,17,h.PAPER)
	h.tx(x,o.y+375,"招式",18,h.GOLD)
	for j in info.moves.size():
		h.tx(x+99+(j%3)*154,o.y+375+floori(j/3.)*36.,info.moves[j],18,h.PAPER)
	h.draw_line(Vector2(x,o.y+544),o+Vector2(1048,544),h.EDGE,1.)
	h.tx(x,o.y+516,"掉落",18,h.GOLD)
	var tip:="战利品每格可叠 20 件，可向旅行商人整组出售。"
	var rewards:=""
	var id:=KilnLoot.group(info.id)
	if id in KilnLoot.NORMAL:
		rewards=KilnLoot.TROPHIES[KilnLoot.NORMAL[id]]+("    必掉  ·  30 金" if id in [4,5] else "    20%  ·  10 金")
	elif id in KilnLoot.ELITES:
		var ledger:Dictionary=h.d.get("ember_groups",{})
		var pair:Array=KilnLoot.ELITES[id]
		var title:String=Def.EQUIPMENT[pair[1]].title
		rewards="熔纹钢锭 35%%   %s 25%%   %s 10%%"%[KilnLoot.TROPHIES[pair[0]],title]
		var copies:=2 if h.d.layout.get("ember_city",0)>=2 else 1
		var cleared:=int(ledger.has(id))+int(ledger.has(KilnLoot.encounter(id,true)))
		var total:=KilnLoot.ELITES.size()*copies
		var progress:="已击败 %d / %d 组精英"%[ledger.size(),total]
		if cleared==copies:
			tip="本组已结算   ·   "+progress
		elif KilnLoot.guaranteed(ledger):
			rewards=title+"    下一组必掉"
			tip="前四组未出传说装备，第五组必掉对应装备。"
		elif ledger.size()>=5 or ledger.values().has(true):
			tip=progress+"   ·   本层保底已结束"
		else:
			tip=progress+"   ·   前四组未出传说，第五组必掉"
	else:
		rewards="首胜解锁烬翎剑   ·   之后掉落随机装备"
		tip="12 秒内斩断三根尾羽并获胜，解锁白焰外观。"
		if h.d.get("white_flame",false):tip="已解锁白焰外观   ·   烬翎剑自动启用"
	h.tx(x+99,o.y+516,rewards,17,h.PAPER)
	h.tx(x,o.y+582,tip,17,h.GREEN)

static func _mine_note(h,o:Vector2,x:float,info:Dictionary):
	var id:int=info.id
	var health:=Enemies.health("abyss_%02d"%id,h.d.floor,h.d.get("nightmare",false))
	h.tx(x,o.y+117,info.name,26,h.GOLD)
	h.tx(x+259,o.y+117,["普通","精英","首领"][info.rank]+"    生命 %d    护甲 %d"%[ceili(health),info.armor],18,h.GREEN)
	h.draw_line(Vector2(x,o.y+156),o+Vector2(1048,156),h.EDGE,1.)
	h.tx(x,o.y+194,"栖息地",18,h.GOLD)
	h.tx(x+113,o.y+194,info.site,18,h.PAPER)
	h.tx(x,o.y+241,"习性",18,h.GOLD)
	h.tx(x+113,o.y+241,info.role,18,h.PAPER)
	# Keep the descriptive sentences intact. This space fits three lines.
	var description:String=info.features
	if id==6:description="扁平的背甲沿地面弯曲。头部有两支长触须，尾端有一对黑色弯钩。"
	h.para(x,o.y+290,description.replace("。","。\n"),562,16,h.MUTED)
	if id==23:
		for stage in 3:
			var y:=o.y+396.+stage*39.
			h.tx(x,y,MINE_PHASES[stage+1],18,h.GOLD)
			h.tx(x+113,y,"    ".join(info.moves.slice(3*stage,3*stage+3)),18,h.PAPER)
		h.tx(x,o.y+522,"生命降至 70% 时进入裂变，降至 35% 时进入共振。",17,h.MUTED)
	else:
		h.tx(x,o.y+402,"招式",18,h.GOLD)
		h.para(x+113,o.y+402,"    ".join(info.moves),447,18,h.PAPER)
	h.draw_line(Vector2(x,o.y+552),o+Vector2(1048,552),h.EDGE,1.)
	h.tx(x,o.y+589,"掉落",18,h.GOLD)
	h.tx(x+113,o.y+589,mine_rewards(id),18,h.GREEN,448)

static func mine_rewards(id:int)->String:
	var kind:="abyss_%02d"%id
	if MineLoot.ELITES.has(kind):
		var pair:Array=MineLoot.ELITES[kind]
		return "  /  ".join([MineLoot.TROPHIES.radiant_ore,MineLoot.TROPHIES[pair[0]],Def.EQUIPMENT[pair[1]].title])
	if MineLoot.NORMAL.has(kind):
		var name:String=MineLoot.TROPHIES[MineLoot.NORMAL[kind][0]]
		return name+" ×1" if kind in MineLoot.FIXED else "有机会获得"+name
	if id==23:return "随机装备  ·  药水  ·  秘籍或 %d 金币"%Def.BOOK_TO_GOLD
	var amount:=MineLoot.extra_gold(kind,0)
	return ("额外获得 %d 金币" if kind in MineLoot.FIXED else "有机会额外获得 %d 金币")%amount
