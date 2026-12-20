extends Node3D
const Demo=preload("res://forest_skills/demo.gd")
const Stage=preload("res://forest_skills/glade.gd")
var demo=Demo.new()
var cam:=Camera3D.new()
var stage:Node3D
var angle:=50.
var pitch:=38.
var zoom:=1.
var mode:=1
var game_view:=false
var ui:=false
var quality:=2
var margin:=0.

func _ready():
	add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.current=true
	add_child(demo)

func select(id:int):
	demo.select(id)
	demo.position=-Vector3(demo.focus.x,0.,demo.focus.z)
	var m:=4.2
	if id in [22,28,29,32,34,36,38]: m=6.8
	if id==35: m=12.4
	if margin!=m or not stage:
		margin=m
		environment(mode)
	camera()
	sample(0.)

func environment(value:int):
	mode=value
	if stage: stage.free()
	stage=Stage.new()
	stage.clearance=margin
	add_child(stage)
	stage.setup(mode)

func camera():
	var focus:Vector3=Vector3.UP*demo.focus.y
	var a:=deg_to_rad(angle)
	var b:=deg_to_rad(pitch)
	cam.size=(16.8 if game_view else float(demo.spec["size"]))*zoom
	if ui and not game_view: cam.size*=1.31
	cam.position=focus+Vector3(sin(a)*cos(b),sin(b),cos(a)*cos(b))*90.
	cam.look_at(focus)
	cam.h_offset=-cam.size*.151 if ui else 0.
	cam.v_offset=-cam.size*.009 if ui else 0.

func sample(t:float):
	stage.sample(t)
	demo.cast.quality=quality
	demo.sample(t)
