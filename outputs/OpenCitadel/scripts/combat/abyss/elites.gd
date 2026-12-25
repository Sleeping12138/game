extends "moves.gd"

func setup():
	match id:
		16:_armour()
		17:_scorpion()
		19:_ape()
		20:_furnace()
		21:_prism()
		22:_crab()

func _armour():
	var p=a.src
	var v=a.dir
	if k==0:
		curve(1.2,.43,2.63)
		move_to(p+v*10.6,1.2,2.41)
		a.wall=a.stop and world.ground(a.dest+v*.99)>5.
		a.move_end=1.2+maxf(.15,flat(a.dest-p).length()/9.28)
		a.time=a.move_end+.17
		path("roll",p,a.dest,1.175,1.2,a.move_end,Vector3.ZERO,{"height":1.48})
	elif k==1:
		curve(1.16,.555,1.98)
		a.frames=[[0.,0.],[.77,.365],[.96,.442],[1.2,.567],[1.44,.65],[1.98,1.]]
		hit("spade",Z.fan(p,-v,2.43,PI*.5,.49),.94,.26,{"height":.77,"family":1})
		disc("breaker",world.ray(p,p-a.right*1.93),1.07,1.42,.15,{"height":.72,"family":0,"scale":1.25,"amount":9})
	else:
		curve(1.,.535,1.7)
		disc("burst",p,2.02,1.,.19,{"force":1.2,"height":1.17,"scale":1.38})

func _scorpion():
	var p=a.src
	var v=a.dir
	match k:
		0:
			curve(.91,.522,1.83)
			a.frames=[[0.,0.],[.63,.366],[.91,.522],[1.27,.663],[1.83,1.]]
			for i in 2:
				var s=-1.+2.*i
				var start=p+v*.66+a.right*s*1.18
				var end=world.ray(start,p+v*2.25-a.right*s*.29)
				hit("shear",Z.strip(start,end,.72),.91 if i==0 else 1.05,.14,{"delay":i*.22,"side":s,"height":1.14})
		1:
			curve(.995,.558,1.71)
			a.frames=[[0.,0.],[.65,.35],[.84,.43],[.995,.558],[1.5,.662],[1.71,.718]]
			a.needle=world.ray(p,p+v*clampf(flat(a.point-p).length(),1.21,4.32))
			disc("jab",a.needle,.965,.995,.145,{"height":2.57,"scale":1.13})
			a.again=a.part==0 and u.far>1.21
			u.far=0.
		2:
			curve(1.19,.534,1.94)
			a.frames=[[0.,0.],[.77,.347],[1.02,.43],[1.38,.61],[1.94,1.]]
			hit("whip",Z.fan(p,-v,4.34,1.185,.75),1.02,.366,{"height":.67})
			u.rear=0.

func _ape():
	var p=a.src
	var v=a.dir
	var speed=DB.RAGE_TIMING if u.enraged else 1.
	match k:
		0:
			var one=.92*speed
			var two=one+.46*speed
			curve(one,.536,two+.63*speed)
			a.frames=[[0.,0.],[one*.7,.353],[one,.536],[two-.19,.629],[two,.717],[a.time,1.]]
			for hand in 2:
				var x=-1.+hand*2.
				var q=world.ray(p,p+v*2.13+a.right*x*.8)
				disc("fist",q,1.17,one if hand==0 else two-.24,.123,{"delay":hand*.24,"side":x,"scale":1.23,"height":1.16})
		1:
			# Anticipation and landing remain fully readable in a frenzy.
			curve(1.67,.605,1.67+.77*speed)
			a.frames=[[0.,0.],[.66,.312],[.77,.337],[1.17,.46],[1.42,.52],[1.67,.605],[a.time,1.]]
			move_to(approach(a.point,7.58)-v*.59,.77,1.67)
			disc("leap",a.dest,2.51,1.67,.15,{"scale":1.73,"height":1.08})
		2:
			var when=.97*speed
			curve(when,.555,when+.97*speed)
			a.frames=[[0.,0.],[when*.46,.24],[when*.73,.39],[when,.555],[a.time,1.]]
			var q=world.ray(p,a.point,.54)
			disc("boulder",q,1.52,when+.94,.14,{"flight":.94,"arc":1.81,"socket":"boulder_socket",
				"height":1.18,"mesh":u.info.slug+"_boulder","scale":1.16})
		3:
			curve(1.52,.55,2.62)
			a.frames=[[0.,0.],[.77,.317],[1.313,.438],[1.52,.55],[2.25,.67],[2.62,1.]]
			var hub=world.ray(p,p+v*1.76)
			disc("wave",hub,7.58,1.52,1.21,{"mode":"ring","width":.61,"height":.42,"scale":1.6})

func _furnace():
	var p=a.src
	var v=a.dir
	match k:
		0:
			curve(1.37,.43,3.26)
			a.frames=[[0.,0.],[.73,.22],[1.37,.43],[2.61,.719],[3.26,1.]]
			hit("furnace",Z.fan(p,v,7.31,.598,1.19),1.37,1.24,{"mode":"turn","width":.52,"height":1.47})
		1:
			curve(.94,.51,2.28)
			a.frames=[[0.,0.],[.62,.34],[.94,.51],[1.24,.658],[2.28,1.]]
			for i in 3:
				# All three land ahead of the door. The opposite flank stays open.
				var lane=clampf(flat(a.point-p).length(),3.4,6.35)
				var offset=0. if i==0 else (2.19 if i==1 else -2.19)
				var q=world.ray(p,p+v*(lane-(.79 if i>0 else 0.))+a.right*offset)
				if flat(q-p).length()<2.13:continue
				disc("droplet",q,1.02,1.94,3.54,{"delay":i*.15,"flight":1.,"arc":2.12,"socket":"smoke"+str(i),
					"scale":1.08,"height":.44,"interval":DB.HEAT_INTERVAL})
		2:
			curve(.79,.548,1.52)
			move_to(p+v*.48,.59,.79)
			hit("door",Z.fan(p,v,3.26,.47,.67),.73,.19,{"force":.59,"height":1.6,"family":1})
			u.close=0.

func _triangle(center:Vector3)->Array:
	var exit=flat(u.spawn-center).normalized()
	if exit.length_squared()<.01:exit=-a.dir
	for i in [0,1,-1,2,-2,3,-3,4]:
		var front=exit.rotated(UP,i*PI/4.)
		var across=UP.cross(front)
		var gate=center+front*1.73
		var pts=[gate-across*2.52,center-front*2.75,gate+across*2.52]
		var clear=true
		if not world.open(gate,.83) or not world.open(center+front*3.93,.77):continue
		for j in 3:
			if not world.open(pts[j],.56) or not world.clear(pts[j],pts[(j+1)%3]):clear=false
			pts[j]=world.snap(pts[j])
		if clear:return pts
	return []

func _prism():
	var p=a.src
	var v=a.dir
	var q=a.point
	var nodes=[]
	var endpoints=[]
	var back=false
	if k==1:
		nodes=_triangle(q)
		if nodes.is_empty():
			a.fallback=true
			u.special=u.info.moves[0]
	if k==0 or (k==1 and nodes.is_empty()):
		var depth=clampf(flat(q-p).length(),2.4,6.12)
		for x in [-1.,1.]:
			var m=world.ray(p,p+v*depth+a.right*2.64*x)
			nodes.append(m)
		var last=world.ray(nodes[1],nodes[1]+v*2.83-a.right*1.95)
		endpoints=[p,nodes[0],nodes[1],last]
		curve(1.45,.538,2.28)
		for i in 3:
			hit("refraction",Z.strip(endpoints[i],endpoints[i+1],.36),1.45,.31,{"group":"reflected","height":1.34,"seg":i})
	elif k==1:
		curve(1.36,.514,2.76)
		for i in 2:
			hit("triangle",Z.strip(nodes[i],nodes[i+1],.39),1.36,.68-i*.26,{"group":"triangle","delay":i*.26,"height":1.34,"seg":i})
		hit("gap",Z.strip(nodes[0],nodes[2],.1),1.35,.71,{"amount":0})
	else:
		back=true
		curve(1.12,.454,2.73)
		for i in 3:
			var dir=v.rotated(UP,(i-1)*.752)
			var node=world.ray(p,p+dir*clampf(flat(q-p).length()+1.21,3.22,6.26))
			nodes.append(node)
			hit("mirror",Z.strip(node,p+dir*.81,.45),1.12,.58,{"mode":"reel","delay":i*.28,"seg":i,"height":1.27})
	a.placements=nodes
	a.mirrors=[]
	a.origins=[]
	a.bases=[]
	for i in nodes.size():
		var t=u.bone("mirror"+str(i))
		a.mirrors.append(t)
		a.origins.append(t)
		var normal=-v
		if endpoints.size()>0:
			normal=flat((endpoints[i]-nodes[i]).normalized()+(endpoints[i+2]-nodes[i]).normalized()).normalized()
		elif not back:normal=flat(q-nodes[i]).normalized()
		a.bases.append(Basis(UP,atan2(normal.x,normal.z))*Basis(Vector3.FORWARD,(i-1.1)*.18))

func _crab():
	var p=a.src
	var v=a.dir
	if k==0:
		var delta=a.point-p
		var along=delta.dot(u.shore)
		var side=signf(along) if absf(along)>.32 else float(u.side)
		var normal=UP.cross(u.shore)
		u.face=normal if delta.dot(normal)>=0. else -normal
		a.dir=u.face
		var dest=p+u.shore*side*clampf(absf(along)+1.,2.,6.5)
		move_to(dest,.97,1.62)
		if flat(a.dest-p).length()<1.:move_to(p-(dest-p),.97,1.62)
		curve(.97,.436,1.97)
		a.frames=[[0.,0.],[.77,.35],[.97,.436],[1.62,.667],[1.97,1.]]
		path("skate",p,a.dest,1.38,.97,1.62,u.face*.51,{"height":1.14,"family":2})
	elif k==1:
		u.face=v.rotated(UP,.198)
		curve(1.01,.562,1.7)
		var end=world.ray(p,p+v*4.41)
		hit("pinch",Z.strip(p+v*.83,end,.624),.875,.205,{"height":.98,"force":-.85,"mode":"extend"})
	else:
		curve(1.15,.557,1.82)
		a.frames=[[0.,0.],[.68,.354],[.96,.43],[1.15,.557],[1.82,.678]]
		for x in [-1.,1.]:
			var q=world.ray(p,p+v*(2.41 if x<0. else 1.91)+a.right*x*1.015)
			disc("crush",q,1.46,1.15,.18,{"group":"twin","side":x,"scale":1.48,"height":.91,"family":2})

func effect(_pose:float)->Array:
	if id==16 and k==0:
		if u.age<a.move_at:return ["curl",u.age/a.move_at]
		if u.age<a.move_end:return ["rolling",fposmod((u.age-a.move_at)*1.57,1.)]
		return ["rolling",.991]
	if id==21:
		for i in a.placements.size():
			var t=smoothstep(.1*i,.63+i*.1,u.age)
			if k==2:
				t*=1.-clampf((u.age-1.12-i*.28)/.58,0.,1.)
			else:t*=1.-smoothstep(a.time-.47,a.time,u.age)
			var origin:Transform3D=a.origins[i]
			var pos=a.placements[i]+UP*1.13
			var pose=Transform3D(a.bases[i],pos)
			a.mirrors[i]=origin.interpolate_with(pose,t)
	return []

func finish():
	match id:
		16:
			if k==0:
				if a.wall:u.pose("overturned",2.16,true,"right")
				else:u.pose("winded",1.43,true)
			else:u.rest(.94)
		17:
			if k==1 and a.again and flat(target()-u.p).length()>2.5:
				start(1,1)
			elif k==1 and not a.hits.get("landed",false):
				u.pose("embedded",2.,true,"unpin")
			else:u.rest(1.03)
		19:
			if k==3:u.pose("pant",1.91,true)
			else:u.rest(1.17*(DB.RAGE_TIMING if u.enraged else 1.))
		20:
			if k in [0,1]:u.heat+=1
			if u.heat>=3:c.vent(u)
			else:u.rest(1.06)
		21:
			if k in [0,1]:u.beams+=1
			if u.beams>=2:u.pose("misaligned",.61,true,"exposed")
			else:u.rest(1.26)
		22:
			if k==2:u.pose("buried",1.65,true,"pull_free")
			else:u.rest(1.12)
