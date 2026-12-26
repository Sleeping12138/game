extends RefCounted
## Supplemental relief is derived on demand from the existing 8 m tile.
## All placement uses local, deterministic seeds. No new gameplay records.
const Plan=preload("plan.gd")
const Relics=preload("relics.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const ROOM=Relics.ROOM
const STEP=[-10,1,10,-1]
const EDGE=[-Z,X,Z,-X]
const SMALL=["fern","caplets","shards","gravel","scree"]
var grid:={}
var heart:=Vector3.INF
var grove:=Vector3.INF
var lode:=Vector3.INF
var mine:=Vector3.INF
var sink:=Vector3.INF
var pockets:=[]
var walk:={}
var tracks:=[]
var streams:=[]
var done:={}
var salt:=0

func register(layout:Dictionary):
	heart=layout.get("boss",Vector3.INF)
	salt=layout.terrain.world_seed
	var regions:Dictionary=layout.get("regions",{})
	for key in ["grove","mine","lode","sink"]:
		if regions.has(key):
			var p:Vector2=regions[key].center
			set(key,Vector3(p.x,0,p.y))
	for t in layout.tiles:
		grid[t.cell]=t
		for fall in t.falls:streams.append(Vector2(fall.at.x,fall.at.z))
		for w in t.get("works",[]):
			if w.kind=="rail":tracks.append(w)
	for item in layout.get("hollows",[]):pockets.append(item)

func at_fall(place:Vector3)->bool:
	var p:=Vector2(place.x,place.z)
	for at in streams:
		if p.distance_squared_to(at)<3.18:return true
	return false

func _height(v:Vector3)->float:
	var tile=grid.get(Plan.parcel(v))
	if not tile:return -INF
	var index:=floori(v.x-tile.pos.x)+5+(floori(v.z-tile.pos.z)+5)*10
	return -INF if tile.rock[index] else tile.ground[index]

func _plant(kit,name:String,at:Vector3,rot:float,scale:float,stretch:=1.):
	kit.add(name,at,Basis(U,rot).scaled_local(Vector3(scale,scale*stretch,scale)),minf(.81,scale*.57))

func _fringe(kit,at:Vector3,s:float,style:String,k:int):
	var n:=10 if style in ["amethyst","canopy","spire"] else 6
	for j in n:
		var yaw:=1.69*k+2.39996*j
		var radial:=(.74+.68*absf(cos(1.4*j)))*s
		var b:=at+Vector3(cos(yaw),0,sin(yaw))*radial
		b.y=_height(b)
		if b.y<0. or _protected(b):continue
		if not is_finite(b.y) or absf(at.y-b.y)>.39:continue
		var species:String
		match style:
			"canopy","mushroom":species=["caplets","fern","fern","scree"][j%4]
			"spire":species=["scree","fern","caplets","tube"][j%4]
			"crystal","amethyst":species=["shards","scree","fern","gravel"][j%4]
			_:species="fern"
		_plant(kit,species,b,yaw,(.69+.56*sin(j*3.81+k)**2)*minf(s,1.27))

func landmarks(kit):
	for room in pockets:
		var dir:Vector3=room.axis
		var axis:=Basis(U,atan2(dir.x,dir.z))
		for s in [-1.,1.]:
			for j in [0,1,2]:
				var loc:Vector3=room.mouth+axis*Vector3(s*(1.35 if not j else 2.72),0.,j*3.49)
				var v:bool=room.kind=="veil"
				_plant(kit,"coral" if v else "shards",loc-dir*.54,axis.get_euler().y,.83)
				_plant(kit,"caplets" if v else "gravel",loc-dir*.35-axis.x*s*.34,3.29*j,.94)
				if j==2:
					_plant(kit,"amethyst" if not v else "crystal",loc+dir*1.47,1.6,.52)
			if room.kind=="shaft":
				_plant(kit,"cache",room.prize+axis*Vector3(1.83*s,0,1.77),2.3,.63)
	# Heart chamber. New large stone is beyond the encounter disc.
	# The shader retracts it on reverse shots. Nothing is placed over the seal.
	if not heart.is_finite():return
	var anchor:=heart-ROOM.z*(preload("res://scripts/world/boss_arena.gd").AZURE+1.62)
	anchor.y=_height(anchor)
	if not is_finite(anchor.y):anchor.y=heart.y-.2
	kit.add("crown",anchor,ROOM.scaled_local(Vector3(1.,.78,1.)),1.7,0.,"",true)
	for side in [-1.,1.]:
		for i in 6:
			var ray:=ROOM*Vector3(sin(.19+i*.211)*side,0,-cos(.19+i*.211))
			var at:=heart+ray*(preload("res://scripts/world/boss_arena.gd").AZURE+2.37+.75*cos(i*1.13))
			at.y=_height(at)
			if not is_finite(at.y):continue
			if at.y<-.2:continue
			_plant(kit,"ledge",at,side*i*.91,1.48,1.04+cos(i*.68))
			_plant(kit,"shards",at-ray*.41,side*i*.29,1.42)
	# Two discontinuous rows of dark, fallen supports flank the original mine.
	if mine.is_finite():
		for j in 17:
			var at:=mine+ROOM*Vector3(-8.+j,.0,-8.-cos(j*.7))
			at.y=_height(at)
			if not is_finite(at.y) or at.y<0.:continue
			_plant(kit,"gravel",at,j,1.31)
			if j%4==1:_plant(kit,"scree",at,j,1.03)

func _protected(at:Vector3)->bool:
	if at.distance_squared_to(heart)<(preload("res://scripts/world/boss_arena.gd").AZURE+1.)**2:return true
	for item in tracks:
		var v:Vector3=at-item.pos
		if absf(v.dot(item.axis))<9.5 and absf(v.dot(item.axis.cross(U)))<1.36:return true
	return false

func _banks(kit,t:Dictionary):
	for a in t.decor:
		if a.kind in ["crystal","amethyst","mushroom","canopy","spire"] and a.scale>.54:
			_fringe(kit,a.pos,a.scale,a.kind,int(a.seed%79))
	var forest:bool=t.pos.distance_squared_to(grove)<450.
	var seam:bool=t.pos.distance_squared_to(lode)<417.
	var dark:bool=t.pos.distance_squared_to(sink)<470.
	var pit:bool=t.pos.distance_squared_to(mine)<470.
	var entry:bool=t.pos.length_squared()<500.
	for z in 8:
		for x in 8:
			var n:=11+z*10+x
			if t.rock[n]:continue
			var p:Vector3=t.pos+Vector3(x-3.5,t.ground[n],z-3.5)
			var k:=absi(hash(Vector3i(floori(p.x),salt,floori(p.z))))
			var angle:=(k%677)*.00928
			var roll:=float((k>>7)%101)*.01
			var size:=.57+float((k>>15)%61)*.01
			var hit:=-1
			var shore:=-1
			var lip:=-1
			for j in 4:
				var i:int=n+STEP[j]
				if t.rock[i]:hit=j
				elif (t.depth[i]>0.)!=(t.depth[n]>0.):shore=j
				elif t.ground[i]>t.ground[n]+.16:lip=j
			if t.depth[n]>0.:
				# The original height and water plane remain the only swim references.
				if p.y< -1.65:continue
				if shore>=0 and roll<.51:
					var b:Vector3=p+EDGE[shore]*.31
					_plant(kit,"scree",b,angle,.61*size,.75)
				elif roll<.15:_plant(kit,"scree",p,angle,size*1.22,.83)
				continue
			if _protected(p) or p.length_squared()<10.:continue
			if hit>=0:
				var axis:Vector3=EDGE[hit]
				if roll<.58 and not at_fall(p):
					_plant(kit,"ledge",p+axis*.49,atan2(-axis.x,-axis.z),.85+size*.31,1.+.48*sin(k))
				if k%3!=2:
					_plant(kit,"shards" if seam else "fern",p+axis*.11,angle,size)
				continue
			if shore>=0:
				var b:Vector3=p+EDGE[shore]*.239
				if roll<.59:_plant(kit,"scree",b,angle,size*.92,.72)
				if k%3==1 or entry and roll<.56:
					_plant(kit,"fern" if k%5 else "coral",p,angle,size*1.04)
					if k%2==1:_plant(kit,"caplets",p-EDGE[shore]*.28,angle,.61*size)
				elif k%5==1:_plant(kit,"tube",p,angle,.54)
				continue
			# Leave central paths and sight lines exposed. Dress the uphill cut
			# and only a fraction of the level ground.
			var edge:=lip>=0
			var chance:=.14 if forest else .052
			if entry and absf(p.dot(ROOM.x))<5.:chance=.009
			if pit and p.distance_squared_to(mine)<68.:chance=.012
			if roll>chance+(.272 if edge else .0):continue
			var grow:=Vector3.ZERO if lip<0 else Vector3(EDGE[lip])*.257
			if edge and roll<.159:
				_plant(kit,"gravel" if pit else "scree",p+grow,angle,.72+size*.37,.62)
			var name:String
			if forest:name=["fern","caplets","fern","scree"][k%4]
			elif dark:name=["fern","scree","caplets"][k%3]
			elif pit:name="gravel"
			elif seam:name="shards" if k%3 else "gravel"
			else:name="scree" if k%4==0 else "fern"
			_plant(kit,name,p+grow,angle,size*(.97 if edge else .64),.74)

func stream(kit,at:Vector3):
	var cell:=Plan.parcel(at)
	if done.has(cell):return
	done[cell]=true
	for z in range(-3,4):
		for x in range(-3,4):
			var q:=cell+Vector2i(x,z)
			if walk.has(q) or not grid.has(q):continue
			walk[q]=true
			_banks(kit,grid[q])
