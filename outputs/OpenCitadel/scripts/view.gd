extends Node
const Hero = preload("res://scripts/knight.gd")
const Controls = preload("res://scripts/controls.gd")
const World = preload("res://scripts/world/world.gd")
var pad=Controls.new()
var budget=preload("res://scripts/frame_budget.gd").new()
var viewport=SubViewport.new()
var camera=Camera3D.new()
var player
var world
var aim=Vector3.ZERO
var shake=0.0
var arena=Node3D.new()
var texture=TextureRect.new()
var offset=Vector3(16,sqrt(512.0)*tan(deg_to_rad(38)), -16)
var terrain_zoom:=true
var _pitch:=38.
var _footing:=0.
var ui_font=preload("res://assets/font/Vigil.ttf")

func _ready():
	pad.bind({})
	get_viewport().disable_3d=true
	add_child(viewport)
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(texture)
	texture.texture=viewport.get_texture()
	texture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	texture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	texture.mouse_filter=Control.MOUSE_FILTER_IGNORE
	texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size_changed.connect(resize)
	resize()
	viewport.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=14
	camera.far=340
	camera.current=true
	var env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0e1324")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("9cb5e8")
	env.ambient_light_energy=.57
	camera.environment=env
	var sun=DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees=Vector3(-55,138,0)
	sun.light_color=Color("fff0e4")
	sun.light_energy=1.06
	viewport.add_child(arena)
	reset_stage()

func resize():
	var size=get_viewport().get_visible_rect().size
	var h=budget.height() if pad.mobile else 360
	if size.y>0: viewport.size=Vector2i(roundi(h*size.x/size.y),h)
	if viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED: draw_once()

func draw_once():
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	if viewport.render_target_update_mode==SubViewport.UPDATE_ONCE:
		viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED

func adjust_resolution(ms:float,active:bool):
	if budget.observe(ms if active else 0.): resize()

func reset_stage():
	for n in arena.get_children(): n.free()
	world=World.new()
	arena.add_child(world)
	player=Hero.new()
	arena.add_child(player)
	aim=Vector3.ZERO
	follow(1,true)

# Keep the same screen axes as the controls. In orthographic projection a
# longer boom clears even the highest peak without changing the sprite size.
func follow(dt:float,snap=false):
	var p:Vector3=player.position
	var target:=p+Vector3.UP*.66
	var alpine:bool=world and not world.relief.is_empty()
	var env:Environment=camera.environment
	if snap:
		_footing=p.y
		env.fog_enabled=alpine
		env.background_color=Color("738d9c") if alpine else Color("0e1324")
		if alpine:
			env.fog_mode=Environment.FOG_MODE_DEPTH
			env.fog_light_color=Color("a7c6d0")
			env.fog_depth_begin=181.
			env.fog_depth_end=270.
			env.fog_density=.75
		else:offset=Vector3(16,sqrt(512.0)*tan(deg_to_rad(38)), -16)
	if alpine:
		if player.is_on_floor(): _footing=p.y
		target.y=clampf(lerpf(_footing,p.y,.32),p.y-.86,p.y+.48)+.77
		var lift:=smoothstep(1.,34.,target.y)
		var pitch:=lerpf(38.,54.,lift)
		var forward:=Vector3(.707107,0,-.707107)
		for metres in [2.,3.5,6.,9.,13.,18.,24.,29.]:
			var y:float=world.ground(p+forward*metres)-target.y
			if y>0.:pitch=maxf(pitch,minf(69.,rad_to_deg(atan2(y+1.,metres))))
		var blend:=1. if snap else 1.-exp(-dt*3.6)
		_pitch=lerpf(_pitch,pitch,blend)
		var angle:=deg_to_rad(_pitch)
		offset=(forward*cos(angle)+Vector3.UP*sin(angle))*165.
		if terrain_zoom:camera.size=lerpf(camera.size,16.8+lift*7.,blend)
	if snap:aim=target
	else:
		var height:float=aim.y
		aim=aim.lerp(target,1-exp(-12*dt))
		if alpine:
			var speed:=5.5+minf(9.,absf(target.y-height)*3.)
			aim.y=lerpf(height,target.y,1.-exp(-speed*dt))
	shake=maxf(0,shake-1.6*dt)
	camera.position=aim+offset+Vector3(randf_range(-shake,shake),randf_range(-shake,shake),0)
	camera.look_at(camera.position-offset)
