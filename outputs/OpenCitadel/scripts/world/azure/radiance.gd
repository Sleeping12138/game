extends RefCounted
## Unlit pixel materials share a single world-space light field and a
## current field. Rebuild at load from the immutable layout, never per tick.
const Plan=preload("plan.gd")
const Relics=preload("relics.gd")
const SIZE:=Plan.N
const ORIGIN:=Vector2.ONE*Plan.HALF
var irradiance:=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGBA8)
var current:=Image.create_empty(SIZE,SIZE,false,Image.FORMAT_RGB8)

func _glow(at:Vector2,r:float,color:Color):
	var center:=at+ORIGIN-Vector2.ONE*.5
	var low:=(center-Vector2.ONE*r).floor().max(Vector2.ZERO)
	var high:=(center+Vector2.ONE*r).ceil().min(Vector2.ONE*(SIZE-1))
	for z in range(int(low.y),int(high.y)+1):
		for x in range(int(low.x),int(high.x)+1):
			var w:=1.-Vector2(x,z).distance_to(center)/r
			if w<=0.:continue
			var tint:=color*(w*w*(3.-2.*w))
			var prev:=irradiance.get_pixel(x,z)
			irradiance.set_pixel(x,z,Color(maxf(prev.r,tint.r),maxf(prev.g,tint.g),maxf(prev.b,tint.b),prev.a))

func _stream(line:PackedVector3Array):
	for j in range(1,line.size()):
		var a:=Plan.River.xy(line[j-1])+ORIGIN
		var b:=Plan.River.xy(line[j])+ORIGIN
		var direction:=a.direction_to(b)
		var r:=maxf(line[j-1].z,line[j].z)+.9
		var lo:=a.min(b)-Vector2.ONE*r
		var hi:=a.max(b)+Vector2.ONE*r
		for z in range(floori(lo.y),ceili(hi.y)):
			for x in range(floori(lo.x),ceili(hi.x)):
				var p:=Vector2(x+.5,z+.5)
				var near:=Geometry2D.get_closest_point_to_segment(p,a,b)
				var weight:=1.-smoothstep(.2,r,p.distance_to(near))
				if weight<=0.:continue
				var old:=current.get_pixel(x,z)
				var dir:=(Vector2(old.r-.5,old.g-.5)*2.*old.b+direction*weight).normalized()
				current.set_pixel(x,z,Color(.5+.5*dir.x,.5+.5*dir.y,maxf(weight,old.b)))

func bake(layout:Dictionary,stone:ShaderMaterial,water:ShaderMaterial):
	var wet:=PackedVector2Array()
	if layout.has("boss"):
		var gate:Vector3=layout.boss-Relics.ROOM.z*(preload("res://scripts/world/boss_arena.gd").AZURE+2.4)
		_glow(Vector2(gate.x,gate.z),7.38,Color("8045ec"))
	if layout.has("sink"):water.set_shader_parameter("sink_center",layout.sink)
	current.fill(Color(.5,.5,0.))
	for line in layout.get("rivers",[]): _stream(line)
	for room in layout.get("hollows",[]):
		var veil:bool=room.kind=="veil"
		var at:Vector3=room.mouth-room.axis
		_glow(Vector2(at.x,at.z),5.94,Color("28cced") if veil else Color("ef863c"))
		_glow(Vector2(room.prize.x,room.prize.z),5.1,Color("88e1ff") if veil else Color("e99555"))
	for t in layout.tiles:
		for z in 8:
			for x in 8:
				var i:=(z+1)*10+x+1
				if t.depth[i]<=0.:continue
				var p:=Vector2(t.pos.x+x-4,t.pos.z+z-4)+ORIGIN
				var lit:=irradiance.get_pixel(int(p.x),int(p.y))
				lit.a=1.
				irradiance.set_pixel(int(p.x),int(p.y),lit)
				if minf(minf(t.depth[i-1],t.depth[i+1]),minf(t.depth[i-10],t.depth[i+10]))<=0.:
					wet.append(p)
		for site in t.get("works",[]):
			var p:=Vector2(site.pos.x,site.pos.z)
			match site.kind:
				"mine","foundry": _glow(p,4.3,Color("da762f"))
				"veins": _glow(p,9.,Color("6d40db"))
		for f in t.falls:
			_glow(Vector2(f.at.x,f.at.z),4.9,Color("35bfdb"))
		for a in t.decor:
			var p:=Vector2(a.pos.x,a.pos.z)
			var s:float=a.scale
			match a.kind:
				"crystal": _glow(p,6.08*s,Color("684bfb")*minf(1.,s*1.35))
				"mushroom": _glow(p,2.94*s,Color("179799"))
				"canopy": _glow(p,5.46*s,Color("20cca8"))
				"amethyst": _glow(p,6.32*s,Color("9839fc"))
				"spire": _glow(p,4.4*s,Color("287eb7"))
				"fern":_glow(p,1.34*s,Color("03645b"))
				"mine","heart":
					for light in Relics.lights(a.kind):_glow(p+light[0],light[2],light[1])
	# A narrow graded band carries rippled light over shore rock and walls.
	for p in wet:
		for z in range(maxi(0,int(p.y)-4),mini(SIZE,int(p.y)+5)):
			for x in range(maxi(0,int(p.x)-4),mini(SIZE,int(p.x)+5)):
				var v:=irradiance.get_pixel(x,z)
				var w:=1.-smoothstep(0.,4.4,p.distance_to(Vector2(x,z)))
				if w>v.a:
					v.a=w
					irradiance.set_pixel(x,z,v)
	var lighting:=ImageTexture.create_from_image(irradiance)
	for m in [stone,water]:
		m.set_shader_parameter("radiance_field",lighting)
		m.set_shader_parameter("field_scale",1./SIZE)
	water.set_shader_parameter("current_field",ImageTexture.create_from_image(current))
