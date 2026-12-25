extends RefCounted
## Each point is (world x, world z, half-width). The same centre lines
## drive the cross-sections, current texture and reconstruction after load.

# Match the adjacent basin treads. Mixed step sizes leave tiny lips at
# confluences that repeatedly catch the capsule when floor snap is active.
const SHOAL:=.18
const TREAD:=.47

static func make(lagoon:Vector2, sink:Vector2, bend:Vector2)->Array:
	var join:=Vector3(-2.1,9.65,1.62)
	var lake:=Vector3(lagoon.x,lagoon.y,2.1)
	var mid:=Vector3(bend.x,bend.y,2.9)
	var end:=Vector3(sink.x,sink.y,3.65)
	return [
		PackedVector3Array([Vector3(-2.55,13.48,1.68),Vector3(-1.2,12.1,1.36),join]),
		PackedVector3Array([Vector3(-10.46,10.55,1.34),Vector3(-9.46,8.48,1.19),Vector3(-7.,8.32,1.32),Vector3(-4.7,9.95,1.20),join]),
		PackedVector3Array([join,Vector3(.6,9.15,1.7),Vector3(3.4,9.42,1.37),Vector3(5.9,8.55,1.63),Vector3(6.86,6.34,1.87),lake]),
		PackedVector3Array([lake,Vector3(13.2,3.,2.32),Vector3(15.9,5.02,1.98),Vector3(17.46,8.56,2.38),
			Vector3(20.4,10.72,2.83),mid.lerp(Vector3(20.4,10.72,2.83),.52)+Vector3(-.3,1.33,-.5),mid,
			mid.lerp(end,.49)+Vector3(.62,-1.27,-.33),end])
	]

static func xy(p:Vector3)->Vector2:
	return Vector2(p.x,p.y)

static func open_valley(p,lines:Array):
	# Downstream water lies inside its own broad valley. Leave the rim intact
	# next to the two authored springs and their supporting cliff columns.
	var line:PackedVector3Array=lines.back()
	for j in range(1,line.size()):
		var a:=xy(line[j-1])
		var b:=xy(line[j])
		var n:=ceili(a.distance_to(b)/2.)
		for k in n+1:
			p._carve(a.lerp(b,float(k)/n),9.75)
	p._carve(xy(line[-1]),17.)

static func cut(p,lines:Array):
	for line in lines:
		for j in range(1,line.size()):
			var u:Vector3=line[j-1]
			var v:Vector3=line[j]
			var a:=xy(u)
			var b:=xy(v)
			var rad:=maxf(u.z,v.z)+1.5
			var lo:=a.min(b)-Vector2.ONE*rad
			var hi:=a.max(b)+Vector2.ONE*rad
			for z in range(floori(lo.y),ceili(hi.y)):
				for x in range(floori(lo.x),ceili(hi.x)):
					var idx:int=p.cell(x,z)
					if p.solid[idx] or p.clear[idx]:continue
					var at:=Vector2(x+.5,z+.5)
					var s:=clampf((at-a).dot(b-a)/a.distance_squared_to(b),0.,1.)
					var reach:float=lerpf(u.z,v.z,s)-at.distance_to(a.lerp(b,s))+.53*p.noise.get_noise_2d(4.*x,4.*z)
					if reach<=0.:continue
					var bed:=SHOAL+TREAD*minf(5.,floorf(reach*1.19))
					p.water[idx]=maxf(p.water[idx],bed)
					p.height[idx]=-p.water[idx]
	# Cap differences on both banks of each deep channel. This includes
	# places where a wide oxbow meets a narrow cut.
	for direction in [1,-1]:
		for i in range(p.N+1,p.N*p.N-p.N-1) if direction==1 else range(p.N*p.N-p.N-2,p.N,-1):
			if p.water[i]<=0.:continue
			for j in [i-direction,i-p.N*direction]:
				if p.solid[j]:continue
				p.water[i]=minf(p.water[i],SHOAL if p.water[j]<=0. else p.water[j]+TREAD)
			p.height[i]=-p.water[i]
