extends RefCounted
## The renderer and the sweep consume the same five points, in world space.
## Points stay in run.d for the next physics tick, including after a save.
const Enemies=preload("res://data/enemies.gd")
const UP=Vector3.UP
const CLIP_STEP:=1./120. # Half of one 60 Hz key interval in Combat.res.

# One saved id per enemy even when several animated hurt volumes overlap.
# A fresh pulse may strike it again. Ordinary swings use state.hit instead.
func targets(c)->Array:return c.near
func capsule(e:Dictionary)->Dictionary:return Enemies.stats(e.kind)
func contact(w,e:Dictionary,point:Vector3):w.strike(e,point)

func sample(p)->PackedVector3Array:
	return _points(p.blade_frame(),p.avatar.blade_reach)

func _points(frame:Transform3D,end:float)->PackedVector3Array:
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
		var struck:={}
		for e in targets(w.c):
			if struck.has(e.id):continue
			if not w.c._target(e,origin.y-.12,origin.y+(1.9 if s.slam_step==1 else .85)):continue
			var v:Vector3=w.c.flat(e.pos-origin)
			var radius:float=capsule(e).r
			var along:=v.dot(p.face)
			if along<0. or along>reach+radius:continue
			if absf(v.dot(p.face.cross(UP)))>width+radius:continue
			if along<v.length()*cos(deg_to_rad(a.arc*.5)):continue
			var foot:Vector3=e.pos+UP*e.lift
			if absf(foot.y-origin.y)>(1.85 if s.slam_step==1 else .85):continue
			var point:=foot+UP*radius
			if w.c.melee_line(origin+UP*.88,point):
				struck[e.id]=true
				contact(w,e,point)
		if s.slam_step==1:w.c._objects(origin,origin+UP*.86,reach,p.face)

func detect(w,current:PackedVector3Array,previous_phase:float):
	var s=w.s
	var window:Vector2=w.spec.active
	var pivot:Vector3=w.p.global_position+UP*.9*w.p.body.scale.y
	var prev:PackedVector3Array=s.get("last_path",current)
	var active:bool=s.phase>=window.x and s.phase<=window.y
	if not w.c._hero_safe:
		if s.action==6:
			if active:_wheel(w,prev,current,pivot)
		elif s.has("last_path") and previous_phase<window.y and s.phase>window.x:
			# Clip both ends of the tick to the attack window. A fast step
			# may pass the last active pose without ever landing on it.
			_ground(w,prev,current,pivot,previous_phase)
		elif active:
			_sweep(w,[current,current])
		if active:
			var pos:Vector3=w.p.global_position
			w.c._objects(pos,pos+UP*.86,w.c._sheet.reach,w.p.face)
	s.last_angle=s.angle
	s.last_pivot=pivot
	s.last_path=current

func _ground(w,prev:PackedVector3Array,current:PackedVector3Array,pivot:Vector3,previous_phase:float):
	if w.c.near.is_empty():return
	var window:Vector2=w.spec.active
	var first:=maxf(previous_phase,window.x)
	var end:=minf(w.s.phase,window.y)
	var steps:=maxi(1,ceili((end-first)/CLIP_STEP))
	var start:Vector3=w.s.get("last_pivot",pivot)
	var path:Array[PackedVector3Array]=[]
	# A chord between poses can skip the entire tip of a fast swing.
	# Reconstruct the keyed arc in the moving player's frame, keeping
	# the actual rendered poses at the ends whenever they are active.
	for i in range(steps+1):
		if i==0 and previous_phase>=first:path.append(prev)
		elif i==steps and w.s.phase<=end:path.append(current)
		else:
			var u:=float(i)/steps
			var frame:Transform3D=w.p.avatar.melee.weapon_frame_at(lerpf(first,end,u))
			frame.origin+=(start-pivot)*(1.-u)
			path.append(_points(frame,w.p.avatar.blade_reach))
	_sweep(w,path)

func _wheel(w,prev:PackedVector3Array,current:PackedVector3Array,pivot:Vector3):
	var theta:float=w.s.angle-w.s.get("last_angle",0.)
	var steps:=clampi(ceili(absf(theta)/deg_to_rad(10.)),1,16)
	var last:=prev
	for i in range(1,steps):
		var slice:=PackedVector3Array()
		var u:=float(i)/steps
		var axis=UP.cross(w.p.face).normalized()
		var start:Vector3=w.s.get("last_pivot",pivot)
		for j in current.size():
			var v0=(prev[j]-start).rotated(axis,theta*u)
			var v1=(current[j]-pivot).rotated(axis,theta*(u-1.))
			slice.append(start.lerp(pivot,u)+v0.lerp(v1,u))
		_sweep(w,[last,slice])
		last=slice
	_sweep(w,[last,current])

func _sweep(w,path:Array[PackedVector3Array]):
	var c=w.c
	var p=w.p
	var s=w.s
	var a=w.spec
	var origin:Vector3=p.global_position+UP*.88*p.body.scale.y
	var reach:float=c._sheet.reach
	var wheel:bool=s.action==6
	var half_arc:=deg_to_rad(a.arc*.5)
	var side_axis:Vector3=p.face.cross(UP)
	var arc_cos:=cos(half_arc)
	var arc_sin:=sin(half_arc)
	var pad:=.175
	if wheel:pad+=maxf(0.,a.radius-.935)
	var scale:float=p.body.scale.y
	pad*=scale
	# The physical tip drives the path. Continue its line along the selected
	# item's effective attack range without swinging a second invisible arc.
	var ends:=PackedVector3Array()
	var from:Vector3=p.global_position
	if not wheel and s.has("last_pivot") and s.has("last_path"):
		from=s.last_pivot-UP*.9*scale
	for i in path.size():
		var points:=path[i]
		var pos:=from.lerp(p.global_position,float(i)/(path.size()-1))
		var edge:Vector3=(points[3]-points[1]).normalized()
		ends.append(points[3]+edge*maxf(0.,reach-scale*.3-pos.distance_to(points[3])))
	# Test the whole tick against each part in encounter order. A large
	# body must not consume the strike before an overlapping weak point.
	for e in targets(c):
		if c.state.hit.has(e.id) or not c._target(e,-INF,INF):continue
		var delta:Vector3=c.flat(e.pos-p.global_position)
		var body=capsule(e)
		var radius:float=body.r
		var dist:=delta.length()
		if dist>reach+radius:continue
		if not wheel:
			# Signed distance to the nearer edge of the cone. A forward step
			# can put the centre outside while the blade still cuts the body.
			var forward:=delta.dot(p.face)
			if forward<0. or absf(delta.dot(side_axis))*arc_cos-forward*arc_sin>radius:continue
		var floor_at:Vector3=e.pos+UP*e.lift
		var bottom:=floor_at+UP*minf(radius,body.h*.5)
		var top:=floor_at+UP*maxf(body.h-radius,body.h*.5)
		# Tiny monsters can have an almost spherical capsule.
		if top.distance_squared_to(bottom)<.000001:top+=UP*.002
		var limit:float=(radius+pad)*(radius+pad)
		var point=_contact_point(path,ends,bottom,top,limit)
		if point!=null and c.melee_line(origin,point):contact(w,e,point)

func _contact_point(path:Array[PackedVector3Array],ends:PackedVector3Array,bottom:Vector3,top:Vector3,limit:float):
	for i in range(1,path.size()):
		var points:=path[i]
		var pair:=Geometry3D.get_closest_points_between_segments(points[1],ends[i],bottom,top)
		if pair[0].distance_squared_to(pair[1])<=limit:return pair[1]
		# The equipment's effective tip may project beyond the mesh.
		if ends[i]!=points[3] or ends[i-1]!=path[i-1][3]:
			pair=Geometry3D.get_closest_points_between_segments(ends[i-1],ends[i],bottom,top)
			if pair[0].distance_squared_to(pair[1])<=limit:return pair[1]
		for j in points.size():
			pair=Geometry3D.get_closest_points_between_segments(path[i-1][j],points[j],bottom,top)
			if pair[0].distance_squared_to(pair[1])<=limit:return pair[1]
	return null
