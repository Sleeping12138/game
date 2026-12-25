extends Node3D
## Visual-only assembly. All clocks and hit ledgers belong to the saved encounter.
const Stats=preload("res://data/enemies.gd")
const BASE="res://scripts/combat/ember/models/"
const Tint=preload("res://scripts/combat/ember/pigment.gdshader")
var skin:=ShaderMaterial.new()
var anim:AnimationPlayer
var model:Node3D
var other:Node3D
var strip:MeshInstance3D
var size_y:float
var serial:int
var clip:=""
var twin_gear:Node3D
var right_hand:MeshInstance3D
# Head/weapon clearance differs from the gameplay hurt capsules.
const HEIGHT={3:2.25,4:2.39,5:2.92,7:1.85,10:3.04,15:2.77,16:2.66,26:1.89}
static var contact_mesh:PlaneMesh
static var contact_ink:ShaderMaterial

func add_contact(radius:float):
	if contact_mesh==null:
		contact_mesh=PlaneMesh.new()
		contact_mesh.size=Vector2.ONE
		contact_ink=ShaderMaterial.new()
		contact_ink.shader=preload("res://scripts/combat/ember/foot.gdshader")
	var foot:=MeshInstance3D.new()
	foot.mesh=contact_mesh
	foot.material_override=contact_ink
	foot.position.y=.021
	foot.scale=Vector3(2.5,1.,3.56 if serial in [2,4,5,16,18] else 2.65)*radius
	foot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(foot)

func equip_twin():
	# Inherited pieces are rigid, local to a shared right-hand socket.
	var rig:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	right_hand=model.find_child("ToolR",true,false)
	var socket:=BoneAttachment3D.new()
	rig.add_child(socket)
	socket.bone_name="weapon_socket.R"
	twin_gear=load_part("ember_twins_blades_toolr" if serial==23 else "ember_twins_toolr")
	twin_gear.reparent(socket,false)
	twin_gear.hide()

func load_part(key:String)->Node3D:
	var piece:Node3D=load(BASE+key+".glb").instantiate()
	add_child(piece)
	for mesh in piece.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=skin
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.extra_cull_margin=2.
	return piece

func mount(e:Dictionary,row:Dictionary):
	skin.shader=Tint
	serial=row.id
	var visual:=Stats.visual_scale(e.kind)
	size_y=Stats.visual_top(e.kind,HEIGHT.get(serial,row.h))
	model=load_part(e.kind)
	model.scale=Vector3.ONE*visual
	anim=model.find_child("AnimationPlayer",true,false)
	if anim:anim.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if serial in [8,24]:
		other=load_part("sun_egg" if serial==24 else "clay_heart")
		other.hide()
	add_contact(row.r*visual)
	if serial in [23,25]:equip_twin()
	if serial==24:return
	strip=MeshInstance3D.new()
	strip.mesh=QuadMesh.new()
	strip.mesh.size=Vector2(1.8,.17) if e.rank else Vector2(1.21,.15)
	strip.material_override=ShaderMaterial.new()
	strip.material_override.shader=preload("res://forest_skills/health.gdshader")
	strip.material_override.set_shader_parameter("clearance",row.r*.74*visual)
	if serial==18:strip.material_override.set_shader_parameter("rear_extent",3.1*visual)
	if e.rank or serial==26:strip.material_override.set_shader_parameter("tint",Color("ffbf53"))
	strip.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(strip)

func sample(key:String,phase:float):
	if not anim:return
	if key!=clip:
		clip=key
		anim.play(key)
	anim.seek(anim.current_animation_length*clampf(phase,0.,.9999),true)
	anim.advance(0.)

func blade_reaction(e:Dictionary,_dir:Vector3,_action:int):
	e.flash=maxf(e.flash,.14)

func present(e:Dictionary,hero:Vector3):
	position.y=e.lift
	rotation.y=atan2(e.face.x,e.face.z)
	if twin_gear:
		twin_gear.visible=e.get("inherit",false) and e.get("handoff",0.)<.72
		right_hand.visible=not twin_gear.visible
	var folded:bool=e.get("egg",false) and e.get("hatch",0.)>12.
	var changed:bool=(e.get("egg",false) and not folded) or e.get("core",0.)>0.
	if other:
		model.visible=not changed
		other.visible=changed
	if strip:
		strip.visible=e.rank==1 or e.aggro or e.hp<e.max_hp or serial==26
		strip.position.y=(.87 if changed else size_y)+.36
		strip.material_override.set_shader_parameter("fraction",e.hp/e.max_hp)
	skin.set_shader_parameter("hurt",minf(1.,e.flash*6.5))
	skin.set_shader_parameter("warrior_foot",hero)
	skin.set_shader_parameter("aura",e.wind+.18*(e.phase-1))
	skin.set_shader_parameter("tell",Color("ff8126") if e.phase<3 else Color("fff9c4"))
	if serial==24:
		skin.set_shader_parameter("mood",[0.,0.,.29,.86][e.phase])
	if serial==26:
		model.scale.y=.58 if e.hp<=1. else 1.
		return
	if folded:
		sample("fold",clampf((13.4-e.hatch)*.5,0.,.7))
		return
	if changed:return
	if e.get("handoff",0.)>0.:
		sample("skill_4",1.-e.handoff/1.5)
		return
	var move:Dictionary=e.get("move_data",{})
	if not move.is_empty():
		var t:float=move.age
		if serial==5 and move.n==1 and t>move.wind:
			sample("gallop",fposmod((t-move.wind)*3.18,1.))
			return
		if serial==14 and move.get("latched",false):
			sample("skill_2",clampf((t-move.wind)/.7,0.,1.))
			return
		var anchor:=.56
		if serial==4:anchor=.28 if move.n==1 else .37
		if serial==6 and move.n==1:anchor=.384
		if serial==5 and move.n==1:anchor=.476
		var pos:float=anchor*t/move.wind if t<move.wind else anchor+(1.-anchor)*(t-move.wind)/(move.end-move.wind+.25)
		if serial==4:pos=anchor+(t-move.wind)/(2.5 if move.n==1 else 2.7) if t>=move.wind else pos
		sample("attack" if move.n==1 else "skill_%d"%move.n,pos)
	elif e.flash>.01 or e.stun>0.:sample("hit",1.-e.flash/.16 if e.flash>.01 else .29)
	elif e.get("moving",false):sample("walk",e.stride)
	elif e.mode=="phase" and serial==24:sample("ascend",1.-e.wait/1.2)
	else:sample("idle",fposmod(e.clock*.5,1.))
