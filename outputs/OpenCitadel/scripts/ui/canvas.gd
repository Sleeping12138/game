extends Control
const INK=Color("101624")
const PAPER=Color("f6efdc")
const MUTED=Color("a5b6cc")
const GOLD=Color("f7c875")
const EDGE=Color("536078")
const PANE=Color("151e30f7")
const GHOST=Color("0c1323e6")
const GREEN=Color("6dddc0")
const RED=Color("ff7765")
const QUALITY=[PAPER,Color("68baff"),Color("de96f6"),GOLD]
const CREST=preload("res://assets/warrior/WarriorFace.png")
var app
var run
var d
var pad
var actions=[]
var cx:float
var cy:float
var margin=24.
var hovered=Vector2.ZERO
var font:Font

func pick(p):
	for i in range(actions.size()-1,-1,-1):
		var b=actions[i]
		if b[0].has_point(p): return b[1]
	return ""

func tx(x,y,text,sz=20,color=PAPER,width=-1,center=false):
	var value=tr(str(text))
	var a=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	draw_string(font,Vector2(x,y+sz*.355),value,a,width,sz,color)

func para(x,y,value,width,sz=19,color=MUTED):
	for line in tr(str(value)).split("\n"):
		var remaining=String(line)
		while remaining.length()>0:
			var n=mini(remaining.length(),floori(width/sz))
			while n<remaining.length() and font.get_string_size(remaining.left(n+1),0,-1,sz).x<=width: n+=1
			tx(x,y,remaining.left(n),sz,color,width)
			remaining=remaining.substr(n)
			y+=sz+9
	return y

func center_line(y,label,sz=20,color=PAPER):
	tx(0,y,label,sz,color,size.x,true)

func frame(rect:Rect2,bg=GHOST,border=EDGE):
	draw_rect(rect,bg)
	draw_rect(rect,border,false,1.5)

func diamond(p:Vector2,r:float,c:Color):
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r,p+Vector2.DOWN*r,p+Vector2.LEFT*r]),c)

func btn(x,y,w,h,title,cmd,primary=false,on=true,sz=20):
	var rect=Rect2(x,y,w,h)
	var focus=rect.has_point(hovered) and on
	var fill=GOLD if primary else Color("26334a")
	var color=INK if primary else PAPER
	if not on:
		fill=Color("161d2b")
		color=EDGE
	if focus: fill=fill.lightened(.13)
	draw_rect(Rect2(x,y+3,w,h),Color("060914b0"))
	frame(rect,fill,GOLD if (primary or focus) and on else EDGE)
	if focus: diamond(Vector2(x+11,y+h/2),4,color)
	tx(x+4,y+h*.5,title,sz,color,w-8,true)
	if on: actions.append([rect,cmd])

func centered_button(y,title,cmd,primary=false,w=356):
	btn(cx-w/2,y,w,52,title,cmd,primary)

func window_box(title,w=920,h=596,can_back=true):
	var box=Rect2(cx-w*.5,cy-h*.5,w,h)
	draw_rect(box.grow(5),Color("090d18d5"))
	frame(box,PANE,Color("957c55"))
	var o=box.position
	diamond(o+Vector2(32,38),8,GOLD)
	tx(o.x+55,o.y+36,title,28,GOLD)
	draw_line(o+Vector2(25,73),o+Vector2(w-25,73),EDGE,1)
	if can_back: btn(o.x+w-115,o.y+14,92,43,"返回","back",false,true,18)
	return o

func bar(x,y,w,h,value,total,color,legend=""):
	frame(Rect2(x,y,w,h),INK,Color("44506a"))
	var extent=(w-4)*clampf(float(value)/maxf(1,total),0,1)
	if extent>0:
		draw_rect(Rect2(x+2,y+2,extent,h-4),color)
		draw_rect(Rect2(x+2,y+2,extent,2),color.lightened(.24))
	if legend!="":
		tx(x+1,y+h/2+1,legend,16,INK,w,true)
		tx(x,y+h/2,legend,16,Color.WHITE,w,true)

func map_xy(p):
	return Vector2(p.dot(pad.RIGHT),-p.dot(pad.FORWARD))

# Keep the two projections independent. The player and compass are dynamic.
var _charts=[{},{}]
const MARKERS={"shop":"商","forge":"锻","altar":"祭","angel":"翼","chest":"宝","portal":"门","loot":"物","letter":"信"}
const CORNERS=[Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]

const FIELD_TINT={
	"moss":Color("528b75"),"ash":Color("866368"),
	"heath":Color("a18857"),"ruin":Color("627995"),
	"high":Color("acb4ca"),"platform":Color("65d8c8")
}
const FIELD_LABEL={"moss":"苔原","ash":"灰烬地","heath":"荒草甸","ruin":"旧城遗址","high":"高地","platform":"跳台"}

# Share terrain vertices in exposed regions. Unseen neighbours never contribute
# to a corner's tint. Islands and the raised paths keep their physical outlines.
func _field_ground(rect,big):
	var projection=rect.grow(-18 if big else -9)
	if big:
		# Side rail for the compass and terrain key.
		projection.position.x+=132.
		projection.size.x-=132.
	elif not pad.mobile:
		projection.size.y-=18.
	var bounds=Rect2(map_xy(d.layout.spawn),Vector2.ZERO)
	for t in d.layout.tiles:
		var reach=Vector2.ONE*((t.size.x+t.size.y)*.353554)
		var pos=map_xy(t.pos)
		bounds=bounds.expand(pos+reach).expand(pos-reach)
	var zoom=minf(projection.size.x/bounds.size.x,projection.size.y/bounds.size.y)
	var origin=projection.get_center()-bounds.get_center()*zoom
	var mesh=ArrayMesh.new()
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var faces=PackedInt32Array()
	var shared={}
	var known_area=0.
	var total_area=0.
	var opened=d.objects.get("wall",{}).get("used",false)
	for t in d.layout.tiles:
		if not opened and t.kind in ["hidden","secret"]: continue
		var area=t.size.x*t.size.y
		total_area+=area
		if not d.seen.has(t.id): continue
		known_area+=area
		var tint=FIELD_TINT.get(t.get("biome","ruin"),FIELD_TINT.ruin)
		var blend=true
		match t.kind:
			"high","ramp","stairs":
				tint=FIELD_TINT.high
				blend=false
			"platform":
				tint=FIELD_TINT.platform
				blend=false
			"bridge":
				tint=Color("c6a67e")
				blend=false
		var half=Vector3(t.size.x*.5,0,t.size.y*.5)
		var quad=[]
		for signs in CORNERS:
			var vertex=t.pos+signs*half
			var at=points.size()
			if blend and shared.has(vertex):
				at=shared[vertex]
				colors[at]+=tint
			else:
				if blend: shared[vertex]=at
				points.append(origin+map_xy(vertex)*zoom)
				colors.append(tint)
			quad.append(at)
		for i in [0,1,2,0,2,3]: faces.append(quad[i])
	for index in colors.size():
		colors[index]/=colors[index].a
	if not points.is_empty():
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_INDEX]=faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return {"mesh":mesh,"origin":origin,"zoom":zoom,"explored":floori(known_area*100/maxf(total_area,1.))}

# A chest group can span several metres but usually projects to less than one
# label. Anchor its marker at the centre of the *visible* choices only.
func _chart_icons(origin,zoom,field):
	var icons=[]
	var groups={}
	for id in d.objects:
		var obj=d.objects[id]
		if not MARKERS.has(obj.kind) or not app.world.active(obj) or not app.world.visible_at(obj.pos): continue
		var p=origin+map_xy(obj.pos)*zoom
		var tint=GREEN if obj.kind in ["shop","forge","angel","portal"] else GOLD
		if field and obj.kind=="chest" and obj.has("group"):
			if groups.has(obj.group):
				var previous=groups[obj.group]
				previous[3]+=1
				previous[0]+=(p-previous[0])/previous[3]
				continue
			groups[obj.group]=[p,tint,obj.kind,1]
			icons.append(groups[obj.group])
		else: icons.append([p,tint,obj.kind])
	return icons

# Reserve the player and gate first. Nearby labels share an area in the
# vault, so try adjacent positions and keep a line to the actual location.
func _field_pin(point:Vector2,used:Array,area:Rect2):
	for delta in [Vector2.ZERO,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP,
			Vector2(1,-1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
		var pos=point+delta*28.
		if not area.has_point(pos): continue
		var clear=true
		for previous in used:
			if pos.distance_squared_to(previous)<26.*26.:
				clear=false
				break
		if clear:
			used.append(pos)
			return pos
	return point

func _field_key(rect,chart):
	var left=rect.position.x+25.
	var top=rect.position.y+146.
	draw_line(Vector2(left+113,rect.position.y+23),Vector2(left+113,rect.end.y-23),EDGE,1)
	for biome in FIELD_LABEL:
		draw_rect(Rect2(left,top-6,13,13),FIELD_TINT[biome])
		tx(left+24,top,FIELD_LABEL[biome],17,PAPER)
		top+=32.
	draw_line(Vector2(left,top-4),Vector2(left+91,top-4),EDGE,1)
	tx(left,top+23,"已探索",15,MUTED)
	tx(left,top+50,"%d%%"%chart.explored,23,PAPER)
	if not d.boss_dead:
		var delta=d.layout.boss-d.pos
		tx(left,top+89,"守门人",15,MUTED)
		tx(left,top+115,"%d 米"%roundi(Vector2(delta.x,delta.z).length()),21,GOLD)

func make_chart(rect,stamp):
	var mid=rect.get_center()
	var bounds=Rect2(map_xy(d.layout.spawn),Vector2.ZERO)
	for t in d.layout.tiles:
		var r=(t.size.x+t.size.y)*.354
		bounds=bounds.expand(map_xy(t.pos)+Vector2.ONE*r)
		bounds=bounds.expand(map_xy(t.pos)-Vector2.ONE*r)
	var zoom=minf((rect.size.x-24)/bounds.size.x,(rect.size.y-24)/bounds.size.y)
	var origin=mid-bounds.get_center()*zoom
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var faces=PackedInt32Array()
	for t in d.layout.tiles:
		if not d.seen.has(t.id): continue
		var v=Vector3(t.size.x/2,0,t.size.y/2)
		var at=points.size()
		var color=Color("576885") if "cell" in t else Color("8190a3")
		for signs in CORNERS:
			points.append(origin+map_xy(t.pos+signs*v)*zoom)
			colors.append(color)
		for i in [0,1,2,0,2,3]: faces.append(at+i)
	var mesh=ArrayMesh.new()
	if not points.is_empty():
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_INDEX]=faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return {"key":stamp,"mesh":mesh,"icons":_chart_icons(origin,zoom,false),"origin":origin,"zoom":zoom}

func map_draw(rect,big=false):
	frame(rect,Color("0a1020ee"),EDGE)
	var stamp=[d.run_id,d.floor,rect,d.seen.size(),d.objects.size(),d.revision,d.angel,d.boss_dead]
	var chart=_charts[int(big)]
	var field=d.layout.get("open_field",false)
	if field:
		var opened=d.objects.get("wall",{}).get("used",false)
		var surface=[d.run_id,d.floor,rect,d.seen.size(),opened,pad.mobile]
		if chart.get("surface")!=surface:
			chart=_field_ground(rect,big)
			chart.surface=surface
			_charts[int(big)]=chart
		if chart.get("key")!=stamp:
			chart.icons=_chart_icons(chart.origin,chart.zoom,true)
			chart.key=stamp
		if big: _field_key(rect,chart)
	elif chart.get("key")!=stamp:
		chart=make_chart(rect,stamp)
		_charts[int(big)]=chart
	var zoom=chart.zoom
	var origin=chart.origin
	if chart.mesh.get_surface_count(): draw_mesh(chart.mesh,null)
	var hero=origin+map_xy(d.pos)*zoom
	var b=origin+map_xy(d.layout.boss)*zoom
	var pins=[hero]
	if not d.boss_dead: pins.append(b)
	for icon in chart.icons:
		var p=icon[0]
		if big and icon[2]!="loot":
			if field:
				p=_field_pin(p,pins,rect.grow(-13))
				if p!=icon[0]:
					draw_line(icon[0],p,INK,3)
					draw_line(icon[0],p,icon[1],1)
			draw_circle(p,12,INK)
			tx(p.x-14,p.y,MARKERS[icon[2]],16,icon[1],28,true)
		elif field and icon[2]!="loot":
			diamond(p,4.5,INK)
			diamond(p,3.,icon[1])
		else: diamond(p,3 if big else 1.6,icon[1])
	if not d.boss_dead:
		diamond(b,13 if big else 6,Color("e34051"))
		diamond(b,5 if big else 2,PAPER)
	var u=map_xy(d.face)
	draw_circle(hero,7 if big else 4,INK)
	draw_circle(hero,5 if big else 3,Color.WHITE)
	draw_line(hero,hero+u*(16 if big else 8),Color.WHITE,2)
	if big:
		var p=rect.position+Vector2(77,65)
		for dir in [Vector3.RIGHT,Vector3.FORWARD]:
			var arrow=map_xy(dir)
			draw_line(p,p+arrow*36,GOLD,2)
			diamond(p+arrow*36,4,GOLD)
			var pt=p+arrow*58
			tx(pt.x-20,pt.y,"+X" if dir==Vector3.RIGHT else "−Z",15,GOLD,40,true)
	else: actions.append([rect,"map"])

func hint(a):
	return "" if pad.mobile else " "+pad.key_title(a)

func orb(pos,r,cmd,label,tint,info=""):
	draw_circle(pos,r,GHOST)
	draw_arc(pos,r-2,0,TAU,40,tint,3 if pad.active(cmd) else 1.5,true)
	if pad.active(cmd): draw_circle(pos,r-6,Color(tint,.35))
	tx(pos.x-r,pos.y-(9 if info!="" else 0),label,20,tint,2*r,true)
	if info!="": tx(pos.x-r,pos.y+15,info,15,PAPER,2*r,true)
	actions.append([Rect2(pos-Vector2.ONE*r,Vector2.ONE*2*r),cmd])

func movement_hud(x,end,y):
	var sprint=app.player.sprinting
	var cooldown=app.player.roll_cooldown
	var restored=1.-clampf(cooldown/app.player.ROLL_COOLDOWN,0.,1.)
	var tint=GREEN if cooldown<=0 else MUTED
	if pad.mobile:
		var moving=pad.fingers.values().has("move")
		var center=pad.origin if moving else Vector2(x+145,y-149)
		draw_circle(center,89,Color("131f346a"))
		draw_arc(center,89,0,TAU,60,GREEN if sprint else Color("bdcfe285"),3 if sprint else 2)
		draw_circle(center+pad.stick*70,34,Color(GREEN,.8) if sprint else Color("becde0aa"))
		if not moving:
			frame(Rect2(x+43,y-51,204,32))
			tx(x+43,y-35,"同向连推两次，推住奔跑",16,PAPER,204,true)
		orb(Vector2(end-94,y-111),71,"attack","攻击",GOLD)
		orb(Vector2(end-218,y-64),41,"jump","跳跃",PAPER)
		var roll=Vector2(end-213,y-151)
		orb(roll,41,"roll","翻滚",tint)
		if cooldown>0: draw_arc(roll,39,-PI*.5,TAU*restored-PI*.5,48,GREEN,3,true)
		orb(Vector2(end-80,y-234),48,"ult","战神",GOLD if d.energy==100 else MUTED,str(d.energy)+"%")
	else:
		frame(Rect2(x,y-118,303,99))
		tx(x+4,y-98,"攻击"+hint("attack"),18,PAPER,97,true)
		tx(x+103,y-98,"跳跃"+hint("jump"),18,PAPER,97,true)
		tx(x+202,y-98,"翻滚"+hint("roll"),18,tint,97,true)
		if cooldown>0:
			draw_rect(Rect2(x+215,y-83,71,3),EDGE)
			draw_rect(Rect2(x+215,y-83,71*restored,3),GREEN)
		tx(x+4,y-68,"战神降临"+hint("ult")+"      互动"+hint("use"),16,GOLD,295,true)
		tx(x+4,y-40,"奔跑中" if sprint else "双击同一方向键并按住可奔跑",16,GREEN if sprint else MUTED,295,true)

func play_hud():
	var x=margin
	var end=size.x-x
	var y=size.y
	if app.danger>0: draw_rect(Rect2(Vector2.ZERO,size),Color(.9,.13,.1,app.danger*.31))
	var stats=run.stats()
	frame(Rect2(x,20,303,99))
	draw_texture_rect(CREST,Rect2(x+9,27,61,61),false)
	tx(x+2,100,"Lv. %d"%d.level,17,GOLD,75,true)
	bar(x+78,30,213,23,d.hp,stats.hp,Color("c6424e"),"生命   %d / %d"%[ceil(d.hp),stats.hp])
	bar(x+78,59,213,22,d.mp,stats.mp,Color("286cb4"),"魔法   %d / %d"%[d.mp,stats.mp])
	bar(x+78,87,213,21,d.energy,100,Color("c58029"),"战神   %d / 100"%d.energy if d.ult<=0 else "降临   %.1f 秒"%d.ult)
	if d.locked:
		var boss=app.combat.boss
		frame(Rect2(cx-228,20,456,74))
		center_line(42,"王城守门人    ·    阶段 %d"%boss.phase,20,GOLD)
		bar(cx-212,61,424,19,boss.hp,boss.max_hp,Color("aa3349"),"%d / %d"%[ceil(boss.hp),boss.max_hp])
	map_draw(Rect2(end-165,20,165,153))
	frame(Rect2(end-165,173,165,36))
	tx(end-165,191,"地下一层  ·  %d 金"%d.gold,16,GOLD,165,true)
	btn(end-268,20,91,45,"暂停"+hint("pause"),"pause",false,true,16)
	btn(end-268,73,91,45,"背包"+hint("bag"),"bag",false,true,16)
	btn(end-268,126,91,45,"属性"+hint("stats"),"stats",false,true,16)
	if not pad.mobile: tx(end-164,153,"地图"+hint("map"),14,MUTED,163,true)
	if app.current!="" and d.objects.has(app.current):
		var ob=d.objects[app.current]
		var label=app.OBJECTS[ob.kind] if ob.kind!="loot" else run.name_of(ob.item)
		if app.can_pick_up_current(): label="拾取 "+label
		elif app.nearby.size()>1: label="附近物品 × %d"%app.nearby.size()
		elif ob.kind=="loot": label="背包已满 · 查看"
		var px=end-264 if pad.mobile else cx-128
		btn(px,y-339 if pad.mobile else y-195,256,54,label+hint("use"),"use",true)
	var level="经验   %d / %d"%[d.xp,run.need_xp()]
	bar(cx-250,y-38,500,19,d.xp,run.need_xp(),Color("438f77"),level)
	movement_hud(x,end,y)
	for i in 3:
		var key="s"+str(i+1)
		var title="未学习"
		var cd=""
		if i<d.skills.size():
			var s=d.skills[i]
			title=run.SKILLS[s.id].title
			cd="%.1f 秒"%s.cd if s.cd>0 else "Lv.%d"%s.level
		if pad.mobile: orb(Vector2(end-[340,311,213][i],y-[100,195,238][i]),43,key,title,GREEN if cd!="" else MUTED,cd)
		else:
			var left=cx-249+i*125
			frame(Rect2(left,y-118,118,61))
			tx(left,y-98,title,18,GREEN if cd!="" else MUTED,118,true)
			tx(left,y-72,pad.key_title(key)+"   "+cd,15,PAPER,118,true)
	if not pad.mobile:
		btn(cx+126,y-118,118,61,"战神"+hint("ult"),"ult",d.energy==100,d.energy==100,17)
	for i in 2:
		var key=["hp","mp"][i]
		var pt=Vector2(x+74+i*99,181) if pad.mobile else Vector2(end-198+i*106,y-76)
		orb(pt,40,key,["生命","魔法"][i],RED if i==0 else Color("71bfff"),"×%d"%run.potion_count(key)+("" if pad.mobile else "  ["+pad.key_title(key)+"]"))
