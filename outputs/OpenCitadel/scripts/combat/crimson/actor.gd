extends Node3D
## One rig, one damage recipient. Timeline ownership stays with the fight so
## pausing, streaming a sector out or restoring a checkpoint cannot replay a hit.
const Stats=preload("res://data/enemies.gd")
const Roster=preload("res://scripts/combat/crimson/roster.gd")
var turn_motion:=preload("res://scripts/turn_motion.gd").new()
var kind:String
var figure:Node3D
var paint:=ShaderMaterial.new()
var anim:AnimationPlayer
var bar:MeshInstance3D
var clearance:float
var veil:Array=[]
var tree_parts:Array=[]
var clip:=""
var last_hp:=-1.
var last_hurt:=-1.
var last_aura:=-1.
var pieces:={}
var rig:Skeleton3D
var palette:=preload("res://scripts/combat/crimson/court_palette.gd").new()
var receiver:=0
var visual:=1.
var detail:=preload("res://scripts/combat/crimson/court_detail.gd").new()

func setup(key:String,height:float,radius:float,elite:bool):
	kind=key
	var row:Dictionary=Roster.ROWS[key]
	receiver=row.id
	figure=(load("res://assets/monsters/crimson/%s.glb"%row.model) as PackedScene).instantiate()
	visual=Stats.visual_scale(key)
	figure.scale=Vector3.ONE*visual
	add_child(figure)
	paint.shader=preload("res://scripts/combat/crimson/pigment.gdshader")
	for part in figure.find_children("*","MeshInstance3D",true,false):
		pieces[String(part.name)]=part
		part.material_override=paint
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.extra_cull_margin=1.75
		if row.id==22:
			if part.name.begins_with("Veil"):veil.append(part)
			if part.name.begins_with("Tree"):tree_parts.append(part)
	detail.fit(figure,pieces,paint,row,visual)
	paint.set_shader_parameter("finish_bias",preload("res://scripts/combat/actor_finish.gd").COURT.get(receiver,Vector3.ZERO))
	rig=figure.find_child("*Skeleton*",true,false)
	palette.bind(rig,pieces.values(),paint,receiver)
	anim=figure.find_child("AnimationPlayer",true,false)
	anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if row.rank==2:return
	clearance=Stats.visual_top(key,height)+.32
	bar=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(1.87,.18) if elite else Vector2(1.23,.15)
	bar.mesh=quad
	bar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.material_override=ShaderMaterial.new()
	bar.material_override.shader=preload("res://forest_skills/health.gdshader")
	bar.material_override.set_shader_parameter("clearance",radius*.8*visual)
	if elite:bar.material_override.set_shader_parameter("tint",Color("ffbf57"))
	add_child(bar)

func set_hp(ratio:float,_elite:bool):
	if bar and last_hp!=ratio:
		bar.material_override.set_shader_parameter("fraction",ratio)
		last_hp=ratio

func _light(hurt:float,aura:float):
	if hurt!=last_hurt:
		paint.set_shader_parameter("hurt",hurt)
		last_hurt=hurt
	if aura!=last_aura:
		paint.set_shader_parameter("aura",aura)
		last_aura=aura

func clear_reaction():
	response.apply(paint,0.,true)
	_light(0.,0.)
	paint.set_shader_parameter("opacity",1.)

const StrikeResponse=preload("res://scripts/combat/strike_response.gd")
var response:=StrikeResponse.new()

func blade_reaction(e:Dictionary,dir:Vector3,action:int):
	response.start(dir,action,e.rank)
	e.flash=maxf(e.flash,.14)

func sample(key:String,f:float):
	if clip!=key:
		anim.play(key,0.)
		clip=key
	# seek(update=true) already writes this pose in manual mode.
	anim.seek(clampf(f,0.,.9999)*anim.current_animation_length,true)

func show_piece(key:String,enabled:bool):
	for part in pieces:
		if part==key or part.begins_with(key+"_") or part.ends_with("_"+key):pieces[part].visible=enabled

func _pair(e:Dictionary):
	# The two unit roots share a single skin, clip, health bar and reward.
	for name_key in ["black","white"]:
		var idx:=rig.find_bone(name_key+"body")
		if idx<0:continue
		var parent:=rig.get_bone_parent(idx)
		var root:=rig.get_bone_global_pose(parent)
		var centre:Vector3=rig.global_transform.affine_inverse()*e[name_key]
		var local:=root.affine_inverse()*centre
		local.y=rig.get_bone_rest(idx).origin.y
		if name_key=="white":local.y+=.051*(.5+.5*sin(e.clock*6.))
		rig.set_bone_pose_position(idx,local)

func pose(face:Vector3,clock:float,lift:float,stride:float,wind:float,_strike:float,flash:float,e:Dictionary,active:Dictionary):
	rotation.y=turn_motion.sample(face,clock)
	figure.rotation=Vector3.ZERO
	figure.position=Vector3.UP*lift
	figure.scale=Vector3.ONE*visual
	detail.refresh(clock,wind)
	if receiver==3:show_piece("Canopy",not e.has("landing"))
	if receiver==22:show_piece("Halo",true)
	if receiver==7:show_piece("Dream",e.glow>0.)
	if receiver==13 and e.get("scattered",false):
		show_piece("Body",false)
		figure.position+=Vector3(0.,.11,-.84)
	elif receiver==13:show_piece("Body",true)
	if receiver==15:
		figure.rotation.y=-TAU*(float(e.mask)-e.turn/.75)/3.
	if receiver==16 and e.stagger_pose>0.:figure.rotation.z=.97*smoothstep(0.,.31,e.stagger_pose)
	if receiver==22 and e.get("entrance",0.)>0.:
		figure.position.z-=minf(.93,e.entrance)
		figure.scale=Vector3.ONE*maxf(.02,1.-smoothstep(.69,1.59,e.entrance))
	if receiver==19 and e.action_code==1901 and e.mode=="wind":
		figure.position.y+=.9*sin(PI*smoothstep(.41,1.,e.age/e.prepare))
	if bar:
		bar.visible=(e.rank==1 or e.aggro or e.hp<e.max_hp) and e.false_time<=0.
		bar.position.y=clearance+lift
	for part in veil:part.visible=e.phase==1
	for part in tree_parts:part.visible=e.phase==3
	var fraction:float=e.flash/.15
	response.apply(paint,fraction,e.mode in ["wind","recover"] or e.stagger_pose>0. or receiver==18)
	_light(StrikeResponse.flash(fraction,e.rank),(wind*.78 if e.rank==2 else 0.)+.13*(e.phase-1))
	if active.has("clip"):
		sample(active.clip,active.phase)
	elif e.mode in ["wind","recover"]:
		var action:String="attack" if e.move_index==0 else "skill_%d"%(e.move_index+1)
		var a:float=e.age
		var t:float=.565*minf(1.,a/e.prepare)
		if a>e.prepare:
			t=.565+.435*clampf((a-e.prepare)/(e.finish-e.prepare),0.,1.)
		if e.action_code in [1800,1802]:
			t=.37*minf(1.,a/e.prepare) if a<e.prepare else lerpf(.37,.565,clampf((a-e.prepare)/(e.release_end-e.prepare),0.,1.))
			if a>e.release_end:t=.565+.435*(a-e.release_end)/(e.finish-e.release_end)
		if e.action_code==402:t=clampf(.565*a/.28,0.,.63)
		if e.action_code==1803:t=minf(.58,.565*a/e.prepare)
		if e.action_code==2211 and e.mode=="recover":t=.76+.21*smoothstep(e.finish-.47,e.finish,a)
		if e.action_code in [801,1001,1703,1801,1903,2003,2103,2200,2201,2204,2208,2210,2211]:
			var prev:float=e.prepare
			for v in e.volumes:
				if v.at<=e.prepare or v.at<=prev:continue
				if a>=prev and a<v.at:t=lerpf(.42,.565,(a-prev)/(v.at-prev))
				prev=v.at
		sample(action,t)
	elif e.stagger_pose>0. and e.fall_pose in ["kneel","sit","bow","fold"]:
		sample("hit",.41)
		figure.scale.y=visual*(1.-.42*smoothstep(0.,.25,e.stagger_pose))
		figure.rotation.x=.42*smoothstep(0.,.25,e.stagger_pose)
	elif flash>0. or e.stun>0. or e.down>0.:
		sample("hit",clampf(1.-flash,.12,.92) if flash>0. else .44)
	elif stride>0.:sample("walk",fposmod(e.steps,1.))
	else:sample("idle",fposmod(clock*.5,1.))

	if receiver==18:_pair(e)
	if receiver==8 and (e.has("v3_air") or e.lift>.08):
		var veil_joint:=rig.find_bone("veil")
		if veil_joint>=0:rig.set_bone_pose_position(veil_joint,rig.get_bone_rest(veil_joint).origin+Vector3.UP*.272)
	if receiver==16 and e.action_code==1602 and e.mode=="recover":
		var lid:=rig.find_bone("curtain")
		if lid>=0:rig.set_bone_pose_rotation(lid,rig.get_bone_rest(lid).basis.get_rotation_quaternion()*Quaternion(Vector3.RIGHT,-1.39))
	if receiver==17 and e.false_time>0.:
		for k in 3:
			var id:=rig.find_bone("bobbin"+str(k))
			if id>=0:rig.set_bone_pose_rotation(id,rig.get_bone_rest(id).basis.get_rotation_quaternion()*Quaternion(Vector3.UP,e.clock*(k+4.)))
	if receiver==22 and e.phase==3:
		show_piece("Halo",e.action_code not in [2209,2211] or e.mode=="idle")
	if receiver==20 and e.action_code==2003 and e.mode=="wind":
		for k in 6:
			var idx:=rig.find_bone("iris"+str(k))
			if idx>=0 and (k==0 or k==(3 if e.age<e.prepare else 4)):rig.set_bone_pose_scale(idx,Vector3(.91,.07,.91))

func fall(progress:float):
	if bar:bar.hide()
	show_piece("Body",true)
	if receiver==3:show_piece("Canopy",true)
	figure.scale=Vector3.ONE*visual
	figure.position=Vector3.DOWN*progress*.85 if receiver==19 else Vector3.ZERO
	figure.rotation=Vector3.ZERO
	sample("death",progress)
	_light(maxf(0.,1.-progress*7.),0.)
	paint.set_shader_parameter("opacity",1.-smoothstep(.67,1.,progress))
