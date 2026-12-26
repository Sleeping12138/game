extends RefCounted
## One move director per actor. All clocks advance together in physics ticks.
## The curve maps attack seconds to the matching normalized Blender pose.
const DB=preload("roster.gd")
const Z=preload("footprint.gd")
const UP=Vector3.UP
var c
var u
var f
var world
var a={}
var id:int
var k:int

func _init(test,actor):
	c=test
	u=actor
	f=c.field
	world=c.world
	id=u.serial

func flat(v:Vector3)->Vector3:return Vector3(v.x,0.,v.z)
func aim(to:Vector3)->Vector3:
	var v=flat(to-u.p)
	return v.normalized() if v.length_squared()>.0001 else u.face

func target()->Vector3:
	return world.snap(c.hero())

func land(p:Vector3,r:=.16)->Vector3:
	return world.nearest(p,r)

func approach(p:Vector3,distance:float)->Vector3:
	return u.p+flat(p-u.p).limit_length(distance)

func start(move:int,part:=0):
	k=move
	u.set_mode("action")
	u.counter+=1
	u.last_shot=k
	u.actions_started.append(k)
	if u.actions_started.size()>128:u.actions_started.pop_front()
	u.knock=Vector3.ZERO
	u.stun=0.
	u.special=u.info.moves[k]
	var facing=u.face
	var at=target()
	if id==11 and u.sense>0.:at=u.memory
	if id not in [10,23] and not (id==22 and k==0):
		var dir=aim(at)
		if id==6 or (id==16 and k==1) or (id==17 and k==2):dir=-dir
		u.face=dir
	# Keep the last displayed yaw until visible_pose samples the wind-up.
	u.position=u.p
	u.a={"k":move,"part":part,"src":u.p,"dir":u.face,"right":UP.cross(u.face),"point":at,"clip":DB.clip(k),
		"hits":{},"time":1.56,"release":.82,"frames":[],"move_at":-1.,"dest":u.p,"done":false,
		"fx":0.,"stop":false,"on":false,"weak":false,"tell":true,"banner":u.info.moves[k]}
	a=u.a
	a.face_from=facing
	curve(.82,.54,1.56)
	setup()
	u.until=a.time

func curve(when:float,frame:float,total:float):
	a.release=when
	a.time=total
	a.frames=[[0.,0.],[when*.72,.35],[when*.87,minf(frame-.05,.438)],[when,frame],[total,1.]]

func pose_at(age:float)->float:
	var points=a.frames
	for j in range(1,points.size()):
		if age<=points[j][0]:
			var lo=points[j-1]
			var hi=points[j]
			return lerpf(lo[1],hi[1],clampf(inverse_lerp(lo[0],hi[0],age),0.,1.))
	return .9999

func move_to(dest:Vector3,begin:float,finish:float,dry:=false,level:=false):
	a.dest=world.travel(a.src,dest,minf(.93,u.radius*.85),dry,level)
	a.stop=flat(a.dest-dest).length()>.23
	a.move_at=begin
	a.move_end=finish

func path(tag:String,start_point:Vector3,end_point:Vector3,r:float,begin:float,finish:float,offset:=Vector3.ZERO,options:={}):
	var z={"mode":"body","offset":offset,"at":end_point}
	z.merge(options,true)
	return f.add(u,tag,Z.strip(start_point+offset,end_point+offset,r),begin,finish-begin,z)

func disc(tag:String,p:Vector3,r:float,when:float,life:=.105,options:={}):
	var q=land(p,.05)
	return f.add(u,tag,Z.disc(q,r),when,life,options)

func hit(tag:String,s:Dictionary,when:float,live:=.14,options:={}):
	return f.add(u,tag,s,when,live,options)

func bolt(tag:String,from:Vector3,to:Vector3,r:float,when:float,speed:float,options:={}):
	var end=world.ray(from,to,.54,true)
	var opts={"mode":"bolt","bridge":true,"height":1.19}
	opts.merge(options,true)
	return hit(tag,Z.strip(from,end,r),when,maxf(.07,flat(end-from).length()/speed),opts)

func slide(t:float)->float:
	return t*t*(3.-2.*t)

func update():
	if a.move_at>=0. and u.age>=a.move_at:
		var t=clampf(inverse_lerp(a.move_at,a.move_end,u.age),0.,1.)
		var s=slide(t)
		if id==10:s=t*t*(2.-t)
		u.p=world.snap(a.src.lerp(a.dest,s))
	var pose=pose_at(u.age)
	u.glow=.25+sin(PI*clampf(u.age/maxf(.1,a.release),0.,1.))*.75
	a.on=u.age>=a.release
	a.fx=pose
	var clip=a.clip
	var override=effect(pose)
	if not override.is_empty():
		clip=override[0]
		pose=override[1]
	if u.mode!="action":return
	u.visible_pose(clip,pose,world)
	if u.age>=a.time:
		u.done_count+=1
		u.glow=0.
		a.done=true
		if u.pending and id==19:
			c.fury(u)
		else:finish()

func setup():pass
func effect(_pose:float)->Array:return []
func finish():u.rest(u.row[6])
