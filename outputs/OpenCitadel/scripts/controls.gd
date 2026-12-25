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
const DIRECTIONS=["left","right","up","down"]
var view_axes := DEFAULT_VIEW
var tap_left := 0.0
var last_key := ""
var run_key := ""
var last_push := Vector2.ZERO
var stick_out := false
var roll_vector := Vector3.ZERO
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
	tap_left=maxf(0.,tap_left-dt)

func _tap(action:String,direction:=Vector2.ZERO):
	var repeat=last_key==action and tap_left>0.
	if action=="move": repeat=repeat and direction.dot(last_push)>=.8
	if repeat:
		run_key=action
		tap_left=0.
	else:
		tap_left=Motion.DOUBLE_TAP
	last_push=direction
	last_key=action

func running()->bool:
	return run_key!="" and active(run_key) and move().length_squared()>.001

# Keep the held direction and stick position, but never carry a double tap ashore.
func cancel_sprint():
	tap_left=0.
	last_key=""
	run_key=""
	last_push=Vector2.ZERO

func clear():
	cancel_sprint()
	stick_out=false
	roll_vector=Vector3.ZERO
	held.clear()
	fingers.clear()
	presses.clear()
	stick = Vector2.ZERO

func keyboard(event:InputEventKey):
	if event.echo: return ""
	for a in keys:
		if event.is_action(a):
			if event.pressed:
				if held.has(a): return ""
				if a in DIRECTIONS: _tap(a)
				elif a=="roll": roll_vector=move()
				held[a] = true
				presses[a] = true
				return a
			if run_key==a: run_key=""
			held.erase(a)
	return ""

func touch(index:int,action:String,pos:Vector2):
	fingers[index] = action
	if action=="move": origin=pos
	else:
		if action=="roll": roll_vector=move()
		presses[action]=true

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
