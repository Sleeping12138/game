extends Control
const Forest=preload("res://scripts/ui/forest.gd")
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
var skill_bar=preload("res://scripts/ui/skill_bar.gd").new()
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

func map_xy(p):
	return Vector2(p.dot(pad.RIGHT),-p.dot(pad.FORWARD))

# Keep the two projections independent. The player and compass are dynamic.
var _charts=[{},{}]
const MARKERS={"shop":"商","forge":"锻","altar":"祭","angel":"翼","chest":"宝","loot":"物","letter":"信"}
const CORNERS=[Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)]

const FIELD_TINT={
	"moss":Color("528b75"),"ash":Color("866368"),
	"heath":Color("a18857"),"ruin":Color("627995"),
	"high":Color("acb4ca"),"platform":Color("65d8c8"),
	"water":Color("2789c4"),"bridge":Color("e3b372")
}
const FIELD_LABEL={"moss":"苔原","ash":"灰烬地","heath":"荒草甸","ruin":"旧城遗址","high":"高地","platform":"跳台","water":"水域","bridge":"木桥"}

# Both chart sizes project the same XZ mesh. During a run, fog only lifts:
# append newly exposed parcels rather than rescanning every previous shoreline.
const WATER_BANDS=[Color("5acbd7"),FIELD_TINT.water,Color("195698")]
const HEIGHT_CORNERS=[0,8,80,72]
const QUAD=[0,1,2,0,2,3]
var _terrain

class Survey:
	var key
	var seen:Dictionary
	var drawn={}
	var corners={}
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var faces=PackedInt32Array()
	var mesh=ArrayMesh.new()
	var water_map=false
	var explored=0
	var bounds=Rect2()
	var opened=false

	func _init(id,visible,extent):
		key=id
		seen=visible
		bounds=extent

	# Running average of the visible parcels sharing this corner only.
	func corner(at:Vector2,color:Color,blend:bool) -> int:
		if blend and corners.has(at):
			var stored:Vector2i=corners[at]
			stored.y+=1
			colors[stored.x]=colors[stored.x].lerp(color,1./stored.y)
			corners[at]=stored
			return stored.x
		var index=points.size()
		if blend: corners[at]=Vector2i(index,1)
		points.append(at)
		colors.append(color)
		return index

	func strip(r:Rect2,tint:Color):
		var at=points.size()
		points.append(r.position)
		points.append(Vector2(r.end.x,r.position.y))
		points.append(r.end)
		points.append(Vector2(r.position.x,r.end.y))
		for i in 4: colors.append(tint)
		for i in QUAD: faces.append(at+i)

	func rebuild():
		mesh=ArrayMesh.new()
		if points.is_empty(): return
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_COLOR]=colors
		data[Mesh.ARRAY_INDEX]=faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

# Coalesce equal depth classes into strips. Do not sample the outer halo:
# it contains terrain belonging to parcels that may still be hidden.
func _field_details(t:Dictionary,extent:Rect2):
	if t.has("depth") and t.kind!="bridge":
		var depths:PackedFloat32Array=t.depth
		for row in 8:
			var start=0
			var band=-1
			for x in 9:
				var depth=depths[(row+1)*10+x+1] if x<8 else 0.
				var next=-1 if depth<=0. else (0 if depth<.16 else 1 if depth<.46 else 2)
				if next==band: continue
				if band>=0:
					var r=Rect2(extent.position+Vector2(start,row),Vector2(x-start,1))
					_terrain.strip(r,WATER_BANDS[band])
				band=next
				start=x
	if t.has("deck"):
		var deck=extent.intersection(t.deck)
		if deck.has_area(): _terrain.strip(deck,FIELD_TINT.bridge)

func _relief(base:Color,height:float) -> Color:
	if height>5.:
		return base.lightened(.30).lerp(Color("c8d9e4"),smoothstep(5.,65.,height)*.85)
	var amount=clampf(.085*height-.075,-.17,.3)
	return base.lightened(amount) if amount>0 else base.darkened(-amount)

func _field_parcel(t:Dictionary):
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
			tint=FIELD_TINT.bridge
			blend=false
	var half=Vector3(t.size.x*.5,0,t.size.y*.5)
	var quad=[]
	var relief=blend and t.has("heights")
	for k in CORNERS.size():
		var vertex=t.pos+CORNERS[k]*half
		var color=_relief(tint,t.heights[HEIGHT_CORNERS[k]]) if relief else tint
		quad.append(_terrain.corner(Vector2(vertex.x,vertex.z),color,blend))
	var center=Vector2(t.pos.x,t.pos.z)
	if relief:
		var middle=_terrain.corner(center,_relief(tint,t.heights[40]),false)
		for k in 4:
			_terrain.faces.append(quad[k])
			_terrain.faces.append(quad[(k+1)%4])
			_terrain.faces.append(middle)
	else:
		for i in QUAD: _terrain.faces.append(quad[i])
	if t.has("depth") or t.has("deck"):
		_terrain.water_map=true
		_field_details(t,Rect2(center-t.size*.5,t.size))

func _survey():
	var opened=d.objects.get("wall",{}).get("used",false)
	var key=[d.run_id,d.floor]
	var changed=not _terrain or _terrain.key!=key or not is_same(_terrain.seen,d.seen)
	if changed or _terrain.drawn.size()>d.seen.size() or (_terrain.opened and not opened):
		var bounds=Rect2(map_xy(d.layout.spawn),Vector2.ZERO)
		for t in d.layout.tiles:
			var reach=Vector2.ONE*((t.size.x+t.size.y)*.353554)
			var pos=map_xy(t.pos)
			bounds=bounds.expand(pos+reach).expand(pos-reach)
		_terrain=Survey.new(key,d.seen,bounds)
	elif _terrain.drawn.size()==d.seen.size() and _terrain.opened==opened:
		return
	_terrain.opened=opened
	var known_area=0.
	var total_area=0.
	for t in d.layout.tiles:
		if not opened and t.kind in ["hidden","secret"]: continue
		var area=t.size.x*t.size.y
		total_area+=area
		if not d.seen.has(t.id): continue
		known_area+=area
		if not _terrain.drawn.has(t.id):
			_field_parcel(t)
			_terrain.drawn[t.id]=true
	_terrain.explored=floori(known_area*100/maxf(total_area,1.))
	_terrain.rebuild()

func _field_ground(rect,big):
	_survey()
	var projection=rect.grow(-18 if big else -9)
	if big:
		projection.position.x+=132.
		projection.size.x-=132.
	elif not pad.mobile:
		projection.size.y-=18.
	var bounds:Rect2=_terrain.bounds
	var zoom=minf(projection.size.x/bounds.size.x,projection.size.y/bounds.size.y)
	var origin=projection.get_center()-bounds.get_center()*zoom
	var projection_xz=Transform2D(map_xy(Vector3.RIGHT)*zoom,map_xy(Vector3.BACK)*zoom,origin)
	return {"mesh":_terrain.mesh,"projection":projection_xz,"origin":origin,"zoom":zoom,
		"water_map":_terrain.water_map,"explored":_terrain.explored,"seen":d.seen}

# A chest group can span several metres but usually projects to less than one
# label. Anchor its marker at the centre of the *visible* choices only.
func _chart_icons(origin,zoom,field):
	var icons=[]
	var groups={}
	for id in d.objects:
		var obj=d.objects[id]
		if not MARKERS.has(obj.kind) or not app.world.active(obj) or not app.world.visible_at(obj.pos): continue
		var p=origin+map_xy(obj.pos)*zoom
		var tint=GREEN if obj.kind in ["shop","forge","angel"] else GOLD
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
		if not chart.water_map and biome in ["water","bridge"]: continue
		draw_rect(Rect2(left,top-6,13,13),FIELD_TINT[biome])
		tx(left+24,top,FIELD_LABEL[biome],17,PAPER)
		top+=24. if chart.water_map else 32.
	draw_line(Vector2(left,top-4),Vector2(left+91,top-4),EDGE,1)
	tx(left,top+23,"已探索",15,MUTED)
	tx(left,top+50,"%d%%"%chart.explored,23,PAPER)
	var delta=Forest.destination(d)-d.pos
	Forest.marker(self,Vector2(left+10,top+88),false)
	tx(left+27,top+89,"传送门" if d.boss_dead else "鹿神祭场",15,MUTED)
	tx(left,top+115,"%d 米"%roundi(Vector2(delta.x,delta.z).length()),21,GREEN if d.boss_dead else RED)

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
	var stamp=[d.run_id,d.floor,rect,d.seen.size(),d.objects.size(),d.revision,d.angel]
	var chart=_charts[int(big)]
	var field=d.layout.get("open_field",false)
	if field:
		var opened=d.objects.get("wall",{}).get("used",false)
		var surface=[d.run_id,d.floor,rect,d.seen.size(),opened,pad.mobile]
		if chart.get("surface")!=surface or not is_same(chart.get("seen"),d.seen):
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
	if chart.mesh.get_surface_count(): draw_mesh(chart.mesh,null,chart.get("projection",Transform2D.IDENTITY))
	var hero=origin+map_xy(d.pos)*zoom
	var pins=[hero]
	# The altar and then the open portal remain visible through the fog.
	var target=origin+map_xy(Forest.destination(d))*zoom
	var goal=target
	if big:
		goal=_field_pin(target,pins,rect.grow(-14))
	elif target.distance_to(hero)<14.:
		var toward=hero.direction_to(target)
		goal=hero+toward*16.
		if toward.is_zero_approx() or not rect.grow(-9.).has_point(goal):
			goal=hero+hero.direction_to(rect.get_center())*16. if hero!=rect.get_center() else hero+Vector2.UP*16.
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
	if goal!=target: draw_line(goal,target,GREEN if d.boss_dead else RED,2,true)
	Forest.marker(self,goal,big)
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
	if cmd!="": actions.append([Rect2(pos-Vector2.ONE*r,Vector2.ONE*2*r),cmd])

func movement_hud(x,end,y):
	var wet=app.player.in_water()
	var sprint=app.player.sprinting
	var cooldown=app.player.roll_cooldown
	var restored=1.-clampf(cooldown/app.player.ROLL_COOLDOWN,0.,1.)
	var tint=GREEN if not wet and cooldown<=0 else MUTED
	if pad.mobile:
		var moving=pad.fingers.values().has("move")
		var center=pad.origin if moving else Vector2(x+145,y-149)
		draw_circle(center,89,Color("131f346a"))
		draw_arc(center,89,0,TAU,60,GREEN if sprint else Color("bdcfe285"),3 if sprint else 2)
		draw_circle(center+pad.stick*70,34,Color(GREEN,.8) if sprint else Color("becde0aa"))
		if not moving:
			frame(Rect2(x+43,y-51,204,32))
			tx(x+43,y-35,"水中不可奔跑或翻滚" if wet else "同向连推两次，推住奔跑",16,PAPER,204,true)
		orb(Vector2(end-94,y-111),71,"attack","攻击",GOLD)
		orb(Vector2(end-218,y-64),41,"jump","跳跃",PAPER)
		var roll=Vector2(end-213,y-151)
		orb(roll,41,"" if wet else "roll","翻滚",tint)
		if not wet and cooldown>0: draw_arc(roll,39,-PI*.5,TAU*restored-PI*.5,48,GREEN,3,true)
	else:
		# Keep the movement reminders clear of the wider bottom bar.
		var w=177.
		frame(Rect2(x,y-113,w,95),Color("0b101bce"),Color("716247"))
		tx(x+2,y-92,"攻击"+hint("attack")+"    跳跃"+hint("jump"),16,PAPER,w-4,true)
		tx(x+2,y-64,"翻滚"+hint("roll")+"    互动"+hint("use"),16,tint,w-4,true)
		if not wet and cooldown>0:
			draw_rect(Rect2(x+21,y-51,54,2),EDGE)
			draw_rect(Rect2(x+21,y-51,54*restored,2),GREEN)
		var tip="奔跑中" if sprint else "同向双击并按住奔跑"
		tx(x+2,y-36,"水中不可奔跑或翻滚" if wet else tip,15,GREEN if sprint else MUTED,w-4,true)

func play_hud():
	var x=margin
	var end=size.x-x
	var y=size.y
	if app.danger>0: draw_rect(Rect2(Vector2.ZERO,size),Color(.9,.13,.1,app.danger*.31))
	Forest.compass(self)
	Forest.effects(self)
	if d.locked and d.enemies.has("morgas"): Forest.boss(self,d.enemies.morgas)
	map_draw(Rect2(end-165,20,165,153))
	frame(Rect2(end-165,173,165,36))
	tx(end-165,191,"地下一层  ·  %d 金"%d.gold,16,GOLD,165,true)
	btn(end-268,20,91,45,"暂停"+hint("pause"),"pause",false,true,16)
	var portrait=Rect2(end-268,73,91,100)
	frame(portrait,GHOST,GOLD if portrait.has_point(hovered) else EDGE)
	draw_texture_rect(CREST,Rect2(end-255,78,65,65),false)
	tx(portrait.position.x,154,"属性"+hint("stats"),16,PAPER,91,true)
	actions.append([portrait,"stats"])
	if not pad.mobile: tx(end-164,153,"地图"+hint("map"),14,MUTED,163,true)
	if app.current!="" and d.objects.has(app.current):
		var ob=d.objects[app.current]
		var label=app.OBJECTS[ob.kind] if ob.kind!="loot" else run.name_of(ob.item)
		if app.can_pick_up_current(): label="拾取 "+label
		elif app.nearby.size()>1: label="附近物品 × %d"%app.nearby.size()
		elif ob.kind=="loot": label="背包已满 · 查看"
		var px=end-264 if pad.mobile else cx-128
		btn(px,y-273 if pad.mobile else y-218,256,54,label+hint("use"),"use",true)
	movement_hud(x,end,y)
	skill_bar.draw(self)
