extends RefCounted
## Extra scenery is projected onto the final seed. No calls to plan construction,
## random streams, collision builders, object ledgers, or gameplay fire sources.
const Kit=preload("kit.gd")
const Plan=preload("plan.gd")
const U=Vector3.UP
const F=Vector3.FORWARD
const X=Vector3.RIGHT
const Z=Vector3.BACK
const CARDINALS=[Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT,Vector2i.UP]

static func mount(bank,layout,city):
	var kit=Kit.new()
	kit.start(bank.root,Vector3.ZERO,city.iron,false)
	# A fixed spillway terminates inside the first two wet cells at x=3..5.
	# This is visual spray only. Preserve the established fire anchors.
	var chute=Kit.new()
	chute.start(bank.root,Vector3(4.13,3.91,9.48),city.iron,false)
	chute.node.basis=Basis(U,PI)
	chute.spill(Vector3.ZERO,1.06,4.75)
	chute.bake()
	bank.add("Sluice",Vector3(4.13,.24,9.68),.99,Basis(U,PI),true)
	bank.haze.append([Vector3(4.15,-.44,8.74),1.36,2])
	for s in [-1.,1.]:
		# High backing against the existing portal, not on its bridge.
		for i in 6:
			var at=Vector3(s*(5.85+i*1.64),-.26,10.34+.17*cos(i*2.9))
			if at.x< -9.8 or at.x>14.4:continue
			var sc=Vector3(.97+.16*sin(i),1.46+.46*sin(2.48*i+s),1.23)
			bank.put("Scarp",Transform3D(Basis(U,PI+.17*s).scaled_local(sc),at),0.,true,.81)
		var post=Vector3(-9.86,.78,s*2.65)
		bank.add("Stele",post,.60,Basis(U,s*.28),true)
		bank.add("Slag",post+Vector3(-.17,0,s*.31),1.18,Basis(U,1.))
		# Low iron dogs on the exposed rail bed. The authored rail heads stay put.
		for i in range(7):
			var cross=Vector3(1.55*s,.022,-5.6-1.192*i)
			kit.box(cross,.422,.067,.223,Kit.BLACK)
			for off in [-.16,.16]:
				kit.cyl(cross+Vector3(off,.042,0),.053,.035,Kit.LIP,.62,6)
	# Buttress feet and small stone fragments read as banks, not a playable step.
	for q in [Vector3(7.77,0,2.14),Vector3(6.97,0,5.67),Vector3(5.39,0,-5.68),
				Vector3(-4.84,0,5.23),Vector3(-5.07,0,-4.95)]:
		bank.add("Stele",q,.78+.147*sin(q.x),Basis(U,.31*sin(q.z)),true)
		for k in 3:
			bank.add("Slag",q+Vector3(.47*cos(k*2.42),0,.49*sin(k*2.42)),1.22+.39*sin(q.x*k),Basis(U,k*1.56))
	# Fragments collect on the leeward side of each foot.
	for q in [Vector3(9.94,0,4.33),Vector3(8.83,0,.34),Vector3(-8.62,1.56,-5.84),Vector3(-5.07,0,-6.72),Vector3(-6.41,0,2.25),Vector3(2.72,0,-9.97)]:
		for j in 3:
			var at=q+Vector3(.43*cos(j*2.1+q.x),-.2,.58*sin(j*1.77))
			# Only place rubble when there is a verified dry cell below it.
			bank.occupied[bank.ix(at)]=[at,1.89+.57*cos(j*3.24)]
	# Drain under a sealed door. Pier rhythm is deliberately asymmetric.
	for i in 4:
		var h=.8+.24*cos(i*2.07)
		kit.box(Vector3(3.94,4.32+.21*i,9.91),2.15-.22*i,.216,.71,Kit.SLATE*h)
	kit.bake()
	var shore:={}
	var stone:={}
	for tile in layout.tiles:
		if tile.has("background_only"):continue
		for z in 8:
			for x in 8:
				var i=(z+1)*10+x+1
				if tile.rock[i] or tile.depth[i]>0.:continue
				var p:Vector3=tile.pos+Vector3(x-3.5,tile.ground[i],z-3.5)
				var g=bank.ix(p)
				stone[g]=p.y
				if bank.occupied.has(g):
					var debris=bank.occupied[g]
					var place:Vector3=debris[0]
					place.y=p.y-.065
					bank.add("Slag",place,debris[1],Basis(U,place.x))
					bank.occupied.erase(g)
				if p.length()<5.48:continue
				var key=absi(g.x*71+g.y*113)
				for j in 4:
					var n:int=i+[1,10,-1,-10][j]
					if tile.depth[n]<=0.:continue
					var facing:Vector2i=CARDINALS[j]
					var normal=Vector3(facing.x,0,facing.y)
					if tile.trail[i]==255 or p.distance_to(layout.boss)<preload("res://scripts/world/boss_arena.gd").EMBER+1.9:
						shore[g]=[p,normal,facing]
					elif (p.length()>15. and key%3!=0) or (p.length()<15. and key%4==1):
						# Cleaved vertical ribs. Top never rises above the dry tread.
						var scale=(p.y-Plan.MAGMA)/4.
						var v=p+normal*.415
						v.y=Plan.MAGMA-.11
						bank.put("Scarp",Transform3D(Basis.looking_at(-normal,U).scaled_local(Vector3(.52,scale,.43)),v),0.,false,.84)
					break
	# Follow long, straight runs only. The arch and the open brick band never
	# span a new playable cell, so they cannot imply an extra crossing.
	bank.occupied.clear()
	var used:={}
	for g in shore:
		var pair=shore[g]
		var side:Vector2i=Vector2i(-pair[2].y,pair[2].x)
		var run=0
		for k in range(4):
			var q=g+k*side
			if used.has(q) or not shore.has(q) or shore[q][1]!=pair[1] or absf(shore[q][0].y-pair[0].y)>.04:break
			run+=1
		if run<2:continue
		var p=pair[0]+pair[1]*.527+Vector3(side.x,0,side.y)*(run-1)*.5
		var scale=Vector3(run*.245,minf(1.,(p.y+.76)*.49),.86)
		bank.put("Arcade",Transform3D(Basis.looking_at(-pair[1],U).scaled_local(scale),p),0.,false,.96)
		for k in run:used[g+k*side]=true
	var silhouettes:={}
	for g in bank.ledges:
		var key=absi((g.x*23131)^(g.y*7087))
		if key%3!=0:continue
		var base=Vector3(g.x+.5,0.,g.y+.5)
		if base.length()<16. or base.distance_to(layout.boss)<preload("res://scripts/world/boss_arena.gd").EMBER+3.9:continue
		for dir in CARDINALS:
			if not stone.has(g+dir):continue
			var v=Vector3(dir.x,0,dir.y)
			var f=Basis.looking_at(-v,U)
			var tread:float=stone[g+dir]
			var h:float=bank.ledges[g]-tread
			var foot=base+v*.227+U*(tread-.17)
			var height=clampf(h*.252,.69,2.83)*(.69+.33*float(key%7)/6.)
			bank.put("Scarp",Transform3D(f.scaled_local(Vector3(.87,height,.78)),foot),0.,true,.74)
			if key%5==1:
				bank.add("Sulphur",foot+v*.32+U*.1,.46+.15*(key%3),f,true,.79)
			# Give the unreachable rim its own small scale architecture.
			var cell=Vector2i(floori(g.x/7.),floori(g.y/7.))
			if key%4==0 and not silhouettes.has(cell) and bank.ledges.has(g-dir):
				var p=base-v*(1.+key%2)+U*(bank.ledges[g]-.74)
				bank.add("Kilnhouse",p,.61+.075*(key%5),f,true,.51)
				silhouettes[cell]=true
			break
	for id in city.hubs:
		var tr=Transform3D(Kit.axes(),city.pos(id))
		for s in [-1.,1.]:
			match id:
				"cache_c":
					bank.add("Sulphur",tr*Vector3(2.56*s,0.,-.77),.8,tr.basis,true)
					bank.add("Stele",tr*Vector3(5.15*s,-2.4,-5.22),1.72,tr.basis,true,.73)
				"altar","pyre":
					bank.add("Chalice",tr*Vector3(2.43*s,.5,-5.97),.56,tr.basis,true)
				"shop","quay","depot":
					bank.add("Lamp",tr*Vector3(4.54*s,.14,-2.05),.72,tr.basis)
				"forge","quench","bellows","cache_a":
					bank.add("Sulphur",tr*Vector3(4.84*s,0.,-3.48),.83,tr.basis,true)
				"foundry":
					for j in 4:
						var place=tr*Vector3(s*(8.8+j*1.78),-2.4,-13.73+sin(2.5*j))
						bank.put("Scarp",Transform3D(tr.basis.scaled_local(Vector3(1.44,2.59+.41*sin(j),1.65)),place),0.,true,.64)
				"viaduct","maw","wharf","race","bastion":
					bank.add("Column1",tr*Vector3(5.91*s,-.25,-4.64),1.25,tr.basis,true)
