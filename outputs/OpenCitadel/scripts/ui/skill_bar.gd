extends RefCounted
## Artwork, numbers and hit boxes use the same local coordinate system.
## All mutations go through the existing action handlers in main.gd.
const RAIL = preload("res://assets/ui/skill_bar/rail.svg")
const Icons = preload("res://scripts/ui/warrior_icons.gd")
const MOUNT = preload("res://assets/ui/skill_bar/mount.svg")
const LIQUID = preload("res://assets/ui/skill_bar/vitality.svg")
const PACK = preload("res://assets/ui/skill_bar/pack.svg")
const FLASKS = preload("res://assets/ui/skill_bar/flasks.svg")
const SIZE := Vector2(972,152)
const MAX_SCALE := 0.8
const CENTER := Vector2(76,76)
const RADIUS := 57.0
const SLICES := 128
const SHADOW := Color("0b0912")
const CREAM := Color("fff6dc")
const MINT := Color("8bffe1")
const BRASS := Color("ffc565")
var origin: Vector2
var scale: float
var tip := ""
var tip_x := 0.
var area_at_height := PackedFloat32Array([0.])
var halves: Array[PackedVector2Array] = []
var half_uv: Array[PackedVector2Array] = []
var fill_uv: Array[PackedVector2Array] = [PackedVector2Array(),PackedVector2Array()]
var levels := [-1.,-1.]
var surfaces: Array[PackedVector2Array] = [PackedVector2Array(),PackedVector2Array()]
var glints: Array[PackedVector2Array] = [PackedVector2Array(),PackedVector2Array()]

func _init():
	# Clockwise half-circles meet on the fixed lower-left to upper-right diameter.
	for i in 2:
		var points := PackedVector2Array()
		for j in 33:
			var angle := PI*(.75+i+j/32.)
			points.append(CENTER+Vector2.from_angle(angle)*RADIUS)
		halves.append(points)
		half_uv.append(_uv(points))
	# Integrate the width left of x = -y once. HP and MP use mirrored tables so
	# half a resource always occupies half its chamber, even near the narrow tip.
	for j in SLICES:
		var y := lerpf(sqrt(.5),-1.,(j+.5)/SLICES)
		var edge := sqrt(1.-y*y)
		area_at_height.append(area_at_height[-1]+minf(edge*2.,edge-y))

func _surface(i:int, f:float) -> float:
	var area := (f if i==0 else 1.-f)*area_at_height[-1]
	var high := clampi(area_at_height.bsearch(area),1,SLICES)
	var t := inverse_lerp(area_at_height[high-1],area_at_height[high],area)
	var y := lerpf(sqrt(.5),-1.,(high-1+t)/SLICES)
	return CENTER.y+RADIUS*(y if i==0 else -y)

func _uv(points:PackedVector2Array) -> PackedVector2Array:
	var uv := PackedVector2Array()
	for point in points: uv.append((point-CENTER)/(2.*RADIUS)+Vector2.ONE*.5)
	return uv

func _button(h, box:Rect2, cmd:String, text:String) -> bool:
	# Round both endpoints identically at adjoining cells, even at fractional UI scale.
	var start := (origin+box.position*scale).round()
	var hit := Rect2(start,(origin+box.end*scale).round()-start)
	h.actions.append([hit,cmd])
	if not h.pad.mobile and hit.has_point(h.hovered):
		tip = text
		tip_x = hit.get_center().x
		return true
	return false

func _label(h, at:Vector2, value:String, size:int, tint:Color=CREAM, limit:=200.):
	var width:float = h.font.get_string_size(value,0,-1,size).x
	if width>limit:
		size = maxi(11,floori(size*limit/width))
		width = h.font.get_string_size(value,0,-1,size).x
	var p := (at+Vector2(-width*.5,size*.355)).round()
	h.draw_string_outline(h.font,p,value,0,-1,size,4,SHADOW)
	h.draw_string(h.font,p,value,0,-1,size,tint)

func _key(h, p:Vector2, cmd:String, width:=42.):
	if not h.pad.mobile:
		_label(h,p,"["+h.pad.key_title(cmd)+"]",15,Color("efebdf"),width)

# Clip just the moving waterline against each semicircle. No viewport or ticking shader.
func _level(i:int, f:float):
	levels[i] = f
	surfaces[i].clear()
	glints[i].clear()
	if f<=0.: return
	if f>=1.:
		surfaces[i] = halves[i].duplicate()
		fill_uv[i] = half_uv[i]
		return
	var y := _surface(i,f)
	var prev := halves[i][-1]
	for point in halves[i]:
		if (prev.y>=y)!=(point.y>=y):
			var edge := prev.lerp(point,(y-prev.y)/(point.y-prev.y))
			surfaces[i].append(edge)
			glints[i].append(edge)
		if point.y>=y: surfaces[i].append(point)
		prev = point
	fill_uv[i] = _uv(surfaces[i])

func _orb(h):
	var sheet:Dictionary = h.run.stats()
	var life := ceili(h.d.hp)
	var mana := floori(h.d.mp)
	var hover := _button(h,Rect2(12,12,126,128),"stats","生命 %d / %d     魔法 %d / %d     属性%s"%[life,sheet.hp,mana,sheet.mp,h.hint("stats")])
	h.draw_circle(CENTER,60,SHADOW)
	for i in 2:
		var stat := "hp" if i==0 else "mp"
		var f := clampf(h.d[stat]/maxf(1.,sheet[stat]),0.,1.)
		if f!=levels[i]: _level(i,f)
		if f<1.:
			h.draw_polygon(halves[i],PackedColorArray([Color(.28,.25,.36)]),half_uv[i],LIQUID)
		if surfaces[i].size()>=3:
			h.draw_polygon(surfaces[i],PackedColorArray([Color.WHITE]),fill_uv[i],LIQUID)
		if glints[i].size()==2:
			h.draw_line(glints[i][0],glints[i][1],Color("ffae89") if i==0 else Color("8ffaff"),1.65,true)
	h.draw_texture_rect(MOUNT,Rect2(0,0,152,152),false,Color(1.25,1.22,1.15) if hover else Color.WHITE)
	_label(h,Vector2(58,58),str(life),26,Color("fff6ef"),54)
	_label(h,Vector2(94,94),str(mana),26,Color("f0ffff"),54)

func _progress(h):
	var active:bool = h.d.ult>0.
	var amount:float = h.d.ult/h.run.Def.TACTIC.duration if active else float(h.d.energy)/h.run.Def.MAX_ENERGY
	_label(h,Vector2(173,21),"Lv. %d"%h.d.level,16,BRASS,67)
	_label(h,Vector2(720,21),"经验  %d / %d"%[h.d.xp,h.run.need_xp()],15,Color("bbebda"),120)
	_label(h,Vector2(562,21),"风暴 %.1fs"%h.d.ult if active else "怒气 %d%%"%h.d.energy,15,BRASS,94)
	for i in 10:
		var p := Vector2(254+i*26,21)
		var charge := clampf(amount*10.-i,0.,1.)
		var gem := Color("4b4245").lerp(Color("ff9235"),charge)
		h.diamond(p,9,SHADOW)
		h.diamond(p,7,gem.darkened(.36))
		h.draw_colored_polygon(PackedVector2Array([p+Vector2(-7,0),p+Vector2(0,-7),p+Vector2(7,0),p+Vector2(0,3)]),gem)
		h.draw_line(p+Vector2(-5,-1),p+Vector2(-1,-5),Color("817166").lerp(Color("ffefab"),charge),1.8,true)
	var xp := clampf(float(h.d.xp)/h.run.need_xp(),0.,1.)
	h.draw_rect(Rect2(145,36,682,8),Color("172224"))
	if xp>0.:
		h.draw_rect(Rect2(145,36,682*xp,8),Color("159c83"))
		h.draw_rect(Rect2(145,36,682*xp,3),Color("56f6b3"))
		h.draw_rect(Rect2(144+682*xp,36,2,8),Color("b7ffde"))
	for i in range(1,10):
		var x := roundf(145+68.2*i)
		h.draw_rect(Rect2(x-1,35,3,10),Color("100f18cc"))
		h.draw_line(Vector2(x+2,36),Vector2(x+2,43),Color("a7bfba66"))

func _flask(h, i:int, wet:bool):
	var key := "hp" if i==0 else "mp"
	var count:int = h.run.potion_count(key)
	var p := Vector2(177 if i==0 else 795,90)
	var hover := not wet and _button(h,Rect2(p-Vector2(38,41),Vector2(76,82)),key,("生命药水" if i==0 else "魔法药水")+" × %d"%count)
	var tint := Color.WHITE if count>0 and not wet else Color(.67,.66,.72)
	if hover: tint = Color(1.19,1.18,1.18)
	h.draw_texture_rect_region(FLASKS,Rect2(p-Vector2(29,30),Vector2(58,58)),Rect2(i*128,0,128,128),tint)
	var cd:float=h.d.get("potion_cd",0.)
	if i==0 and cd>0.:
		h.draw_circle(p,23,Color("100e19d8"))
		h.draw_arc(p,22,-PI*.5,TAU*(1.-cd/h.run.Nightmare.POTION_DELAY)-PI*.5,40,h.GOLD,2.,true)
		_label(h,p,"%.1f"%(ceilf(cd*10.)*.1),20,CREAM,50)
	_key(h,p+Vector2(-19,-28),key,27)
	_label(h,p+Vector2(18,24),"×%d"%count,16,CREAM if count else Color("aaa9ac"),39)

func _slot(h, i:int, wet:bool):
	var box := Rect2(216+i*108,49,108,82)
	var p := box.get_center()
	var ult := i==4
	var key := "ult" if ult else "s"+str(i+1)
	var empty:bool = not ult and i>=h.d.skills.size()
	var title := "到地图「师」处向武功大师学习"
	var icon := ""
	var cost := 0
	var rank := 0
	var cd := 0.
	var cooldown := 1.
	var ready := false
	var charges := -1
	var follow := ""
	var blood := 0.
	if ult:
		icon = "storm"
		title = "狂刃风暴  ·  满怒释放，连续挥斩期间减伤 80%"
		ready = (h.d.energy>=h.run.Def.MAX_ENERGY or h.d.ult>0.) and not h.run.disarmed()
		if h.run.disarmed(): title = "狂刃风暴  ·  请先拾回武器"
	elif not empty:
		var skill:Dictionary = h.d.skills[i]
		icon = skill.id
		var data:Dictionary = h.run.SKILLS[icon]
		rank = skill.level
		cooldown = h.run.cooldown(skill)
		title = "%s Lv.%d    耗魔 %d    冷却 %.1f 秒"%[data.title,rank,data.mp,cooldown]
		cost = data.mp
		cd = skill.cd
		var cap: int = h.run.skill_cap(skill)
		if cap>1:
			charges = skill.get("charges",cap)
			title += "    充能 %d / %d"%[charges,cap]
		if icon=="blood": blood=h.d.get("blood",0.)
		ready = h.d.mp>=cost and blood<=0. and (charges>0 or cd<=0.)
		if icon=="triple" and h.app.combat.arts and h.app.combat.arts.id==15:
			ready = h.app.combat.arts.chain<h.app.combat.arts.chain_limit() and h.app.combat.arts.pending==0
		if h.app.combat.arts and h.app.combat.arts.follow_up(h.run.Arts.IDS.find(icon)):
			follow = {"dash":"连袭","step":"返回","plunge":"再刺"}[icon]
			ready = true
		if h.run.needs_weapon(icon):
			ready = false
			follow = ""
			title = data.title+"  ·  请先拾回武器"
	if wet:
		ready=false
		follow=""
	var hover := not wet and _button(h,box,key,title)
	var pressed:bool = not wet and h.pad.active(key)
	var inner := box.grow(-6)
	var arts=h.app.combat.arts
	var queued:bool=arts!=null and arts.queue>0 and arts.B.IDS[arts.queue]==icon
	if hover or pressed or (ult and ready):
		var color := BRASS if ult else MINT
		h.draw_rect(inner,Color(color,.23 if pressed else .09))
		h.draw_rect(inner,color,false,2.)
	if empty:
		h.diamond(p-Vector2(0,4),17,Color("556265"))
		h.diamond(p-Vector2(0,4),15,Color("1b282e"))
		h.diamond(p-Vector2(0,4),6,Color("61767a"))
		_label(h,p+Vector2(0,22),"未学习",14,Color("abb9bb"))
	else:
		var tint := Color.WHITE if ready else Color(.52,.59,.65)
		if hover or pressed: tint *= 1.2
		var side := 63. if pressed else 71.
		var area := Rect2(p-Vector2.ONE*side*.5,Vector2.ONE*side)
		Icons.draw(h,icon,area,tint)
		if charges>=0:
			_label(h,p+Vector2(29,-25),"×%d"%charges,16,MINT if charges>0 else CREAM)
		if follow != "":
			h.draw_rect(inner,MINT,false,2.)
			_label(h,p,follow,20,MINT)
		elif blood>0.:
			h.draw_rect(inner,Color("92162866"))
			_label(h,p,"%.1f"%blood,23)
		elif charges>0 and cd>0.:
			h.draw_rect(Rect2(inner.position.x+6,inner.end.y-6,(inner.size.x-12)*clampf(1.-cd/cooldown,0.,1.),3),MINT)
		elif cd>0.:
			h.draw_rect(Rect2(inner.position,Vector2(inner.size.x,inner.size.y*minf(1.,cd/cooldown))),Color("07091bc7"))
			_label(h,p,"%.1f"%(ceilf(cd*10.)*.1),25)
		if ult:
			_label(h,p+Vector2(26,24),"风暴",15,BRASS if ready else Color("bbc4ce"))
		else:
			for n in rank:
				h.diamond(p+Vector2(-39+9*n,25),4,BRASS)
			_label(h,p+Vector2(33,24),str(cost),16,Color("a4e4ff") if h.d.mp>=cost else Color("ff8071"))
	if queued:
		# A small gold bracket confirms a queued command even after key-up.
		h.draw_rect(inner.grow(1),BRASS,false,3.)
		h.diamond(Vector2(p.x,inner.position.y+1),6,CREAM)
	if h.pad.mobile:
		if not ult: _label(h,p+Vector2(-37,-25),str(i+1),15)
	else: _key(h,p+Vector2(-25 if ult else -32,-25),key,51 if ult else 35)

# Retain the original artwork. Extend only the central progress strip and
# repeat the fourth socket once, keeping the endcaps and touch bounds intact.
func _rail(h):
	for piece in [[0,0,216,152,0,216],[216,0,432,49,216,540],
		[216,49,432,82,216,432],[540,49,108,82,648,108],
		[216,131,432,21,216,540],[648,0,216,152,756,216]]:
		var from := Rect2(piece[0]*2,piece[1]*2,piece[2]*2,piece[3]*2)
		var to := Rect2(piece[4],piece[1],piece[5],piece[3])
		h.draw_texture_rect_region(RAIL,to,from)

func _rhythm(h,arts):
	var x:float=h.cx-175.
	var y:float=origin.y-33.
	var progress:=clampf(arts.t/arts.duration,0.,1.)
	var left:float=arts.duration-arts.t
	var label:="三叠斩    第 %d 剑"%arts.chain
	if arts.pending>0: label+="     "+("完美衔接" if arts.pending==2 else "已接剑")
	elif left<=arts.perfect_window(): label+="     完美！"
	elif left<=.25: label+="     再按一次"
	else: label+="     金色续按，青色完美"
	h.frame(Rect2(x-13,y-36,376,61),h.GHOST,h.EDGE)
	h.tx(x,y-20,label,16,MINT if arts.pending==2 or left<=arts.perfect_window() else CREAM,350,true)
	h.draw_rect(Rect2(x,y,350,10),h.EDGE)
	for span in [.25,arts.perfect_window()]:
		var w:float=350.*span/arts.duration
		h.draw_rect(Rect2(x+350.-w,y,w,10),BRASS if span==.25 else MINT)
	h.draw_rect(Rect2(x+350.*progress-2,y-4,4,18),Color.WHITE)

func draw(h):
	var free_width:float = h.size.x-2.*(h.margin+(265. if h.pad.mobile else 184.))
	scale = minf(MAX_SCALE if h.pad.mobile else MAX_SCALE*.6,free_width/SIZE.x)
	origin = Vector2(h.cx-SIZE.x*scale*.5,h.size.y-SIZE.y*scale-6).round()
	tip = ""
	h.draw_set_transform(origin,0.,Vector2.ONE*scale)
	_rail(h)
	_orb(h)
	_progress(h)
	var wet:bool=h.app.player.in_water()
	for i in 2: _flask(h,i,wet)
	for i in 5: _slot(h,i,wet)
	var hover := _button(h,Rect2(833,8,132,136),"bag","背包    %d / %d"%[h.d.bag.size(),h.run.Def.BAG_SIZE])
	var pack_size := Vector2(152,152)*0.7
	var pack_rect := Rect2(Vector2(896,76)-pack_size*.5,pack_size)
	h.draw_texture_rect(PACK,pack_rect,false,Color(1.25,1.21,1.15) if hover else Color.WHITE)
	if not h.pad.mobile:
		_key(h,Vector2(896,134),"bag",78)
	if h.d.bag.size()>=h.run.Def.BAG_SIZE:
		_label(h,Vector2(941,112),"满",18,Color("ff8e75"))
	h.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
	var arts=h.app.combat.arts
	if arts and arts.id==15 and arts.chain<arts.chain_limit():
		_rhythm(h,arts)
	elif arts and arts.id==10 and arts.ctx.has("charge"):
		var ratio: float = clampf(arts.ctx.charge / arts.MOON_HOLD,0.,1.)
		var y:float=origin.y-28.
		h.draw_rect(Rect2(h.cx-110,y-35,220,46),h.Style.PANEL)
		h.tx(h.cx-110,y-17,"斩月剑气   ·   蓄满" if ratio>=.999 else "斩月剑气   ·   松开释放",16,MINT,220,true)
		h.draw_rect(Rect2(h.cx-100,y,200,4),h.Style.DIVIDER)
		h.draw_rect(Rect2(h.cx-100,y,200*ratio,4),MINT)
	elif tip!="" and h.app.current=="":
		var width:float = h.font.get_string_size(tip,0,-1,16).x+32.
		var left := clampf(tip_x-width*.5,h.margin,h.size.x-h.margin-width)
		h.frame(Rect2(left,origin.y-39,width,36),h.GHOST,Color("9e815e"))
		h.tx(left,origin.y-21,tip,16,h.PAPER,width,true)
