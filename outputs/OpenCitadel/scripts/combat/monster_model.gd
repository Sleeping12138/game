extends Node3D
## 怪物视觉层。局部 +Z 为正面，根节点贴脚。所有动作只改变模型，不驱动伤害。
## Ink Studio 的替代模型可以沿用 Body、RightHand 和 Head 三个挂点与 pose 接口。
const KayKit = preload("res://scripts/combat/kaykit_rig.gd")
var rig: KayKit
const RigBatch = preload("res://scripts/combat/rig_batch.gd")
static var _materials := {}
static var _shapes := {}
static var _rigs := {}
static var _paint: ShaderMaterial
const INK = "211e35"
const BONE = "f4deb2"
const GOLD = "f1a347"
const IRON = "667194"
const EMBER = "ff4825"
const MINT = "65ffdc"
const VIOLET = "cd63ff"
const CAPE = "862843"
const SHADOW = "211631"
var body: Node3D
var weapon: Node3D
var head: Node3D
var wings := []
var legs := []
var kind := ""
var bar_bg: MeshInstance3D
var bar_fg: MeshInstance3D
var shadow: MeshInstance3D
var crown: MeshInstance3D
var eye: MeshInstance3D
var _last_hp := -1.0
var _last_phase := 0
var _is_masked := false
var _pieces := []
static var _veil_shader: Shader
static var _veil_materials := {}
static var _view_center = Vector3.INF
static var _viewport_scale = 1.0

# If a large foe crosses in front of the hero, a 2x2 pixel screen door keeps both
# silhouettes legible. No renderer-specific GeometryInstance.transparency needed.
func obscure(value:bool, center:Vector3, extent:float) -> void:
	if value and (center != _view_center or extent != _viewport_scale):
		_view_center = center
		_viewport_scale = extent
		for material_id in _veil_materials:
			_veil_materials[material_id].set_shader_parameter("viewer",Vector4(center.x,center.y,center.z,extent))
	if value==_is_masked: return
	_is_masked = value
	_last_phase = 0
	if _pieces.is_empty():
		for mesh in body.find_children("*","MeshInstance3D",true,false):
			_pieces.append([mesh,mesh.material_override])
	if not _veil_shader:
		_veil_shader = Shader.new()
		_veil_shader.code = """shader_type spatial;
uniform vec4 viewer;
uniform vec4 tint : source_color;
void fragment(){
	vec2 cell = floor(FRAGCOORD.xy);
	vec3 hero = (VIEW_MATRIX*vec4(viewer.xyz,1.)).xyz;
	vec2 d = (VERTEX.xy-hero.xy) / (vec2(.78,1.09)*viewer.w);
	if (dot(d,d)<1.0 && mod(cell.x,2.)+mod(cell.y,2.)>0.) { discard; }
	vec3 paint = mix(COLOR.rgb, tint.rgb, tint.a);
	EMISSION = paint*.23;
	ALBEDO = paint;
}"""
	for piece in _pieces:
		var solid = piece[1]
		piece[0].material_override = _veil(solid) if value else solid

static func _veil(solid:Material) -> ShaderMaterial:
	if not _veil_materials.has(solid):
		var veil := ShaderMaterial.new()
		veil.shader = _veil_shader
		var painted := solid == _paint or solid == KayKit.paint
		veil.set_shader_parameter("tint", Color.TRANSPARENT if painted else solid.albedo_color)
		veil.set_shader_parameter("viewer", Vector4(_view_center.x, _view_center.y, _view_center.z, _viewport_scale))
		_veil_materials[solid] = veil
	return _veil_materials[solid]


static func material(tint:String, glow:bool=false, billboard:bool=false) -> StandardMaterial3D:
	var key = tint + str(glow) + str(billboard)
	if _materials.has(key):
		return _materials[key]
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = 0.78
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.emission_enabled = true
		m.emission = Color(tint)
		m.emission_energy_multiplier = 0.21
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.no_depth_test = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = 3 if tint == INK else 4
	_materials[key] = m
	return m

static func part(parent:Node3D, pos:Vector3, size:Vector3, tint:String, shape:String="box", glow:bool=false) -> MeshInstance3D:
	if not _shapes.has(shape):
		var item:Mesh
		match shape:
			"orb":
				item = SphereMesh.new()
				item.radial_segments = 10
				item.rings = 5
				item.height = 1
			"post","tip":
				item = CylinderMesh.new()
				item.radial_segments = 8
				item.height = 1
				if shape == "tip":
					item.top_radius = 0
			"bar":
				item = QuadMesh.new()
			_:
				item = BoxMesh.new()
		_shapes[shape] = item
	var obj = MeshInstance3D.new()
	obj.mesh = _shapes[shape]
	obj.material_override = material(tint,glow,shape=="bar")
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position = pos
	obj.scale = size
	parent.add_child(obj)
	return obj

# 主菜单分帧预热。尚未预热的类型可由 setup 按需构建。
static func warm_rig(id:String) -> void:
	if KayKit.LOADOUT.has(id):
		KayKit.warm(id)
		return
	if _rigs.has(id):
		return
	var model = new()
	model._build_rig(id)
	model.body.free()
	model.free()

func setup(id:String, h:float, r:float, elite:bool) -> void:
	kind = id
	if KayKit.LOADOUT.has(id):
		rig = KayKit.new()
		rig.build(id)
		body = rig
		head = rig.head
		weapon = rig.weapon
		crown = rig.crown
	elif _rigs.has(id):
		body = _rigs[id].instantiate()
		head = body.get_node("Head")
		weapon = body.get_node("RightHand")
		if body.has_node("Leg0"):
			legs = [body.get_node("Leg0"),body.get_node("Leg1")]
		if id=="bat":
			wings = [body.get_node("Wing0"),body.get_node("Wing1")]
		if id=="boss":
			crown = head.get_node("Crown")
		if id=="mushroom":
			eye = body.get_node("Eye")
		if id=="mage":
			eye = weapon.get_node("Eye")
	else:
		_build_rig(id)
	add_child(body)
	shadow = part(self,Vector3(0,0.025,0), Vector3(r*2.3,0.018,r*2.3),SHADOW,"post",true)
	bar_bg = part(self,Vector3(0,h+.4,0),Vector3(1.32,.15,1),INK,"bar",true)
	bar_fg = part(self,Vector3(0,h+.4,0), Vector3(1.22,.085,1),GOLD if elite else "fa645e","bar",true)
	if elite:
		part(self,Vector3(0,h+.75,0),Vector3(.17,.17,.17),GOLD,"box",true).rotation.z = .785
	set_hp(1.0,elite)

# 为同种敌人缓存静止姿态。只有刚性相连的装饰能合并，移动部件仍有独立挂点。
# 先在树外构造，避免把临时部件注册到渲染场景。
func _build_rig(id:String) -> void:
	body = Node3D.new()
	head = Node3D.new()
	weapon = Node3D.new()
	body.name = "Body"
	head.name = "Head"
	weapon.name = "RightHand"
	body.add_child(head)
	body.add_child(weapon)
	match id:
		"slime":
			# Moss growth and eyes recessed in a two-tone bell.
			part(body,Vector3(0,.32,0),Vector3(1.1,.64,1),"369482","orb")
			part(body,Vector3(0,.55,-.015),Vector3(.95,.68,.86),"70d586","orb")
			part(body,Vector3(-.1,.9,-.02),Vector3(.14,.29,.12),"bce45a","tip").rotation.z = .6
			part(body,Vector3(.02,.89,0),Vector3(.14,.21,.12),"c6ef64","tip").rotation.z = -.7
			for s in [-1,1]:
				part(body,Vector3(s*.185,.51,.39),Vector3(.11,.17,.075),INK)
				part(body,Vector3(s*.185,.54,.433),Vector3(.06,.05,.015),"f6ffb2","box",true)
			part(body,Vector3(0,.33,.49),Vector3(.19,.04,.03),INK)
		"guard","archer":
			_bones(id=="archer")
		"bat":
			part(body,Vector3(0,.29,0),Vector3(.76,.61,.65),"5a3a85","orb")
			for s in [-1,1]:
				part(body,Vector3(s*.22,.61,0),Vector3(.28,.39,.22),"bf6c9c","tip").rotation.z = -.33*s
				part(body,Vector3(s*.14,.35,.302),Vector3(.13,.075,.06),"ffb347","box",true).rotation.z = .4*s
				part(body,Vector3(s*.07,.14,.266),Vector3(.05,.15,.05),BONE,"tip").rotation.z = PI
				var wing = Node3D.new()
				body.add_child(wing)
				wings.append(wing)
				wing.position = Vector3(s*.26,.36,0)
				part(wing,Vector3(s*.33,.1,0),Vector3(.76,.1,.21),"8e60ad").rotation.z = .3*s
				for i in 3:
					var x = .12 + i*.215
					part(wing,Vector3(s*x,x*.42-.17,0),Vector3(.28,.43-i*.04,.08),"723f86","tip").rotation.z = PI+.24*s
		"mushroom":
			part(body,Vector3(0,.36,0),Vector3(.54,.72,.5),"fee0a4","post")
			part(body,Vector3(0,.74,0),Vector3(1.16,.34,1.16),"df5029","post")
			part(body,Vector3(0,.9,0),Vector3(1.05,.64,1.05),"de4437","orb")
			part(body,Vector3(0,1.22,0),Vector3(.08,.36,.09),INK).rotation.z = .32
			eye = part(body,Vector3(-.06,1.4,0),Vector3(.16,.21,.16),"ffd92b","tip",true)
			for s in [-1,1]:
				part(body,Vector3(.19*s,.77,.522),Vector3(.16,.11,.06),INK).rotation.z = .42*s
				part(body,Vector3(.19*s,.765,.556),Vector3(.052,.057,.025),"ffdf65","box",true)
				part(body,Vector3(.29*s,1.1,.16*s),Vector3(.24,.07,.24),"fff4ce","post").rotation.z = -.5*s
		"mage":
			_sorcerer()
		"knight","boss":
			_plate(id=="boss")
	for i in legs.size():
		legs[i].name = "Leg"+str(i)
	for i in wings.size():
		wings[i].name = "Wing"+str(i)
	if eye: eye.name = "Eye"
	if crown: crown.name = "Crown"
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = Shader.new()
		_paint.shader.code = """shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
void fragment(){
	ROUGHNESS = .78;
	SPECULAR = COLOR.a*.5;
	ALBEDO = COLOR.rgb*COLOR.a;
	EMISSION = COLOR.rgb*mix(1.,.21,COLOR.a);
}"""
	var separate = legs+[eye,crown]
	for joint in [body,head,weapon]+wings:
		RigBatch.merge_rigid(joint,separate,_paint)
	for node in body.find_children("*","",true,false):
		node.owner = body
	var template = PackedScene.new()
	if template.pack(body)==OK:
		_rigs[id] = template

func _bones(bow:bool) -> void:
	head.position.y = 1.24
	var cloth = "368678" if bow else "b44242"
	if bow:
		part(head,Vector3(0,.03,-.08),Vector3(.87,.78,.81),"23535c","orb")
		part(head,Vector3(0,.23,-.26),Vector3(.5,.41,.5),"40826b","tip").rotation.x = -.7
	else:
		part(head,Vector3(0,.22,0),Vector3(.81,.28,.81),IRON,"post")
		part(head,Vector3(0,.14,0),Vector3(.91,.08,.89),INK,"post")
		part(head,Vector3(0,.43,0),Vector3(.11,.24,.48),cloth)
	part(head,Vector3(0,0,.04),Vector3(.73,.62,.66),BONE,"orb")
	part(head,Vector3(0,-.24,.15),Vector3(.43,.17,.31),BONE)
	part(body,Vector3(0,.91,0),Vector3(.64,.19,.54),cloth,"post")
	part(body,Vector3(0,.64,0),Vector3(.4,.51,.33),"554455")
	for i in 3:
		part(body,Vector3(0,.55+i*.115,.14),Vector3(.44,.06,.1),BONE)
	for s in [-1,1]:
		part(head,Vector3(s*.15,.016,.323),Vector3(.21,.18,.09),INK)
		part(head,Vector3(s*.144,.016,.377),Vector3(.065,.066,.03),MINT if bow else EMBER,"box",true)
		part(head,Vector3(s*.066,-.24,.309),Vector3(.027,.09,.019),INK)
		part(body,Vector3(s*.31,.76,.06),Vector3(.14,.46,.15),BONE).rotation.x = -.31
		legs.append(part(body,Vector3(s*.17,.25,0),Vector3(.14,.49,.14),BONE))
		part(body,Vector3(s*.17,.12,.04),Vector3(.24,.23,.32),INK)
	weapon.position = Vector3(-.39,.63,.22)
	if bow:
		for s in [-1,1]:
			part(weapon,Vector3(0,s*.27,.09),Vector3(.087,.66,.087),"c48245").rotation.x = -.5*s
		part(weapon,Vector3(0,0,-.065),Vector3(.024,1.1,.024),BONE)
		part(weapon,Vector3(0,0,.25),Vector3(.04,.04,.86),BONE)
		part(weapon,Vector3(0,0,.66),Vector3(.12,.22,.12),MINT,"tip",true).rotation.x = PI*.5
	else:
		part(body,Vector3(.36,.69,.35),Vector3(.45,.7,.12),IRON)
		_sword(1,false)

func _sword(k:float, rust:bool) -> void:
	weapon.scale = Vector3.ONE*k
	part(weapon,Vector3.ZERO,Vector3(.09,.48,.1),INK)
	part(weapon,Vector3(0,.2,0),Vector3(.44,.1,.15),GOLD)
	part(weapon,Vector3(0,.62,0),Vector3(.22,.79,.09),"a94b34" if rust else "bdcbdf")
	part(weapon,Vector3(-.12,.62,0),Vector3(.048,.79,.12),"f5e0b9")
	part(weapon,Vector3(0,1.08,0),Vector3(.26,.18,.09),"d1b990","tip")
	if rust:
		for i in 3:
			part(weapon,Vector3(0,.45+i*.18,.05),Vector3(.06,.06,.019),EMBER,"box",true).rotation.z = .785

func _plate(boss:bool) -> void:
	var iron = "4a4157" if boss else "364760"
	var trim = GOLD if boss else "d3bf95"
	body.scale = Vector3.ONE*(1.48 if boss else 1.1)
	head.position = Vector3(0,1.62,0)
	part(body,Vector3(0,1,-.46),Vector3(1.03,1.49,.14),CAPE).rotation.x = .23
	part(body,Vector3(0,.99,0),Vector3(1.24,1.05,.93),iron,"post")
	part(body,Vector3(0,.81,.02),Vector3(1.25,.15,.94),INK,"post")
	part(body,Vector3(0,1.17,.46),Vector3(.25,.25,.08),trim).rotation.z = .79
	part(head,Vector3(0,.05,0),Vector3(.88,.83,.84),INK,"post")
	part(head,Vector3(0,.23,0),Vector3(.98,.35,.94),iron,"post")
	part(head,Vector3(0,.11,0),Vector3(1,.085,.96),trim,"post")
	part(head,Vector3(0,-.12,0),Vector3(.94,.28,.9),iron,"post")
	part(head,Vector3(0,.03,.47),Vector3(.1,.53,.07),trim)
	for s in [-1,1]:
		part(head,Vector3(s*.191,.003,.41),Vector3(.22,.068,.053),EMBER,"box",true).rotation.z = s*.25
		part(body,Vector3(s*.64,1.29,0),Vector3(.62,.48,.81),IRON,"post")
		part(body,Vector3(s*.64,1.15,0),Vector3(.65,.091,.85),trim,"post")
		part(body,Vector3(s*.63,.96,.16),Vector3(.34,.62,.46),iron)
		legs.append(part(body,Vector3(s*.285,.277,.02),Vector3(.45,.55,.61),INK))
		part(body,Vector3(s*.285,.4,.215),Vector3(.43,.28,.32),iron)
		if boss:
			part(head,Vector3(.5*s,.32,0),Vector3(.25,.68,.29),trim,"tip").rotation.z = -.56*s
			part(body,Vector3(.62*s,1.65,0),Vector3(.21,.42,.23),trim,"tip")
	if boss:
		crown = part(head,Vector3(0,.53,.18),Vector3(.18,.5,.19),GOLD,"tip")
		part(body,Vector3(.7,.93,.48),Vector3(.66,.94,.18),IRON)
		part(body,Vector3(.7,.93,.59),Vector3(.3,.3,.05),GOLD).rotation.z = .78
	else:
		part(body,Vector3(.56,1.52,-.37),Vector3(.085,2.22,.08),trim)
		part(body,Vector3(.93,2.3,-.37),Vector3(.74,.49,.07),CAPE)
		part(body,Vector3(.84,2.3,-.33),Vector3(.13,.13,.05),GOLD).rotation.z = .78
		part(body,Vector3(1.18,2.14,-.37),Vector3(.27,.37,.07),CAPE).rotation.z = .66
	weapon.position = Vector3(-.79,.88,.29)
	_sword(1.76 if boss else 1.42, boss)

func _sorcerer() -> void:
	part(body,Vector3(0,.87,0),Vector3(1.32,1.63,1.18),"532c78","tip")
	part(body,Vector3(0,.21,0),Vector3(1.18,.11,1.08),GOLD,"post")
	part(body,Vector3(0,1.29,0),Vector3(1.13,.32,1.02),"703994","post")
	head.position.y = 1.59
	part(head,Vector3(0,0,0),Vector3(.91,.83,.85),INK,"orb")
	part(head,Vector3(0,.33,0),Vector3(1.61,.13,1.6),"9d4baf","post")
	part(head,Vector3(0,.87,-.11),Vector3(1.04,1.08,1.04),"603390","tip").rotation.x = -.24
	part(head,Vector3(0,.5,-.04),Vector3(.92,.12,.91),GOLD,"post")
	for s in [-1,1]:
		part(head,Vector3(.16*s,.03,.39),Vector3(.11,.22,.08),MINT,"box",true)
		part(body,Vector3(.53*s,1,.21),Vector3(.37,.52,.39),"703994","post")
	weapon.position = Vector3(-.72,1.06,.4)
	part(weapon,Vector3.ZERO,Vector3(.08,1.88,.08),GOLD)
	eye = part(weapon,Vector3(0,1,0),Vector3(.31,.31,.31),VIOLET,"box",true)
	eye.rotation.z = .79

func set_hp(ratio:float,elite:bool) -> void:
	if _last_hp == ratio: return
	_last_hp = ratio
	bar_bg.visible = kind!="boss" and (elite or ratio<1)
	bar_fg.visible = bar_bg.visible
	bar_fg.scale.x = maxf(.01,1.22*ratio)
	# The bar's left edge follows the projected camera right axis.
	bar_fg.position = bar_bg.position + Vector3(-1,0,-1).normalized()*.61*(ratio-1.0)

func pose(face:Vector3, t:float, lift:float, stride:float, wind:float, strike:float, flash:float, phase:int, state:Dictionary={}) -> void:
	if face.length_squared()>.001:
		body.rotation.y = atan2(face.x,face.z)
	if crown and _last_phase != phase:
		_last_phase = phase
		# The GLB already has a gold crown. Reuse the warmed body shader on entry.
		var color := KayKit.paint if rig and phase == 1 else material([GOLD,EMBER,VIOLET][phase-1], phase>1)
		crown.material_override = _veil(color) if _is_masked else color
	if rig:
		body.position.y = lift + .1 * flash
		body.rotation.x = -.15 * flash
		rig.sample(t, stride, KayKit.attack_time(state, wind, strike))
		return
	var bob = sin(t*5)*.022+absf(sin(t*9))*.07*stride
	body.position.y = lift+bob+.1*flash
	head.rotation.x = .08*sin(t*4)-wind*.33
	weapon.rotation.x = (.4 if kind!="archer" else 0.0)-wind*.85+strike*1.27
	weapon.rotation.y = (-.72*(1-wind) if kind=="archer" else .35*strike)
	body.rotation.x = -.17*wind+.17*strike-.15*flash
	if kind=="slime" or kind=="mushroom":
		body.scale = Vector3(1+wind*.35,1-wind*.24+bob*1.35,1+wind*.22)
	if kind=="bat":
		wings[0].rotation.z = sin(t*19)*.7
		wings[1].rotation.z = -sin(t*19)*.7
	if eye:
		eye.rotation.y = t*4
		eye.position.y = 1+sin(t*5)*.09 if kind=="mage" else 1.4+sin(t*18)*.04
	if not legs.is_empty():
		legs[0].rotation.x = stride*.58*sin(t*9)
		legs[1].rotation.x = -legs[0].rotation.x
