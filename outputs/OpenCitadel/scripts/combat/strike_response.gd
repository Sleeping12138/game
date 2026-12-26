extends RefCounted
## Per-actor presentation. No timers, extra hits or displacement in the encounter.
var push:=Vector3.ZERO
var last:=Vector3.ZERO

# Camera and contact streaks use the same cut direction, even after an orbit.
static func axis(view:Basis,face:Vector3,id:int)->Vector2:
	var forward:=Vector2(view.x.dot(face),view.y.dot(face)).normalized()
	var side:=1. if forward.x>=0. else -1.
	match id:
		1:return Vector2(.82*side,-.57)
		2:return Vector2(-.69*side,-.72)
		3:return forward
		4:return Vector2(.22*side,.975)
		5:return Vector2(.12*side,-.99)
		_:return Vector2(.84*side,.54)

static func flash(remaining:float,rank:int)->float:
	# About two bright frames, followed by an amber afterimage. Large bodies
	# retain their surface detail and attack tells throughout the pulse.
	var gain:=.48 if rank==2 else .77 if rank==1 else 1.
	return gain*(.78*smoothstep(.51,.86,remaining)+.22*smoothstep(.19,.75,remaining))

static func spring(remaining:float)->float:
	# Compression at contact, then one small overshoot on the way back.
	return smoothstep(.26,.76,remaining)-.18*smoothstep(0.,.21,remaining)*(1.-smoothstep(.21,.46,remaining))

func start(direction:Vector3,id:int,rank:int):
	if rank==2:return
	var bias:=.92 if id==1 else -.92 if id==2 else 0.
	var force:=(.16 if id in [4,5] else .12 if id==3 else .10)*(.54 if rank else 1.)
	push=(direction+Vector3.UP.cross(direction)*bias).normalized()*force
	push.y=force*(.36 if id==4 else -.48 if id==5 else -.22)

func apply(mat:ShaderMaterial,remaining:float,protected_pose:bool):
	if push==Vector3.ZERO:return
	if remaining<=0. or protected_pose:push=Vector3.ZERO
	var offset:=push*spring(remaining)
	if offset!=last:
		mat.set_shader_parameter("blade_push",offset)
		last=offset
