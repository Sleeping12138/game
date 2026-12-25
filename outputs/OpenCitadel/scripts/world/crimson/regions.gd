extends RefCounted
## Both the HUD and the colour field are driven by the saved anchors. One
## district can have several seeds, e.g. both shores of the ferry route.
const D=preload("res://scripts/world/crimson/districts.gd")
const Plan=preload("res://scripts/world/crimson/plan.gd")
const Secrets=preload("res://scripts/world/crimson/secrets.gd")
const X=D.RIGHT
const Z=D.NEAR
const U=Vector3.UP
const NAMES=["泣血神树","血河古渡","彼岸花海","赤枫幽林","百鬼集市","铸钟工坊","血瀑深潭","月下钟楼"]
const WASH=["b75570","598ca7","f23b6b","cb5936","f19a61","ea6725","37afb6","9176ba"]
const AREA=[0,0,1,6,2,3,4,5,1,7,3,7,5,1,2]
var centers:PackedVector2Array
var ink:=PackedColorArray()
var landmarks:=[]
var garden

static func _xz(p:Vector3)->Vector2:
	return Vector2(p.x,p.z)

static func _seeds(s:Dictionary,heart:Vector3)->PackedVector2Array:
	return PackedVector2Array([Vector2.ZERO,Plan.TREE,Vector2(9.,0),Plan.POOL,
		_xz(s.cache_a),_xz(s.master),_xz(s.shop),_xz(s.forge),_xz(s.cache_c),_xz(heart),
		Plan.local(-26.,11.),_xz(s.cache_b),Plan.local(55.,-26.),Plan.local(-16.,-55.),
		_xz(s.get("altar",heart.lerp(s.cache_a,.6)))])

static func title(d:Dictionary)->String:
	var s:={}
	for id in D.ORDER:
		if d.get("objects",{}).has(id):s[id]=d.objects[id].pos
	if s.size()<6 or not d.has("pos"):return "血泣神庭"
	var dots:=_seeds(s,d.layout.boss)
	var pos:=_xz(d.pos)
	var dist:=INF
	var zone:=0
	for i in dots.size():
		var gap:=pos.distance_squared_to(dots[i])
		if gap<dist:
			dist=gap
			zone=AREA[i]
	return NAMES[zone]

func _init(districts,layout:Dictionary):
	garden=districts
	var s:Dictionary=garden.sites
	if s.size()<6:return
	var heart:Vector3=layout.boss
	centers=_seeds(s,heart)
	for name in WASH:ink.append(Color(name))
	for side:float in [-1.,1.]:
		_mark("parasol",s.shop+X*side*4.41-Z*2.123,1.03+side*.102,.32*side)
		_mark("lycoris",s.cache_a+X*side*2.76-Z*1.921,1.3+side*.18)
		_mark("lycoris",s.cache_a+X*side*4.72+Z*3.55,.754)
		_mark("paper_line",s.master+X*side*4.781-Z*2.32,.94,-side*.87)
		_mark("hull",s.cache_c+X*side*5.21-Z*3.56,.957,-side*.726)
	_mark("bronze",s.forge+X*4.07-Z*4.23,1.12,-.446)
	_mark("tide",Vector3(-1.41,0,-16.81),.963,-.24,true)
	_mark("bridal",heart-X*6.11-Z*4.412,1.242,.377)
	_mark("moon",heart-Z*4.56+X*4.56,.885)
	_mark("hull",Vector3(12.517,0,6.216),.831,-.643)
	# Echoes off the main axis, no solid bodies over the seeded routes.
	for i in 11:
		var a:=TAU*i/11.
		var p:Vector3=s.cache_a+(X*cos(a)+Z*sin(a))*(8.65+sin(11.73*i))
		_mark("lycoris",p,.46+.222*absf(sin(i*7.6)),a)
	_mark("paper_line",s.master+Z*9.39-X*4.9,.819,.762)
	# Reuse regional silhouettes on the new roads. Leave the trail and
	# the encounter's centre unobstructed, even at a fork in the path.
	var road:PackedVector2Array=layout.get("outer_road",PackedVector2Array())
	if not road.is_empty():
		for turn in ROAD_MARKS:
			var p:=road[turn]
			var away:=p.normalized()
			var at:=p-away*4.7+away.orthogonal()*2.75
			_mark(ROAD_MARKS[turn],Vector3(at.x,0,at.y),.91,.23 if turn%2 else -.37)

const ROAD_MARKS={0:"bronze",2:"paper_line",5:"hull",7:"parasol",8:"hull",10:"parasol",
	12:"lycoris",14:"lycoris",16:"paper_line",18:"hull",19:"bronze"}

func _mark(key:String,guess:Vector3,scale:float,angle:=0.,wet:=false):
	var p:=Secrets.spot(garden,guess,wet)
	if not p.is_finite():return
	var t:Dictionary=garden.sections[Plan.parcel(p)]
	if key=="moon":p.y=guess.y-.58
	garden.tiles[t.id].ornaments.append([key,p,scale,D.YAW+angle])
	landmarks.append([key,p,scale])

func bake(rock:ShaderMaterial):
	if centers.is_empty():return
	var image:=Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGBA8)
	for t in garden.tiles.values():
		for z in 8:
			for x in 8:
				var p:=Vector2(t.pos.x+x-3.5,t.pos.z+z-3.5)
				var first:=INF
				var next:=INF
				var a:=0
				var b:=0
				for j in centers.size():
					var gap:=centers[j].distance_squared_to(p)
					if gap<first:
						next=first
						b=a
						first=gap
						a=AREA[j]
					elif gap<next:
						next=gap
						b=AREA[j]
				var col:=ink[b].lerp(ink[a],.5+.5*smoothstep(0.,10.,sqrt(next)-sqrt(first)))
				col.a=.46+.54*smoothstep(2.,11.,p.length())
				image.set_pixel(floori(p.x)+Plan.HALF,floori(p.y)+Plan.HALF,col)
	rock.set_shader_parameter("wash",ImageTexture.create_from_image(image))
	for mark in landmarks:
		var light:=Color(.43,.162,.038,0.)
		match mark[0]:
			"lycoris":light=Color(.29,.014,.072,0)
			"tide","hull":light=Color(.029,.283,.342,0.)
			"bronze":light=Color(.97,.217,.04,0.)
			"bridal":light=Color(.632,.068,.04,0.)
			"parasol":pass
			_:continue
		garden._stamp(mark[1],3.46*mark[2],light)
	rock.set_shader_parameter("lamplight",ImageTexture.create_from_image(garden.atlas))
