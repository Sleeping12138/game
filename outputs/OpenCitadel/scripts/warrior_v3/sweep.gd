extends RefCounted
## The renderer and the sweep consume the same five points, in world space.
## Points stay in run.d for the next physics tick, including after a save.
const Enemies=preload("res://data/enemies.gd")
const UP=Vector3.UP

func sample(p)->PackedVector3Array:
	var frame:Transform3D=p.blade_frame()
	var end:float=p.avatar.blade_reach
	var length:=end-.28
	var axis:=frame.basis.y
	var h:=frame.origin+axis*.28
	return PackedVector3Array([h+axis*length*.4714,h,h+axis*length*.7372,frame.origin+axis*end,h+axis*length*.2368])

func detect(w,current:PackedVector3Array,slam:bool):
	var s=w.s
	var a=w.spec
	var pivot:Vector3=w.p.global_position+UP*.9*w.p.body.scale.y
	var prev:PackedVector3Array=s.get("last_path",current)
	if s.phase>=a.active.x and s.phase<=a.active.y and not w.c._hero_safe:
		var theta:float=s.angle-s.get("last_angle",0.) if s.action==6 else 0.
		var steps:=clampi(ceili(absf(theta)/deg_to_rad(10.)),1,16)
		var last:=prev
		for i in range(1,steps):
			var slice:=PackedVector3Array()
			var u:=float(i)/steps
			var axis=UP.cross(w.p.face).normalized()
			var start:Vector3=s.get("last_pivot",pivot)
			for j in current.size():
				var v0=(prev[j]-start).rotated(axis,theta*u)
				var v1=(current[j]-pivot).rotated(axis,theta*(u-1.))
				slice.append(start.lerp(pivot,u)+v0.lerp(v1,u))
			_segment(w,last,slice,false)
			last=slice
		_segment(w,last,current,slam)
		var c=w.c
		var pos=w.p.global_position
		var origin=pos+UP*.86
		c._objects(pos,origin,c._sheet.reach,w.p.face)
	s.last_angle=s.angle
	s.last_pivot=pivot
	s.last_path=current

func _segment(w,prev:PackedVector3Array,points:PackedVector3Array,slam:bool):
	var c=w.c
	var p=w.p
	var s=w.s
	var a=w.spec
	var origin:Vector3=p.global_position+UP*.88*p.body.scale.y
	var reach:float=c._sheet.reach
	var wheel:bool=s.action==6
	var cone=cos(deg_to_rad(a.arc*.5))
	var pad:=.175
	if wheel:pad+=maxf(0.,a.radius-.935)
	if s.action==5:pad+=.19*s.ratio
	var scale:float=p.body.scale.y
	pad*=scale
	# The physical tip drives the path. Continue its line along the selected
	# item's effective attack range without swinging a second invisible arc.
	var edge:Vector3=(points[3]-points[1]).normalized()
	var endpoint:Vector3=points[3]+edge*maxf(0.,reach-scale*.3-p.global_position.distance_to(points[3]))
	for e in c.near:
		if c.state.hit.has(e.id) or not c._target(e,-INF,INF):continue
		var delta:Vector3=c.flat(e.pos-p.global_position)
		var body=Enemies.TYPES[e.kind]
		var radius:float=body.r
		var dist:=delta.length()
		if dist>reach+radius and not slam:continue
		if not wheel and dist>.01 and delta.dot(p.face)<dist*cone:continue
		var floor_at:Vector3=e.pos+UP*e.lift
		var bottom:=floor_at+UP*minf(radius,body.h*.5)
		var top:=floor_at+UP*maxf(body.h-radius,body.h*.5)
		# Tiny monsters can have an almost spherical capsule.
		if top.distance_squared_to(bottom)<.000001:top+=UP*.002
		var limit:float=(radius+pad)*(radius+pad)
		var point=null
		if dist<=reach+radius:
			var pair=Geometry3D.get_closest_points_between_segments(points[1],endpoint,bottom,top)
			if pair[0].distance_squared_to(pair[1])<=limit:point=pair[1]
			else:
				for j in points.size():
					pair=Geometry3D.get_closest_points_between_segments(prev[j],points[j],bottom,top)
					if pair[0].distance_squared_to(pair[1])<=limit:
						point=pair[1]
						break
		if point==null and slam and absf(p.global_position.y-floor_at.y)<.85 and dist<=scale*(1.32+.84*s.ratio)+radius:
			point=bottom
		if point!=null and c.melee_line(origin,point):w.strike(e,point)

