extends SceneTree
## Run the checks with the same physics frequency as the game. Each case
## uses a new volatile sheet. No profile, audio or disk save is ever opened.
const Scene=preload("../Abyss.tscn")
const DB=preload("res://scripts/combat/abyss/roster.gd")
const Z=preload("res://scripts/combat/abyss/footprint.gd")
const DT=1./60.
var g
var checks=0
var failed=[]
var opt=[]
func _initialize():
	_start.call_deferred()
func _start():
	opt=OS.get_cmdline_user_args()
	g=Scene.instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	g.hud.disabled=true
	g.invincible=true
	await physics_frame
	await cases()
	g.free()
	print("Checks=",checks," failed=",failed.size()," ",failed)
	quit(int(not failed.is_empty()))
func cases():pass
func ok(value:bool,text:String):
	checks+=1
	if value:return
	failed.append(text)
	printerr("FAIL ",text)
func trial(num:int,move:=-1,pair:=-1):
	g.change(num,pair,move)
	g.hud.disabled=true
	g.invincible=true
	return g.primary()
func tick(frames:int,render:=false):
	for i in frames:
		await physics_frame
		g.simulation(DT)
		if render:g.fx.draw_all()
func key(code,down:=true):
	var e=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	g._input(e)
func close_to(actor,distance:float,dir:=Vector3.BACK):
	g._warp(actor.p+dir.normalized()*distance)
	g.player.face=g.flat(actor.p-g.hero()).normalized()
func choose(num:int)->bool:
	return opt.is_empty() or str(num) in opt
