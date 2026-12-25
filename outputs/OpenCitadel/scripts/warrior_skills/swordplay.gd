extends RefCounted
## Pose keys are sword yaw / elevation in degrees, grip x/y/z in metres,
## chest yaw, lean, hip compression, front-foot stride. Local forward is +Z.
const B=preload("book.gd")
const Single=preload("single_hand.gd")
const GrowthPose=preload("growth_pose.gd")
const Y=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const READY=[-26,31,-.16,.83,.47,-10,8,.046,.065]
const SALUTE=[0,90,.0,.88,.51,0,5,.087,.074]
const BEHIND=[16,153,-.446,1.234,-.048,-53,-18,.012,-.14]
const CATCH=[-14,96,-.249,1.137,.416,-18,1,.037,.071]
const LOW=[1,-19,.014,.454,.577,16,35,.178,.188]
const LEFT=[137,35,.443,1.083,.069,65,-10,.043,-.154]
const RIGHT=[-137,35,-.443,1.083,.069,-65,-10,.043,.154]
const LR=[-144,-15,-.452,.521,-.066,-69,24,.132,.167]
const LL=[144,-15,.452,.521,-.066,69,24,.132,-.167]
const OPEN=[139,6,.481,.834,-.051,68,-7,.058,-.132]
const CLOSE=[-139,6,-.481,.834,-.051,-68,-7,.058,.132]
const PUSH=[2,5,0.,.836,.621,13,14,.082,.15]
const CROUCH=[-125,-11,-.421,.462,.091,-59,24,.159,-.143]
const DIVE=[-6,-82,-.07,1.328,.483,-9,11,.071,.12]
const KNEEL=[0,-89,0.,1.263,.553,0,22,.227,.217]
const BLAZE=[-3,91,-.027,1.03,.545,-3,2,.092,.095]
var p
var sk
var rest=[]
var single
var growth:GrowthPose
var posed=false
var base=[]
var entry=[]
var outgoing=[]
var ease_out=0.
var reverse=0.
var spinning=0.
var walking=0.
func _init(hero):
	p=hero
	sk=p.avatar.bones
	single=Single.new(p)
	growth=GrowthPose.new(p)
	for i in sk.get_bone_count():
		rest.append(sk.get_bone_global_rest(i))
		base.append(sk.get_bone_global_rest(i).origin)
func start(_id):
	ease_out=0.
	entry.clear()
	for i in sk.get_bone_count():entry.append(sk.get_bone_pose(i))
	spinning=0.
	walking=0.
func release():
	p.rig.transform=Transform3D.IDENTITY
	outgoing.clear()
	for i in sk.get_bone_count():outgoing.append(sk.get_bone_pose(i))
	ease_out=.095
func prepare_base(link_to_attack=false):
	# Clear IK translations only when the next base pose is about to be sampled.
	# Never display the skeleton rest pose on the last frame of an attack.
	if posed:
		# V3 samples the current joints as its transition source. Keep rotations
		# and the hips for that one frame, never the skill's IK translations.
		if link_to_attack:
			for i in range(2,sk.get_bone_count()):
				sk.set_bone_pose_position(i,sk.get_bone_rest(i).origin)
		else:sk.reset_bone_poses()
		posed=false
func recover(dt,can_blend):
	if not can_blend:ease_out=0.
	if ease_out<=0.:return
	posed=true
	ease_out=maxf(0.,ease_out-dt)
	for i in range(1,sk.get_bone_count()):
		var q=sk.get_bone_pose(i)
		sk.set_bone_pose(i,q.interpolate_with(outgoing[i],smoothstep(0.,.095,ease_out)))
func lerp_key(a,b,u):
	var out=[]
	for i in a.size():out.append(lerpf(float(a[i]),float(b[i]),u))
	return out
func curve(keys,t):
	for j in range(1,keys.size()):
		if t<=keys[j][0]:
			return lerp_key(keys[j-1][1],keys[j][1],smoothstep(keys[j-1][0],keys[j][0],t))
	return keys.back()[1]
func crosscut(start_pose,finish,moment,span,now,slash=0):
	var mid=lerp_key(start_pose,finish,.5)
	mid[0]=0
	mid[1]=slash
	mid[2]=0.
	mid[4]=.579
	mid[3]=.866
	mid[5]=0.
	mid[6]=11.
	mid[7]=.077
	var u=smoothstep(moment-span,moment+span,now)
	# A quadratic Bezier gives peak blade speed through contact.
	for k in mid.size():mid[k]=2.*mid[k]-.5*(start_pose[k]+finish[k])
	return lerp_key(lerp_key(start_pose,mid,u),lerp_key(mid,finish,u),u)
func flurry(times,now,initial):
	var a=initial
	var ends=[LR,LEFT,LR,LEFT,LL,RIGHT,CLOSE,OPEN,LR,LL,CLOSE,OPEN,LR,LL,CLOSE]
	var starts=[initial,LR,LEFT,LR,RIGHT,LL,OPEN,CLOSE,LEFT,RIGHT,OPEN,CLOSE,LEFT,RIGHT,OPEN]
	for i in times.size():
		var spacing=minf(.171,((times[i+1]-times[i])*.49 if i+1<times.size() else .151))
		if i:spacing=minf(spacing,(times[i]-times[i-1])*.49)
		var b=ends[i%ends.size()]
		var lead=starts[i]
		# Carry the blade around the outside shoulder when the next cut changes side.
		if i and a!=lead:
			var recover=times[i]-(times[i]-times[i-1])*.20
			var wind=times[i]-(times[i]-times[i-1])*.56
			if now<recover:
				var bridge=lerp_key(a,lead,smoothstep(wind,recover,now))
				if a[0]*lead[0]<0.:
					var pass_front=sin(PI*smoothstep(wind,recover,now))
					bridge[1]+=48.*pass_front
					bridge[4]+=.478*pass_front
				return bridge
			spacing=times[i]-recover
		if now<times[i]+spacing:return crosscut(lead,b,times[i],spacing,now,4 if i%2 else -2)
		a=b
	return a
func power_key(s):
	var t=s.t
	match s.id:
		6:return curve([[0.,READY],[.134,CATCH],[.286,BEHIND],[.339,BEHIND],[.425,[0,25,0,.936,.61,0,11,.081,.14]],[.472,LOW],[.683,LOW],[1.03,READY]],t)
		8:
			var f=0. if s.airborne else .09
			var turns=clampf((t-f)/.631,0.,1.)
			# Body-local -X becomes +X in character space (+Z forward).
			var angle=2.*TAU*(turns-.052*sin(TAU*turns))
			var tumble=Basis(-X,angle)
			var pivot=Y*.886
			p.rig.transform=Transform3D(tumble,pivot-tumble*pivot)
			if s.land>=0.:return curve([[0.,LOW],[.14,LOW],[.34,READY]],t-s.land)
			return curve([[0.,CROUCH],[f+.105,BEHIND],[f+.576,BEHIND],[f+.682,PUSH],[f+.733,LOW]],t)
		14:
			reverse=smoothstep(.09,.34,t)*(1.-smoothstep(.14,.295,t-s.land) if s.land>=0. else 1.)
			if s.land>=0.:return curve([[0.,KNEEL],[.14,KNEEL],[.24,DIVE],[.31,PUSH],[.36,READY]],t-s.land)
			return curve([[0.,READY],[.115,CROUCH],[.242,[-93,-43,-.424,.864,.273,-46,21,.138,.168]],[.394,[-11,-86,-.13,1.283,.471,-11,0,.014,.19]],[.6,[-19,-87,-.251,1.422,.443,-21,-11,.0,.172]],[.78,KNEEL]],t)
		15:
			return curve([[0.,CATCH],[.158,CATCH],[.299,BEHIND],[.377,BEHIND],[.483,PUSH],[.53,LOW],[.687,LOW],[.86,READY]],t)
		16:
			if t<.698:return curve([[0.,READY],[.243,SALUTE],[.526,BLAZE],[.609,BLAZE],[.698,LEFT]],t)
			if t<=4.18:
				var times=B.FAST if s.rate16 else B.TIME[16]
				return flurry(times.slice(0,times.size()-2),t,LEFT)
			if t<4.60:
				spinning=TAU*smoothstep(4.185,4.59,t)
				return curve([[4.18,LL],[4.294,OPEN],[4.460,OPEN],[4.60,RIGHT]],t)
			return curve([[4.60,RIGHT],[4.744,BEHIND],[4.886,BEHIND],[4.974,PUSH],[5.02,LOW],[5.126,LOW],[5.2,READY]],t)
	return READY
func basis_map(up,side):
	var y=up.normalized()
	var x=side.slide(y).normalized()
	if x.length_squared()<.001:x=Y.cross(y).normalized() if abs(y.y)<.98 else X
	return Basis(x,y,x.cross(y))
func global_pose(i,at,turn):
	sk.set_bone_global_pose(i,Transform3D(turn*rest[i].basis,at))
func solve(a,b,c,target,pole):
	var dir=(target-a).normalized()
	var length=clampf(a.distance_to(target),abs(b-c)+.001,b+c-.0002)
	var ext=(b*b-c*c+length*length)/(2.*length)
	return a+dir*ext+pole.slide(dir).normalized()*sqrt(maxf(0.,b*b-ext*ext))
func aim(i,j,v):
	return Basis(Quaternion((base[j]-base[i]).normalized(),v.normalized()))
func hands(i,pivot,target,blade,chest,down):
	var signum=-1. if i==9 else 1.
	var shoulder=(chest*(base[i+1]-base[i])).normalized()
	var center=(target-pivot)
	var offset=base[i+4]-base[i+3]
	var palm_direction=center.slide(blade)+X*(signum*.226)-Y*.05
	var hand_rot=basis_map(blade,palm_direction)*basis_map(Z,offset).inverse()
	if down>0.:hand_rot=Basis(palm_direction.slide(blade).normalized(),PI*down)*hand_rot
	var wrist=target-hand_rot*offset
	var l1=base[i+2].distance_to(base[i+1])
	var l2=base[i+3].distance_to(base[i+2])
	var collar=base[i+1].distance_to(base[i])
	var toward=(wrist-pivot).normalized()
	shoulder=shoulder.lerp(toward,.31).normalized()
	for k in 7:
		if (pivot+shoulder*collar).distance_to(wrist)<l1+l2-.001:break
		shoulder=shoulder.lerp(toward,.306).normalized()
	var joint=pivot+shoulder*collar
	var elbow=solve(joint,l1,l2,wrist,Vector3(signum,-.88,-.38))
	global_pose(i,pivot,aim(i,i+1,shoulder))
	global_pose(i+1,joint,aim(i+1,i+2,elbow-joint))
	global_pose(i+2,elbow,aim(i+2,i+3,wrist-elbow))
	global_pose(i+3,wrist,hand_rot)
	global_pose(i+4,target,basis_map(blade,X*signum*.24-Y)*rest[i+4].basis.inverse())
func power_pose(s,dt,track=null):
	spinning=0.
	reverse=0.
	var q=power_key(s)
	if track:q=track.two_handed(s,q)
	var grip=Vector3(q[2],q[3],q[4])
	var blade=Basis(Y,deg_to_rad(q[0]))*Basis(X,-deg_to_rad(q[1]))*Z
	# The upgraded reverse-grip landing follows the equipped blade length.
	# Lift both palms together before solving the elbows.
	if track and s.id==14 and s.land>=0.:
		grip.y=maxf(grip.y,.02-blade.y*(.073+p.avatar.blade_reach))
	var run=s.id in [10,16] and Vector2(p.velocity.x,p.velocity.z).length()>.1
	walking+=dt*13. if run else 0.
	var lean=deg_to_rad(q[6])
	var twist=deg_to_rad(q[5])
	var hips=base[1]+Vector3(.045*sin(twist),-q[7],-.022)
	var turn=Basis(Y,twist)*Basis(X,lean)
	var point=hips
	for i in [1,2,3]:
		var k=[.0,.34,.69,1.][i]
		var body=Basis(Y,twist*k)*Basis(X,lean*k)
		global_pose(i,point,body)
		point+=body*(base[i+1]-base[i])
	var neck=point+turn*(base[14]-base[4])
	var head=Basis(Y,twist*.32)*Basis(X,lean*.5)
	global_pose(14,neck,head)
	global_pose(15,neck+head*(base[15]-base[14]),Basis(Y,twist*.2)*Basis(X,lean*.37))
	hands(9,point,grip+blade*.073,blade,turn,reverse)
	hands(4,point,grip-blade*.087,blade,turn,reverse)
	for i in [16,19]:
		var k=1 if i==16 else -1
		var hip=hips+Basis(Y,twist*.34)*(base[i]-base[1])
		var foot=Vector3(k*.214,.14,-q[8]*k)
		if run:
			foot+=Z*sin(walking)*k*.135+Y*maxf(0.,cos(walking)*k)*.094
		if not s.on_land():
			foot.y+=.121+.076*k
			foot.z+=.126*k
		if s.id==14 and s.land>=0. and i==16:
			foot.z=-.265
			foot.y=.135
		var knee=solve(hip,base[i].distance_to(base[i+1]),base[i+1].distance_to(base[i+2]),foot,Vector3(.46*k,0,1))
		global_pose(i,hip,aim(i,i+1,knee-hip))
		global_pose(i+1,knee,aim(i+1,i+2,foot-knee))
		global_pose(i+2,foot,Basis(Y,k*.24))
	if spinning:
		p.rig.transform=Transform3D(Basis(Y,spinning),Vector3.ZERO)
func sample(s,dt):
	posed=true
	var keep=[]
	for i in sk.get_bone_count():keep.append(sk.get_bone_pose(i))
	var support=B.two_handed(s.id,s.chain)
	var track=growth if s.id!=B.U and s.ctx.get("rank",1)>=2 and s.ctx.get("branch",-1) in [0,1,2] else null
	if support:power_pose(s,dt,track)
	else:single.sample(s,keep,track)
	var start_span={1:.094,2:.132,3:.038,5:.131,7:.07,9:.058,10:.072,11:.08,12:.049,13:.123}.get(s.id,.094)
	if s.id==15:
		if s.chain==2:start_span=0.
		if s.chain in [3,5]:start_span=.158
	var blend=1. if start_span==0. else smoothstep(0.,start_span,s.t)
	var entering=blend<.99999
	# The airborne finisher hits at duration. Blend it back via release()
	# after the strike, never toward idle while it is still descending.
	var air_cut=s.route(3,2,3) and s.duration>B.DURATION[3] and s.queue!=8 and not s.on_land()
	if not air_cut and (s.id!=15 or s.chain==s.chain_limit()) and s.id!=12 and (s.id not in [8,14] or s.land>=0.):
		blend*=smoothstep(0.,.104 if support else .064,s.duration-s.t)
	if blend<.99999:
		for i in range(1,sk.get_bone_count()):
			var old=entry[i] if entering else keep[i]
			sk.set_bone_pose(i,old.interpolate_with(sk.get_bone_pose(i),blend))
	# Skill tracks overwrite the swimming hip lift. Raise only the rendered rig.
	if p.swim and p.swim.in_water:
		p.rig.position.y+=maxf(0.,p.swim.water.calc_water_height(p.position)-p.position.y-p.swim.MAX_STRIKE_DEPTH)
	# Capture the actual last single-hand pose. No re-grip on an expired press.
	if s.id==15 and s.chain in [2,3,4] and s.pending and s.t>=s.duration-.00001:
		for i in sk.get_bone_count():entry[i]=sk.get_bone_pose(i)
