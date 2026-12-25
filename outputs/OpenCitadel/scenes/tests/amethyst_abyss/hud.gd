extends "res://scripts/ui/canvas.gd"
## Test-only controls pinned to the safe perimeter. Modals replace, rather
## than append to, the active hit list, including while a finger is held.
const UI=preload("res://scripts/ui/ui_style.gd")
const DB=preload("res://scripts/combat/abyss/roster.gd")
const DEEP=Color("091524ea")
const ICE=Color("92e6ec")
const PURPLE=Color("cbb6fc")
const CHAINS=["正面","侧面","背面","斜俯"]
const PHASES=["苏醒","裂变","共振"]
var page=""
var focus=""
var figures=false
var disabled=false
var digit=""
var once=0

func setup(scene):
	app=scene
	pad=scene.pad
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font=preload("res://assets/font/Vigil.ttf").duplicate()
	var sys=SystemFont.new()
	sys.font_names=PackedStringArray(["PingFang SC","Heiti SC","Noto Sans CJK SC","Microsoft YaHei"])
	sys.font_weight=500
	font.fallbacks=[sys]

func _edge(p:Vector2,w:float,h:float,tint:Color):
	var r=Rect2(p,Vector2(w,h))
	draw_rect(r,DEEP)
	draw_rect(r,Color(UI.LINE,.88),false,1.)
	for s in [-1.,1.]:
		var pos=p+Vector2(w if s>0. else 0.,0.)
		draw_line(pos,pos+Vector2(-s*11.,0.),tint,2.)
		draw_line(pos,pos+Vector2(0.,5.),tint,2.)

func _gem(p:Vector2,r:float,tint:Color):
	var a=p+Vector2(0.,-r)
	var b=p+Vector2(r*.64,0)
	var z=p+Vector2(0,r)
	var e=p-Vector2(r*.64,0)
	var f=p-Vector2(.14,.17)*r
	draw_colored_polygon([a,b,z,e],tint.darkened(.31))
	draw_colored_polygon([a,b,f],tint)
	draw_colored_polygon([a,f,e],tint.lightened(.51))
	draw_colored_polygon([f,b,z],tint.darkened(.14))
	draw_line(a,e,Color("fff9e1"),1.)

func _button(x:float,y:float,w:float,title:String,cmd:String,lit:=false,tall:=false,enabled:=true):
	var h=49. if pad.mobile or tall else 40.
	var rect=Rect2(x,y,w,h)
	var hit=UI.hit_rect(rect,pad.mobile)
	var over=enabled and not pad.mobile and hit.has_point(hovered)
	var edge=UI.action_edge(lit,enabled,over)
	var fill=UI.action_fill(lit,enabled)
	draw_rect(Rect2(x,y+3.,w,h),Color("050b12a6"))
	draw_rect(rect,Color(fill,.94))
	draw_rect(rect,edge,false,UI.STROKE)
	if lit or over:
		draw_line(Vector2(x+5,y+1),Vector2(x+17,y+1),UI.ACCENT,2.)
		draw_line(Vector2(x+w-17,y+h-1),Vector2(x+w-5,y+h-1),UI.ACCENT,2.)
	tx(x,y+h*.5,title,UI.BODY_SIZE,UI.TEXT if enabled else UI.SUBTLE,w,true)
	if enabled:actions.append([hit,cmd])

func _nav(x:float,y:float):
	_button(x,y,50.,"〈","prev")
	_button(x+56,y,116.,"名册" if pad.mobile else "名册  Tab","catalogue",true)
	_button(x+178,y,50.,"〉","next")

func _bar(x,y,w,h,f,fill):
	draw_rect(Rect2(x-1,y-1,w+2,h+2),Color("040910"))
	draw_rect(Rect2(x,y,w,h),Color("422439"))
	if f>0.:
		draw_rect(Rect2(x,y,maxf(1.,w*f),h),fill)
		draw_rect(Rect2(x,y,w*f,1.5),fill.lightened(.36))

func _player():
	skill_bar.scale=.574
	skill_bar.origin=Vector2(12,8)
	draw_set_transform(skill_bar.origin,0.,Vector2.ONE*skill_bar.scale)
	skill_bar._orb(self)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	actions.pop_back()
	var u=app.primary()
	var status="自由试战"
	if app.invincible:status="不死练习"
	if app.single:status="单招循环"
	if app.pair>=0:status=DB.MATCH_NAMES[app.pair]
	if app.field.slow<1.:status="黏液减速"
	if app.Reaction.locked(app.state):status="倒地"
	var roll=app.player.roll_cooldown
	_edge(Vector2(98,21),164,59,ICE)
	tx(112,38,status,17,UI.TEXT,103)
	if app.invincible:_gem(Vector2(243,38),8.,UI.ACCENT)
	var info="翻滚就绪" if roll<=0. else "翻滚 %.1f"%roll
	tx(112,62,info,15,UI.SUBTLE,82)
	tx(193,62,"受击 "+str(app.hits),15,UI.NUMBER,68)
	if u.serial==9 and u.mode=="mimic" and app.world.length2(u.p,app.hero())<6.86:
		if not pad.mobile:_button(20.,107.,154.,"E    查看宝箱","reveal",true)

func _opponent():
	var u=app.primary()
	var id=u.serial
	var many=app.units.size()>1
	var w=428. if not many else 480.
	var x=cx-w*.5
	_edge(Vector2(x,16),w,76,PURPLE if u.rank==1 else (UI.NUMBER if u.rank==2 else UI.ACCENT))
	if many:
		var count=app.units.size()
		var segment=(w-20.)/count
		for j in count:
			var mob=app.units[j]
			var at=x+10+j*segment
			var text=mob.info.name+(" "+str(j+1) if app.pair==4 else "")
			tx(at,38,text,17,UI.SUBTLE if mob.dead else UI.TEXT,segment,true)
			_bar(at+6,56,segment-12,7,mob.hp/mob.max_hp,RED)
			tx(at,77,"已击败" if mob.dead else label_for(mob),15,UI.SUBTLE,segment,true)
		return
	_gem(Vector2(x+21,37),10.,[UI.ACCENT,PURPLE,UI.NUMBER][u.rank])
	tx(x+39,37,"%02d"%id,18,UI.NUMBER)
	tx(x+78,37,u.info.name,20,PAPER,205)
	var percent="%d / %d"%[ceili(u.hp),roundi(u.max_hp)]
	var width=font.get_string_size(percent,0,-1,17).x
	tx(x+w-17-width,37,percent,17,UI.NUMBER)
	_bar(x+17,54,w-34,6,u.hp/u.max_hp,Color("da6269"))
	if id==23:
		for ratio in [DB.PHASE_2,DB.PHASE_3]:
			var mark=x+17+(w-34)*ratio
			draw_line(Vector2(mark,52),Vector2(mark,62),UI.NUMBER,2.)
	var type_text=["普通","精英","首领"][u.rank]
	if id==23:type_text=PHASES[u.phase-1]
	if id==19 and (u.enraged or u.pending):type_text="狂暴" if u.enraged else "即将狂暴"
	if id==20:type_text="炉温  %d / 3"%u.heat
	if id==21:type_text="折射  %d / 2"%u.beams
	tx(x+17,77,type_text,15,UI.SUBTLE,112)
	tx(x+95,77,label_for(u),16,UI.ACCENT if u.exposed else (RIM_COLOR() if u.mode=="action" and _announce(u) else UI.TEXT),w-190,true)
	var count="命中  "+str(app.hero_hits)
	tx(x+w-17-font.get_string_size(count,0,-1,15).x,77,count,15,UI.SUBTLE)

func RIM_COLOR()->Color:return Color("ffbb8a")

# Keep the first floor’s distinction between reading the pose and a
# boss callout. The single-move drill and hitbox inspector still name it.
func _announce(u)->bool:
	return app.single or app.dev_boxes or u.rank==2

func label_for(u)->String:
	if u.dead:return "已击败"
	if u.mode=="action":
		if not _announce(u):return "破绽" if u.exposed else u.info.role
		var prefix="起手" if not u.a.on else "出招"
		if u.a.k==6 and u.serial==23:prefix="弱点"
		if u.serial==12 and u.a.k==1:prefix="%d / 3"%(u.a.part+1)
		if u.age>u.a.release+(u.until-u.a.release)*.76 and u.serial!=23:prefix="收招"
		if app.units.size()>1:return u.special
		return prefix+"  ·  "+u.special
	if u.mode=="mimic":return "宝箱伪装"
	if not u.special.is_empty():return u.special+("  ·  破绽" if u.exposed else "")
	return "接近中" if u.moving and _announce(u) else u.info.role

func _notes():
	var u=app.primary()
	var h=size.y
	var note=DB.HINT[u.serial] if app.single else ""
	if app.dev_boxes:note="黄线预警   粉色伤害   青线受击部位"
	if app.warrior.s.charging:note="蓄力  %d%%     松开重击"%roundi(app.warrior.s.ratio*100.)
	if app.message_time>0.:note=app.message
	if not digit.is_empty():note="输入两位编号   "+digit+" _"
	if app.paused:note="已暂停    ·    空格继续    /    句号逐帧"
	if not note.is_empty():
		var width=maxf(318.,font.get_string_size(note,0,-1,17).x+50.)
		var y=h-57. if not pad.mobile else h-45.
		draw_rect(Rect2(cx-width*.5,y-18,width,36),Color("081427d8"))
		_gem(Vector2(cx-width*.5+15,y),6.,UI.ACCENT)
		tx(cx-width*.5+22,y,note,17,UI.TEXT,width-36,true)
	if not pad.mobile:
		var cap="WASD 移动     J 攻击 / 长按重击     K 跳跃     L 翻滚"
		if app.single:cap="单招循环   ·   R 重播     Esc 回到自由试战"
		if app.paused:cap="B 判定范围    I 不死练习    H 隐藏界面"
		var at=Vector2(cx-font.get_string_size(cap,0,-1,15).x*.5,h-14)
		draw_string_outline(font,at,cap,0,-1,15,4,INK)
		draw_string(font,at,cap,0,-1,15,UI.TEXT)

func _touch():
	var h=size.y
	var w=size.x
	var center=Vector2(133,h-129) if not pad.fingers.values().has("move") else pad.origin
	draw_circle(center,78,Color("08152199"))
	draw_arc(center,73,0.,TAU,44,Color(UI.ACCENT,.67),2.)
	for i in 4:
		var v=Vector2.from_angle(i*PI*.5)
		diamond(center+v*58.,5.,Color(UI.ACCENT,.7))
	draw_circle(center+pad.stick*52.,31,Color("86bdb39e"))
	draw_arc(center+pad.stick*52.,31,0.,TAU,32,UI.TEXT,1.5)
	actions.append([Rect2(0,h-273,285,273),"move"])
	orb(Vector2(w-108.,h-117.),61,"attack","攻击",GOLD,"长按重击")
	orb(Vector2(w-232.,h-86.),42,"jump","跳跃",ICE)
	var roll=app.player.roll_cooldown
	orb(Vector2(w-220.,h-226.),40,"roll","翻滚" if roll<=0. else "%.1f"%roll,GREEN if roll<=0. else MUTED)
	if app.primary().mode=="mimic":orb(Vector2(w-87,h-251),37,"use","查看",GOLD)

func _battle():
	_player()
	_opponent()
	var y=size.y
	var w=size.x
	if pad.mobile:
		_nav(20.,97.)
		_button(w-242,18,102,"招式","moves",true)
		_button(w-132,18,112,"试战设置","tools")
		_button(w-242,77,102,"继续" if app.paused else "暂停","pause")
		_button(w-132,77,112,"重置","reset")
		_touch()
	else:
		_button(w-280,19,83,"重置 R","reset")
		_button(w-190,19,78,"继续" if app.paused else "暂停","pause")
		_button(w-105,19,85,"设置 G","tools")
		_nav(21.,y-65.)
		_button(w-361,y-65.,109,"招式 F","moves",true)
		_button(w-245,y-65.,109,DB.FORM[app.id]+" V","special")
		_button(w-129,y-65.,109,"模型 C","inspect")
	_notes()
	if app.id==23 and app.pair in [-1,6] and not pad.mobile:
		for j in 3:_button(w-280+j*89,69,82,PHASES[j],"phase."+str(j+1),app.primary().phase==j+1)
	if app.id==19 and not pad.mobile:
		_button(w-192,69,81,"50%","half")
		_button(w-104,69,84,"49%","low")

func _viewer():
	var u=app.primary()
	_nav(20.,20.)
	var w=size.x
	var y=size.y
	_edge(Vector2(cx-191,16),382,75,PURPLE)
	tx(cx-191,40,"%02d    %s"%[u.serial,u.info.name],21,PAPER,382,true)
	tx(cx-191,71,u.info.size+"    ·    1H 为战士身高",15,UI.SUBTLE,382,true)
	_button(w-275,20,121,"返回试战","battle",true)
	_button(w-145,20,125,"动作列表","poses")
	if app.inspected_move()>=0:
		_button(w-275,79,255,"带特效试战" if pad.mobile else "带特效试战    X","preview_fx",true)
	var row=y-73.
	_button(20,row,55,"〈","clip_prev")
	_button(82,row,156,u.caption(app.inspection),"poses",true)
	_button(245,row,55,"〉","clip_next")
	_button(308,row,92,"继续" if app.paused else "暂停","pause")
	_button(407,row,91,"逐帧","step")
	for i in 4:_button(w-417+i*100,row,93,CHAINS[i],"view."+str(i),i==app.look)
	var distance=minf(322.,w-960.)
	var left=cx-distance*.5+31.
	var prog=minf(1.,fposmod(app.visual_time,u.length_of(app.inspection)+.35)/u.length_of(app.inspection))
	_bar(left,y-48,distance,5,prog,UI.ACCENT)
	tx(left,y-27,"拖动旋转   ·   战士等比参照",15,UI.SUBTLE,distance,true)

func _draw():
	actions.clear()
	if disabled or not app or app.units.is_empty():return
	run=app.run
	d=app.d
	cx=size.x*.5
	cy=size.y*.5
	if page!="":
		_modal()
		return
	if app.stopped:
		_result()
		return
	if app.inspect_mode:_viewer()
	else:
		_damage()
		_battle()

func _damage():
	for item in app.numbers:
		var c0=app.root_camera
		if c0.is_position_behind(item.at):continue
		var p=c0.unproject_position(item.at)
		p+=Vector2(item.side*62.-12.,-item.t*61.)
		if p.y<104.:p.y=104.
		var a=1.-smoothstep(.43,.77,item.t)
		draw_string_outline(font,p,item.text,0,-1,19,4,Color(INK,a))
		draw_string(font,p,item.text,0,-1,19,Color(item.color,a))

func _window(title:String,subtitle:String,w:float,h:float)->Vector2:
	draw_rect(Rect2(Vector2.ZERO,size),Color("030e1cb4"))
	var o=Vector2(cx-w*.5,cy-h*.5)
	var rect=Rect2(o,Vector2(w,h))
	draw_rect(rect.grow(5.),Color("070c14bc"))
	draw_rect(rect,UI.PANEL)
	draw_rect(rect,UI.LINE,false,1.)
	draw_rect(Rect2(o,Vector2(w,77)),Color(UI.HEADER,.72))
	_gem(o+Vector2(30.,29.),13.,PURPLE)
	tx(o.x+53,o.y+28,title,UI.TITLE_SIZE,UI.TEXT,w-207)
	tx(o.x+53,o.y+56,subtitle,UI.NOTE_SIZE,UI.SUBTLE,w-207)
	_button(o.x+w-114,o.y+14,98,"返回","back",false,true)
	return o

func _entries(o:Vector2,ids:Array,cols:int,gap:float,xoff:float):
	var width=(xoff-(cols-1)*gap)/cols
	for i in ids.size():
		var id=ids[i]
		var x=o.x+(i%cols)*(width+gap)
		var y=o.y+floori(float(i)/cols)*59.
		var rect=Rect2(x,y,width,50)
		var selected=app.id==id and app.pair<0
		var over=not pad.mobile and rect.has_point(hovered)
		draw_rect(rect,UI.SELECTED if selected else UI.SECONDARY)
		draw_rect(rect,UI.action_edge(selected,true,over),false,1.)
		var col=UI.NUMBER if id==23 else (PURPLE if id>=16 else ICE)
		tx(x+12,y+25,"%02d"%id,17,col,35)
		tx(x+50,y+25,app.roster[str(id)].name,17,UI.TEXT,width-54.)
		actions.append([rect,"select."+str(id)])

func _catalogue():
	var o=_window("紫晶矿渊   /   试战名册","点选怪物或输入两位编号，单独进入训练场。",1024,566)
	tx(o.x+25,o.y+106,"普通   15",17,UI.ACCENT)
	_entries(o+Vector2(24,129),DB.IDS.slice(0,15),5,8.,976.)
	tx(o.x+25,o.y+325,"精英   6     /     首领   1",17,PURPLE)
	_entries(o+Vector2(24,348),DB.IDS.slice(15),4,8.,976.)
	draw_line(o+Vector2(24,478),o+Vector2(1000,478),UI.DIVIDER,1.)
	_button(o.x+24,o.y+496,169,"组合试战","pairs",true,true)
	_button(o.x+201,o.y+496,169,"查看当前模型","inspect",false,true)
	var hint0="已输入   "+digit+" _" if not digit.is_empty() else "选择后恢复生命，试战不写入冒险存档"
	if app.message_time>0.:hint0=app.message
	tx(o.x+415,o.y+520,hint0,16,UI.SUBTLE,585)

func _pairs():
	var o=_window("组合试战","不同地形会影响移动、视线和出招。",846,421)
	for i in DB.MATCHES.size():
		var x=o.x+24+405*(i%2)
		var y=o.y+96+61*floori(i/2.)
		var names=[]
		for id in DB.MATCHES[i]:
			if id==1 and not names.is_empty():continue
			names.append(app.roster[str(id)].name)
		var label="  +  ".join(names)
		if i==4:label+="  × 3"
		_button(x,y,394,DB.MATCH_NAMES[i]+"    ·    "+label,"pair."+str(i),app.pair==i,true)
	_button(o.x+24,o.y+352,179,"单体名册","catalogue",true,true)

func _choices():
	var u=app.units[0]
	var is_clip=page=="poses"
	var list=u.motions() if is_clip else u.info.moves
	var columns=4 if is_clip else 3
	var count=ceili(list.size()/float(columns))
	var w=886. if is_clip else 804.
	var h=225.+count*61.
	var title="动作预览" if is_clip else "单招循环"
	var note="选中攻击动作后，可直接进入对应的带特效试战。" if is_clip else "选中的招式会反复施放，可以操作战士走位和反击。"
	var o=_window(u.info.name+"   /   "+title,note,w,h)
	var group_width=(w-48.-(columns-1)*10.)/columns
	var origin=o+Vector2(24.,99.)
	for j in list.size():
		var x=origin.x+(j%columns)*(group_width+10.)
		var y=origin.y+floori(float(j)/columns)*61.
		var key=list[j]
		var current=app.inspection==key if is_clip else app.single and app.chosen==j
		var command="pose."+key if is_clip else "move."+str(j)
		var label=u.caption(key) if is_clip else "%02d   %s"%[j+1,key]
		_button(x,y,group_width,label,command,current,true)
	tx(o.x+24,o.y+h-99,u.info.role+"    ·    "+u.info.feature,16,UI.NUMBER,w-48.)
	_button(o.x+24,o.y+h-72.,175,"自由试战","battle",true,true)
	_button(o.x+210,o.y+h-72.,175,"单招循环" if is_clip else "动作预览","moves" if is_clip else "poses",false,true)
	_button(o.x+w-198,o.y+h-72.,174,"名册","catalogue",false,true)

func _tools():
	var o=_window("试战设置","仅本次试战生效，退出后不保留进度。",838,531)
	var buttons=[
		["自由试战","battle",not app.single and app.pair<0],["动作预览","poses",false],["组合试战","pairs",app.pair>=0],
		["判定范围   "+("开" if app.dev_boxes else "关"),"debug",app.dev_boxes],["不死练习   "+("开" if app.invincible else "关"),"immortal",app.invincible],["触控布局   "+("开" if pad.mobile else "关"),"touch",pad.mobile],
		["特殊形态   "+DB.FORM[app.id],"special",false],["逐帧查看","step",false],["重置试战","reset",false]]
	for j in buttons.size():
		var row=buttons[j]
		_button(o.x+23+(j%3)*267,o.y+94+61*floori(j/3.),258,row[0],row[1],row[2],true)
	if app.id==23:
		for j in 3:_button(o.x+23+267*j,o.y+277,258,"阶段 "+str(j+1)+"   "+PHASES[j],"phase."+str(j+1),app.primary().phase==j+1,true)
	elif app.id==19:
		_button(o.x+23,o.y+277,258,"生命调到 50%","half",false,true)
		_button(o.x+290,o.y+277,258,"生命调到 49%","low",false,true)
	else:tx(o.x+24,o.y+302,"判定范围    黄色为预警，粉色为伤害，青色为可命中部位。",17,UI.SUBTLE)
	draw_line(o+Vector2(24,347),o+Vector2(814,347),UI.DIVIDER)
	if pad.mobile:
		tx(o.x+24,o.y+373,"左侧摇杆移动，右侧轻触攻击，长按后松开重击。连续两次推杆可以奔跑。",16,UI.TEXT)
		tx(o.x+24,o.y+405,"在模型预览中横向拖动旋转，点击「逐帧」查看动作。",16,UI.SUBTLE)
	else:
		tx(o.x+24,o.y+373,"WASD 移动    J 攻击 / 长按重击    K 跳跃    L 翻滚    E 交互    R 重置    B 判定    I 不死",16,UI.TEXT)
		tx(o.x+24,o.y+405,"← → 切换    C 模型    F 招式    V 形态    空格暂停    H 隐藏界面    右键转镜头    滚轮缩放",16,UI.SUBTLE)
	_button(o.x+24,o.y+459,186,"返回试战","back",true,true)
	_button(o.x+627,o.y+459,186,"退出测试","quit",false,true)

func _modal():
	match page:
		"catalogue":_catalogue()
		"pairs":_pairs()
		"moves","poses":_choices()
		"tools":_tools()

func _result():
	var success=app.defeat<=0.
	var title="试战完成" if success else "战士倒下了"
	var o=_window(title,"受击 %d 次    ·    命中 %d 次    ·    总伤害 %d"%[app.hits,app.hero_hits,roundi(app.dealt)],612,191)
	actions.clear()
	_button(o.x+498,o.y+14,98,"退出","quit",false,true)
	_button(o.x+24,o.y+109,178,"再试一次  R" if not pad.mobile else "再试一次","reset",true,true)
	_button(o.x+216,o.y+109,178,"返回名册","catalogue",false,true)
	_button(o.x+408,o.y+109,178,"下一个","next",false,true)
