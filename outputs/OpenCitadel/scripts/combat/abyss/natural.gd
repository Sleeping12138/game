extends "moves.gd"
## The fifteen smaller inhabitants of the mine.
func setup():
	var p=a.src
	var v=a.dir
	var q=a.point
	var dist=flat(q-p).length()
	match id:
		1:
			curve(.62,.427,1.39)
			move_to(p+v*clampf(dist+.31,.76,3.95),.62,.96)
			a.frames=[[0.,0.],[.48,.345],[.62,.427],[.82,.568],[.96,.747],[1.39,1.]]
			path("bite",p,a.dest,.53,.62,.96,v*.41,{"height":.98})
		2:
			curve(.84,.45,1.72)
			move_to(p+v*clampf(dist+1.31,1.45,7.16),.84,1.39)
			a.frames=[[0.,0.],[.67,.36],[.84,.47],[1.15,.59],[1.39,.72],[1.72,.98]]
			path("dive",p,a.dest,.62,.84,1.39,Vector3.ZERO,{"height":1.19})
		3:
			curve(.81,.534,1.61)
			disc("slime",q,1.22,1.49,3.6,{"flight":.68,"arc":1.58,"socket":"mouth","family":0,"height":.41})
		4:
			var dest=approach(q,5.69)-v*.51
			if dist<.81:dest=p
			var dur=clampf(flat(dest-p).length()/6.,.35,.97)
			move_to(dest,.53,.53+dur,true,true)
			a.move_end=.53+flat(a.dest-p).length()/6.+.002
			a.emerge=a.move_end+.28
			a.release=a.emerge+.42
			a.time=a.release+.69
			a.frames=[[0.,0.],[a.emerge,.07],[a.emerge+.25,.37],[a.release,.565],[a.time,1.]]
			hit("tunnel",Z.strip(p,a.dest,.36),.53,maxf(.12,a.move_end-.53),{"amount":0,"mode":"body"})
			if not a.stop:
				var center=world.ray(a.dest,a.dest+v*.58)
				disc("drill",center,1.04,a.release,.13,{"height":1.28})
			else:a.time=a.emerge+.01
		5:
			curve(.77,.558,1.45)
			move_to(p+v*clampf(dist-.78,0.,.96),.55,.77)
			hit("jaw",Z.fan(a.dest,v,1.28,.87),.74,.16,{"height":.83,"at":a.dest+v*.74})
		6:
			curve(.95,.538,1.66)
			# The head faces away. The C-shaped chain uncoils over the rear arc.
			hit("hook",Z.fan(p,-v,2.36,1.17,.56),.82,.255,{"height":.59})
		7:
			if k==0:
				curve(.84,.517,1.44)
				move_to(p+v*clampf(dist-1.31,0.,.54),.49,.78)
				hit("swing",Z.fan(a.dest,v,1.87,1.27),.775,.153,{"height":1.05})
			else:
				curve(1.17,.553,1.64)
				a.frames=[[0.,0.],[.56,.355],[.94,.439],[1.17,.553],[1.64,.69]]
				disc("pick",world.ray(p,p+v*1.065),.96,1.17,.115,{"height":.88,"scale":1.26})
		8:
			curve(1.43,.56,2.15)
			a.frames=[[0.,0.],[.31,.31],[.58,.43],[1.31,.51],[1.43,.56],[2.15,1.]]
			a.spot=disc("flare",q,1.43,1.43,.29,{"height":3.35,"scale":1.35,"lock":.43})
		9:
			if k==0:
				curve(.82,.463,1.59)
				move_to(p+v*clampf(dist-.36,.45,2.36),.82,1.14)
				path("snap",p,a.dest,.86,.82,1.14,v*.44,{"height":1.11})
			else:
				curve(.85,.46,1.54)
				var end=world.ray(p,p+v*3.24)
				hit("tongue",Z.strip(p,end,.425),.85,.21,{"mode":"extend","height":1.18})
		10:
			curve(1.16,.435,3.21)
			var end=world.rail_target(u)
			u.face=aim(end)
			a.dir=u.face
			move_to(end,1.16,3.05,true)
			a.frames=[[0.,0.],[.75,.35],[1.16,.43],[2.81,.67],[3.21,1.]]
			path("cart",p,a.dest,1.01,1.16,3.05,u.face*.85,{"height":1.56,"scale":1.28})
		11:
			curve(.89,.439,1.71)
			move_to(p+v*clampf(dist+.14,.66,4.82),.89,1.33)
			a.frames=[[0.,0.],[.68,.36],[.89,.438],[1.15,.56],[1.33,.74],[1.71,1.]]
			path("fish",p,a.dest,.66,.89,1.33,v*.28,{"height":1.08})
			u.sense=0.
		12:
			var when=.885 if k==0 else .706
			curve(when,.554,1.59 if k==0 else 1.219)
			var air=clampf(.52+dist*.042,.62,.9)
			var goal=land(q)
			a.rock=disc("ore",goal,.94 if k==0 else .775,when+air,.094,{
				"flight":air,"arc":1.25+dist*.144,"socket":"ore_socket","height":.91,
				"mesh":u.info.slug+"_ore","scale":1.03 if k==0 else .85,"family":0})
		13:
			curve(1.15,.54,1.86)
			a.projectile=bolt("arrow",p,p+v*12.4,.345,1.15,16.5,{"lift":.99,"lock":.38})
			a.frames=[[0.,0.],[.35,.291],[.98,.435],[1.15,.54],[1.86,1.]]
		14:
			curve(1.06,.526,2.07)
			hit("gas",Z.fan(p,v,4.36,.788),1.06,2.66,{"height":.52,"interval":DB.GAS_INTERVAL,"family":4})
		15:
			curve(1.84,.52,2.54)
			a.frames=[[0.,0.],[.48,.22],[1.23,.36],[1.6,.429],[1.84,.52],[2.54,1.]]
			hit("pull",Z.fan(p,v,4.95,.59),.54,.657,{"height":.96,"amount":0})
			disc("spin",p,1.935,.87,.21,{"height":.82,"delay":.97,"family":7})

func effect(_pose:float)->Array:
	var t=u.age
	match id:
		4:
			u.targetable=t<.27 or t>a.move_end+.18
			if t<.53:return ["submerge",t/.53]
			if t<a.move_end:return ["tunnel",fposmod(t,.5)*2.]
			if t<a.emerge:return ["emerge",clampf((t-a.move_end)/.28,0.,1.)]
		8:
			if t<.43:
				a.spot.shape.p=target()
				a.spot.at=a.spot.shape.p
			u.exposed=t>=.24 and not a.on
		10:
			if t>1.25 and t<2.91:return ["walk",fposmod(t*2.12,1.)]
		13:
			if t<.39:
				if not world.clear(u.p,target(),.54,true):
					f.clear(u)
					u.rest(.64)
					u.blocked=.95
					return []
				u.face=aim(target())
				var end=world.ray(u.p,u.p+u.face*12.4,.54,true)
				a.projectile.shape=Z.strip(u.p,end,.345)
				a.projectile.life=maxf(.07,flat(end-u.p).length()/16.5)
			u.exposed=t>.19
		15:
			if t<1.18:return ["attract",t/1.18]
	return []

func finish():
	var miss=not a.hits.get("landed",false)
	match id:
		1:
			if miss:u.pose("brake",.75,true)
			else:u.rest(1.07)
			c.rat_turn(u)
		2:
			if a.stop:u.pose("grounded",1.39,true)
			else:u.pose("glide",1.24,true,"",world.travel(u.p,u.p+u.face*1.24,.44))
		4:
			if a.stop:u.pose("shake",.89,true)
			else:u.rest(1.47)
		6:
			# Resume at the actual uncoiled head-to-tail line, never the
			# trajectory from before the creature turned to sweep.
			u.route.clear()
			u.rest(u.row[6])
		5:
			if miss:u.pose("stuck",1.02,true)
			else:u.rest(1.05)
		7:
			if k==0 and flat(target()-u.p).length()<2.39 and aim(target()).dot(u.face)>.52 and not c.single:
				start(1)
			elif k==1 and miss:u.pose("stuck",.55,true,"pry")
			else:u.rest(1.17)
		9:
			if miss and k==0:u.pose("ajar",.84,true)
			else:u.rest(.91)
		10:u.pose("brake",.52,false,"uncovered")
		11:u.pose("slide",1.36,true,"",a.src)
		12:
			if k==1 and a.part<2:start(1,a.part+1)
			else:u.pose("fetch",1.18 if k==1 else .65,true)
		13:u.pose("exposed",1.23,true)
		14:u.pose("flat",1.42,true)
		15:u.pose("stall",.41,false,"fallen")
		_:u.rest(u.row[6])
