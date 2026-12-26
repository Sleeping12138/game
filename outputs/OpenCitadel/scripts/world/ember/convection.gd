extends RefCounted
## Immutable, per-level velocity texture. Neither the chart nor physics needs it.
## Fit a principal axis through wet neighbours. Orient its sign by circulation
## around the city, or around the local crucible when inside its own moat.
const Plan = preload("plan.gd")
const NEIGHBOURS = [Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(-1,1),
	Vector2i(2,0),Vector2i(0,2),Vector2i(2,1),Vector2i(1,2),Vector2i(-1,2),Vector2i(-2,1)]
static func texture(points:PackedVector2Array, heat:Image, districts:Dictionary) -> ImageTexture:
	var rgb := Image.create_empty(Plan.N,Plan.N,false,Image.FORMAT_RGB8)
	rgb.fill(Color(.5,.5,0.))
	var kernel := []
	for offset in NEIGHBOURS:
		var d := Vector2(offset).normalized()
		kernel.append([offset,Vector2(d.x*d.x-d.y*d.y,2.*d.x*d.y)])
	var pivot:Vector2=districts.foundry
	var island:Vector2=districts.cache_b
	for pt in points:
		var xy:=Vector2i(pt)+Vector2i.ONE*Plan.HALF
		if xy.x<2 or xy.y<2 or xy.x>=Plan.N-2 or xy.y>=Plan.N-2:continue
		var mass:=0.
		var axes:=Vector2.ZERO
		for j in kernel.size():
			var offset:Vector2i=kernel[j][0]
			var pair:=heat.get_pixelv(xy+offset).r+heat.get_pixelv(xy-offset).r
			if j<4:mass+=pair
			axes+=kernel[j][1]*pair
		var radial:=pt+Vector2(.5,.5)
		if radial.distance_squared_to(pivot)<222.:radial-=pivot
		elif radial.distance_squared_to(island)<162.:radial-=island
		var drift:=radial.orthogonal().normalized()
		var main:=Vector2.from_angle(axes.angle()*.5)
		if main.dot(drift)<0.:main=-main
		# A narrow, cool meniscus slows fragments of rock at either bank.
		var speed:=.27+.73*smoothstep(2.,8.,mass)
		var flow:=drift.lerp(main,.81*smoothstep(.1,3.1,axes.length())).normalized()*speed
		rgb.set_pixelv(xy,Color(.5+.49*flow.x,.5+.49*flow.y,mass*.125))
	return ImageTexture.create_from_image(rgb)
