extends "moves.gd"
## The central geode never turns away from the open side of its shell.
## All bearing calculations use the player's last sampled footing.
const RADIUS=preload("res://scripts/world/boss_arena.gd").AZURE+.01
func setup():
	var v=aim(a.point)
	match k:
		0:
			curve(1.16,.478,3.68)
			a.frames=[[0.,0.],[.82,.355],[1.16,.524],[1.61,.653],[2.17,.348],[2.55,.533],[3.68,1.]]
			_volley(v.rotated(UP,-.55),0.,1.16,0)
			a.second=false
		1:
			curve(.98,.438,2.92)
			var m=0
			for j in 3:
				if vein(j).dot(v)>vein(m).dot(v):m=j
			a.vein=m
			for i in 7:
				var p=u.p+vein(m)*(2.06+1.12*i)
				disc("spike",p,.823,.98,.308,{"delay":i*.185,"height":1.65,"scale":.86,"family":0,"vein":m,"slot":i})
		2:
			curve(1.34,.575,5.71)
			a.frames=[[0.,0.],[.87,.382],[1.34,.575],[2.35,.67],[4.31,.813],[5.71,1.]]
			for i in 2:
				var side=-1.+i*2.
				var p=u.p+v.rotated(UP,side*1.067)*5.47
				disc("bud",p,.627,1.34,.1,{"delay":i*.27,"flight":.78,"arc":1.58,"socket":"socket"+str(i*3),
					"amount":0,"scale":.89,"family":0,"wait":1.08+i*.81})
		3:
			curve(.98,.448,3.15)
			a.frames=[[0.,0.],[.64,.35],[.98,.438],[1.429,.499],[1.91,.594],[2.5,.743],[3.15,1.]]
			for j in 3:
				for side in [-1,1]:
					var d=v.rotated(UP,float(j)*PI/3.)*side
					bolt("splinter",world.snap(u.p+d*1.99),u.p+d*RADIUS,.41,.98,9.67,{"delay":.465*j,"family":0,
						"group":"pair"+str(j),"slot":j+(3 if side<0 else 0),"lift":.83,"rising":true})
		4:
			curve(1.33,.438,3.69)
			a.frames=[[0.,0.],[1.,.37],[1.33,.438],[2.98,.712],[3.69,1.]]
			hit("laser",Z.fan(u.p,v,RADIUS,1.16,3.19),1.33,1.63,{"mode":"turn","width":.41,"height":1.36,
				"forward":u.counter%2==1,"family":8})
		5:
			curve(1.21,.487,3.38)
			_shower(v,a.point,0)
			a.second=false
			a.retreat=v.rotated(UP,PI*.5)
			a.initial_axis=v
		6:
			curve(1.31,.508,3.25)
			a.frames=[[0.,0.],[.72,.37],[1.24,.566],[2.64,.65],[3.25,1.]]
			u.exposed=true
			u.special="心核暴露"
		7:
			curve(1.58,.523,4.17)
			a.frames=[[0.,0.],[.81,.349],[1.58,.523],[2.09,.122],[2.72,.36],[3.39,.56],[4.17,1.]]
			_pulse(v,0)
			a.second=false
		8:
			curve(1.25,.471,3.35)
			world.blocks.clear()
			var dir=v
			for i in 5:
				var p=u.p+dir.rotated(UP,sin(1.43*i)*.112)*(RADIUS-1.09-i*1.24)
				disc("collapse",p,1.25,1.25,.142,{"delay":.28*i,"flight":.605,"arc":.1,"from":p+UP*8.4,
					"barrier":i<2,"family":0,"scale":1.38,"height":1.35,"slot":i})
			a.wall=dir

static func vein(j:int)->Vector3:
	var angle=.43+j*TAU/3.
	return Vector3(sin(angle),0.,cos(angle))

func _volley(gap:Vector3,delay:float,wind:float,batch:int):
	# The missing central bullet gives a full safe lane even by the root.
	a.gap=gap
	for i in 6:
		var v=gap.rotated(UP,(float(i)-2.5)*.494+(-.29 if i<3 else .29))
		bolt("rain",world.snap(u.p+v*1.77),u.p+v*RADIUS,.284,wind,8.19,{"family":0,"delay":delay,"group":"wave"+str(batch),
			"slot":i,"lift":.86,"rising":true})

func _shower(v:Vector3,point:Vector3,batch:int):
	point-=u.p
	var radius=clampf(flat(point).length(),2.49,RADIUS-1.84)
	var lane=UP.cross(v)
	for j in [-1,0,1]:
		var p=flat(point) if j==0 else v*radius+lane*2.37*j
		if batch==1:
			# Leave a contiguous, marked-free side after the previous volley.
			# Follow the new stopping distance but retain the original axis,
			# leaving the positive side open even if the hero passed behind.
			p=a.initial_axis*radius+a.retreat*(j-1)*2.23
		p=p.limit_length(RADIUS-1.03)
		if p.length_squared()<3.6:p=v*2.23
		p+=u.p
		disc("stone",p,1.221,1.18,.146,{"flight":.592,"arc":.14,"from":p+UP*7.31,"family":1,
			"scale":1.24,"height":1.47,"group":"stones"+str(batch)})

func _pulse(toward:Vector3,batch:int):
	# Every other 36 degree sector is open. At the outer lip walking to
	# the nearest edge takes <= 0.94 s even at the reduced 3.4 m/s speed.
	# The second group is only placed after the first one has extinguished.
	if batch==0:a.axis=toward
	for j in 5:
		var direction=a.axis.rotated(UP,(2*j+batch)*PI*.2)
		var zone=Z.fan(u.p,direction,RADIUS,PI*.098,1.24)
		hit("echo",zone,1.58-j*.068,.174,{"delay":j*.068,"group":"beat"+str(batch),"scale":1.2,
			"height":1.25,"at":u.p+direction*4.,"slot":j})

func effect(_pose:float)->Array:
	if k==0 and u.age>=1.48 and not a.second:
		a.second=true
		_volley(aim(target()).rotated(UP,.55),0.,1.07,1)
	if k==5 and u.age>=1.5 and not a.second:
		a.second=true
		_shower(aim(target()),target(),1)
	if k==7 and u.age>=1.81 and not a.second:
		a.second=true
		_pulse(aim(target()),1)
	return []

func finish():
	if k in [2,5,8]:
		u.pose("vulnerable" if k==8 else u.neutral(),2.24,true)
		u.special=["根部暴露","裂隙暴露","心核沉寂"][u.phase-1]
	else:u.rest(.83 if u.phase==3 else 1.05)
