extends RefCounted

const DEFAULT = {"up":KEY_W,"left":KEY_A,"down":KEY_S,"right":KEY_D,"attack":KEY_J,"jump":KEY_K,"roll":KEY_L,
	"s1":KEY_U,"s2":KEY_I,"s3":KEY_O,"s4":KEY_P,"ult":KEY_SPACE,"use":KEY_E,"hp":KEY_1,"mp":KEY_2,
	"bag":KEY_TAB,"map":KEY_M,"stats":KEY_C,"skills":KEY_G,"pause":KEY_ESCAPE}
const LABEL=preload("res://i18n/zh_cn.gd").ACTIONS
const RIGHT = Vector3(-0.70710678,0,-0.70710678)
const FORWARD = Vector3(-0.70710678,0,0.70710678)
# The maps keep their original orientation. Movement and the compass rotate together.
const DEFAULT_VIEW = Basis(RIGHT,Vector3.UP,-FORWARD)
const Motion=preload("res://data/movement.gd")
const COMBAT_BUTTONS=["attack","jump","roll","s1","s2","s3","s4","ult"]
const SKILL_KEYS=["s1","s2","s3","s4"]
const DIRECTIONS=["left","right","up","down"]
var view_axes := DEFAULT_VIEW
var _clock:=0.
var _taps:={}
var _physical_down:={}
var _press_dirs:={}
var run_key := ""
var last_push := Vector2.ZERO
var stick_out := false
var roll_vector := Vector3.ZERO
var _roll_left := 0.
var _jump_left := 0.
var jump_attack:=false
var _skill_order:Array[int]=[]
var keys := {}
var fingers := {}
var held := {}
var presses := {}
var stick := Vector2.ZERO
var origin := Vector2.ZERO
var mobile := OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()

func bind(custom:Dictionary):
	keys = DEFAULT.duplicate()
	# Old profiles stored the entire table after a single remap, including P
	# for the old stats shortcut. Preserve every user remap ahead of new defaults.
	var assigned := {}
	for a in keys:
		if not custom.has(a): continue
		if a=="stats" and not custom.has("s4") and custom[a]==KEY_P: continue
		if assigned.has(custom[a]): continue
		keys[a]=custom[a]
		assigned[custom[a]]=a
	for a in keys:
		if assigned.get(keys[a],a)!=a:
			for code in range(KEY_A,KEY_Z+1):
				if code not in keys.values():
					keys[a]=code
					break
		assigned[keys[a]]=a
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		InputMap.action_erase_events(a)
		var key = InputEventKey.new()
		key.keycode = keys[a]
		InputMap.action_add_event(a,key)
	clear()

func key_title(a):
	if keys[a]==KEY_SPACE: return "空格"
	return "Esc" if keys[a]==KEY_ESCAPE else OS.get_keycode_string(keys[a])

func advance(dt:float):
	_clock+=dt

func _tap(action:String,direction:=Vector2.ZERO):
	# W+D, release, W+D must count as two taps on both keys.
	var repeat=_clock<_taps.get(action,0.)
	if action=="move":repeat=repeat and direction.dot(last_push)>=.8
	if repeat:
		run_key=action
		# The first completed pair owns this sprint until its key is released.
		_taps.clear()
	else:
		_taps[action]=_clock+Motion.DOUBLE_TAP
	if action=="move":last_push=direction

func running()->bool:
	return run_key!="" and active(run_key) and move().length_squared()>.001

# Keep the held direction and stick position, but never carry a double tap ashore.
func cancel_sprint():
	_taps.clear()
	_clock=0.
	run_key=""
	last_push=Vector2.ZERO

# Keep one edge across physics ticks. Direction belongs to the key-down or
# finger-down, even when it is released before the first eligible tick.
func wants_roll(dt:float)->bool:
	if presses.has("roll"):
		_roll_left=Motion.ROLL_BUFFER
	elif _roll_left>0.:
		_roll_left=maxf(0.,_roll_left-dt)
		# An intentional new action supersedes a pending dodge. Steering does not.
		for action in presses:
			if action in ["jump","attack","s1","s2","s3","s4","ult"]:
				_roll_left=0.
				break
	return _roll_left>0.

func clear_roll():
	_roll_left=0.
	roll_vector=Vector3.ZERO
	presses.erase("roll")

# A jump survives a short action tail, but never a second takeoff.
func stage_jump(dt:float,locked:bool,landing:bool):
	if locked:
		clear_jump()
	elif presses.has("jump"):
		jump_attack=false
		_jump_left=Motion.INPUT_BUFFER
	elif _jump_left>0.:
		# A wheel's landing animation owns movement until it finishes.
		# A live takeoff request must not age out inside that pose.
		if not landing:_jump_left=maxf(0.,_jump_left-dt)
		if _jump_left>0.:presses.jump=true
		else:jump_attack=false

func clear_jump():
	jump_attack=false
	_jump_left=0.
	presses.erase("jump")

# Keep distinct taps that arrived between simulation ticks. A held key,
# key repeat and a second finger on the same button do not create an edge.
func _press(action:String):
	var count:=mini(2,int(presses.get(action,0))+1)
	presses.erase(action)
	presses[action]=count
	if action=="attack" or action=="ult" or action in SKILL_KEYS:
		_press_dirs[action]=move()

# A direction released within the same tick can aim a cut, never move the body.
func press_aim(action:String)->Vector3:
	return _press_dirs.get(action,Vector3.ZERO) if presses.has(action) else Vector3.ZERO

func skill_slots()->Array[int]:
	_skill_order.clear()
	for action in presses:
		var slot:=SKILL_KEYS.find(action)
		if slot>=0:_skill_order.push_front(slot)
	return _skill_order

func clear():
	cancel_sprint()
	stick_out=false
	clear_roll()
	clear_jump()
	_physical_down.clear()
	_press_dirs.clear()
	held.clear()
	fingers.clear()
	presses.clear()
	stick = Vector2.ZERO

# Respect logical layout and rebinds. Some window backends only deliver
# a physical position, or report a different symbol on key-up.
func key_code(event:InputEventKey)->int:
	if event.keycode not in [KEY_NONE,KEY_UNKNOWN]:return event.keycode
	return event.physical_keycode

func keyboard(event:InputEventKey):
	if event.echo:return ""
	var pos:=Vector2i(event.device,event.physical_keycode)
	var located:=event.physical_keycode not in [KEY_NONE,KEY_UNKNOWN]
	var a=keys.find_key(key_code(event))
	if not event.pressed:
		if located and _physical_down.has(pos):
			a=_physical_down[pos]
			_physical_down.erase(pos)
		elif a!=null:
			var old=_physical_down.find_key(a)
			if old!=null:_physical_down.erase(old)
		if a!=null:
			if run_key==a:run_key=""
			held.erase(a)
		return ""
	if a==null or held.has(a) or (located and _physical_down.has(pos)):return ""
	if located:_physical_down[pos]=a
	var already_down:bool=a not in DIRECTIONS and active(a)
	if a in DIRECTIONS:_tap(a)
	elif a=="roll":roll_vector=move()
	held[a]=true
	if already_down:return ""
	_press(a)
	return a

func touch(index:int,action:String,pos:Vector2):
	var already_down:bool=action!="move" and active(action)
	fingers[index] = action
	if already_down:return
	if action=="move": origin=pos
	else:
		if action=="roll": roll_vector=move()
		_press(action)

func drag(index:int,pos:Vector2):
	if fingers.get(index)=="move":
		stick=((pos-origin)/70.0).limit_length(1.0)
		if stick.length()<0.17: _center()
		elif not stick_out and stick.length()>=.52:
			stick_out=true
			_tap("move",stick.normalized())

func _center():
	stick=Vector2.ZERO
	stick_out=false
	if run_key=="move": run_key=""

func release(index):
	if fingers.get(index)=="move": _center()
	fingers.erase(index)

func active(a:String):
	if held.has(a): return true
	for id in fingers:
		if fingers[id]==a: return true
	return false

func move()->Vector3:
	var v = stick + Vector2(float(active("right"))-float(active("left")),float(active("down"))-float(active("up")))
	return (view_axes.x*v.x+view_axes.z*v.y).limit_length(1.0)

func view_xy(direction:Vector3)->Vector2:
	return Vector2(direction.dot(view_axes.x),direction.dot(view_axes.z))
