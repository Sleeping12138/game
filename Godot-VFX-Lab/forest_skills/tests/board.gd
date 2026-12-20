extends SceneTree
## Draw the asset contact sheet with the same real-time renderer as the viewer.
const Theatre=preload("res://forest_skills/theatre.gd")
const Book=preload("res://forest_skills/book.gd")
const PICKS=[1,3,6,7,9,11,14,16,17,19,23,26,28,31,36,38]
var font:=SystemFont.new()
var board:=SubViewport.new()
var screen:=SubViewport.new()

func _process(delta:float)->bool:
	if not DisplayServer.window_can_draw() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false,delta)
	return false

func _initialize():
	call_deferred("run")

func panel(x:int,y:int,w:int,h:int,shade:String):
	var p:=ColorRect.new()
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.color=Color(shade)
	board.add_child(p)

func caption(x:int,y:int,h:int,words:String,shade:String):
	var label:=Label.new()
	label.add_theme_font_override("font",font)
	label.add_theme_font_size_override("font_size",h)
	label.add_theme_color_override("font_color",Color(shade))
	label.position=Vector2(x,y)
	label.text=words
	board.add_child(label)

func run():
	font.font_names=PackedStringArray(["PingFang SC","Heiti SC","Microsoft YaHei","Noto Sans CJK SC"])
	var full:=OS.get_cmdline_user_args().size()>1
	var count:=38 if full else 16
	var rows:=ceili(count/4.)
	board.size=Vector2i(2048,150+rows*334)
	screen.size=Vector2i(960,540)
	screen.msaa_3d=Viewport.MSAA_2X
	for v in [screen,board]:
		v.own_world_3d=true
		v.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(v)
	var rig=Theatre.new()
	screen.add_child(rig)
	panel(0,0,2048,board.size.y,"0c1a1e")
	caption(42,29,48,"幽暗森林   /   怪物技能","f6ebd2")
	caption(1390,52,24,"第一层    ·    15 种怪物    /    38 招    ·    Godot 4.8","e8c07b")
	panel(42,109,1960,2,"34544d")
	for j in count:
		var id:int=j+1 if full else PICKS[j]
		var x:=42+(j%4)*495
		var y:=134+floori(j/4.)*334
		rig.select(id)
		rig.sample(rig.demo.spec.peak)
		await RenderingServer.frame_post_draw
		var pic:=TextureRect.new()
		pic.texture=ImageTexture.create_from_image(screen.get_texture().get_image())
		pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		pic.size=Vector2(480,270)
		pic.position=Vector2(x,y)
		board.add_child(pic)
		panel(x,y+270,480,50,"182d31")
		caption(x+14,y+281,20,"%02d    %s"%[id,Book.ROWS[id][0]],"f4ebd6")
		var text:String=Book.NAMES[Book.species(id)]
		caption(x+463-text.length()*19,y+282,18,text,"96cfbd")
	if full:
		caption(1045,3204,32,"从林缘到鹿神祭场","f6ebd2")
		caption(1045,3270,24,"01 — 20      普通怪物　　姿势、武器与飞行轨迹","96cfbd")
		caption(1045,3322,24,"21 — 32      精英怪物　　危险边缘和破绽","96cfbd")
		caption(1045,3374,24,"33 — 38      幽林鹿神　　三阶段与鹿影折返","e8c07b")
	await RenderingServer.frame_post_draw
	var err:=board.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	print("BOARD ",count," ",board.size," err=",err)
	quit(err)
