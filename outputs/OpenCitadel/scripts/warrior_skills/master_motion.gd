extends RefCounted
## 武功大师授招。复用实际战士招式的动作与节拍，将持剑点、步法和转体映射到大师的短臂骨架。
## 独立动作采样，不启动实战控制器、伤害或音效。
const Book=preload("res://scripts/warrior_skills/book.gd")
const Swordplay=preload("res://scripts/warrior_skills/swordplay.gd")
const Warrior=preload("res://scripts/gold_warrior.gd")
const Knight=preload("res://scripts/knight.gd")
const MIRROR=Basis.FLIP_X
const LEAD=.18
const STRETCH=1.30
const RECOVER=.36
const U=Vector3.UP
const F=Vector3.BACK
const X=Vector3.RIGHT

class Beat:
	var id:=0
	var t:=0.
	var chain:=1
	var wave:=1
	var land:=-1.
	var back:=0.
	var airborne:=false
	var ctx:={}
	func route(_a,_b,_c=0):return false
	func on_land():return not airborne
	func beats():return Book.TIME[id]

var master:Node3D
var sk:Skeleton3D
var source:Skeleton3D
var proxy:Dictionary
var tracks:Swordplay
var blade:Node3D
var home:Transform3D
# The lesson IK solver works in this logical order. Hair, pendants and
# chains can insert extra bones anywhere in the imported hierarchy.
const JOINTS := ["root","hips","spine","head","upper_arm.L","forearm.L","hand.L",
	"upper_arm.R","forearm.R","hand.R","weapon_socket",
	"thigh.L","shin.L","foot.L","thigh.R","shin.R","foot.R"]
var joints: Array[int] = []
var bind:Array[Vector3]=[]
var axes:Array[Basis]=[]
var sword_length:=0.

# The caller supplies a disposable display actor already in the scene tree.
# The real world NPC can therefore resume its animation without any bone restoration.
func setup(npc:Node3D):
	master=npc
	home=master.transform
	sk=npc.model.get_node("Armature/Skeleton3D")
	# The practice sword replaces the field staff and palm effects for this display only.
	for item in ["JadeStaff","Echo","Sparks"]:
		var prop := sk.get_node_or_null(item)
		if prop: prop.hide()
	sk.reset_bone_poses()
	for joint in JOINTS:
		var index := sk.find_bone(joint)
		assert(index >= 0, "Missing lesson joint " + joint)
		joints.append(index)
		bind.append(sk.get_bone_global_rest(index).origin)
	# The invisible reference rig only supplies local joint matrices from the combat library.
	var driver=Node3D.new()
	driver.name="ReferenceRig"
	driver.hide()
	master.add_child(driver)
	var avatar=Warrior.new()
	driver.add_child(avatar)
	# Use the same baked royal sword as the field warrior. Keep this mesh
	# builder outside the tree so it never spawns a controller or a capsule.
	var gear=Knight.new()
	gear.weapon=avatar.socket
	avatar.outfit(gear,{},"royal")
	gear.rig.free()
	gear.shadow.free()
	gear.lamp.free()
	gear.body.free()
	gear.free()
	source=avatar.bones
	for i in source.get_bone_count():axes.append(source.get_bone_global_rest(i).basis.inverse())
	proxy={"avatar":avatar,"rig":driver,"velocity":Vector3.ZERO}
	tracks=Swordplay.new(proxy)
	blade=Node3D.new()
	blade.name="PracticeSword"
	master.add_child(blade)
	avatar.blade_mesh.reparent(blade,false)
	sword_length=avatar.blade_reach
	sample(0,0.)

func grip()->Vector3:
	return blade.global_position
func tip()->Vector3:
	return blade.global_transform*(U*sword_length)

static func span(index:int)->float:
	if index==10:return Book.DURATION[10]*3.
	if index==15:return Book.TRIPLE[0]+Book.TRIPLE[1]+Book.TRIPLE[2]
	return Book.DURATION[index]

func duration(index:int)->float:
	return LEAD+span(index)*STRETCH+RECOVER if index>0 else 0.

func _beat(i:int,t:float)->Beat:
	var b=Beat.new()
	b.id=i
	b.t=t
	match i:
		1:b.airborne=t>.14 and t<.93
		8,14:
			var landing=.88 if i==8 else .79
			b.land=landing if t>=landing else -1.
		10:
			b.wave=mini(3,1+floori(t/Book.DURATION[10]))
			b.t-=(b.wave-1)*Book.DURATION[10]
		15:
			while b.chain<3 and b.t>Book.TRIPLE[b.chain-1]:
				b.t-=Book.TRIPLE[b.chain-1]
				b.chain+=1
	return b

func _arc(t:float,a:float,b:float)->float:
	var f=clampf((t-a)/(b-a),0.,1.)
	return f*(1.-f)*4.

func _travel(i:int,t:float,v:float)->Vector3:
	# Short teaching steps keep both figures on the podium. Centre jumps on the same impact beats.
	var move:=Vector3.ZERO
	match i:
		1:move=F*.06*smoothstep(.12,.6,t)+U*.56*_arc(t,.14,.93)
		2:move=F*.06*smoothstep(.26,.56,t)
		3:move=F*.10*smoothstep(0.,.19,t)
		4:move=F*.14*smoothstep(.22,.39,t)
		5:move=U*.13*_arc(t,.13,.34)
		6:move=F*.14*smoothstep(.29,.47,t)
		7:move=F*.43*(smoothstep(.03,.44,t)-smoothstep(.59,1.03,t))
		8:move=F*.36*smoothstep(.08,.88,t)+U*.59*_arc(t,.08,.88)
		9:move=F*.45*smoothstep(0.,.18,t)
		10:move=F*.12*smoothstep(.76,.97,t)
		11:
			var f=smoothstep(.08,.24,t)*(1.-smoothstep(1.,1.26,t))
			move=F*.04*f+X*.23*f*sin((t-.23)*PI/.19)
		12:move=F*.75*smoothstep(0.,.245,t)
		13:move=F*.12*_arc(t,.12,.94)
		14:move=F*.52*smoothstep(.12,.79,t)+U*.68*_arc(t,.12,.79)
		15:move=F*(.09*smoothstep(.19,.37,t)+.08*smoothstep(.82,1.,t)+.10*smoothstep(1.69,1.88,t))
	return move*v

func _bone(i:int,point:Vector3,basis:Basis):
	sk.set_bone_global_pose(joints[i],Transform3D(basis,point))

func _drive(i:int,a:Vector3,b:Vector3):
	var axis=(bind[i+1]-bind[i]).normalized()
	_bone(i,a,Basis(Quaternion(axis,(b-a).normalized())))

func _limb(i:int,root:Vector3,end:Vector3,pole:Vector3,basis:Basis):
	var mid=tracks.solve(root,bind[i].distance_to(bind[i+1]),bind[i+1].distance_to(bind[i+2]),end,pole)
	_drive(i,root,mid)
	_drive(i+1,mid,end)
	_bone(i+2,end,basis)

# Mirror the entire motion for a clear view of the leading arm from the lesson camera.
func _turn(i:int)->Basis:
	return MIRROR*(source.get_bone_global_pose(i).basis*axes[i]).orthonormalized()*MIRROR

func _point(i:int)->Vector3:
	return MIRROR*source.get_bone_global_pose(i).origin

func _pose_reference(b:Beat):
	proxy.rig.transform=Transform3D.IDENTITY
	source.reset_bone_poses()
	if b.id==0:return
	if Book.two_handed(b.id,b.chain):
		tracks.power_pose(b,0.)
	else:
		var stored=[]
		for j in source.get_bone_count():stored.append(source.get_bone_pose(j))
		tracks.single.sample(b,stored)

# Blend the end of one press into the next press of the three-part moves.
func _pose_chain(b:Beat,t:float):
	var crossfade=.085 if b.id==10 else .12
	if b.t>=crossfade or (b.chain<=1 and b.wave<=1):
		_pose_reference(b)
		return
	_pose_reference(_beat(b.id,t-b.t-.0001))
	var last=[]
	for j in source.get_bone_count():last.append(source.get_bone_pose(j))
	_pose_reference(b)
	var f=smoothstep(0.,crossfade,b.t)
	for j in source.get_bone_count():
		source.set_bone_pose(j,last[j].interpolate_with(source.get_bone_pose(j),f))

func sample(index:int,clock:float):
	var t=clampf((clock-LEAD)/STRETCH,0.,span(index))
	var weight=smoothstep(0.,LEAD,clock)*smoothstep(0.,RECOVER,duration(index)-clock) if index else 0.
	var b=_beat(index,t)
	_pose_chain(b,t)
	var off=_travel(index,t,weight)
	var turn:Basis=MIRROR*proxy.rig.basis*MIRROR
	# The hero's pivot node faces -Z. Here both the GLB mesh and display root face +Z.
	if index==8:turn=turn.inverse()
	var pivot=U*.97
	var angle=.24
	if index in [7,9]:angle=.74
	if index in [8,14]:angle=.38
	if index==12:angle=.08
	var present=Basis(U,angle*weight)
	master.transform=home*Transform3D(present*turn,off+present*(pivot-turn*pivot))
	var breath=.013*sin(clock*3.3)*(1.-weight)
	var hips=bind[1]+(_point(1)-source.get_bone_global_rest(1).origin)*weight
	var hip_turn=Basis.IDENTITY.slerp(_turn(1),weight*.79)
	var chest=Basis.IDENTITY.slerp(_turn(3),weight*.82)
	var head=Basis.IDENTITY.slerp(_turn(15),weight*.59)
	var centre=hips+hip_turn*(bind[2]-bind[1])+U*breath
	_bone(1,hips,hip_turn)
	_bone(2,centre,chest)
	_bone(3,centre+chest*(bind[3]-bind[2]),head)
	var sword=source.get_bone_global_pose(13)
	var aim=Basis(X,.82).slerp(MIRROR*sword.basis.orthonormalized()*MIRROR,weight)
	var target=Vector3(.41,.88+breath,.49).lerp(MIRROR*sword.origin*Vector3(1.03,1.04,1.10)+U*.049,weight)
	if index==2:
		var raised=smoothstep(.36,.54,t)*weight
		target=target.lerp(Vector3(.40,1.18,.69),raised)
		aim=aim.slerp(Basis(X,.27),raised)
	if index in [4,10] or (index==15 and b.chain==2):
		# Clear the brim on rising strikes without changing the sword's contact time.
		target.x+=.28*weight*smoothstep(1.06,1.30,target.y)*smoothstep(.32,.75,aim.y.y)
	if index in [6,8] or (index==15 and b.chain==3):
		# Bring the overhead wind-up outside the shadow of the bamboo hat.
		target.x+=.31*weight*smoothstep(1.04,1.29,target.y)
	if index==14:target.y-=.12*weight*smoothstep(.63,.79,t)
	var edge=aim.y
	var both=Book.two_handed(index,b.chain)
	var rear_grip=target-edge*.184
	for signum in [-1.,1.]:
		var right=signum<0.
		var joint=7 if right else 4
		var shoulder=centre+chest*(bind[joint]-bind[2])
		var hand=target
		if right:
			var balance=_point(8)*Vector3(1.10,1.04,1.10)+U*.095
			hand=Vector3(-.45,.85+breath,.34).lerp(rear_grip if both else balance,weight)
		var offset=bind[10]-bind[9]
		if not right:offset.x=-offset.x
		var palm=Basis(Quaternion(U,edge)) if not right or both else Basis.IDENTITY
		var wrist=hand-palm*offset
		var push=wrist-shoulder
		var max_reach=bind[joint].distance_to(bind[joint+1])+bind[joint+1].distance_to(bind[joint+2])
		if push.length()>max_reach:shoulder+=push.normalized()*minf(.08,push.length()-max_reach)
		_limb(joint,shoulder,wrist,Vector3(signum,-.84,-.42),palm)
		var thigh=14 if right else 11
		var foot=18 if right else 21
		var hip=hips+hip_turn*(bind[thigh]-bind[1])
		var ankle=_point(foot)+Vector3(.026*signum,-.006,0)
		if off.y>.01:ankle+=U*(.09+signum*.04)*minf(off.y*5.,1.)
		ankle=bind[thigh+2].lerp(ankle,weight)
		_limb(thigh,hip,ankle,Vector3(.33*signum,0,1),Basis.IDENTITY.slerp(_turn(foot),weight*.68))
	blade.transform=Transform3D(aim.scaled_local(Vector3(.80,.74,.80)),target)
