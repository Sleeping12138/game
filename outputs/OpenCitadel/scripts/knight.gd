extends CharacterBody3D
const Stepper=preload("res://scripts/world/stepper.gd")
var auto_step_height:=.38
## Movement root and hit capsule are independent from the selected visual.
const GoldWarrior=preload("res://scripts/gold_warrior.gd")
@export var use_blender_warrior:=true
const SwimMotion=preload("res://scripts/swim_motion.gd")
const HurtMotion=preload("res://scripts/hurt_motion.gd")
const HitReaction=preload("res://data/hit_reaction.gd")
var reaction:HurtMotion
var combat_state:Dictionary
var swim:SwimMotion
var water:SwimMotion.Surface
var avatar:GoldWarrior
var body := Node3D.new()
var rig := Node3D.new()
var weapon: Node3D
var equipment := {}
var feet := []
var accent := []
var lamp := OmniLight3D.new()
var shadow := MeshInstance3D.new()
var face := Vector3.FORWARD
var jumps := 0
var jumped_this_step:=false
const FlipMotion = preload("res://scripts/flip_motion.gd")
const FlipBurst = preload("res://scripts/environment/flip_burst.gd")
var flip_motion: FlipMotion
var flip_fx: FlipBurst
var flip_age := -1.
var flip_origin := Vector3.ZERO
const Motion=preload("res://data/movement.gd")
const ROLL_COOLDOWN=Motion.COOLDOWN
var roll_period:=ROLL_COOLDOWN
var roll_cooldown := 0.
var sprinting := false
var clock := 0.0
var flash := 0.0
var model_key := ""
const Batch=preload("res://scripts/combat/rig_batch.gd")
static var _paint:StandardMaterial3D
# The mesh keys cover only visible choices. No meshes for stat rolls or upgrades.
static var _parts:Dictionary={}
var turn_motion:=preload("res://scripts/turn_motion.gd").new()
var step_motion:=preload("res://scripts/step_motion.gd").new()
var shadow_ray=PhysicsRayQueryParameters3D.new()
var _ground_tick:=-1
var _ground_hit:Dictionary
const STEEL="b8d7eb"
const DARK="2d415e"
const GOLD="ffc55c"
const CLOTH="dd4241"
const MAIL="6685a6"

func piece(parent,point,dim,tint,sides=0,top=1.0):
	var node = MeshInstance3D.new()
	if sides==0: node.mesh=BoxMesh.new()
	else:
		var cylinder=CylinderMesh.new()
		cylinder.radial_segments=sides
		cylinder.rings=1
		cylinder.height=1
		cylinder.top_radius=top*0.5
		cylinder.bottom_radius=0.5
		node.mesh=cylinder
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(tint)
	mat.roughness=0.64
	node.mesh.material=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position=point
	node.scale=dim
	return node

func _ready():
	collision_layer=2
	collision_mask=1
	floor_snap_length=.32
	floor_constant_speed=true
	var col=CollisionShape3D.new()
	col.shape=CapsuleShape3D.new()
	col.shape.radius=Motion.BODY_RADIUS
	col.shape.height=1.68
	col.position.y=.84
	add_child(col)
	add_child(body)
	body.add_child(rig)
	if use_blender_warrior:
		avatar=GoldWarrior.new()
		rig.add_child(avatar)
		flip_motion=FlipMotion.new(avatar)
		flip_fx=FlipBurst.new()
		add_child(flip_fx)
		weapon=avatar.socket
		equipment=avatar.sockets
		feet=[equipment["Foot.L"],equipment["Foot.R"]]
	add_child(lamp)
	lamp.position=Vector3(0,1.85,0)
	lamp.light_color=Color("ffdfa0")
	lamp.light_energy=2.1
	lamp.omni_range=6.4
	lamp.omni_attenuation=1.35
	var disk=CylinderMesh.new()
	disk.height=.012
	disk.top_radius=.43
	disk.bottom_radius=.43
	shadow.mesh=disk
	var shade=StandardMaterial3D.new()
	shade.albedo_color=Color(0.025,0.04,0.09,.58)
	shade.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	disk.material=shade
	add_child(shadow)
	shadow.top_level=true
	shadow_ray.collision_mask=1
	outfit({})

func reuse(key:String,joint:Node3D) -> bool:
	if not _parts.has(key): return false
	var part=MeshInstance3D.new()
	part.name="Paint"
	part.mesh=_parts[key]
	part.material_override=_paint
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	joint.add_child(part)
	return true

func bake(key:String,joint:Node3D):
	if _paint==null:
		_paint=StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo=true
		_paint.vertex_color_is_srgb=true
		_paint.roughness=.64
	_parts[key]=Batch.merge_rigid(joint,[],_paint).mesh

func outfit(gear):
	var id=gear.get("weapon",{}).get("id","rust")
	var key=id
	for slot in ["head","chest","legs","feet"]:
		key+="|"+gear.get(slot,{}).get("id","")
	if key==model_key: return
	model_key=key
	if avatar:
		avatar.outfit(self,gear,id)
		return
	for n in rig.get_children(): n.free()
	feet.clear()
	accent.clear()
	var armor=gear.has("chest")
	var helm=gear.has("head")
	var boots=gear.has("feet")
	for s in [-1,1]:
		var leg=Node3D.new()
		rig.add_child(leg)
		leg.position=Vector3(.17*s,.52,0)
		feet.append(leg)
		var leg_key="boot"+str(boots)+str(gear.has("legs"))
		if not reuse(leg_key,leg):
			piece(leg,Vector3(0,-.17,0),Vector3(.232,.37,.246),GOLD if gear.has("legs") else DARK,8)
			piece(leg,Vector3(0,-.41,-.05),Vector3(.269,.215,.39),STEEL if boots else MAIL)
			if boots: piece(leg,Vector3(0,-.32,0),Vector3(.29,.09,.3),GOLD)
			bake(leg_key,leg)
	var torso_key="torso"+str(armor)+str(helm)
	if not reuse(torso_key,rig):
		torso(armor,helm)
		bake(torso_key,rig)
	weapon=Node3D.new()
	weapon.name="SwordSocket"
	rig.add_child(weapon)
	weapon.position=Vector3(.47,.76,-.2)
	var weapon_key="blade"+id
	if not reuse(weapon_key,weapon):
		blade(id)
		bake(weapon_key,weapon)

func torso(armor,helm):
	piece(rig,Vector3(0,.79,0),Vector3(.64,.64,.52),MAIL if armor else STEEL,8,1.18)
	piece(rig,Vector3(0,.59,0),Vector3(.72,.13,.59),"593437",8)
	piece(rig,Vector3(0,.59,-.285),Vector3(.17,.13,.05),GOLD)
	piece(rig,Vector3(0,.79,.31),Vector3(.64,.88,.115),CLOTH).rotation.x=-.24
	piece(rig,Vector3(0,.4,.41),Vector3(.65,.08,.13),GOLD).rotation.x=-.24
	piece(rig,Vector3(0,1.1,0),Vector3(.8,.15,.73),CLOTH,10)
	for s in [-1,1]:
		piece(rig,Vector3(s*.4,.975,0),Vector3(.36,.26,.48),GOLD if armor else MAIL,8,.83)
		piece(rig,Vector3(s*.425,.79,-.08),Vector3(.22,.26,.27),DARK,8)
		piece(rig,Vector3(s*.442,.737,-.212),Vector3(.23,.21,.24),MAIL,8)
	piece(rig,Vector3(0,1.46,0),Vector3(.86,.62,.79),STEEL,10,1.02)
	piece(rig,Vector3(0,1.779,0),Vector3(.88,.15,.81),GOLD if helm else MAIL,10,.67)
	piece(rig,Vector3(0,1.36,-.27),Vector3(.67,.31,.315),DARK,8,1.11)
	piece(rig,Vector3(0,1.49,-.328),Vector3(.69,.142,.17),"121c31")
	for s in [-1,1]:
		piece(rig,Vector3(.165*s,1.484,-.42),Vector3(.083,.064,.028),"fff3ac")
		piece(rig,Vector3(.39*s,1.48,0),Vector3(.089,.16,.16),GOLD)
		if helm: piece(rig,Vector3(.431*s,1.776,0),Vector3(.16,.42,.17),GOLD,6,.25).rotation.z=-.59*s
	piece(rig,Vector3(0,1.56,-.417),Vector3(.079,.345,.083),GOLD)
	piece(rig,Vector3(0,1.902,.04),Vector3(.152,.18,.32),CLOTH)
	piece(rig,Vector3(0,1.99,.234),Vector3(.155,.17,.41),"f45042").rotation.x=.29
	piece(rig,Vector3(0,1.923,.49),Vector3(.13,.15,.25),CLOTH).rotation.x=.6

func blade(id):
	var reach=1.78 if id=="spear" else 1.22 if id in ["greatsword","royal"] else 1.01
	var blunt=id in ["hammer","axe","spear"]
	var w=.29 if id=="greatsword" else .18
	piece(weapon,Vector3(0,0,-.03),Vector3(.098,.11,.58),"65362b")
	piece(weapon,Vector3(0,0,.24),Vector3(.135,.14,.1),GOLD)
	piece(weapon,Vector3(0,0,-.27),Vector3(.48,.124,.105),GOLD)
	piece(weapon,Vector3(0,0,-.29-reach*.5),Vector3(.082 if blunt else w,.077,reach),"965537" if blunt else "da9061" if id=="rust" else "c1efff")
	if blunt:
		piece(weapon,Vector3(0,0,-.27-reach),Vector3(.53 if id!="spear" else .24,.37 if id=="hammer" else .125,.4),STEEL,0 if id=="hammer" else 6)
	else:
		piece(weapon,Vector3(w*.46,0,-.29-reach*.5),Vector3(.047,.084,reach),"fff3cd")
		piece(weapon,Vector3(0,0,-.31-reach),Vector3(w,.172,.078),STEEL,4,0).rotation.x=-PI/2

func in_water() -> bool:
	return water!=null and water.covers_feet(global_position)

func stop_land_actions(pad):
	pad.cancel_sprint()
	sprinting=false
	# An interrupted land roll goes straight to recovery. Its movement,
	# invulnerability and pose all read this same clock.
	if Motion.phase(roll_cooldown,roll_period)>=0.:
		roll_cooldown=roll_period-Motion.DURATION
		velocity.x=0.
		velocity.z=0.

# The capsule can lose is_on_floor() for several ticks on a short descent.
# Accept only a continuous walkable tread, never proximity alone on a fall.
func on_tread(dt:float)->bool:
	if is_on_floor():return true
	return step_motion.supported and step_motion.contact(self,dt,_probe_ground(),auto_step_height,false)==step_motion.Contact.CONTINUOUS

func roll_ready(dt:float)->bool:
	return roll_cooldown<=0. and on_tread(dt)

func drive(dt:float,pad,speed:float,double:bool,can_roll:bool)->bool:
	jumped_this_step=false
	var v:Vector3=pad.move()
	var locked:=HitReaction.locked(combat_state)
	var wet:=in_water()
	if wet: stop_land_actions(pad)
	var started:bool=not wet and not locked and pad.presses.has("roll") and can_roll and roll_ready(dt)
	if started:
		var intent:Vector3=pad.roll_vector if pad.roll_vector.length_squared()>.001 else v
		if intent.length_squared()>.001: face=intent.normalized()
		roll_cooldown=roll_period
	var elapsed:=roll_period-roll_cooldown
	roll_cooldown=maxf(0.,roll_cooldown-dt)
	if roll_cooldown<.00001: roll_cooldown=0.
	if locked:
		sprinting=false
		move_step(dt,Vector3.ZERO,false,0.,false)
		return false
	if elapsed<Motion.DURATION:
		sprinting=false
		var distance:=Motion.travel(elapsed+dt)-Motion.travel(elapsed)
		move_step(dt,face,false,distance/dt,double)
	else:
		sprinting=pad.running()
		move_step(dt,v,pad.presses.has("jump"),speed*(Motion.RUN_SCALE if sprinting else 1.),double)
	# The movement itself may cross the bank before combat runs this frame.
	if not wet and (sprinting or elapsed<Motion.DURATION) and in_water():
		stop_land_actions(pad)
		velocity.x=v.x*speed
		velocity.z=v.z*speed
	return started

# A compatible skill can own this step's horizontal motion. It must still
# use the same jump count, floor contact and impulse, with one physics move.
func try_jump(dt:float,double:bool,show_flip:=true)->bool:
	var grounded:=on_tread(dt)
	# Before the first physics tick of a new or restored game, Godot has
	# no floor contact yet. Only probe a stationary takeoff, never a fall.
	if not grounded and velocity.y==0.:
		var contact:=KinematicCollision3D.new()
		grounded=test_move(global_transform,Vector3.DOWN*.01,contact) and contact.get_normal().y>=cos(floor_max_angle)
	if grounded: jumps=0
	else: jumps=maxi(jumps,1)
	if not in_water() and (grounded or (double and jumps==1)):
		jumped_this_step=true
		jumps+=1
		velocity.y=8
		if jumps==2 and avatar and show_flip:
			flip_age=0.
			flip_origin=global_position
			combat_state.air_flip={"age":flip_age,"origin":flip_origin}
		return true
	return false

func move_step(dt:float,v:Vector3,jump:bool,speed:float,double:bool):
	if v.length_squared()>.001: face=v.normalized()
	velocity.x=v.x*speed
	velocity.z=v.z*speed
	if not jump:
		jumps=0 if is_on_floor() else maxi(jumps,1)
	if not jump or not try_jump(dt,double):
		if flip_age>=0.:
			flip_age+=dt
			combat_state.air_flip.age=flip_age
		velocity.y-=20*dt
		if is_on_floor() and velocity.y<=0. and not v.is_zero_approx():
			var limit:=auto_step_height
			if water:
				var depth:=water.level_at(global_position)-global_position.y
				if depth>0.:
					limit=minf(Motion.MAX_BANK_STEP,depth+Motion.BANK_ABOVE_WATER)
			Stepper.try_step(self,Vector3(velocity.x,0.,velocity.z)*dt,limit)
	move_and_slide()
	if flip_age>=0. and (is_on_floor() or in_water() or flip_age>=FlipBurst.LIFE):
		_end_flip()

func _end_flip():
	flip_age=-1.
	combat_state.erase("air_flip")
	flip_fx.clear()

func bind_combat(state:Dictionary):
	combat_state=state
	if avatar:
		var saved:Dictionary=state.get("air_flip",{})
		if jumps==2 and not in_water() and saved.get("age",-1.)>=0. and saved.age<FlipBurst.LIFE:
			flip_age=saved.age
			flip_origin=saved.origin
			# The first and last frames crossfade with the normal airborne pose.
			avatar.lift=saved.get("lift",1.)
			avatar.gait=saved.get("gait",0.)
			avatar.sprint=saved.get("sprint",0.)
			avatar.stride=saved.get("stride",0.)
			avatar.idle.seek(saved.get("idle",0.),true)
		elif not saved.is_empty() or flip_age>=0.:
			_end_flip()
		reaction=HurtMotion.new(avatar,state)
		add_child(reaction.splash)

func bind_water(surface):
	water=surface
	if avatar and surface:
		swim=SwimMotion.new(avatar,surface)
		add_child(swim.wake)

# Use the sampled bone, not a possibly one-frame-old BoneAttachment transform.
func blade_frame()->Transform3D:
	if avatar:
		return avatar.bones.global_transform*avatar.bones.get_bone_global_pose(avatar.index["Weapon.R"])
	return weapon.global_transform*Transform3D(GoldWarrior.BLADE_BASIS.inverse(),Vector3.ZERO)

# A lunge can change the ground between input and the final pose. Reuse
# the ray only within the same physics tick and at exactly the same position.
func _probe_ground()->Dictionary:
	var from:=global_position+Vector3.UP*.18
	var tick:=Engine.get_physics_frames()
	if _ground_tick!=tick or shadow_ray.from!=from:
		_ground_tick=tick
		shadow_ray.from=from
		shadow_ray.to=from-Vector3.UP*110
		_ground_hit=get_world_3d().direct_space_state.intersect_ray(shadow_ray)
	return _ground_hit

func _airborne_motion()->bool:
	return not is_on_floor() and (jumps>0 or absf(velocity.y)>.1)

func airborne_for_attack(dt:float)->bool:
	if not _airborne_motion() or in_water():return false
	# The previous pose alone cannot distinguish a new step from a jump.
	return step_motion.contact(self,dt,_probe_ground(),auto_step_height,false)==step_motion.Contact.NONE

func pose(dt:float,moving:bool,swing:float,ult:bool,skill_active:=false,until_hit:=INF):
	clock+=dt
	var hit:=_probe_ground()
	var state:Dictionary=combat_state.get("v3",{})
	var melee:bool=state.get("action",0) in [1,2,3,4,5]
	var wet:=in_water()
	body.position.y=step_motion.update(self,dt,hit,auto_step_height,wet,melee)
	body.scale=Vector3.ONE
	var disabled:=HitReaction.locked(combat_state) or (reaction!=null and reaction.death_time>=0.)
	if disabled:
		moving=false
		swing=-1.
	var phase:=-1. if disabled else Motion.phase(roll_cooldown,roll_period)
	# The warrior faces local -Z. A zero-time pose restores the saved heading.
	if dt<=0.:turn_motion.reset()
	var seconds:=turn_motion.HERO
	if phase>=0.:seconds=turn_motion.ROLL
	elif skill_active or swing>=0.:seconds=turn_motion.ACTION
	body.rotation.y=turn_motion.sample(-face,clock,seconds,until_hit)
	rig.transform=GoldWarrior.roll_transform(phase)
	if avatar:
		flip_motion.clear_pose()
		if reaction: reaction.clear_pose()
		if swim: swim.clear_pose()
		var label:String=state.get("clip","")
		var attacking:=not disabled and phase<0. and not label.is_empty() and label!="Guard"
		if attacking:
			if label=="Wheel":rig.transform=GoldWarrior.AttackPose.wheel_transform(state.angle)
			avatar.melee.sample(dt,state,Vector2(velocity.x,velocity.z).length(),avatar.blade_mesh)
			avatar.sprint=0.
			avatar.gait=avatar.melee.step_weight
			if avatar.gait>0.:
				avatar.stride=avatar.melee.cycle*TAU
				avatar._ground_feet()
			avatar.lift=0.
			# Let the blade stay visible through the windup, charge and follow-through.
			swing=clampf(swing,0.,.73)
		else:
			avatar.melee.release(avatar.blade_mesh)
			if not state.is_empty():swing=-1.
			var airborne:=_airborne_motion() and not step_motion.supported
			avatar.animate(dt,moving,airborne,velocity.y,swing,flash,sprinting,phase)
			if not airborne and not wet and not disabled and phase<0. and swing<0. and not skill_active:
				avatar.lead_turn((-body.basis.z).cross(face).y)
		if flip_age>=0.:
			if attacking or disabled or phase>=0. or is_on_floor() or wet:
				_end_flip()
			else:
				var saved:Dictionary=combat_state.air_flip
				saved.lift=avatar.lift
				saved.gait=avatar.gait
				saved.sprint=avatar.sprint
				saved.stride=avatar.stride
				saved.idle=avatar.idle.current_animation_position
				flip_motion.sample(flip_age,swing)
				flip_fx.sample(flip_age,flip_origin,global_position,face,body.scale.y)
		if swim:
			swim.update(dt,self,face,moving,not is_on_floor() and velocity.y>0.1,phase>=0.,0.25 if skill_active else swing,body.scale.y)
		if reaction:
			reaction.update(dt,self,swim,moving or not is_on_floor(),swing>=0. and swing<.74,phase>=0.)
	else:
		var cadence:=17. if sprinting else 12.
		if phase<0.: rig.position.y=abs(sin(clock*cadence))*.068 if moving else .025*sin(clock*3)
		for n in 2: feet[n].rotation.x=-.95 if phase>=0. else sin(clock*cadence+PI*n)*.6 if moving else 0
		weapon.rotation=Vector3(.73,-.25,-.1)
		if swing>=0:
			weapon.rotation.x=.24+cos(swing*TAU)*.37
			weapon.rotation.y=lerpf(-1.42,1.52,smoothstep(.08,.58,swing))
			weapon.position.z=-.21-.32*sin(swing*PI)
		else: weapon.position.z=-.21
	# Swimming and the get-up pose both restore the socket during animation.
	if combat_state.has("dropped_weapon"):
		weapon.hide()
	flash=maxf(flash-dt,0)
	lamp.light_color=Color("ff5040") if flash>0 else Color("ffb433" if ult else "ffe2af")
	lamp.light_energy=6.2 if ult or flash>0 else 1.95
	shadow.visible=not hit.is_empty()
	if shadow.visible:
		shadow.global_position=hit.position+hit.normal*.018
		shadow.global_basis=Basis(Quaternion(Vector3.UP,hit.normal))
		if reaction and reaction.grounded>0.:
			var stretch:=Vector3(1.+.12*reaction.grounded,1.,1.+1.12*reaction.grounded)
			shadow.global_basis*=Basis.looking_at(face,Vector3.UP).scaled_local(stretch)
