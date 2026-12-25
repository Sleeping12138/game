extends "res://scripts/combat/abyss/unit.gd"
## Only the field actor gets a health strip. Its pose and hit flash come from
## the shared rig. The heart uses the single boss HUD instead.
const Stats=preload("res://data/enemies.gd")
var bar:MeshInstance3D
var strip_height:float
var fraction:=-1.

func create(id:int,data:Dictionary):
	super.create(id,data)
	var key:="abyss_%02d"%id
	model.scale=Vector3.ONE*Stats.visual_scale(key)
	var extra:=float({2:1.2,8:.94,13:.92,15:.24}.get(id,0.))
	strip_height=Stats.visual_top(key,height+extra)

func mount_strip(parent:Node3D):
	if rank==2:return
	bar=MeshInstance3D.new()
	bar.name="Health"
	var quad:=QuadMesh.new()
	quad.size=Vector2(1.96,.2) if rank else Vector2(1.26,.17)
	bar.mesh=quad
	bar.material_override=ShaderMaterial.new()
	bar.material_override.shader=preload("res://forest_skills/health.gdshader")
	bar.material_override.set_shader_parameter("clearance",radius*.8*model.scale.x)
	if rank:bar.material_override.set_shader_parameter("tint",Color("ffc353"))
	bar.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.hide()
	parent.add_child(bar)

func update_strip(e:Dictionary):
	if not bar:return
	bar.visible=(rank==1 or e.aggro or e.hp<e.max_hp) and mode!="mimic" and targetable and not dead
	if not bar.visible:return
	bar.position.y=strip_height+e.lift+.39
	var ratio:float=e.hp/e.max_hp
	if fraction!=ratio:
		fraction=ratio
		bar.material_override.set_shader_parameter("fraction",ratio)

func blade_reaction(_enemy:Dictionary,_dir:Vector3,_action:int):
	hurt=maxf(.14,hurt)
