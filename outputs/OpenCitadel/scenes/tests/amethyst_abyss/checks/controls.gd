extends "base.gd"
## Exercise actual InputEvent dispatch and the same draw-time hit rectangles
## as the visible HUD, including modal layering / two simultaneous touches.
var screens=0
var buttons=0

func draw_frame():
	await physics_frame
	g._physics_process(DT)
	g.hud.queue_redraw()
	await process_frame
	await process_frame

func tap(code):
	key(code)
	key(code,false)

func point(name0:String)->Vector2:
	for row in g.hud.actions:
		if row[1]==name0:return row[0].get_center()
	return Vector2.INF

func touch(i:int,at:Vector2,down:bool):
	var e=InputEventScreenTouch.new()
	e.index=i
	e.position=at
	e.pressed=down
	g._input(e)

func drag(i:int,at:Vector2,delta:Vector2):
	var e=InputEventScreenDrag.new()
	e.index=i
	e.position=at
	e.relative=delta
	g._input(e)

func click(name0:String):
	var p=point(name0)
	ok(p!=Vector2.INF,"available "+name0+" in "+g.hud.page)
	if p==Vector2.INF:return
	if g.pad.mobile:
		touch(1,p,true)
		touch(1,p,false)
	else:
		var e=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=true
		e.position=p
		g._input(e)
		e.pressed=false
		g._input(e)
	await draw_frame()

func layout(label:String):
	var rects=g.hud.actions
	screens+=1
	buttons+=rects.size()
	var outside=false
	var overlaps=[]
	var tiny=false
	var modal=g.hud.page!=""
	for i in rects.size():
		var rect=rects[i][0]
		var action=rects[i][1]
		if not Rect2(Vector2.ZERO,g.hud.size).encloses(rect):outside=true
		if g.pad.mobile and (rect.size.x<48. or rect.size.y<48.):tiny=true
		for j in i:
			if rect.intersects(rects[j][0]):overlaps.append([action,rects[j][1]])
		if modal and action in ["attack","move","jump","roll","reveal","use"]:outside=true
	ok(not rects.is_empty(),label+" has controls")
	ok(overlaps.is_empty(),label+" no overlap "+str(overlaps))
	ok(not tiny and not outside,label+" buttons legal")

func cases():
	# Headless display reports a square window unless assigned a real size.
	if DisplayServer.get_name()=="headless":
		root.size=Vector2i(1280,720)
		root.content_scale_size=Vector2i(1280,720)
	g.hud.disabled=false
	g.pad.mobile=false
	await draw_frame()
	print("INITIAL CONTROLS ",g.hud.size," ",g.hud.actions.size())
	ok(g.hud.size.x>=1280. and g.hud.size.y>=720. and g.hud.size.x/g.hud.size.y>=1.32,"landscape")
	if g.hud.actions.is_empty():
		ok(false,"requires canvas callbacks in this Godot build")
		return
	for mobile in [false,true]:
		g.pad.mobile=mobile
		g.change(12)
		await draw_frame()
		layout("free")
		await click("catalogue")
		layout("catalogue")
		ok(point("select.18")==Vector2.INF and point("select.12")!=Vector2.INF and point("select.19")!=Vector2.INF,"approved list")
		await click("pairs")
		layout("pairs")
		await click("back")
		ok(g.hud.page=="catalogue" and g.id==12,"back only one modal")
		tap(KEY_1)
		tap(KEY_8)
		await draw_frame()
		ok(g.id==12 and g.hud.page=="catalogue" and g.hud.digit=="","reject missing id")
		var before=g.d.elapsed
		tap(KEY_J)
		tap(KEY_E)
		# Touch an empty part of the modal over the underlying joystick.
		touch(3,Vector2(88.,600.),true)
		drag(3,Vector2(144.,600.),Vector2(56.,0.))
		touch(3,Vector2(144.,600.),false)
		await draw_frame()
		ok(g.d.elapsed==before and not g.pad.active("attack") and g.pad.stick==Vector2.ZERO and g.pad.presses.is_empty(),"modal captures input")
		await click("select.19")
		layout("ape")
		if mobile:await click("tools")
		await click("half")
		ok(g.primary().hp==g.primary().max_hp*.5 and g.primary().roars==0,"ape half control")
		if mobile:await click("tools")
		await click("low")
		ok(g.primary().roars==1,"ape low control")
		await click("reset")
		ok(g.primary().roars==0 and not g.primary().enraged,"reset below threshold")
		await click("catalogue")
		await click("select.23")
		layout("heart")
		await click("tools")
		layout("heart tools")
		await click("phase.3")
		ok(g.primary().phase==3,"phase control")
		await click("moves")
		layout("heart attacks")
		await click("move.7")
		ok(g.id==23 and g.single and g.chosen==7 and g.primary().phase==3,"choose resonance")
		await click("pause")
		before=g.visual_time
		await draw_frame()
		ok(g.visual_time==before,"pause stops physics")
		tap(KEY_PERIOD)
		await draw_frame()
		ok(g.paused and is_equal_approx(g.visual_time-before,DT),"advance exactly one frame")
		await click("pause")
		await click("tools")
		await click("debug")
		ok(g.dev_boxes and g.hud.page=="tools","debug shows without dismissing")
		await click("debug")
		await click("immortal")
		var safe=g.invincible
		await click("immortal")
		ok(safe!=g.invincible,"toggle immortality")
		await click("poses")
		layout("heart pose index")
		await click("pose.shed")
		layout("inspection")
		ok(g.inspect_mode and g.inspection=="shed","boss transformation")
		for index in 4:
			await click("view."+str(index))
			ok(g.look==index,"orientation "+str(index))
		var yaw=g.yaw
		touch(2,Vector2(605,342),true)
		drag(2,Vector2(690,358),Vector2(85,16))
		touch(2,Vector2(690,358),false)
		ok(g.yaw!=yaw and g.finger_orbit==-1,"orbit and release")
		await click("clip_next")
		await click("clip_prev")
		ok(g.inspection=="shed","clip cycle")
		await click("poses")
		await click("pose.skill_8")
		layout("attack viewer")
		ok(g.inspected_move()==7,"pose identifies correct attack")
		await click("preview_fx")
		ok(g.single and g.chosen==7 and g.primary().phase==3,"open attack including FX")
		tap(KEY_C)
		await draw_frame()
		ok(g.inspect_mode and g.inspection=="skill_8","return to raw pose")
		tap(KEY_X)
		await draw_frame()
		ok(g.single and g.chosen==7,"keyboard FX switch")
		tap(KEY_C)
		await draw_frame()
		await click("battle")
		await click("prev")
		ok(g.id==22 and not g.inspect_mode,"exit inspection")
		g.change(9)
		await draw_frame()
		layout("mimic")
		await click("use" if mobile else "reveal")
		ok(g.primary().wake and g.d.kills==0 and g.hits==0,"interact")
		if mobile:
			var stick=point("move")
			var attack=point("attack")
			var at=g.hero()
			touch(2,stick,true)
			drag(2,stick+Vector2.RIGHT*63.,Vector2.RIGHT*63.)
			touch(3,attack,true)
			ok(g.pad.active("attack") and g.pad.stick.x>.68,"two simultaneous contacts")
			await draw_frame()
			await draw_frame()
			touch(3,attack,false)
			ok(not g.pad.active("attack") and g.pad.stick.x>.68,"release second only")
			touch(2,stick,false)
			ok(g.pad.stick==Vector2.ZERO and g.pad.fingers.is_empty() and g.hero()!=at,"release stick")
		for id in DB.IDS:
			if not choose(id):continue
			g.change(id)
			await draw_frame()
			layout("battle"+str(id))
			tap(KEY_F)
			await draw_frame()
			layout("moves"+str(id))
			await click("poses")
			layout("list"+str(id))
			await click("back")
			await click("back")
			ok(g.hud.page.is_empty() and g.id==id,"back restores "+str(id))
		g.change(12)
		g.invincible=false
		await draw_frame()
		g.d.hp=.001
		await tick(277)
		await draw_frame()
		layout("defeat")
		ok(g.stopped and g.defeat>0. and g.field.list.is_empty(),"defeat clears dangers")
		await click("reset")
		ok(not g.stopped and g.d.hp==g._sheet.hp and g.hits==0 and g.d.kills==0,"replay from defeat")
		g.die(g.primary())
		await tick(83)
		await draw_frame()
		layout("victory")
		ok(g.stopped and g.death_count==1,"victory")
		await click("catalogue")
		await click("pairs")
		await click("pair.4")
		layout("pack")
		ok(g.pair==4 and g.units.size()==3,"group mode")
	tap(KEY_H)
	tap(KEY_TAB)
	await draw_frame()
	ok(not g.hud.disabled and g.hud.page=="catalogue","opening index restores hidden controls")
	tap(KEY_1)
	tap(KEY_7)
	tap(KEY_RIGHT)
	ok(g.id==19,"keyboard skips rejected id")
	tap(KEY_M)
	await draw_frame()
	await click("pair.0")
	ok(g.pair==0 and g.units.size()==2,"water duo")
	tap(KEY_C)
	tap(KEY_Y)
	tap(KEY_C)
	ok(g.id==11 and not g.inspect_mode,"switch inspection")
	g.change(23)
	tap(KEY_F2)
	ok(g.primary().phase==2,"keyboard phase")
	tap(KEY_F3)
	ok(g.primary().phase==3,"keyboard last phase")
	tap(KEY_F1)
	ok(g.primary().phase==1,"keyboard first phase")
	tap(KEY_BRACKETRIGHT)
	ok(g.single and g.chosen==0,"first solo")
	tap(KEY_ESCAPE)
	ok(not g.single and g.id==23,"back from solo")
	print("HUD ",screens," screens, ",buttons," controls")
