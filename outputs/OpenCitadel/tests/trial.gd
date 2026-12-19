extends "res://scripts/view.gd"
var swing=-1.0
var state=0
var buttons=VBoxContainer.new()
var title=Label.new()
var strikes=0
func _ready():
	super()
	world.trial()
	add_child(buttons)
	buttons.position=Vector2(40,48)
	buttons.add_theme_constant_override("separation",12)
	buttons.add_child(title)
	title.add_theme_font_override("font",ui_font)
	title.text="暮堡换岗   /   训练场"
	for action in ["战士出发","暂停 / 继续","重新开始"]:
		var b=Button.new()
		b.text=action
		b.custom_minimum_size=Vector2(165,49)
		b.add_theme_font_override("font",ui_font)
		b.pressed.connect(do_action.bind(action))
		buttons.add_child(b)
func do_action(a):
	if a=="暂停 / 继续": state=1 if state==2 else 2
	else:
		state=1
		player.position=Vector3.ZERO
		player.velocity=Vector3.ZERO
		strikes=0
		swing=-1
	pad.clear()
func _input(e):
	if e is InputEventKey and pad.keyboard(e)=="pause": do_action("暂停 / 继续")
	if e is InputEventScreenTouch:
		if not e.pressed: pad.release(e.index)
		elif e.position.y>300: pad.touch(e.index,"move" if e.position.x<640 else "attack" if e.position.x>1000 else "jump",e.position)
	if e is InputEventScreenDrag: pad.drag(e.index,e.position)
func _physics_process(dt):
	if state!=1: return
	player.move_step(dt,pad.move(),pad.presses.has("jump"),5,false)
	if swing>=0:
		swing+=dt
		if swing>=.999: swing=-1
	if swing<0 and (pad.active("attack") or pad.presses.has("attack")):
		swing=0.0
		strikes+=1
	pad.presses.clear()
	player.pose(dt,pad.move()!=Vector3.ZERO,swing,false)
	follow(dt)
	if player.position.y < -4: do_action("重新开始")
