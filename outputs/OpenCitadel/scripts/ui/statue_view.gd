extends SubViewport
## One isolated render on opening. The inspection panel never drives the world clock.
const Models = preload("res://scripts/world/props.gd").STATUE_MODELS
var _camera:=Camera3D.new()
var _subject:Node3D
var _key:=""

func _ready():
	size=Vector2i(512,512)
	world_3d=World3D.new()
	transparent_bg=true
	gui_disable_input=true
	msaa_3d=Viewport.MSAA_2X
	render_target_update_mode=UPDATE_DISABLED
	add_child(_camera)
	_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment=Environment.new()
	_camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color=Color("d2e4ff")
	_camera.environment.ambient_light_energy=.74
	for angles in [Vector3(-43,145,0),Vector3(-30,-50,0)]:
		var lamp:=DirectionalLight3D.new()
		lamp.rotation_degrees=angles
		lamp.light_color=Color("fff2dd") if angles.y>0 else Color("9cffe6")
		lamp.light_energy=1.25 if angles.y>0 else .82
		add_child(lamp)

func present(key:String):
	if _key==key:return
	_key=key
	if _subject:_subject.free()
	_subject=Models[key].instantiate()
	add_child(_subject)
	var mesh:MeshInstance3D=_subject.find_children("*","MeshInstance3D",true,false)[0]
	var bounds:=mesh.global_transform*mesh.get_aabb()
	var center:=bounds.get_center()
	_camera.size=maxf(bounds.size.x,bounds.size.y)*1.17
	_camera.look_at_from_position(center+Vector3(1.5,1.35,-7),center)
	render_target_update_mode=UPDATE_ONCE
