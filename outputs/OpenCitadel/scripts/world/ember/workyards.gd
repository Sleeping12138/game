extends "res://scripts/world/ember/industry.gd"
## Small working stations on the outer roads. Leave the centre lanes and
## river-facing side open. survey() calls these same builders without meshes.
func _lamp(p:Vector3,scale:=1.):
	if mould:
		cast_piece("Chalice",p,Basis.IDENTITY.scaled(Vector3(.87,.65,.87)))
		fire(p+Y*1.24,scale)
		body(p+Y*.55,Vector3(1.04,1.2,1.04))
		return
	cyl(p+Y*.52,.48,1.04,D)
	cyl(p+Y*.22,.64,.24,LIP)
	cyl(p+Y*.94,.65,.24,B)
	cyl(p+Y*1.12,.57,.17,ORE,.99)
	fire(p+Y*1.24,scale)
	body(p+Y*.55,Vector3(1.04,1.2,1.04))

func _rack(p:Vector3):
	for side in [-1.,1.]:
		stack(p+X*side*1.56,.33,2.4,.56)
	for y in [.53,1.58]:box(p+Y*y,3.7,.24,.48,LIP)
	for j in 5:
		var foot=p+X*(j*.53-1.14)+Y*.18+Z*.32
		var tip=foot+Y*(1.95+.18*cos(j*4.2))+X*.16
		bar(foot,tip,.24,SLATE if j%2 else TIN,.086,.65)
		bar(tip-X*.24,tip+X*.24,.096,GOLD)
		bar(tip,tip+Y*.56,.105,BLACK)
		disc(tip+Y*.6,.115,.13,B)
	body(p+Y,Vector3(3.26,2.,.86))

func _rails(p:Vector3,lines:int):
	for k in lines:
		var centre:=p+Z*(float(k)*3.2)
		for i in range(-6,7):
			var q:=centre+X*(i*.91)
			if mould:
				cast_piece("Tie",q)
				continue
			box(q+Y*.025,.22,.068,1.97,D)
			for s in [-1.,1.]:
				box(q+Z*.69*s+Y*.072,.91,.09,.121,TIN,.58)
				box(q+Z*.69*s+Y*.126,.18,.03,.16,B)

func _mooring(p:Vector3,side:float):
	stack(p,1.16,3.38,1.13,D)
	var axle:=p+Y*3.07+Z*.7
	wheel(axle,.77,10,B,side*.36)
	bar(axle+Y*.27,axle+X*2.46*side+Y*1.39,.28,LIP)
	bar(p+Y*1.62,axle+X*1.83*side+Y*1.12,.21,SLATE)
	var end:=axle+X*side*2.37+Y*1.36
	chain(end,end-Y*1.41,.12,.0)
	torus(end-Y*1.61,.23,.055,GOLD)
	standard(p+Y*2.69+Z*.59,.8,1.96,TEAL)

func quench():
	oven(Vector3(-3.41,0,-3.61),.91)
	anvil(Vector3(.5,0,-3.91),1.24)
	vat(Vector3(4.5,0,-2.7),.86)
	body(Vector3(4.5,.7,-2.7),Vector3(2.36,1.66,2.36))
	pipe(Vector3(-2.63,.26,-1.77),Vector3(4.,.26,-1.77),.095)
func stamps():
	_rack(Vector3(2.91,0,-3.8))
	anvil(Vector3(-2.63,0,-3.61),1.17)
	for i in 4:brazed_tile(Vector3(-1.7+i*1.1,0.,-1.92),.91,.82,SLATE)
func sentence():
	for s in [-1.,1.]:
		var a:=Vector3(3.51*s,0,-3.14)
		stack(a,1.25,4.78,1.31,D)
		wheel(a+Y*3.17+Z*.77,.62,8,SLATE)
		standard(a+Y*4.35+Z*.78,1.08,1.02,RED)
		chain(a+Y*4.62,-Z*3.14+Y*3.71,.18,.61)
		chain(a+Y*2.89+Z*.79,a+Y*.5+Z*.79,.139,.0)
	torus(Vector3(0,3.24,-3.14),.52,.094,LIP)
func pyre():
	var eye:=Vector3(0.,2.18,-4.72)
	stack(eye-Y*2.18,1.81,2.48,1.26)
	torus(eye+Z*.75,1.77,.21,B)
	disc(eye+Z*.77,.87,.24,RED)
	disc(eye+Z*.94,.66,.14,ORE,.99)
	for j in 12:
		var b:=Basis(Z,j*TAU/12.)
		box(eye+Z*.77+b.x*2.14,.56,.19,.27,GOLD,.58,b)
	for s in [-1.,1.]:
		_lamp(Vector3(4.*s,0,-2.6),1.5)
		standard(eye+X*2.61*s+Y*.73,1.22,2.41,RED)
		bar(eye+X*2.61*s+Y*.73,eye+X*1.46*s+Y*.73,.137,B)
func coal():
	_rails(-Z*3.78,1)
	wagon(Vector3(-2.78,.081,-3.78))
	wagon(Vector3(1.14,.081,-3.78))
	_lamp(Vector3(4.58,0.,-2.16))
func landing():
	_mooring(Vector3(-4.,0.,-2.9),1.)
	_lamp(Vector3(4.7,0.,-2.61))
func stocks():
	_rack(Vector3(-2.51,0,-3.78))
	_rack(Vector3(2.51,0,-3.78))
	_lamp(Vector3(0.,0.,-4.27),.83)
func dike():
	for s in [-1.,1.]:
		var a:=Vector3(3.91*s,0,-3.4)
		stack(a,1.33,2.16,1.61)
		pipe(a+Y*2.51,Vector3(0.,2.51,-3.4),.31)
		pipe(a+Y*2.51,a+Y*.22,.28)
		wheel(a+Y*1.16+Z*.87,.79,8,LIP,s*.53)
		vent(a+Y*2.67,.87)
func wharf():
	_mooring(Vector3(-4.31,0,-3.),1.)
	_mooring(Vector3(4.31,0,-3.),-1.)
	_lamp(Vector3(-2.24,0,-3.92))
func winch():
	gantry(Vector3(0,0,-3.5),8.,5.11)
	for side in [-1.,1.]:standard(Vector3(3.9*side,4.06,-2.68),.92,1.94,TEAL)
func maw():
	for s in [-1.,1.]:
		var a:=Vector3(3.56*s,0,-3.49)
		stack(a,1.38,4.16,1.61)
		bar(a+Y*4.18,Vector3(s*.43,5.44,-3.49),.71,PLATE,.98)
		bar(a+Y*4.56,Vector3(s*.46,5.82,-3.49),.22,GOLD,1.13)
		standard(a+Y*3.91+Z*.93,1.25,2.59,RED)
		_lamp(a+Z*2.32,1.25)
func watch():
	_rack(Vector3(-3.26,0.,-3.6))
	stack(Vector3(3.69,0.,-3.72),1.04,3.6,1.04)
	standard(Vector3(3.69,3.5,-3.12),1.36,2.5,RED)
	for i in 5:brazed_tile(Vector3(i*.89-1.78,0.,1.64),.82,.72,EDGE)
func bastion():
	for s in [-1.,1.]:
		stack(Vector3(s*4.32,0,-2.73),1.86,3.24,1.36,SLATE)
		for k in [-1.,1.]:box(Vector3(s*4.32+k*.6,3.54,-2.73),.55,.72,1.39,D)
		_lamp(Vector3(s*4.32,0,-.87),.79)
func race():
	_rails(Vector3(0,0,-3.85),1)
	wagon(Vector3(-1.82,.081,-3.85))
	for s in [-1.,1.]:_lamp(Vector3(4.62*s,0,-2.14))
func twin_rail():
	_rails(-Z*1.57,2)
	for s in [-1.,1.]:
		wagon(Vector3(4.12*s,.081,-1.57*s))
		_lamp(Vector3(3.98*s,0,-3.82))
func bellows():
	oven(Vector3(-2.23,0,-3.98),.82)
	var at:=Vector3(2.61,0,-3.9)
	stack(at,2.21,2.83,1.82)
	wheel(at+Y*1.47+Z*1.06,1.39,11,B,.86)
	pipe(at+Y*2.33,-Z*3.9+Y*2.33,.23)
	vent(at+Y*2.89,1.15)
