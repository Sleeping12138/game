extends "res://scripts/ui/canvas.gd"
## This screen only exists in the stand-alone test package. No game data is read.
var results={}
var interrupted=false

func _draw():
	font=preload("res://assets/font/Vigil.ttf")
	cx=size.x*.5
	cy=size.y*.5
	hovered=Vector2(-5,-5)
	actions.clear()
	draw_rect(Rect2(Vector2.ZERO,size),Color("0b1120"))
	var pos=window_box("暮堡换岗    /    M3    ·    帧率统计",1112,622,false)
	var x=pos.x+36
	var device=OS.get_model_name()+"    "+OS.get_name()+"    "+str(DisplayServer.window_get_size())
	tx(x,pos.y+105,device,20,PAPER,950)
	tx(x,pos.y+143,results.menu.gpu.left(98),16,MUTED,1040)
	var columns=[0,136,249,365,495,622,749,881]
	for col in 8:
		tx(x+columns[col],pos.y+206,["场景","帧数","平均 FPS","P95 ms","P99 ms","最大 ms","慢帧数","3D 分辨率"][col],18,GOLD)
	draw_line(Vector2(x,pos.y+229),Vector2(x+1040,pos.y+229),EDGE,1)
	for row in 3:
		var v=results[["idle","skills","portal"][row]]
		var y=pos.y+266+row*57
		var values=[["探索","英雄技能","传送门"][row],str(v.n),"%.2f"%v.fps,"%.2f"%v.p95,"%.2f"%v.p99,"%.2f"%v.max,str(v.stalls),v.internal]
		for col in 8:
			tx(x+columns[col],y,values[col],19,GREEN if col==2 else PAPER)
	draw_line(Vector2(x,pos.y+414),Vector2(x+1040,pos.y+414),EDGE,1)
	tx(x,pos.y+451,"种子 354    /    入场首帧  %.1f ms    /    目标 60 FPS    /    统计超过 33.34 ms 的慢帧"%results.idle_load.to_draw_ms,18,MUTED)
	tx(x,pos.y+496,"本次中断，请重试。" if interrupted else "统计结束。可截图保存本页。",19,RED if interrupted else GREEN)
	btn(x+610,pos.y+531,205,56,"重新开始","again",true)
	btn(x+831,pos.y+531,205,56,"退出","exit")

func _input(event):
	if not (event is InputEventScreenTouch or event is InputEventMouseButton) or not event.pressed: return
	var command=pick(event.position)
	if command=="": return
	get_viewport().set_input_as_handled()
	set_process_input(false)
	if command=="again": get_tree().call_deferred("reload_current_scene")
	else: get_tree().quit()
