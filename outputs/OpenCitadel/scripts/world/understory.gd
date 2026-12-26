extends RefCounted
## Visual ground cover only. Keep clearance masks off saved tiles and use a
## parcel-local RNG so streaming in a different order never moves the plants.
const Garden=preload("res://scripts/world/statue_garden.gd")
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const Flora=preload("res://scripts/world/woodland.gdshader")
const Dust=preload("res://scripts/world/dust.gdshader")
var moon
var green=ShaderMaterial.new()
var lamps=ShaderMaterial.new()
var verts:PackedVector3Array
var norms:PackedVector3Array
var inks:PackedColorArray
var uv:PackedVector2Array
var rr=RandomNumberGenerator.new()
var motes=[]
var protected={}
var ring={}
var route={}
var quiet={}
var pavers={}
var fallen={}
var pockets={}
var ash=false
var ruin=false
var tree_points=[]
var t
var b
var colors={}
var meadows:Dictionary={}
var gardens:Dictionary={}

func compose(layout:Dictionary) -> void:
	var woods={}
	var available={}
	var clear={}
	for tile:Dictionary in layout.tiles:
		if tile.kind!="field" or not tile.has("surface"): continue
		for pt:Vector3 in tile.get("forest",[]):
			var p:Vector3=tile.pos+pt
			woods[Vector2i(floori(p.x),floori(p.z))]=true
		if tile.has("block"):
			var p:Vector3=tile.pos+tile.block
			woods[Vector2i(floori(p.x),floori(p.z))]=true
		# Pavers use ruin cells. Fallen logs are wholly inside their ash
		# parcel (centres 1..6 and neighbours at most one cell away).
		if tile.biome!="ruin" and not _log_site(tile):continue
		var origin:=Vector2i(int(tile.pos.x)-4,int(tile.pos.z)-4)
		var depth=tile.depth
		var trail=tile.trail
		for z in 8:
			for x in 8:
				var cell:=origin+Vector2i(x,z)
				var i=(z+1)*10+x+1
				if depth[i]>0. or trail[i]>0 or protected.has(cell) or route.has(cell):continue
				if tile.has("deck") and tile.deck.grow(.7).has_point(Vector2(cell)+Vector2.ONE*.5):continue
				available[cell]=true
				if tile.biome=="ruin":clear[cell]=tile.surface[i]
	for cell in clear:
		if woods.has(cell):continue
		# Hint at a buried road where three adjacent cells of the old city meet.
		var crossway=absf(wrapf(cell.y+1.5*sin(.135*cell.x+1.)+1.4,-9.,9.))
		if crossway<=1.3 and clear.has(cell+Vector2i(-1,0)) and clear.has(cell+Vector2i(1,0)):
			pavers[cell]=crossway
	# Short grass only touches paths, camps and garden clearings. Index
	# their occupied 8 m parcels and retain the original row order inside.
	var touched:Dictionary={}
	for mask:Dictionary in [quiet,pavers]:
		for cell:Vector2i in mask:
			touched[Vector2i((cell.x+4)>>3,(cell.y+4)>>3)]=true
	for tile:Dictionary in layout.tiles:
		if not tile.has("surface") or tile.kind!="field":continue
		var center:Vector3=tile.pos
		var key:=Garden.parcel(center)
		if touched.has(key) or center.x!=key.x*8 or center.z!=key.y*8:
			var short_grass:=[]
			for z in 8:
				for x in 8:
					var cell:=Vector2i(center.x+x-4,center.z+z-4)
					if quiet.has(cell) or pavers.has(cell):
						short_grass.append((z+1)*10+x+1)
			if not short_grass.is_empty():meadows[tile.id]=short_grass
		if not _log_site(tile):continue
		var best=-1.
		var anchor=Vector2i.ZERO
		var delta=Vector2i.ZERO
		for z in range(1,7):
			for x in range(1,7):
				var cell=Vector2i(tile.pos.x+x-4,tile.pos.z+z-4)
				var i=(z+1)*10+x+1
				for d:Vector2i in [Vector2i.RIGHT,Vector2i.DOWN]:
					var j=d.x+d.y*10
					if not available.has(cell+d) or not available.has(cell-d) or not available.has(cell):continue
					if woods.has(cell+d) or woods.has(cell-d) or woods.has(cell):continue
					if quiet.has(cell) or quiet.has(cell-d) or quiet.has(cell+d):continue
					var diff=absf(tile.surface[i+j]-tile.surface[i])+absf(tile.surface[i-j]-tile.surface[i])
					if diff>.09:continue
					var score=absf(sin(cell.x*1.93+cell.y*.91))
					if score>best:
						best=score
						anchor=cell
						delta=d
		if best>=0:
			fallen[anchor]=delta
			pockets[anchor-delta]=true
			pockets[anchor+delta]=true

static func _log_site(tile:Dictionary) -> bool:
	return tile.biome=="ash" and tile.seed%5<=2 and Vector2(tile.pos.x,tile.pos.z-8.).length()>=21.

func pave(p,cell):
	var q=Vector3(floorf(p.x)+.5,p.y,floorf(p.z)+.5)
	var d=pavers[cell]
	var r=RandomNumberGenerator.new()
	r.seed=hash(cell)
	if r.randf()<(.13 if d<.92 else .54):return
	var ro=U*r.randf_range(-.046,.046)
	var k=r.randf_range(.85,.94)
	for j in 2:
		var a=q+Z*(j-.5)*.47
		if j==1 and r.randf()<.28:continue
		var shades=["#6d7a7a","#87908a","#627575","#738887"]
		b.box(a-U*.042,Vector3(k,.137,.419),shades[r.randi_range(0,3)],ro)
		if r.randf()<.26:
			b.box(a+U*.03,Vector3(.14,.012,.14),"#ae9967",ro+U*.785)
		else:
			b.box(a+U*.031+Z*.09+X*.29,Vector3(.185,.018,.19),"#49724a",ro)
		if r.randf()<.48:
			b.box(a+U*.036-Z*.08-X*.24,Vector3(.031,.017,.23),"#4c5956",U*.62)

func burnt(p,d):
	var q=Vector3(floorf(p.x)+.5,p.y,floorf(p.z)+.5)
	var yaw=atan2(-d.z,d.x)
	var side=U.cross(d)
	var rot=Vector3(0,yaw,0)
	var a=q+U*.246
	var charred=["#49343b","#47313a","#593538","#453442","#63392e"]
	b.box(a,Vector3(2.66,.50,.54),"#36242b",rot)
	for j in 5:
		var off=side*(j-2)*.109
		var w=f(2.18,2.93)
		var h=f(.21,.3)
		b.box(a+U*h+off,Vector3(w,.09,.112),choose(charred),rot)
		if j%2==0:b.box(a+U*(h+.048)+off-d*f(.05,.53),Vector3(f(.12,.49),.015,.022),"#de7744",rot)
	for j in [-1,1]:
		var end=a+d*1.338*j
		b.box(end,Vector3(.026,.41,.43),"#977053",rot)
		b.box(end+d*.02*j,Vector3(.012,.29,.32),"#694537",rot)
		b.box(end+d*.03*j,Vector3(.014,.16,.15),"#976143",rot)
		b.box(a+side*.268*j,Vector3(2.45,.26,.06),"#4a3234",rot)
		var v=a+d*.69*j+U*.331
		b.box(v,Vector3(.112,.51,.116),"#473034",rot+Z*(j*.79))
		b.box(v+U*.17+d*j*.095,Vector3(.072,.23,.08),"#45323a",rot+Z*(j*-.61))
		for k in 2:
			var m=q+side*(.43+k*.18)*j+d*f(-1.12,1.1)
			herbs(m,f(.58,.98),["#ad5e35","#a88736","#b76542"],6)
		wisp(a+d*f(-1.,1.)+U*f(.26,.64),tone("#ff913d"),f(.145,.224))

func plot(center:Vector3,radius:float):
	var p=Vector2(center.x,center.z)
	for z in range(floori(p.y-radius),ceili(p.y+radius)):
		for x in range(floori(p.x-radius),ceili(p.x+radius)):
			var ds=Vector2(x+.5,z+.5).distance_to(p)
			if ds>radius:continue
			var cell=Vector2i(x,z)
			if ds<=radius-.95:
				quiet[cell]=true
			else:
				ring[cell]=true

func _init():
	green.shader=Flora
	lamps.shader=Dust

func _reserve(p:Vector3,r:float):
	for z in range(floori(p.z-r),ceili(p.z+r)):
		for x in range(floori(p.x-r),ceili(p.x+r)):
			if Vector2(x+.5-p.x,z+.5-p.z).length()<r:protected[Vector2i(x,z)]=true

func prepare(layout,objects):
	_reserve(layout.spawn,3.2)
	_reserve(layout.spawn+Vector3(-2.7,0,-1.35),1.83)
	var parcels:={}
	for o in objects.values():
		if o.kind=="loot":continue
		if o.kind=="master":
			_reserve(o.pos,1.83)
			continue
		if o.kind=="statue":
			# The parcel containing the plinth owns the whole vignette.
			# Sample its neighbours too, so a path can cross a tile seam.
			if parcels.is_empty():
				for tile in layout.tiles:
					if tile.has("surface") and tile.has("cell"):parcels[tile.cell]=tile
			var owner=parcels.get(Garden.parcel(o.pos))
			if owner:
				var garden=Garden.new(o,parcels)
				gardens[owner.id]=garden
				_reserve(o.pos,2.48)
				plot(o.pos,3.13)
				for cell in garden.cells:
					var local=garden.facing.transposed()*Vector3(cell.x,0,cell.y)
					if local.z<1. or local.z>3.72 or absf(local.x)>1.12:continue
					var grid=Vector2i(floori(o.pos.x),floori(o.pos.z))+cell
					quiet[grid]=true
					protected[grid]=true
			continue
		_reserve(o.pos,1.7 if o.kind in ["altar","chest","spike","tablet"] else 1.18)
	for s in layout.get("spawns",[]):
		_reserve(s.pos,1.68)
		if s.kind in ["stone_giant","briar_rider","broodmother","goblin_matron","bell_keeper","cursed_bear"]:
			plot(s.pos,6.8)
		elif s.kind in ["cursed_scarecrow","thunder_newt","goblin_archer"]:
			plot(s.pos,4.5)
	# Give the bridge a continuous approach from the entry seal to the first path.
	for tile in layout.tiles:
		if not tile.has("deck"):continue
		var anchor:Vector2=tile.deck.get_center()
		for z in range(floori(anchor.y)-7,floori(anchor.y)+10):
			var cx=anchor.x-maxf(z-anchor.y-5.,0.)*.25
			for x in range(floori(cx)-2,floori(cx)+3):
				if absf(x+.5-cx)<1.34:route[Vector2i(x,z)]=true
		break
	compose(layout)
	var q=layout.boss
	var rim:=ceili(preload("res://scripts/world/boss_arena.gd").FOREST+1.)
	for j in range(-rim,rim):
		for k in range(-rim,rim):protected[Vector2i(q.x+j,q.z+k)]=true

func f(a=0.,c=1.):return rr.randf_range(a,c)

func choose(a):return a[rr.randi_range(0,a.size()-1)]

func tone(hex):
	if not colors.has(hex):colors[hex]=Color(hex)
	return colors[hex]

func _add(p,n,c,w):
	verts.append(p)
	norms.append(n)
	inks.append(c)
	uv.append(Vector2(w,0.))

func tri(p,q,r,c,br=0.,shade=1.):
	var n:Vector3=(q-p).cross(r-p).normalized()
	if n.y<0:n=-n
	_add(p,n,c*shade,br)
	_add(q,n,c,br)
	_add(r,n,c,br)

func blade(p,q,r,s,c,br=0.):
	tri(p,q,r,c,br,.44)
	tri(p,r,s,c*.86,br,.44)

func done(root,dust=false):
	if verts.is_empty():return
	var a=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=verts
	a[Mesh.ARRAY_NORMAL]=norms
	a[Mesh.ARRAY_COLOR]=inks
	a[Mesh.ARRAY_TEX_UV]=uv
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var node=MeshInstance3D.new()
	node.name="Wisp" if dust else "ForestFloor"
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.mesh=mesh
	node.material_override=lamps if dust else green
	node.extra_cull_margin=.6
	root.add_child(node)
	verts.clear()
	norms.clear()
	inks.clear()
	uv.clear()

func wisp(p,col,sz):
	motes.append([p,col,sz])

func flush(root):
	done(root)
	for a in motes:
		for corner in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ONE,Vector2.DOWN,Vector2.ZERO]:
			verts.append(a[0])
			norms.append(Vector3(a[2],sqrt(1.-a[2]*a[2]),0.))
			inks.append(a[1])
			uv.append(corner)
	done(root,true)
	motes.clear()

# Angular hand-cut rosettes with a high central fold.

func herbs(p,k,shades,n=8):
	var yaw=f(0.,TAU)
	for j in n:
		var axis=X.rotated(U,yaw+j*2.4+f(-.2,.2))
		var high=f(.36,.84)*k
		var reach=f(.28,.66)*k
		var width=axis.cross(U)*f(.063,.128)*k
		var end=p+axis*reach+U*high
		var mid=p+axis*reach*.42+U*high*.71
		var c=tone(choose(shades))*f(.8,1.1)
		blade(p,mid-width,end,mid+width,c,.048)

func fern(p,k,hues):
	var rot=f(0.,TAU)
	for i in 6:
		var d=X.rotated(U,rot+i*1.047+f(-.19,.19))
		var s=d.cross(U)
		var size=k*f(.68,1.14)
		var last=p
		var tint=tone(choose(hues))*f(.84,1.15)
		for a in range(1,6):
			var u=a*.2
			var q=p+(d*.86*u+U*(1.48*u-1.07*u*u))*size
			var sw=s*.018*size
			tri(last-sw,q,last+sw,tint,.04)
			if a<5:
				for si in [-1.,1.]:
					var end=q+(d*.116+s*si*(.23-.024*a))*size
					var mid=(q+end)*.5
					blade(q-d*.056*size,mid+d*.063*size,end+U*.025*size,mid-d*.075*size,tint*(.74+.077*a),.13)
			else:blade(last,last+s*.059*size,q,last-s*.059*size,tint,.14)
			last=q

func fungus(p,k,sea):
	var warm=tone("#ff9655")
	var cool=tone("#68edca")
	for i in rr.randi_range(2,5):
		var q=p+X.rotated(U,f(0,TAU))*f(.02,.29)*k
		var a=k*f(.46,1.12)
		var c=cool if sea else warm
		var r=f(.092,.154)*a
		var v=f(.20,.39)*a
		b.box(q+U*v*.5,Vector3(.048*a,v,.056*a),"#dbc59d")
		var top=q+U*v
		for j in 6:
			var d=X.rotated(U,j*TAU/6)
			var e=X.rotated(U,(j+1)*TAU/6)
			var m=top+d*r
			var n=top+e*r
			var u=top+(d+U)*r*.59
			var w=top+(e+U)*r*.59
			tri(m,n,u,c*.82,.35)
			tri(n,u,w,c*.82,.35)
			tri(top+U*r*.69,u,w,c,.62)
			tri(m,n,top-U*r*.22,c,.85)
		if i==0:wisp(top+U*.025,c,r*2.6)

func rootwork(p):
	if f()<.87:
		var tint=["#81874f","#b96742","#b2764c"] if ash else ["#5fac64","#56945a","#6baf58"]
		for j in 3:
			var q=p+X.rotated(U,TAU/3*j+f(-.27,.27))*.49
			var i=(floori(q.z)+5)*10+floori(q.x)+5
			if i<0 or i>=100 or t.trail[i] or t.depth[i]>0. or absf(t.surface[i]-p.y-t.pos.y)>.08:continue
			herbs(q,f(.75,1.4),tint)
	if f()<.47:
		for i in rr.randi_range(2,5):
			var q=p+Vector3(.155,f(.51,1.37),f(-.105,.102))
			var w=f(.19,.33)
			b.add("oct",q,Vector3(w,.066,w*.89),"#934d2e")
			b.add("oct",q+U*.035,Vector3(w*.88,.04,w*.76),"#eda75c")

func rock(p,k):
	var d=X.rotated(U,f(0,TAU))
	for i in 3:
		var scale2=k*(1.-i*.26)
		var a=p+d*float(i)*.265*k
		var sz=Vector3(.64,f(.27,.57),.51)*scale2
		var rot=Vector3(f(-.22,.22),f(0,3),f(-.18,.18))
		b.add("oct",a+U*sz.y*.32,sz,choose(["#494857","#625963","#595e62"] if ash else ["#40515b","#526477","#4c5862"]),rot)
		b.add("oct",a+U*sz.y*.75,sz*Vector3(.91,.17,.90),choose(["#885449","#786253"] if ash else ["#64944b","#46794a","#5a8867"]),rot)

func logpiece(p,d,k):
	moon.scatter("windfall",p,k,atan2(-d.z,d.x))

func reeds(p,k):
	for i in 8:
		var d=X.rotated(U,i*2.4)
		var s=U.cross(d)
		var q=p+d*f(.01,.14)*k
		var h=f(.42,1.15)*k
		var mid=q+U*h*.58+d*.05
		var head=q+U*h+d*f(.13,.29)*k
		blade(q,mid-s*.05*k,head,mid+s*.05*k,tone(choose(["#8dba54","#b5bd62","#75b077","#72a369"])),.12)
		if i<2:
			var a=q+U*h*1.1
			b.box(q+U*h*.55,Vector3(.027,h*1.1,.027),"#9bb563")
			b.box(a,Vector3(.084,.25,.084)*k,"#bf7638")
			b.box(a+U*.14*k,Vector3(.056,.062,.056)*k,"#ffd675")

func lily(p):
	var a=f(0,TAU)
	for j in rr.randi_range(2,4):
		var q=p+X.rotated(U,a+2.4*j)*f(.09,.29)
		var r=f(.11,.26)
		var c=tone(choose(["#509776","#74ac6a","#387d68"]))
		for i in 8:
			tri(q+U*.024,q+X.rotated(U,a+i*TAU/9)*r,q+X.rotated(U,a+(i+1)*TAU/9)*r,c,.095)
		if j==0 and f()<.38:
			herbs(q+U*.01,.205,["#ffc7dc","#fff2c9","#fc96a1"],6)
			wisp(q+U*.081,tone("#ffe3b4"),.136)

# Grow in patches along banks and raised shelves. Leave space for combat.

func grow(root,tile,batch):
	if tile.kind not in ["field","entry"]:return
	t=tile
	b=batch
	ash=t.biome=="ash" and Vector2(t.pos.x,t.pos.z-8.).length()>18.
	ruin=t.biome=="ruin"
	rr.seed=t.seed^0x53bc734f
	tree_points.clear()
	for a in t.get("forest",[]): tree_points.append(a)
	if t.has("block"): tree_points.append(t.block)
	for a in tree_points: rootwork(a)
	var emerald=["#5baf64","#75ad40","#84d570","#378a59","#409c71"]
	var jade=["#3a966f","#359b82","#5fbf89","#91cc77","#529755"]
	var copper=["#c67c32","#ad4a2d","#f99c3d","#cc6e3a","#7d713d"]
	var colorset=copper if ash else (jade if ruin else emerald)
	var deck=t.get("deck",Rect2())
	if t.has("deck"):deck=deck.grow(.53)
	var logs=0
	var blooms=0
	var lights=0
	for z in 8:
		for x in 8:
			var i=(z+1)*10+x+1
			var p=Vector3(x-3.5+f(-.21,.21),t.surface[i]-t.pos.y,z-3.5+f(-.21,.21))
			var world=p+t.pos
			var point=Vector2(world.x,world.z)
			if deck.has_point(point) or protected.has(Vector2i(floori(world.x),floori(world.z))):continue
			var nearwater=false
			var edge=false
			var shore=false
			for d in [-1,1,-10,10]:
				if t.depth[i+d]>0.:nearwater=true
				else:shore=true
				if t.surface[i+d]>t.surface[i]+.16:edge=true
			var n=.44+.21*sin(world.x*.65+world.z*.35)+.23*cos(world.z*.87-world.x*.35)+.14*cos(world.z*1.55+world.x*1.15)
			if t.depth[i]<=0. and not t.trail[i]:
				for delta in [-1,1,-10,10]:
					var diff=t.surface[i]-t.surface[i+delta]
					var bank=t.depth[i+delta]>0.
					if diff<.298 and not bank:continue
					if f()>(.29 if diff<.34 else .79) and not bank:continue
					var dir=X*delta if abs(delta)==1 else Z*(delta*.1)
					var rim=Vector3(x-3.5,p.y,z-3.5)+dir*f(.225,.339)
					var face=atan2(dir.x,dir.z)+f(-.12,.12)
					var tall=diff>.58 or (bank and f()<.52)
					var cut="outcrop" if tall else "shelf"
					moon.scatter(cut,rim,1.,face,Vector3(f(.87,1.14),clampf(diff+.13,.41,2.13),f(.64,1.06)))
					if bank and not edge and f()<.44:
						moon.scatter("hartleaf",rim-dir*.13,f(.86,1.25),f(0.,TAU))
					if bank and f()<.28:moon.scatter("snowbell",p,f(.73,1.07),f(0.,TAU))
			if t.depth[i]>0.:
				var depth:float=t.depth[i]
				if shore and depth<.97:
					var roll=f()
					if depth<.56 and roll<.37:
						var k=f(.76,1.26)
						moon.shoal(t,p+U*minf(k*.18,depth-.024),k,f(0.,TAU))
					elif depth<.62 and roll<.54+n*.18:
						moon.scatter("sedge",p,f(.79,1.16),f(0.,TAU),Vector3(1,1.+depth*.51,1))
					elif roll<.52+n*.26:
						moon.scatter("lily",p+U*(depth+.024),f(.77,1.16),f(0.,TAU))
				continue
			var cell=Vector2i(floori(world.x),floori(world.z))
			if fallen.has(cell):
				var axis=fallen[cell]
				burnt(p,Vector3(axis.x,0,axis.y))
				continue
			if pockets.has(cell):continue
			if pavers.has(cell):
				moon.scatter("causeway",p,f(.78,1.07),f(-.36,.36))
				continue
			if route.has(cell):
				if t.depth[i]<=0. and f()<.79:
					var q=Vector3(x-3.5,p.y,z-3.5)
					moon.scatter("causeway",q,f(.75,1.08),f(-.19,.19))
				continue
			if t.trail[i]:
				if f()<.31:
					moon.scatter("causeway",p,f(.37,.77),f(-.37,.37))
				continue
			var near=9.
			for v in tree_points:near=minf(near,p.distance_to(v))
			if near<.34:continue
			if quiet.has(cell) and not nearwater:
				if ruin and f()<.34:
					b.box(p+U*.015,Vector3(f(.31,.68),.05,f(.22,.5)),choose(["#666f68","#607678","#55635e"]),U*f(-.15,.15))
				continue
			if nearwater:
				if f()<n*.6+.08:moon.scatter("sedge",p,f(.74,1.25),f(0.,TAU))
				elif f()<.51:moon.scatter("skerry",p-U*.073,f(.59,1.18),f(0.,TAU))
				else:moon.scatter("hartleaf",p,f(.64,1.06),f(0.,TAU))
				continue
			var lush=n+.18*int(edge)+.4*int(near<1.49)+.22*int(ring.has(cell))
			var center=Vector3(x-3.5,p.y,z-3.5)
			if f()<.088+.12*int(near<1.55):
				moon.scatter("litter",center,f(.51,.88),f(0.,TAU))
			elif (edge and f()<.33) or (lush>.6 and f()<.21):
				moon.scatter("moss",center-U*.016,f(.54,.91),f(0.,TAU))
			if ruin and n<.45 and f()>.4:
				var length=f(.40,.75)
				var base=p+U*.017
				b.box(base,Vector3(length,.045,length*.76),choose(["#718182","#778381","#526b6a"]),U*f(-.13,.13))
			if f()<.185 and logs<1 and n>.34 and x<7 and t.surface[i]==t.surface[i+1] and t.depth[i+1]<=0. and not t.trail[i+1] and near>1.:
				if not protected.has(Vector2i(floori(world.x)+1,floori(world.z))) and not deck.has_point(point+Vector2.RIGHT):
					logpiece(p+X*.49,X,f(.74,1.))
					logs+=1
					continue
			if f()>smoothstep(.26,.97,lush)*.66:continue
			var roll=f()
			var k=f(.78,1.34)
			if roll<.15 or t.rock[i]>150:
				moon.scatter("boulder",p,k*f(.46,1.15),f(0.,TAU))
			elif roll<.25 and blooms<2:
				blooms+=1
				moon.scatter("flycap",p,k,f(0.,TAU))
			elif roll<.43:
				moon.scatter("hartleaf",p,k*f(.69,1.09),f(0.,TAU))
			elif roll<.59:
				moon.scatter("bilberry",p,k*.88,f(0.,TAU))
			elif roll<.77:
				moon.scatter("bracken",p,k*f(.74,1.05),f(0.,TAU))
			else: herbs(p,k*f(.65,1.08),colorset,rr.randi_range(6,10))
			if lush>.76 and f()<.18 and lights<2:
				lights+=1
				var color=tone("#ffad44" if ash else "#d7ff7a")
				for j in rr.randi_range(1,3):
					wisp(p+Vector3(f(-.68,.68),f(.52,1.7),f(-.66,.68)),color,f(.12,.29))
			if f()<.28 and not ash and blooms<4:
				blooms+=1
				moon.scatter("snowbell",p,f(.69,1.3),f(0.,TAU))
	flush(root)
	if gardens.has(t.id):
		var garden=gardens[t.id]
		garden.paint(root,t,self)
		for side in [-1.,1.]:
			for k in 4:
				var foot=garden._at(side*(1.68+.38*cos(k)),k*.61-1.06,.29)
				if not foot.is_finite():continue
				var bed=garden.center-t.pos+garden.facing*foot
				moon.scatter("hartleaf" if k%2 else "moss",bed,.69+.184*float(k%2),side*k*.77)
				if k==2:moon.scatter("dust",bed+U*1.27,.44)
		if garden.kind=="stag":
			var q=garden.center-t.pos+U*garden.lift
			moon.one(root,t.pos,"chapel",q-garden.facing.z*1.41,atan2(garden.facing.z.x,garden.facing.z.z),Vector3(1.16,1.19,1.09))
			moon.lamp(root,t.pos,q+garden.facing*Vector3(-1.93,0,.6),false)
	t=null
	b=null
