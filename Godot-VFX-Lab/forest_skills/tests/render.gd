extends SceneTree
const Theatre=preload("res://forest_skills/theatre.gd")
const Book=preload("res://forest_skills/book.gd")
var view:=SubViewport.new()
var rig=Theatre.new()
var font:=SystemFont.new()

func _process(delta:float)->bool:
	if not DisplayServer.window_can_draw() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false,delta)
	return false

func _initialize():
	call_deferred("run")

func label(x:float,y:float,size_px:int,c:String):
	var l:=Label.new()
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",Color(c))
	l.add_theme_color_override("font_outline_color",Color("0e1a22db"))
	l.add_theme_constant_override("outline_size",5)
	l.position=Vector2(x,y)
	view.add_child(l)
	return l

func run():
	var args:=OS.get_cmdline_user_args()
	var folder:=args[0]
	var kind:=args[1]
	var movie:=kind=="movie"
	var annotated:=movie or kind=="poster"
	font.font_names=PackedStringArray(["PingFang SC","Heiti SC","Noto Sans CJK SC","Microsoft YaHei"])
	view.size=Vector2i(1280,720) if annotated else Vector2i(736,414)
	view.own_world_3d=true
	view.msaa_3d=Viewport.MSAA_2X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	view.add_child(rig)
	var cap=label(38,30,21,"f2c780")
	var title=label(36,62,36,"f9f4dd")
	var detail=label(38,654,22,"ddf5df")
	var time=label(1034,654,22,"f4d089")
	var bar:=ColorRect.new()
	bar.color=Color("f4c877")
	view.add_child(bar)
	var fps:=30.
	for id in range(int(args[2]),int(args[3])+1):
		rig.select(id)
		var d=rig.demo
		if annotated:
			rig.zoom=1.16
			rig.camera()
		var row=Book.ROWS[id]
		if annotated:
			cap.text="%02d    /    %s"%( [id,Book.NAMES[d.spec.species]] )
			title.text=row[0]
			detail.text=row[7]
		var frames:=ceili(d.spec.duration*fps) if movie else (3 if kind=="angles" else 1)
		var peak:int=0
		for j in frames:
			var t:float=j/fps if movie else d.spec.peak
			if kind=="angles":
				rig.angle=[50.,-62.,136.][j]
				rig.environment([0,2,1][j])
				rig.game_view=(j==2)
				rig.quality=j
				rig.camera()
				t=[d.spec.wind-.14,d.spec.peak,d.spec.peak][j]
			if annotated:
				time.text="%05.2f   /   %05.2f  s"%[t,d.spec.duration]
				bar.size=Vector2(1280.*minf(1.,t/d.spec.duration),5)
				bar.position.y=715
			rig.sample(t)
			peak=maxi(peak,d.cast.vertices)
			await RenderingServer.frame_post_draw
			var im:=view.get_texture().get_image()
			var name:="%02d"%id
			if movie: name+="_%04d"%j
			if kind=="angles": name+="_%d"%j
			if im.save_png(folder.path_join(name+".png"))!=OK:
				quit(1)
				return
		print("RENDER ",id," frames ",frames," vertices ",peak," gear ",d.gear)
	quit()
