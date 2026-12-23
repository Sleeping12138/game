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

# Trigger the imprint at the authored landing frame. Recheck line of sight,
# elevation and contact on each pulse, including at low frame rates.
func slam(w):
	var s=w.s
	var a=w.spec
	var phases=[a.active.y,a.shock_phases.x,a.shock_phases.y]
	var count:=3 if s.ratio==1. else 1
	while s.slam_step<count and s.phase+.000001>=phases[s.slam_step]:
		s.slam_step+=1
		if w.c._hero_safe:continue
		var p=w.p
		var origin:Vector3=p.global_position
		var reach:=lerpf(minf(w.c._sheet.reach,a.reach),a.reach,s.ratio)
		var width:=lerpf(.65,1.17,s.ratio)
		for e in w.c.near:
			if not w.c._target(e,origin.y-.12,origin.y+(1.9 if s.slam_step==1 else .85)):continue
			var v:Vector3=w.c.flat(e.pos-origin)
			var radius:float=Enemies.TYPES[e.kind].r
			var along:=v.dot(p.face)
			if along<0. or along>reach+radius:continue
			if absf(v.dot(p.face.cross(UP)))>width+radius:continue
			if along<v.length()*cos(deg_to_rad(a.arc*.5)):continue
			var foot:Vector3=e.pos+UP*e.lift
			if absf(foot.y-origin.y)>(1.85 if s.slam_step==1 else .85):continue
			var point:=foot+UP*radius
			if w.c.melee_line(origin+UP*.88,point):w.strike(e,point)
		if s.slam_step==1:w.c._objects(origin,origin+UP*.86,reach,p.face)

func detect(w,current:PackedVector3Array):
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
			_segment(w,last,slice)
			last=slice
		_segment(w,last,current)
		var c=w.c
		var pos=w.p.global_position
		var origin=pos+UP*.86
		c._objects(pos,origin,c._sheet.reach,w.p.face)
	s.last_angle=s.angle
	s.last_pivot=pivot
	s.last_path=current

func _segment(w,prev:PackedVector3Array,points:PackedVector3Array):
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
		if dist>reach+radius:continue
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
		if point!=null and c.melee_line(origin,point):w.strike(e,point)

