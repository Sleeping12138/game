extends "res://scripts/ui/panels.gd"
const Title = preload("res://scripts/ui/title.gd")
var pack = preload("res://scripts/ui/bag_panel.gd").new()

func _process(dt):
	pack.tick(self,dt)

var _safe_size=Vector2.ZERO
var _mobile=false
var _play_state=[]
var field_note=1
const Master=preload("res://scripts/ui/warrior_master.gd")
var master_id:="spin"

func master_select(id:String):
	if id in app.run.SKILLS:
		master_id=id
		queue_redraw()

func refresh_insets():
	_safe_size=Vector2.ZERO
	queue_redraw()

# Invalidate only when a value printed or drawn by play_hud changes.
# Direct UI commands and toast transitions also invalidate the canvas.
func refresh_play():
	var session=app.run.d
	var controls=app.pad
	var hero_pos=session.pos
	var sword=session.combat.get("v3",{})
	var next=[sword.get("action",0),sword.get("combo",0),sword.get("charging",false),roundi(sword.get("ratio",0.)*100),session.run_id,session.revision,session.hp,session.mp,session.energy,
		roundi(session.ult*10),session.xp,session.gold,session.level,session.bag.size(),
		session.kills,ceili(session.get("potion_cd",0.)*10),session.combat.get("mist_time",0.)>0.,
		session.angel,session.seen.size(),session.objects.size(),session.boss_dead,session.locked,session.flawless,
		session.combat.get("poison",0),ceili(session.combat.get("web",0.)*10),ceili(session.combat.get("mark",0.)*10),
		hero_pos.x,hero_pos.z,session.face,app.danger,app.current,app.nearby.size(),
		controls.mobile,controls.origin,controls.stick,controls.fingers.hash(),controls.held.hash(),
		app.player.in_water(),app.player.sprinting,ceili(app.player.roll_cooldown*30),app.lasting>0]
	# Reproject even when only the camera moves.
	next.append(_master_label())
	next.append(_npc_label("shop"))
	if session.locked and session.enemies.has("morgas"):
		var boss=session.enemies.morgas
		next.append_array([boss.hp,boss.max_hp,boss.phase,boss.skill,boss.mode,ceili(boss.time*10),boss.get("nightmare_cue","")])
	var arts=app.combat.arts
	next.append(ceili(session.get("blood",0.)*10))
	if arts:next.append(arts.queue)
	if arts and arts.id==15:
		next.append_array([arts.chain,arts.t,arts.pending])
	for skill in session.skills:
		next.append(skill.get("charges",1))
		next.append(skill.id)
		next.append(skill.level)
		next.append(ceili(skill.cd*10))
	if session.combat.has("dropped_weapon") or next!=_play_state:
		_play_state=next
		queue_redraw()


func _draw():
	run=app.run
	pad=app.pad
	d=run.d
	font=app.ui_font
	cx=size.x*.5
	cy=size.y*.5
	hovered=get_local_mouse_position() if not pad.mobile else Vector2(-10,-10)
	if _safe_size!=size or _mobile!=pad.mobile:
		_mobile=pad.mobile
		_safe_size=size
		margin=24.
		if pad.mobile:
			var safe=DisplayServer.get_display_safe_area()
			var vp=DisplayServer.screen_get_size()
			if vp.x>0 and safe.size.x>0: margin=maxf(22.,maxf(safe.position.x,vp.x-safe.end.x)*size.x/vp.x+10)
	actions.clear()
	var panel=app.page()
	if panel=="result" and app.showing_defeat(): return
	if panel=="":
		play_hud()
		_draw_npc_label(_master_label(),"武功大师")
		_draw_npc_label(_npc_label("shop"),"旅行商人")
	elif panel=="menu": Title.menu(self)
	elif panel=="choose": Title.choose(self)
	else:
		if panel in ["history","help","settings"] and app.get("live")==false:
			Title.landscape(self)
		draw_rect(Rect2(Vector2.ZERO,size),Color("080f1bc5"))
		match panel:
			"pause":
				window_box("冒险暂停  ·  噩梦" if d.get("nightmare",false) else "冒险暂停",494,522,false)
				centered_button(cy-159,"继续探索","back",true)
				btn(cx-178,cy-91,169,52,"操作指南","help")
				btn(cx+9,cy-91,169,52,"怪物图鉴","bestiary")
				btn(cx-178,cy-23,169,52,"设置","settings")
				btn(cx+9,cy-23,169,52,"帧率统计","metrics")
				centered_button(cy+45,"保存并回到主菜单","home")
				centered_button(cy+113,"放弃本局","restart")
				center_line(cy+212,"地下一层   /   种子 %d   /   %02d:%02d"%[d.seed,int(d.elapsed/60),int(d.elapsed)%60],17,MUTED)
			"level","stats": attributes(panel=="level")
			"map":
				var hard=d.get("nightmare",false)
				var title="噩梦  ·  幽暗森林" if hard else ("幽暗森林" if d.layout.get("open_field",false) else "城堡地图")
				var width=minf(1190.,size.x-32.) if hard else 1010.
				var o=window_box(title+"     /     种子 %d"%d.seed,width,658)
				map_draw(Rect2(o+Vector2(25,89),Vector2(width-329 if hard else 960,489)),true)
				if hard: guardian_key(o+Vector2(width-287,89))
				var goal="青色菱形  传送门" if d.boss_dead else "红色鹿角  鹿神祭场"
				center_line(cy+284,"白点  当前位置和朝向      "+goal+"      青字  师为武功大师      金色  事件和物品",18,MUTED)
			"settings": settings_page()
			"metrics": frame_report()
			"history": history()
			"help": help_page()
			"bestiary": Forest.bestiary(self,field_note)
			"bag": pack.paint(self)
			"master": Master.draw(self)
			"shop","forge": inventory(panel)
			"result": result()
			"nearby": objects_list()
			"loot": inspect()
			_: prompt(panel)
	if app.lasting>0 and app.toast!="":
		var w=clampf(font.get_string_size(app.toast,0,-1,19).x+58,210,size.x-80)
		var y=126 if panel=="" else size.y-28
		frame(Rect2(cx-w*.5,y-21,w,42),GHOST,Color("947445"))
		center_line(y,app.toast,19,GOLD)

func _master_label() -> Vector2:
	return _npc_label("master")

# Project into the full resolution HUD even at the lowest 3D render tier.
func _npc_label(id: String) -> Vector2:
	if app.page()!="": return Vector2.INF
	var session: Dictionary = app.run.d
	var site: Dictionary = session.objects.get(id,{})
	if site.is_empty() or site.used or session.pos.distance_squared_to(site.pos)>36.: return Vector2.INF
	# The dropped weapon marker takes priority, even when it is out of reach.
	if session.combat.has("dropped_weapon"): return Vector2.INF
	if not app.world.visible_at(site.pos): return Vector2.INF
	var anchor: Vector3 = site.pos + Vector3.UP*1.72 + app.camera.global_basis.y*.8
	return (app.camera.unproject_position(anchor)*size/Vector2(app.viewport.size)).round() - Vector2(0,24)

func _draw_npc_label(point: Vector2, title: String):
	if point == Vector2.INF: return
	var box := Rect2(point-Vector2(49,15),Vector2(98,30))
	if not Rect2(Vector2(margin,12),size-Vector2(2*margin,128)).encloses(box): return
	if box.position.y<154. and (app.lasting>0 or app.run.d.locked): return
	if box.intersects(Rect2(margin,20,211,250)) or box.intersects(Rect2(size.x-margin-165,20,165,189)): return
	for button in actions:
		if box.intersects(button[0]): return
	frame(box,GHOST,Color("bd924f"))
	diamond(point+Vector2(0,16),4.,GOLD)
	tx(box.position.x,point.y,title,18,GOLD,box.size.x,true)

func objects_list():
	var o=window_box("附近的物品",845,594)
	var start=app.nearby_page*18
	if start>0: btn(cx-240,o.y+536,220,44,"上一页","paginate/"+str(app.nearby_page-1))
	if start+18<app.nearby.size(): btn(cx+20,o.y+536,220,44,"下一页","paginate/"+str(app.nearby_page+1))
	for i in mini(18,app.nearby.size()-start):
		var id=app.nearby[start+i]
		var obj=d.objects[id]
		var label=run.name_of(obj.item) if obj.kind=="loot" else app.OBJECTS[obj.kind]
		btn(o.x+25+(i%2)*402,o.y+87+floori(i/2.)*49,389,43,label,"object/"+id,false,true,17)

func inspect():
	var full=not run.can_pickup(app.current)
	var o=window_box("背包已满    /    地面物品" if full else "地面物品",755,620)
	var it=d.objects[app.current].item
	item_detail(o.x+40,o.y+119,668,it)
	var y=cy+212
	btn(o.x+37,y,206,54,"背包已满" if full else "收入背包","pickup",true,not full)
	if it.kind in ["gear","book"]: btn(o.x+270,y,212,54,"直接穿戴" if it.kind=="gear" else "技能升级","wear" if it.kind=="gear" else "study")
	btn(o.x+507,y,211,54,"留在原地","back")

func prompt(panel):
	var title=""
	var detail=""
	var ok=""
	var cmd=panel
	match panel:
		"altar":
			title="献祭石台"
			detail=run.offer(app.current)
			ok="接受献祭"
		"letter":
			title="未送出的换岗令"
			detail=app.Texts.STORY.letter
			ok="收下信件"
		"angel":
			title="天使赐福"
			detail="无伤守住了骑士的誓约。羽翼落在你的掌心。"
			ok="接受赐福"
		"portal":
			title="离开地下城堡"
			detail="传送门后是通往下一层的长阶。离开后本层将不可返回，原型在此结算。"
			ok="离开并结算"
		"tablet":
			title="誓言碑"
			detail=app.Texts.STORY.tablet
			ok="继续探索"
			cmd="back"
		"restart","overwrite":
			title="放弃未完成的冒险？"
			detail="本局等级、装备、技能、金币和地图将被清除。已解锁的物品、战绩和设置保留。"
			ok="确认放弃"
			if panel=="restart": cmd="confirm_restart"
			else: ok="开始噩梦冒险"
		"discard":
			title="丢弃"+run.name_of(app.item())+"？"
			detail="物品将留在脚下，可再次拾取。"
			ok="丢弃"
			cmd="drop"
		"replace":
			title="背包已满"
			detail="穿上此装备后，原装备将放在脚下。取消会保留原装备和地面物品。"
			ok="确认替换"
	var o=window_box(title,664,370,false)
	para(o.x+38,o.y+125,detail,583,21,PAPER)
	if cmd=="back": centered_button(cy+79,ok,cmd,true)
	else:
		btn(cx-276,cy+79,261,56,"暂不接受" if panel=="altar" else "取消","back")
		btn(cx+16,cy+79,261,56,ok,cmd,true)

func help_page():
	var o=window_box("骑士手册",885,626)
	btn(o.x+619,o.y+14,135,43,"怪物图鉴","bestiary",false,true,18)
	var y=o.y+111
	var text="左手拖动摇杆移动。同向连推两次，第二次推住即可奔跑。\n右手轻点攻击可连击，长按后松开重击。点小地图查看全层。"
	if not pad.mobile:
		text="%s %s %s %s  移动转向    连按两次同一方向键，第二次按住即可奔跑。\n%s  轻点连击，长按松手重击    %s  跳跃    %s  翻滚    %s  互动\n%s / %s / %s / %s  主动技能    %s  狂刃风暴    %s / %s  生命与魔法药水\n%s 背包    %s 全图    %s 属性    %s 暂停 / 返回"%[pad.key_title("up"),pad.key_title("left"),pad.key_title("down"),pad.key_title("right"),pad.key_title("attack"),pad.key_title("jump"),pad.key_title("roll"),pad.key_title("use"),pad.key_title("s1"),pad.key_title("s2"),pad.key_title("s3"),pad.key_title("s4"),pad.key_title("ult"),pad.key_title("hp"),pad.key_title("mp"),pad.key_title("bag"),pad.key_title("map"),pad.key_title("stats"),pad.key_title("pause")]
		text+="\n按住鼠标右键拖动可旋转视角、调整俯角。滚轮缩放，按中键复位。"
	y=para(o.x+39,y,text,807,19,GREEN)
	y=para(o.x+39,y+8,"空中再按一次跳跃可二段跳。翻滚中段可闪避。水中不能跳跃、奔跑或翻滚。",807,19,GOLD)
	var take:="点「拾取武器」" if pad.mobile else "按 "+str(pad.key_title("use"))+" 拾取"
	y=para(o.x+39,y,"被击倒时有 80%% 概率掉落武器。起身后靠近金色箭头，%s。"%take,807,19,GOLD)
	var hold:="按住宝箱" if pad.mobile else "长按 "+str(pad.key_title("use"))
	y=para(o.x+39,y+10,"四击挑飞后可跳起追击。空中按攻击放风火轮。蓄力 1.5 秒蓄满。\n互动拾取最近一件。%s %.1f 秒开箱，营地宝箱须先清光守军。\n在地图「师」处找武功大师，用金币学习四招。本局不可替换，技能书可升级。\n普攻击中积攒怒气，满怒可释放狂刃风暴。商人和铁匠周围是安全区。"%[hold,app.CHEST_HOLD_SECONDS],803,19,PAPER)
	y=para(o.x+39,y+15,"红色鹿角标出鹿神祭场，可绕过沿途怪物直接挑战。踏入祭场后战区封锁。\n击败鹿神后可继续探索，主动使用青色传送门结算。死亡会结束本局。",803,19,GOLD)
	para(o.x+39,y+15,"林毒会持续扣血，黏网可翻滚挣脱。中了鸦印就离开原地。\n打开怪物图鉴可查看每一招的起手动作和躲避方法。",803,18,MUTED)

func result():
	var won=app.outcome=="portal"
	window_box("第一层结算  ·  噩梦" if d.get("nightmare",false) else "第一层结算",736,552,false)
	center_line(cy-129,"钟声再起" if won else "守望终止",45,GOLD if won else RED)
	var cause=app.combat.state.cause
	var why=Forest.cause_name(cause)
	center_line(cy-67,app.Texts.STORY.story_end if won else "阵亡   /   最后受击来源  "+why,19,MUTED)
	center_line(cy-6,"等级 %d       击杀 %d       技能 %d       用时 %02d:%02d"%[d.level,d.kills,d.skills.size(),int(d.elapsed/60),int(d.elapsed)%60],22)
	center_line(cy+44,"金币收入 %d        支出 %d        余款 %d"%[d.earned,d.spent,d.gold],20,GREEN)
	center_line(cy+99,"永久解锁记录见主菜单战绩。新局从生锈铁剑开始。",17,MUTED)
	btn(cx-287,cy+161,270,59,"主菜单","home")
	btn(cx+17,cy+161,270,59,"重新选择战士","next",true)

func frame_report():
	var o=window_box("本局帧率统计",952,592)
	var dims=DisplayServer.window_get_size()
	tx(o.x+35,o.y+113,"%s   /   %d × %d    %s"%[OS.get_name(),dims.x,dims.y,RenderingServer.get_video_adapter_name().left(62)],18,GREEN,875)
	var widths=[35,194,301,419,549,671,789]
	for j in 7:
		tx(o.x+widths[j],o.y+173,["场景","帧数","平均 FPS","P95 ms","P99 ms","最大 ms","慢帧数"][j],18,GOLD)
	for i in 4:
		var y=o.y+224+47*i
		var row=app.readings[i]
		tx(o.x+35,y,["探索","普通战斗","鹿神祭场","群怪战斗"][i],19)
		if row.is_empty(): tx(o.x+194,y,"未采样",18,MUTED)
		else:
			for j in 6: tx(o.x+widths[j+1],y,str(row[j]) if j in [0,5] else "%.2f"%row[j],18)
	var res=app.viewport.size
	tx(o.x+35,o.y+432,"入场首帧  %.1f ms     /     3D  %d × %d     /     分辨率调整  %d 次"%[app.metrics.entry_ms,res.x,res.y,app.budget.changes],19,GREEN,880)
	para(o.x+35,o.y+485,"每类取最近 900 帧，排除暂停。慢帧超过 33.34 毫秒。目标 60 FPS，约 16.7 毫秒一帧。\n三只以上怪物同时追击计入群怪战斗。战区封锁期间单独计入鹿神祭场。",876,18)
