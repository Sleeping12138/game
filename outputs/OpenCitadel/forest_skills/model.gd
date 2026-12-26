extends Node3D
## Pose and attachments are sampled from the saved combat clock. Movement,
## jumps and impacts belong to the enemy body. Imported clips stay in place.
const Cast = preload("res://forest_skills/cast.gd")
const Crown = preload("res://forest_skills/morgas.gd")
const Stats = preload("res://data/enemies.gd")
const Times=preload("res://data/forest_actions.gd")
const BABY_SCALE := .404
const UP := Vector3.UP
var turn_motion:=preload("res://scripts/turn_motion.gd").new()
var kind: String
var rig: Skeleton3D
var figure: Node3D
var player: AnimationPlayer
var bar := MeshInstance3D.new()
var shadow := MeshInstance3D.new()
var _pairs: Array[Vector2i]=[]
var _pupils: MeshInstance3D
var _rage: ShaderMaterial
var _crest: MeshInstance3D
var _clapper: MeshInstance3D
var _litter: MeshInstance3D
var _arrow: MeshInstance3D
var _sacs: Array[MeshInstance3D] = []
var _coat: ShaderMaterial
var _flash := 0.
var _health := 1.
var _ward := 0.
var _bar_y: float
var _normal := UP
var _size := 1.
var _crown: Cast
var _last_feet := Vector3.INF

const LodStream = preload("res://forest_skills/stream.gd")
var lod := LodStream.new()

func setup(species:String, height:float, radius:float, elite:bool) -> void:
	kind = species
	var asset := "venom_spider" if kind == "spiderling" else kind
	var visual := Stats.visual_scale(kind)
	# Spiderlings reuse the adult mesh but already have their own height and radius.
	_size = BABY_SCALE if kind == "spiderling" else visual
	figure = lod.init(asset, height*visual, 2 if kind=="morgas" else (1 if elite else 0))
	_coat = lod.coat
	add_child(figure)
	figure.scale = Vector3.ONE * _size
	rig = figure.find_children("*","Skeleton3D",true,false)[0]
	player = figure.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for part:MeshInstance3D in figure.find_children("*","MeshInstance3D",true,false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = _coat
		match String(part.name):
			"Arrow": _arrow = part
			"Clapper": _clapper = part
			"Crest": _crest = part
			"Pupils":
				_pupils = part
				_rage = ShaderMaterial.new()
				_rage.shader = preload("res://forest_skills/frenzy.gdshader")
				lod.eyes = _rage
			"EggSac.L","EggSac_L","EggSacL": _sacs.push_front(part)
			"EggSac.R","EggSac_R","EggSacR": _sacs.push_back(part)
	if kind=="goblin_berserker":
		for joint in ["upper_arm","forearm","hand"]:
			_pairs.append(Vector2i(rig.find_bone(joint+".R"),rig.find_bone(joint+".L")))
		for joint in ["spine","head"]:
			var bone:=rig.find_bone(joint)
			_pairs.append(Vector2i(bone,bone))
	if kind=="jade_serpent":
		_pairs.append(Vector2i(rig.find_bone("neck.L"),rig.find_bone("neck.R")))
		_pairs.append(Vector2i(rig.find_bone("head"),rig.find_bone("second_head")))
	if kind=="leaf_mantis":
		_litter=_leaf_cover()
		add_child(_litter)
	if kind == "morgas":
		_crown = Cast.new()
		add_child(_crown)
		_crown.bind_rig(rig)
	_play(&"idle", 0.)
	lod.bind_pose(rig)
	# Morgas uses the screen HUD. The other actors need headroom above
	# the *visible* silhouettes, including the giant's shoulders and egg sacs.
	_bar_y = height*visual+.39
	var rim:float = {"broodmother":1.05,"stone_giant":1.08,"giant_hornet":.95,
		"cursed_raven":.78,"venom_spider":.58,"old_treant":.83}.get(kind,radius*.7)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.96,.2) if elite else Vector2(1.26,.17)
	if kind == "spiderling": quad.size = Vector2(.71,.13)
	bar.mesh = quad
	# Same main-camera-only layer as the hero's ground contact. The water
	# mirror must not redraw health gauges or a second copy of the shadow.
	bar.layers = 2
	shadow.layers = 2
	bar.name = "Health"
	bar.position.y = _bar_y
	bar.material_override = ShaderMaterial.new()
	bar.material_override.shader = preload("res://forest_skills/health.gdshader")
	bar.material_override.set_shader_parameter("clearance",rim*visual)
	if elite: bar.material_override.set_shader_parameter("tint",Color("ffc353"))
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.visible = elite
	add_child(bar)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.,1.64)*maxf(.3,radius*1.32)*visual
	shadow.mesh = plane
	shadow.name = "Contact"
	shadow.material_override = ShaderMaterial.new()
	shadow.material_override.shader = preload("res://forest_skills/contact.gdshader")
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)

func set_hp(fraction:float, elite:bool) -> void:
	if fraction != _health:
		_health = clampf(fraction,0.,1.)
		bar.material_override.set_shader_parameter("fraction",_health)
	bar.visible = not _crown and (elite or _health < 1.)

func contact(world, feet:Vector3, terraces:=false, hero:=Vector3(0.,-10000.,0.)) -> void:
	if lod.large: _coat.set_shader_parameter("hero",hero)
	if _last_feet != feet:
		_last_feet = feet
		var y:float = world.ground(feet)
		shadow.visible = y > -5. and absf(y-feet.y)<2.8
		shadow.position.y = y-feet.y+.022
		shadow.material_override.set_shader_parameter("fade",clampf(1.-.48*(feet.y-y),.28,1.))
		# Slopes need an inclined contact plane. The stepped map already
		# samples a horizontal tread at the actor's feet.
		if not terraces:
			var dx:float = world.ground(feet+Vector3.RIGHT*.18)-y
			var dz:float = world.ground(feet+Vector3.BACK*.18)-y
			_normal = Vector3(-dx,.18,-dz).normalized() if maxf(absf(dx),absf(dz))<.18 else UP
	if not terraces: shadow.global_basis = Basis(Quaternion(UP,_normal))

func _play(clip:StringName, phase:float) -> void:
	if player.current_animation != clip: player.play(clip)
	player.seek(clampf(phase,0.,.99999)*player.current_animation_length,true)

# Reflect only the sampled movement. Both weapons, the horns and the uneven
# neck heights stay on their own rest transforms. Local rest axes are aligned.
func _other_side():
	for pair in _pairs:
		var left:=rig.get_bone_pose(pair.x)
		var right:=rig.get_bone_pose(pair.y)
		var l:=rig.get_bone_rest(pair.x).origin
		var r:=rig.get_bone_rest(pair.y).origin
		rig.set_bone_pose(pair.x,Transform3D(Basis.FLIP_X*right.basis*Basis.FLIP_X,l+Basis.FLIP_X*(right.origin-r)))
		rig.set_bone_pose(pair.y,Transform3D(Basis.FLIP_X*left.basis*Basis.FLIP_X,r+Basis.FLIP_X*(left.origin-l)))

# Display-only response. Neither the collision shape nor attack steering moves.
const StrikeResponse=preload("res://scripts/combat/strike_response.gd")
var _struck_id := ""
var _struck_until := -1.
var _strike_vector := Vector3.ZERO
var _strike_kind := 0
func clear_reaction():
	_strike_kind=0
	_struck_id=""

func blade_reaction(e:Dictionary, direction:Vector3, id:int):
	_struck_id=str(e.id)
	_struck_until=e.clock+.145
	_strike_vector=direction
	_strike_kind=id

func pose(face:Vector3, clock:float, lift:float, stride:float, _wind:float, _strike:float,
		flash:float, e:Dictionary, cast:Dictionary={}) -> void:
	lod.update(self)
	bar.visible = not _crown and (bar.visible or e.aggro)
	if _ward != e.get("shield",0.):
		_ward = e.shield
		bar.material_override.set_shader_parameter("ward",_ward/18.)
	if _flash != flash:
		_flash = flash
		_coat.set_shader_parameter("flash",StrikeResponse.flash(flash/.9,e.rank)*.72)
	var skill:int = cast.get("id",0)
	var t:float = cast.get("t",0.)
	var u:float = t-cast.get("wind",0.)
	var flight:float = cast.get("flight",0.)
	var q := clampf(u/maxf(.001,flight),0.,1.)
	var lead:float = cast.get("lead",0.)
	var w := clampf((t-lead)/maxf(.001,cast.get("wind",0.)-lead),0.,1.)
	# Skill 14 already turns during its wind-up. Sample that heading once.
	if skill==14:
		turn_motion.reset()
		face=face.rotated(UP,face.signed_angle_to(cast.from_yaw,UP)*(1.-smoothstep(0.,.66,w)))
	rotation.y=turn_motion.sample(face,clock)
	var angle := Vector3.ZERO
	if _pupils:
		_pupils.material_override = _rage if e.get("frenzy",false) else _coat
	if _crest:
		_crest.visible = not e.get("awakened",false)
	if _clapper:
		_clapper.visible=skill!=55 or u<0. or u>flight*2.+Times.CHAIN_PAUSE
	if _litter:
		_litter.visible=e.get("hp",0.)>0. and not e.aggro and not skill and stride==0. and e.mode=="idle"
		figure.visible=not _litter.visible
	var shift := UP*lift
	var size := Vector3.ONE
	var walk := stride > .0
	var step := stride
	var alternate:=skill==41
	var action := .375*w+.25*smoothstep(-.12,.02,u)+.375*smoothstep(.05,.77,u)
	if skill:
		walk = u>0. and q<1. and skill in [10,13,22,34,38]
		step = fposmod(t*(1. if skill==10 else 2.65),1.)
	match skill:
		40,42:
			var beat:float=cast.get("beat",Times.SECOND_BITE)
			var slot:=clampi(floori((u+.14)/beat),0,1 if skill==40 else 2)
			alternate=slot%2==1
			var local:=u-slot*beat
			if slot>0:
				action=.36*smoothstep(-.16,-.085,local)+.265*smoothstep(-.085,.0,local)+.375*smoothstep(.02,.17,local)
			else:
				action=.375*w+.25*smoothstep(-.12,.0,u)+.375*smoothstep(.03,beat-.16,u)
			angle.y=(1. if slot%2 else -1.)*(.28 if skill==42 else .112)*sin(PI*action)
		43,52,53:
			angle.x=-.19*w*(1.-smoothstep(.0,.36,u))
			size.y+=.12*sin(PI*action)
		44:
			size.y=.23+.77*smoothstep(0.,.58,w)
		45:
			angle.x=.11*w*(1.-smoothstep(flight,flight+.46,u))
			if u>=flight: action=.63+.37*smoothstep(flight+.34,flight+.78,u)
		47,50,56:
			size.y=1.-.17*smoothstep(.0,1.,w)*(1.-smoothstep(.0,.22,u))
		51:
			angle.x=-.24*sin(PI*2.*q)
			size.y-=.24*w*(1.-smoothstep(.0,.093,u))
		54:
			angle.y=(-.9*w+1.88*smoothstep(-.08,.18,u))*(1.-smoothstep(.18,.68,u))
		1,4:
			var low := smoothstep(.15,1.,w)*(1.-smoothstep(0.,.09,u))
			var land := smoothstep(.85,1.,q)*(1.-smoothstep(.65,1.19,u-flight))
			var squeeze := low*.32+land*(.57 if skill==1 else .21)
			size = Vector3(1.+squeeze*.46,1.-squeeze,1.+squeeze*.46)
		2:
			angle.x = -TAU*q
			var pivot := UP*.46
			shift += pivot-pivot.rotated(Vector3.RIGHT,angle.x)
		12:
			walk = t<lead
		13,22,34,38:
			size.y -= .13*w*(1.-smoothstep(0.,.13,u))
			if skill in [34,38] and q>=1.:
				angle.x = .14*sin(PI*clampf((u-flight)/maxf(.01,cast.duration-cast.wind-flight),0.,1.))
		15,33,37:
			var local := u-1.1 if skill==37 and u>=.31 else u
			var side := -1. if skill==37 and u<.31 else 1.
			var prep := smoothstep(-.68,-.02,local)
			var after := smoothstep(-.02,.18,local)
			angle.y = side*(-.87*prep+1.64*after)*(1.-smoothstep(.2,.68,local))
			if skill==37 and u>=.31: action = .375*prep+.25*after+.375*smoothstep(.21,.89,local)
		17,20:
			angle.x = .51*sin(PI*q)
			# The v001 flying meshes have a built-in hover, even at zero lift.
			shift.y -= .31*q*(1.-smoothstep(.99,1.35,u-flight))
		18:
			angle.z = -.39*w*(1.-q)*signf(cast.dist)
		23:
			angle.y = -.34*sin(PI*clampf((u+.7)/1.14,0.,1.))
		28,35:
			var reach := smoothstep(.41,.96,w)*(1.-smoothstep(-.14,.01,u))
			angle.x = -.26*reach
			shift.y += .28*reach
			size.y -= .12*smoothstep(-.12,.0,u)*(1.-smoothstep(.12,.55,u))
		36:
			angle.x = -.18*w*(1.-smoothstep(0.,.23,u))
	if e.get("exposed",0.)>0. or e.get("stun",0.)>0.:
		angle.x += .15+.025*sin(clock*8.)
		size.y *= .9
	if e.mode=="phase": angle.x = -.19*sin(PI*clampf(e.time,0.,1.))
	var basis:=Basis.from_euler(angle)
	if _strike_kind and _struck_id==str(e.id) and clock<_struck_until and not skill and not _crown:
		var f:=clampf((_struck_until-clock)/.145,0.,1.)
		var pressure:=StrikeResponse.spring(f)*(.54 if e.rank else 1.)
		var launch:=_strike_kind==4
		var move:=_strike_vector.rotated(UP,-rotation.y)
		var side:=UP.cross(move)
		var bias:float=[0.,.92,-.92,.0,.0,.0,.0][_strike_kind]
		var deflect:Vector3=(move+side*bias).normalized()
		basis=Basis(UP.cross(deflect).normalized(),pressure*(.25 if launch else .18))*basis
		shift+=deflect*pressure*(.075 if launch else .056)
		var compression:float=pressure*(.08 if _strike_kind==5 else .052)
		size*=Vector3(1.+compression*.4,1.-compression,1.+compression*.4)
	elif _strike_kind and clock>=_struck_until:
		clear_reaction()
	figure.transform = Transform3D(basis.scaled_local(size*_size),shift)
	bar.position.y = _bar_y+shift.y
	if walk: _play(&"walk",step)
	elif skill and action<1.:
		_play(&"attack",action)
		if alternate: _other_side()
	else: _play(&"idle",fposmod(clock,2.)*.5)
	lod.sync_pose()
	if _arrow: _arrow.visible = skill not in [11,12]
	for i in _sacs.size():
		var dropping:bool = skill==26 and u>=-.45 and not cast.released
		_sacs[i].visible = i >= e.eggs+int(dropping)
	if _crown:
		# The crown survives the end of an attack and changes on the actual
		# phase transition, even when an earlier attack is reused later.
		_crown.begin_frame()
		_crown._poses.clear()
		_crown.id = skill
		_crown.w = w
		_crown.t = clock
		_crown.u = u
		Crown.crown(_crown,e.phase)
		_crown.finish_frame()

# A single static mesh covers the resting insect. It shares the actor's
# transform, culling and pool lifetime. The glints face along local +Z.
func _leaf_cover() -> MeshInstance3D:
	var mesh:=ImmediateMesh.new()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for j in 21:
		var v:=Vector3.BACK.rotated(UP,2.4*j)
		var p:=v*(.31 if j<9 else .095)+UP*(.086 if j<9 else .188)
		var side:=v.cross(UP)*.178
		var spine:=p+UP*.129
		var rim:=[p+v*.39-UP*.068,p+side,p-v*.31+UP*.068,p-side]
		for k in 4:
			mesh.surface_set_color([Color("ae4d1a"),Color("b76f1e"),Color("e49333"),Color("773621")][(k+j)%4])
			mesh.surface_add_vertex(spine)
			mesh.surface_add_vertex(rim[k])
			mesh.surface_add_vertex(rim[(k+1)%4])
		# Raised midrib and branching veins of the concealed form.
		for end in [rim[0],rim[2]]:
			var middle:Vector3=(spine+end)*.5+UP*.011
			for sign_x in [-1.,1.]:
				mesh.surface_set_color(Color("ecac57"))
				mesh.surface_add_vertex(spine+UP*.014)
				mesh.surface_add_vertex(middle+side*sign_x*.055)
				mesh.surface_add_vertex(end+UP*.007)
	for sign_x in [-1.,1.]:
		var center:=Vector3(.086*sign_x,.198,.424)
		mesh.surface_set_color(Color("ffe372"))
		mesh.surface_add_vertex(center+Vector3(.067*sign_x,.044,0))
		mesh.surface_add_vertex(center+Vector3(-.046*sign_x,.014,0))
		mesh.surface_add_vertex(center+Vector3(0,-.039,.03))
	mesh.surface_end()
	var cover:=MeshInstance3D.new()
	cover.name="LeafCover"
	cover.mesh=mesh
	cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return cover
