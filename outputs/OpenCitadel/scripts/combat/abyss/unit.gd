extends "rig.gd"
## Combat state belongs to this instance, never to the shared PackedScene.
const UP=Vector3.UP
var uid:int
var row:Array
var max_hp:float
var hp:float
var radius:float
var height:float
var rank:int
var p:Vector3
var face:Vector3
var spawn:Vector3
var shore:=Vector3.BACK
var mode="free"
var age=0.
var life=0.
var until=0.
var cd=0.
var next=0
var counter=0
var a={}
var phase=1
var exposed=false
var hurt=0.
var glow=0.
var guard=0.
var side=1
var walk=0.
var moving=false
var targetable=true
var dead=false
var returned=false
var pose_clip=""
var pose_start=Vector3.ZERO
var pose_end=Vector3.ZERO
var pose_to=""
var pose_data={}
var stun=0.
var lift=0.
var vz=0.
var knock=Vector3.ZERO
var retreat_cd=0.
var memory=Vector3.ZERO
var sense=0.
var far=0.
var rear=0.
var close=0.
var blocked=0.
var wake=false
var enraged=false
var pending=false
var roars=0
var heat=0
var beams=0
var extended=false
var hinged=false
var mirrors=[]
var transition=0
var shield=0.
var special=""
var count_hit=0
var animation_override=""
var contact_count=0
var done_count=0
var last_shot=-1
var last_hit=-10.
var actions_started=[]
var exit_path=[]
var path_wait=0.
var previous_pose=[]
var blend_clock=0.
var blend_duration=0.
var last_clip=""
var turn_motion:=preload("res://scripts/turn_motion.gd").new()
var last_life=0.

func start(id:int,token:int,desc:Dictionary,at:Vector3,direction:Vector3):
	uid=token
	row=DB.ROWS[id]
	max_hp=float(row[0])
	hp=max_hp
	radius=float(row[3])
	height=float(row[4])
	rank=2 if id==23 else (1 if id>=16 else 0)
	p=at
	spawn=p
	face=direction
	side=1 if token%2 else -1
	create(id,desc)
	place(p,face)
	cd=.83
	if id==9:mode="mimic"
	if id==21:
		for i in 3:
			var mirror=prop(desc.slug+"_mirror"+str(i),mat)
			add_child(mirror)
			mirror.top_level=true
			mirror.visible=false
			for obj in mirror.find_children("*","MeshInstance3D",true,false):
				obj.material_override=mat
			mirrors.append(mirror)

func set_mode(which:String):
	mode=which
	age=0.
	exposed=false
	targetable=not dead
	moving=false
	special=""
	pose_clip=""
	pose_to=""
	pose_data={}
	transition=0

func pose(clip:String,seconds:float,weak:=false,after:="",to:=Vector3.INF,data:={}):
	set_mode("pose")
	until=seconds
	pose_start=p
	pose_end=p if to==Vector3.INF else to
	pose_clip=clip
	pose_to=after
	pose_data=data
	exposed=weak
	special=DB.CLIP_NAMES.get(clip,"")
	targetable=clip not in ["tunnel","submerged"]
	if clip=="misaligned":extended=false

func rest(seconds:float):
	set_mode("free")
	cd=seconds
	a={}

func neutral()->String:
	if serial==19 and enraged:return "enraged"
	if serial==23:return "idle" if phase==1 else "phase_"+str(phase)
	if serial==5:return "guard"
	if serial==20 and heat>=2:return "primed"
	return "idle"

func motions()->Array:
	var list=["idle","walk"]
	for j in info.moves.size():list.append(DB.clip(j))
	list.append_array(["hit","death"])
	for clip in anim.get_animation_list():
		if String(clip) not in list and clip!="RESET":list.append(String(clip))
	return list

func caption(clip:String)->String:
	for j in info.moves.size():
		if DB.clip(j)==clip:return info.moves[j]
	return DB.CLIP_NAMES.get(clip,clip)

func visible_pose(clip:String,t:float,world):
	var offset=UP*(lift+(.15 if serial==10 else 0.))
	if serial==11:
		offset.y+=clampf(-p.y,0.,.34)
	var facing=face
	if mode=="action" and a.has("face_from") and age<.37 and serial not in [10,23]:
		var windup:=.367 if serial in [6,16,17] else .227
		var rate=smoothstep(0.,windup,age)
		facing=a.face_from.rotated(UP,a.face_from.signed_angle_to(face,UP)*rate)
		# This clip already eases the turn. Track it without a second delay.
		if age<=windup:turn_motion.reset()
	position=p+offset
	rotation.y=turn_motion.sample(facing,life)
	# Sample into a new pose; blend from the pose that was actually on
	# screen. Keep the split shell open when a phase-3 heart is killed.
	if clip!=last_clip:
		blend_clock=0.
		blend_duration=.108 if last_clip!="" else 0.
		if serial==23:
			if clip=="death":blend_duration=until*.73
			elif clip in ["split","shed"]:blend_duration=.39
			else:blend_duration=.19
			if last_clip=="":blend_duration=0.
		if serial==6:blend_duration=0.
		previous_pose.clear()
		if blend_duration>0.:
			for i in bones.get_bone_count():
				previous_pose.append([bones.get_bone_pose_position(i),bones.get_bone_pose_rotation(i),bones.get_bone_pose_scale(i)])
		last_clip=clip
	else:blend_clock+=maxf(0.,life-last_life)
	last_life=life
	play(clip,t)
	if blend_clock<blend_duration:
		var mix_amount=smoothstep(0.,blend_duration,blend_clock)
		for i in previous_pose.size():
			var before=previous_pose[i]
			var pos=bones.get_bone_pose_position(i)
			var rot=bones.get_bone_pose_rotation(i)
			var factor=bones.get_bone_pose_scale(i)
			adjusted[i]=[pos,rot,factor]
			bones.set_bone_pose_position(i,before[0].lerp(pos,mix_amount))
			bones.set_bone_pose_rotation(i,before[1].slerp(rot,mix_amount).normalized())
			bones.set_bone_pose_scale(i,before[2].lerp(factor,mix_amount))
	elif not previous_pose.is_empty():previous_pose.clear()
	if serial==6:
		var f=1. if mode=="free" else (1.-smoothstep(0.,.25,t) if mode=="action" else 0.)
		follow_path(p,basis.z,world,f)
	elif serial==17 and a.has("needle") and (clip=="skill_2" or clip in ["embedded","unpin"]):
		var k=smoothstep(.41,.56,t)*(1.-smoothstep(.68,.96,t))
		if clip=="embedded":k=1.
		if clip=="unpin":k=1.-smoothstep(.05,.64,t)
		target_tail(a.needle+UP*.064,k)
	elif serial==20:
		for i in 3:
			if i>=heat or dead:continue
			var xf=bone("heat"+str(i))
			xf.basis=xf.basis.orthonormalized().scaled(Vector3.ONE*1.06*model.scale.x)
			anchor("heat"+str(i),xf)
	elif serial==19 and enraged and clip not in ["enraged","rage","death"]:
		var xf=bone("mane")
		xf.basis=xf.basis.scaled(Vector3(1.08,1.3,1.11))
		xf.origin+=UP*.116
		anchor("mane",xf)
	if serial==21:
		for i in 3:
			var separate=not dead and mode=="action" and a.has("mirrors") and i<a.mirrors.size()
			pieces["Mirror"+str(i)].visible=not separate
			mirrors[i].visible=separate
			if separate:
				# Detached mirrors use world-space paths, outside the scaled rig.
				var pose_world:Transform3D=a.mirrors[i]
				pose_world.basis=pose_world.basis.orthonormalized().scaled(model.scale)
				mirrors[i].global_transform=pose_world
	var cut=-1000.
	if serial in [4,11]:cut=p.y-.025
	if serial==11 and clip=="submerged":cut=p.y-.21
	var tone=Color("99fff7") if exposed else (Color("f98cff") if serial==23 else Color("ffb44e"))
	var fade=1.-smoothstep(until*.75,until,age) if dead else 1.
	var light=.48 if enraged else 0.
	if serial==23:light=.56 if phase==3 else .19
	var night=.85 if serial==8 and (clip=="dim" or (mode=="action" and t>.25)) else 0.
	ink(hurt/.14,maxf(glow,light) if rank==2 else light,tone,night,fade,cut,.26 if exposed else 0.)

# Preserve the original animated hit elevation even when the model grows.
# World-space lift and terrain height are outside the scaled model.
func _hit_y(key:String)->float:
	var base:=model.global_position.y
	return base-p.y+(pin(key).y-base)/model.scale.y

func hit_parts(out:Array):
	if not targetable or dead:return
	var f=lift
	if serial in [2,8,13,15,21]:
		var key={2:"thorax",8:"wick",13:"pupil",15:"wheel",21:"heart"}[serial]
		f=maxf(0.,_hit_y(key)-height*.52)
	if serial==19 and mode=="action" and a.k==1:
		f+=maxf(0.,_hit_y("hips")-1.65)
	if serial==6:
		for j in [8,6,4,2,0]:
			var v=pin("plate"+str(j))
			_part(out,"plate",Vector3(v.x,p.y,v.z),.385,.78,f)
	if serial==17 and exposed and pose_clip=="embedded":
		for key in ["sting","caudal5","caudal4"]:
			var v=pin(key)
			_part(out,"tail",Vector3(v.x,p.y,v.z),.53,1.06,maxf(0.,v.y-p.y-.53))
	if serial==23:
		if phase==3:
			var v=pin("pulse")
			_part(out,"core",Vector3(v.x,p.y,v.z),.92,1.9,maxf(.02,v.y-p.y-.91))
		if phase>=2:
			for j in 6:
				var v=pin("spear"+str(j))
				_part(out,"fin",Vector3(v.x,p.y,v.z),.57,1.5,maxf(.1,v.y-p.y-1.38))
	if serial==22 and exposed:_part(out,"belly",p+face*.39,1.15,1.32,.0)
	_part(out,"body",p,radius,height,f)

func _part(out:Array,key:String,at:Vector3,r:float,h:float,f:float):
	out.append({"unit":self,"part":key,"shape":{"r":r,"h":h},"id":uid,"kind":info.slug,"rank":rank,
		"pos":at,"lift":f,"dead":false,"owner":"","mode":"act" if mode=="action" else mode,"recoil":Vector3.ZERO,"stun":0.})
