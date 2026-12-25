extends "res://scripts/ui/canvas.gd"

func attributes():
	var o=window_box("战士属性     /     等级 %d"%d.level,1000,604)
	panel_action(Rect2(o.x+599,o.y+532,366,50),"技能加点"+hint("skills")+"    ·    %d 技能点"%d.skill_points,"skills",true)
	panel_action(Rect2(o.x+398,o.y+532,163,50),"属性成长","growth_view")
	var s=run.stats()
	var bonus=run.bonus()
	for j in 4: tx(o.x+[41,178,302,440][j],o.y+102,["属性","本体","装备加成","当前值"][j],18,MUTED)
	var i=0
	for k in run.STATS:
		var y=o.y+143+i*43
		if i%2==0: draw_rect(Rect2(o.x+27,y-19,530,39),Color("202c41"))
		tx(o.x+41,y,run.STATS[k],18)
		tx(o.x+178,y,run.fmt(k,d.base[k]),18)
		tx(o.x+302,y,run.fmt_add(k,bonus[k]),18,GREEN)
		tx(o.x+440,y,run.fmt(k,s[k]),18,GOLD)
		i+=1
	var x=o.x+598
	var y=o.y+102
	tx(x,y,"主动技能    %d / %d"%[d.skills.size(),run.Def.MAX_SKILLS],20,GOLD)
	for skill in d.skills:
		var spec=run.SKILLS[skill.id]
		y+=31
		tx(x,y,"%s  Lv.%d     %d 魔法  /  %.1f 秒"%[spec.title,skill.level,spec.mp,run.cooldown(skill)],18)
	y+=36
	tx(x,y,"专属大招    狂刃风暴    " + ("满怒释放" if pad.mobile else pad.key_title("ult")),18,GREEN)
	y+=38
	tx(x,y,"被动    ·    "+("天生二段跳" if run.double_jump() else "一段跳"),20,GOLD)
	for k in d.passives:
		y+=38
		y=para(x,y,run.PASSIVES[k].title+"   "+run.PASSIVES[k].desc,371,16)
	tx(x,o.y+464,"攻击距离  %.2f 米     天赋增幅  %.1f%%"%[s.reach,50*(1-d.hp/s.hp)],17,GREEN)
	tx(x,o.y+501,"暴击率上限 100%    幸运影响装备品质",16,MUTED)
	tx(o.x+40,o.y+543,"击杀 %d    ·    收入 %d    ·    支出 %d"%[d.kills,d.earned,d.spent],17,MUTED)
	tx(o.x+40,o.y+571,"本局种子 %d"%d.seed,16,MUTED)

func history():
	var o=window_box("守望记录    /    最近八局",940,600)
	if not run.profile.history: center_line(cy-30,"尚无冒险记录",23,MUTED)
	var i=0
	for h in run.profile.history.slice(0,8):
		var label={"death":"阵亡","portal":"过关","restart":"重开"}[h.reason]
		if h.get("nightmare",false): label="噩梦·"+label
		var y=o.y+108+i*46
		tx(o.x+34,y,label,19,RED if h.reason=="death" else GOLD)
		tx(o.x+131,y,"%02d 分 %02d 秒    Lv.%d    击杀 %d    技能 %d    余额 %d    种子 %d"%[int(h.elapsed/60),int(h.elapsed)%60,h.level,h.kills,h.skills,h.gold,h.seed],18,PAPER)
		i+=1
	tx(o.x+34,o.y+492,"成就   "+("  /  ".join(run.profile.achievements) if run.profile.achievements else "未获得"),18,GOLD)
	var names=[]
	for k in run.profile.unlocks:
		if run.EQUIPMENT.has(k):names.append(run.EQUIPMENT[k].title)
		elif k==run.EmberLoot.WHITE:names.append("白焰外观")
	tx(o.x+34,o.y+543,"永久解锁   "+("  /  ".join(names) if names else "尚未解锁"),18,GREEN)

func settings_page():
	var o=window_box("设置   /   简体中文",956,630)
	var x=o.x+32
	var y=o.y+100
	var s=run.settings
	tx(x,y+20,"音量   %d%%"%roundi(100*s.volume))
	btn(x+140,y,51,43,"−","vol/-0.1")
	btn(x+202,y,51,43,"+","vol/0.1")
	btn(x,y+67,253,48,"屏幕震动   "+("开" if s.shake else "关"),"shake")
	var tier=app.EnvironmentQuality.read(s)
	btn(x,y+(131 if pad.mobile else 195),253,48,"环境品质   "+app.EnvironmentQuality.LABELS[tier],"environment_quality")
	if pad.mobile:
		para(x+315,y+15,"固定横屏\n左侧摇杆同向连推两次，第二次推住即可奔跑。右侧可长按攻击，轻点翻滚或跳跃。空中再点跳跃可二段跳。水中不能跳跃、奔跑或翻滚。点小地图查看全层，点背包换装，点「技能」升级招式。",497,21)
	else:
		btn(x,y+131,253,48,"全屏   "+("开" if s.fullscreen else "关"),"fullscreen")
		btn(x,y+259,253,48,"恢复默认键位","defaults")
		para(x,y+332,"点击右侧动作后按下新键。遇到冲突可交换。\n按 Esc 取消改键。\n\n同一方向键连按两次，第二次按住即可奔跑。",245,18)
		var i=0
		for a in pad.keys:
			var xx=x+305+(i%2)*292
			var yy=y+floori(i/2.)*51
			btn(xx,yy,274,44,pad.LABEL[a]+"    "+pad.key_title(a),"key/"+a,app.waiting==a,true,18)
			i+=1
	if app.waiting!="":
		actions.clear()
		draw_rect(Rect2(Vector2.ZERO,size),Color("06080db5"))
		window_box("修改按键",580,275)
		if app.conflict!="":
			center_line(cy-17,"此键已用于「"+pad.LABEL[app.conflict]+"」，是否交换？")
			centered_button(cy+35,"交换按键","swap",true,254)
		else: center_line(cy+10,"请按下「"+pad.LABEL[app.waiting]+"」的新按键")

func inventory(kind):
	var shop=kind=="shop"
	var forge=kind=="forge"
	var o=window_box(({"shop":"旅行商人","forge":"守夜铁匠"})[kind]+"    /    %d 金币"%d.gold,1110,644)
	var x=o.x+27
	var y=o.y+93
	var a=app.source
	var entries=app.list_items()
	var alt="stock" if shop else "gear"
	btn(x,y,193,46,"背包   %d / 20"%d.bag.size(),"source/bag",a=="bag",true,18)
	btn(x+207,y,182,46,"商店库存" if shop else "已穿戴","source/"+alt,a==alt,true,18)
	if shop: btn(x+402,y,172,46,"刷新  %d 金"%run.refresh_cost(),"refresh",false,true,18)
	var cols=5 if a!="gear" else 4
	var step=115 if cols==5 else 144
	for i in (20 if a=="bag" else entries.size()):
		var left=x+(i%cols)*step
		var top=y+65+floori(i/float(cols))*93
		var r=Rect2(left,top,step-8,85)
		if i>=entries.size():
			frame(r,Color("0e1626"),Color("2d374d"))
			continue
		var it=entries[i]
		var sel=i==app.selected
		var col=QUALITY[it.get("quality",0)]
		frame(r,Color("3a3a47") if sel else Color("28364e") if r.has_point(hovered) else GHOST,GOLD if sel else EDGE)
		var sub=run.SLOTS[it.slot] if it.kind=="gear" else "技能书" if it.kind=="book" else "战利品" if it.kind=="trophy" else "药剂"
		if a=="stock": sub=str(run.price(it))+" 金币"
		diamond(r.position+Vector2(r.size.x/2,14),6,col)
		tx(left,top+39,run.name_of(it),12 if run.name_of(it).length()>7 else 15,col,r.size.x,true)
		tx(left,top+66,sub,14,MUTED,r.size.x,true)
		actions.append([r,"select/"+str(i)])
	if a=="gear":
		var slots=[]
		for k in run.SLOTS:
			if not d.gear.has(k): slots.append(run.SLOTS[k])
		para(x,y+306,"空槽    "+" · ".join(slots),554,17)
	var msg="在左侧选中物品查看详情。"
	if shop: msg=app.Texts.STORY.shop
	if forge: msg=app.Texts.STORY.forge
	if forge and run.CourtLoot.active(d):
		var n:int=run.CourtLoot.clear_count(d)
		var ready:bool=run.CourtLoot.eligible(d)
		var full:bool=d.bag.size()>=run.Def.BAG_SIZE
		var status:String=d.choices.get("court_legend","")
		msg="精英清剿  %d / 6    全部击败且未掉落专属装备，免费重铸一件。" % n
		if status=="forge":msg="本层已重铸。装备已交付。"
		elif status=="drop":msg="本层精英已掉落专属装备，无需重铸。"
		elif ready:msg="清剿完成    随机获得一件精英传说装备。每层一次。"
		if ready and full:msg="清剿完成    请先腾出一格背包。重铸资格保留。"
		if status=="":
			panel_action(Rect2(x+402,y,172,48),"免费重铸" if ready else "精英清剿  %d / 6"%n,"court_reforge",true,ready and not full)
	para(x,y+458,msg,564,17)
	x+=600
	frame(Rect2(x,y,454,518))
	var it=app.item()
	if it.is_empty():
		tx(x,y+242,"暂无物品",21,MUTED,454,true)
		return
	item_detail(x+18,y+32,418,it,a!="gear" and not forge)
	var bottom=y+447
	if forge and it.kind=="gear":
		var cost=run.forge_cost(it)
		if cost>=0:
			var labels=[]
			var preview=run.item_stats(it,true)
			var curr=run.item_stats(it)
			for k in curr: labels.append(run.STATS[k]+"  "+run.fmt(k,curr[k])+" → "+run.fmt(k,preview[k]))
			para(x+18,y+265,"强化至 +%d    /    词条保留\n%s"%[it.level+1,"   ".join(labels)],417,17,GREEN)
		btn(x+17,bottom,418,48,"强化    %d 金币"%cost if cost>=0 else "已强化至上限","forge",true,cost>=0)
	elif shop:
		if a=="stock": btn(x+17,bottom,418,48,"购买    %d 金币"%run.price(it),"buy",true)
		else:
			var accepts=it.kind in ["gear","trophy"]
			var verb="整组出售" if it.kind=="trophy" else "出售"
			btn(x+17,bottom,418,48,verb+"    %d 金币"%run.sale_price(it) if accepts else "收购装备和战利品","sell",true,accepts)


func item_detail(x,y,w,it,compare=true):
	tx(x,y,run.name_of(it),24,QUALITY[it.get("quality",0)])
	y=para(x,y+40,run.describe(it),w,17,PAPER)
	if compare and it.kind=="gear" and d.gear.has(it.slot):
		var old=d.gear[it.slot]
		tx(x,y+17,"已装备    /    "+run.name_of(old),18,GOLD)
		para(x,y+49,run.describe(old),w,16)
