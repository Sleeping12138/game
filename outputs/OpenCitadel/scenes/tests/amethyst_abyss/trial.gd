extends "combat.gd"
## Run this scene directly (F6). No autoloads, save providers, or main-scene
## switches. Menus are transient testing aids, not part of the adventure UI.
const FX=preload("res://scripts/combat/abyss/effects.gd")
const Hud=preload("hud.gd")
var hud
var menus=[]
var keys_timer=0.
var mouse_drag=false
var finger_orbit=-1
var held_touches={}
var pending_redraw=true
var seen_layout=0
var frame_step=false
var pointer_guard=0

func _ready():
	DisplayServer.window_set_title("暮堡换岗   /   紫晶矿渊 · 怪物试战")
	init_game()
	fx=FX.new()
	add_child(fx)
	fx.setup(self)
	hud=Hud.new()
	add_child(hud)
	hud.setup(self)
	var num=12
	var combo=-1
	var move=-1
	var clip=""
	for a in OS.get_cmdline_user_args():
		var v=a.get_slice("=",1)
		if a.begins_with("--monster=") and int(v) in DB.IDS:num=int(v)
		if a.begins_with("--pair=") and int(v) in range(1,DB.MATCHES.size()+1):combo=int(v)-1
		if a.begins_with("--move="):move=int(v)-1
		if a.begins_with("--clip="):clip=v
		if a=="--invincible":invincible=true
		if a=="--regions":dev_boxes=true
		if a=="--clean":hud.disabled=true
	if combo>=0:
		move=-1
		clip=""
	if move>=roster[str(num)].moves.size():move=-1
	if not clip.is_empty():
		move=-1
		if clip not in DB.CLIP_NAMES and clip not in ["attack","skill_2","skill_3","skill_4","skill_5","skill_6","skill_7","skill_8","skill_9"]:clip="idle"
	change(num,combo,move,clip)
	if "--catalogue" in OS.get_cmdline_user_args():open_menu("catalogue")

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST or what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if what==NOTIFICATION_WM_GO_BACK_REQUEST and hud:back()
		else:get_tree().quit()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and pad:_release()

func _release():
	pad.clear()
	mouse_drag=false
	finger_orbit=-1
	held_touches.clear()
	if warrior:warrior.cancel_input()

func change(num:int,combo:=-1,move:=-1,clip:=""):
	_release()
	close_all()
	hud.disabled=false if stopped else hud.disabled
	load_trial(num,combo,move,clip)
	pending_redraw=true
	_refresh()

func _refresh():
	hud.actions.clear()
	hud.queue_redraw()
	pointer_guard=1
	pending_redraw=true

func open_menu(key:String):
	hud.disabled=false
	if hud.page==key:
		back()
		return
	_release()
	if key in menus:
		menus.resize(menus.find(key)+1)
	else:menus.append(key)
	hud.page=key
	hud.digit=""
	_refresh()

func close_all():
	menus.clear()
	hud.page=""
	hud.digit=""
	keys_timer=0.
	_refresh()

func back():
	_release()
	if hud.disabled:
		hud.disabled=false
	elif not menus.is_empty():
		menus.pop_back()
		hud.page="" if menus.is_empty() else menus.back()
	elif inspect_mode or single:change(id)
	elif paused:paused=false
	else:get_tree().quit()
	_refresh()

func _cycle(dir:int):
	var num=DB.IDS[posmod(DB.IDS.find(id)+dir,DB.IDS.size())]
	if inspect_mode:change(num,-1,-1,"idle")
	else:change(num)

func inspected_move()->int:
	if not inspect_mode:return -1
	for k in primary().info.moves.size():
		if DB.clip(k)==inspection:return k
	return -1

func _pick_clip(step:int):
	if not inspect_mode:return
	var list=primary().motions()
	inspection=list[posmod(list.find(inspection)+step,list.size())]
	visual_time=0.
	paused=false
	pending_redraw=true

func _replay():
	change(id,pair,chosen if single else -1,inspection if inspect_mode else "")

func _special():
	var num=id
	if stopped or inspect_mode or single or pair>=0:change(num)
	else:close_all()
	paused=false
	var u=primary()
	if id==23 and u.phase==3:change(id)
	else:director.force(u)

func _jump(n:int):
	if id!=23:return
	change(23)
	if n>1:set_phase(primary(),n,true)

func _ape_health(percent:int):
	if id!=19:return
	if stopped or inspect_mode or single or primary().roars>0:change(19)
	close_all()
	var u=primary()
	var goal=u.max_hp*percent*.01
	if goal<u.hp:
		u.hp=goal
		if percent<50 and u.roars==0:
			if u.mode=="action":u.pending=true
			else:fury(u)
	else:u.hp=goal
	paused=false
	notify("生命 %d%%    ·    "%percent+("常态" if percent>=50 else "狂暴"),1.3)

func _action(cmd:String):
	var kind=cmd.get_slice(".",0)
	var value=cmd.get_slice(".",1)
	match kind:
		"quit":get_tree().quit()
		"back":back()
		"prev":_cycle(-1)
		"next":_cycle(1)
		"reset":_replay()
		"reveal":
			if not stopped:pad.presses.use=true
		"select":change(int(value))
		"pair":change(id,int(value))
		"move":change(id,-1,int(value))
		"pose":change(id,-1,-1,value)
		"battle":change(id)
		"inspect":change(id,-1,-1,DB.clip(chosen) if single else "idle")
		"preview_fx":
			var index=inspected_move()
			if index>=0:change(id,-1,index)
		"special":_special()
		"phase":_jump(int(value))
		"half":_ape_health(50)
		"low":_ape_health(49)
		"catalogue","moves","poses","pairs","tools":open_menu(kind)
		"view":
			look=int(value)
			present()
			camera_step(0.,true)
			player.pose(0.,false,-1.,false)
		"clip_next":_pick_clip(1)
		"clip_prev":_pick_clip(-1)
		"pause":
			paused=not paused
			pad.clear()
		"step":
			close_all()
			frame_step=true
		"debug":
			dev_boxes=not dev_boxes
			notify("显示受击部位和伤害区" if dev_boxes else "已隐藏判定范围")
		"immortal":
			invincible=not invincible
			if invincible and defeat==0.:d.hp=_sheet.hp
			notify("不死练习已开启" if invincible else "已恢复正常受伤")
		"touch":
			_release()
			pad.mobile=not pad.mobile
		"hide":hud.disabled=not hud.disabled
	pending_redraw=true
	hud.queue_redraw()

func _number(n:int):
	hud.disabled=false
	hud.digit+=str(n)
	keys_timer=1.44
	if hud.digit.length()==2:
		var index=int(hud.digit)
		if index in DB.IDS:change(index)
		else:
			notify("没有该编号，请从名册选择",1.75)
			hud.digit=""
			keys_timer=0.
	hud.queue_redraw()

func _key(e:InputEventKey):
	if e.echo:return
	if not e.pressed:
		pad.keyboard(e)
		return
	var code=e.keycode
	if code==KEY_ESCAPE:
		back()
		return
	if e.ctrl_pressed or e.meta_pressed or e.alt_pressed:return
	if code>=KEY_0 and code<=KEY_9 and hud.page in ["","catalogue"]:
		_number(code-KEY_0)
		return
	if code==KEY_TAB:
		open_menu("catalogue")
		return
	if hud.page!="":return
	if stopped:
		if code in [KEY_R,KEY_ENTER,KEY_SPACE]:_replay()
		if code==KEY_RIGHT:_cycle(1)
		return
	match code:
		KEY_LEFT:_action("prev")
		KEY_RIGHT:_action("next")
		KEY_B:_action("debug")
		KEY_I:_action("immortal")
		KEY_T:_action("touch")
		KEY_H:_action("hide")
		KEY_C:_action("battle" if inspect_mode else "inspect")
		KEY_F:_action("poses" if inspect_mode else "moves")
		KEY_X:_action("preview_fx")
		KEY_M:_action("pairs")
		KEY_G:_action("tools")
		KEY_V:_action("special")
		KEY_R:_action("reset")
		KEY_SPACE,KEY_P:_action("pause")
		KEY_PERIOD:_action("step")
		KEY_BRACKETRIGHT:
			if inspect_mode:_pick_clip(1)
			else:change(id,-1,(chosen+1)%units[0].info.moves.size() if single else 0)
		KEY_BRACKETLEFT:
			if inspect_mode:_pick_clip(-1)
			else:change(id,-1,posmod(chosen-1,units[0].info.moves.size()))
		KEY_Y:
			if inspect_mode:_action("view."+str((look+1)%4))
		KEY_F1,KEY_F2,KEY_F3:
			if id==23:_jump(code-KEY_F1+1)
			elif id==19 and code!=KEY_F3:_ape_health(50 if code==KEY_F1 else 49)
		_:
			if not inspect_mode and not paused:pad.keyboard(e)

func _pointer(i:int,p:Vector2,pressed:bool):
	if not pressed:
		if i==finger_orbit:finger_orbit=-1
		pad.release(i)
		held_touches.erase(i)
		return
	if pointer_guard>0:return
	var command=hud.pick(p)
	held_touches[i]=command
	if command=="":
		if inspect_mode and hud.page=="":finger_orbit=i
		return
	if command in ["attack","roll","jump","use","move"]:
		if not paused and not stopped and hud.page=="":
			pad.touch(i,command,p)
	elif command!="":_action(command)

func _orbit(delta:Vector2):
	yaw=wrapf(yaw+deg_to_rad(delta.x*.31),-PI,PI)
	tilt=clampf(tilt+delta.y*.16,-12.,42.)
	if not inspect_mode:pad.view_axes=Basis(UP,yaw)*Basis(RIGHT,UP,EYE)
	camera_step(0.,true)
	pending_redraw=true

func _input(event):
	if not hud or units.is_empty():return
	if event is InputEventKey:_key(event)
	elif event is InputEventScreenTouch:_pointer(event.index,event.position,event.pressed)
	elif event is InputEventScreenDrag:
		if event.index==finger_orbit:_orbit(event.relative)
		else:pad.drag(event.index,event.position)
	elif event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:_pointer(-2,event.position,event.pressed)
		elif event.button_index==MOUSE_BUTTON_RIGHT:mouse_drag=event.pressed
		elif event.pressed and hud.page=="" and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var dir=-1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.
			zoom=clampf(zoom+dir*.08,.52,1.42)
			camera_step(0.,true)
			pending_redraw=true
	elif event is InputEventMouseMotion:
		hud.hovered=event.position
		if (mouse_drag or finger_orbit==-2) and hud.page=="":_orbit(event.relative)
		elif pad.mobile:pad.drag(-2,event.position)
		hud.queue_redraw()

func _physics_process(delta):
	if not hud:return
	pointer_guard=maxi(0,pointer_guard-1)
	if keys_timer>0.:
		keys_timer-=delta
		if keys_timer<=0.:
			hud.digit=""
			hud.queue_redraw()
	if hud.page!="":return
	if frame_step:paused=false
	if not paused and not stopped:
		simulation(delta)
		pending_redraw=true
		if stopped:
			hud.disabled=false
			_release()
	if frame_step:
		paused=true
		frame_step=false
	if pending_redraw:
		fx.draw_all()
		hud.queue_redraw()
		pending_redraw=false
