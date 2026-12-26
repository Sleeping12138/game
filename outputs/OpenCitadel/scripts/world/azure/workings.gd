extends RefCounted
## Stream each landmark with its centre parcel. Single batch per material,
## no new collision, lights, per-frame scripts or point-of-interest icons.
const Masonry = preload("res://scripts/world/masonry.gd")
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK

static func build(node:Node3D,t:Dictionary):
	if not t.has("works"):return
	for site in t.works:
		var host:=Node3D.new()
		host.position=site.pos-t.pos
		# The heart's three veins are already drawn in world directions.
		if site.kind!="veins":host.rotation.y=atan2(site.axis.x,site.axis.z)
		node.add_child(host)
		var batch:=Masonry.new(host,false)
		match site.kind:
			"rail":_rail(batch)
			"mine":_mine(batch)
			"foundry":_foundry(batch)
			"veins":_veins(batch)
		batch.finish()

static func _rail(b:Masonry):
	for j in range(-12,13):
		var p:=Z*j*.71
		var timber:Color=[Color("543938"),Color("483238"),Color("604641")][absi(j)%3]
		b.add("*box",p+U*.017,Vector3(2.19+.074*sin(12.*j),.048,.29),timber)
		b.add("*box",p+U*.045-Z*.091,Vector3(2.12,.016,.05),"8c6656")
		for s:float in [-1.,1.]:
			b.add("*box",p+X*.89*s+U*.061,Vector3(.12,.062,.09),"b28c64")
	for s:float in [-1.,1.]:
		var rail:=X*(s*.688)
		b.add("*box",rail+U*.065,Vector3(.155,.073,17.52),"34404d")
		b.add("*box",rail+U*.115,Vector3(.106,.042,17.52),"8ba4b3")
		b.add("*box",rail-X*s*.027+U*.138,Vector3(.029,.015,17.52),"bdd3d6")
		_buffer(b,s)

static func _buffer(b:Masonry,s:float):
	# A braced timber stop, a split sleeper and an offset brass signal lamp.
	# The first post sits past the end of the cart's travel, not beside it.
	var end:=Z*(s*8.77)
	var outward:=Z*s
	b.add("*box",end+U*.44,Vector3(2.34,.54,.32),"694033")
	b.add("*box",end+U*.716,Vector3(2.39,.055,.33),"995d3e")
	b.add("*box",end+U*.501-outward*.166,Vector3(2.32,.079,.03),"392f39")
	for sign0:float in [-1.,1.]:
		var post:=end+X*sign0*.779
		b.add("*box",post+U*.093+outward*.096,Vector3(.43,.164,.97),"372d34")
		b.add("*box",post+U*.481+outward*.099,Vector3(.26,.932,.358),"734234")
		b.add("*box",post+U*.408+outward*.363,Vector3(.169,.81,.165),"8c5636",X*(-s*.587))
		b.add("*box",post+U*.485,Vector3(.29,.588,.397),"413f47")
		b.add("*box",post+U*.807,Vector3(.285,.14,.392),"ab6740")
		for height in [.325,.617]:
			b.add("*box",post+U*height-outward*.22,Vector3(.12,.118,.087),"b37a4a")
			b.add("*box",post+U*(height+.041)-outward*.263,Vector3(.087,.026,.011),"ebba6e")
		for j in 6:
			var q:=post+X*(sign0*(.59+j*.159))+Z*(sin(j*3.63)*.431)
			var w:=.108+.249*absf(cos(j+sign0*.976))
			b.add("*oct",q+U*.038,Vector3(w,w*.47,w*.89),"374155" if j%3 else "665363",U*(j*.8))
			if j%2==0:
				b.add("*cone",q+U*.15,Vector3(.149,w*1.24,.174),"9d87e3" if j else "61539b",Z*(sign0*.335))
	var lamp:=end+X*1.278*s
	b.add("*box",lamp+U*.662,Vector3(.264,1.392,.284),"543938")
	b.add("*box",lamp+U*.239,Vector3(.321,.345,.334),"383844")
	b.add("*box",lamp+U*1.028,Vector3(.293,.198,.32),"995c3e")
	b.add("*oct",lamp+U*1.463,Vector3(.364,.417,.364),"f7953f")
	b.add("*oct",lamp+U*1.477,Vector3(.381,.237,.381),"ffe990")
	for y in [1.249,1.676]:
		b.add("*oct",lamp+U*y,Vector3(.486,.102,.486),"844c34")
	b.add("*cone",lamp+U*1.801,Vector3(.389,.193,.389),"453c40")
	for i in 14:
		var q:=Vector3(s*(1.274+.34*sin(i*2.3)),.039,s*(-7.61+i*1.148))
		var w:=.067+.041*(i%4)
		b.add("*oct",q,Vector3(w,.074,w*1.43),"47465a" if i%3 else "9671c1",U*(i*.38))
	for j in 2:
		var p:=Vector3(s*(1.72+j*.18),.032,s*(6.76+j*.2))
		b.add("*box",p,Vector3(.146,.078,1.57-j*.39),"594036" if j else "6b4a3d",U*(.263-j*.457))

# A single split mine timber carries a battered brass lantern. The foot fits
# one metre of slate, including on stepped ground alongside an old working.
static func _mine(b:Masonry):
	b.add("*box",U*.053,Vector3(.82,.14,.73),"332d36")
	for side:float in [-1.,1.]:
		var x:=X*.266*side
		b.add("*box",x+U*.61,Vector3(.19,1.21,.209),"64423a")
		b.add("*box",x+Z*.109+U*.66,Vector3(.074,1.08,.023),"93654a")
		b.add("*box",x+U*.217,Vector3(.227,.235,.26),"3c4757")
		b.add("*box",x+U*1.174,Vector3(.227,.22,.26),"55505b")
	b.add("*box",U*1.346,Vector3(.98,.17,.27),"895637")
	b.add("*box",U*1.442,Vector3(.91,.027,.26),"bc834f")
	b.add("*box",U*1.01,Vector3(.075,.51,.072),"513830")
	b.add("*oct",U*.894,Vector3(.253,.363,.253),"ffad44")
	b.add("*oct",U*.92,Vector3(.279,.147,.279),"ffdf83")
	for y in [.693,1.095]:
		b.add("*oct",U*y,Vector3(.343,.095,.343),"7a5235")

static func _foundry(b:Masonry):
	# Recessed ore drains and cracked rings read as an old smelting floor.
	# The centre stays below the actor's contact shadow and all attack tells.
	for y in range(-3,4):
		for x in range(-3,4):
			if x*x+y*y>12:continue
			var p:=X*x+Z*y
			b.add("*box",p+U*.003,Vector3(.98,.012,.98),"372e39" if (x+y)%2 else "40343f")
			for s:float in [-1.,1.]:
				b.add("*box",p+U*.011+(X+Z)*.35*s,Vector3(.088,.012,.088),"7b5351")
	for i in 16:
		var angle:=TAU*i/16.
		var dir:=Z.rotated(U,angle)
		b.add("*box",dir*2.51+U*.015,Vector3(.96,.018,.267),"694542",U*angle)
		if i%3!=1:b.add("*box",dir*2.54+U*.027,Vector3(.78,.011,.056),"b06539",U*angle)
	for s:float in [-1.,1.]:
		var p:=X*2.87*s
		b.add("*box",p+U*.016,Vector3(.51,.018,2.84),"281d29")
		for k in range(-6,7):
			b.add("*box",p+U*.034+Z*k*.208,Vector3(.58,.035,.08),"625263")

static func _veins(b:Masonry):
	# Directions match Auris.vein(). Leave the outer metre free for the seal.
	for i in 3:
		var angle:=.43+i*TAU/3.
		var dir:=Z.rotated(U,angle)
		var tangent:=U.cross(dir)
		for j in ceili((preload("res://scripts/world/boss_arena.gd").AZURE-.48-1.73)/.403):
			var a:=.108*sin(i*3.24+j*1.44)
			var p:=dir*(1.73+j*.403)+tangent*a
			b.add("*box",p+U*.009,Vector3(.18,.017,.51),"352e60",U*(angle+a))
			b.add("*box",p+U*.021,Vector3(.063,.012,.48),"8969bd" if j%3 else "caa0f9",U*(angle+a))
			if j%4==1:b.add("*box",p+tangent*.24+U*.014,Vector3(.057,.016,.66),"815bad",U*(angle+.82))
