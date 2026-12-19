extends "res://tests/android_benchmark.gd"
var samples={}
var interrupted=false
var complete=false

func mark(label,fields):
	super(label,fields)
	samples[label]=fields
	if label=="menu": app.ready_for_input=false

func _notification(what):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and not complete and not samples.is_empty():
		interrupted=true
	if what in [NOTIFICATION_WM_GO_BACK_REQUEST,NOTIFICATION_WM_CLOSE_REQUEST] and is_inside_tree():
		get_tree().quit()

func finish_benchmark():
	complete=true
	app.set_process(false)
	app.viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	app.ui.hide()
	app.texture.hide()
	var screen=preload("res://tests/benchmark_screen.gd").new()
	screen.results=samples
	screen.interrupted=interrupted
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
