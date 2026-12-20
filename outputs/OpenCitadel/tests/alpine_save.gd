extends SceneTree
const Plan=preload("res://scripts/world/layout.gd")
const Store=preload("res://scripts/run/store.gd")
var faults:=0
var checks:=0
func check(result:bool,label:String):
	checks+=1
	if result:return
	faults+=1
	printerr("FAIL ",label)
func _initialize():
	var path:=ProjectSettings.globalize_path("user://terrain_save_"+str(Time.get_ticks_usec()))
	var cache=Store.new(path)
	var layout=Plan.new().generate(354)
	var record={"layout":layout,"revision":1,"hp":100,"pos":layout.lookout}
	check(cache.write("run",record),"first")
	var shared:Dictionary=cache._terrain_blob
	var one:=record.duplicate()
	record.hp=83
	record.revision=2
	record.pos=layout.trailhead
	check(cache.write("run",record) and is_same(shared,cache._terrain_blob),"same immutable map")
	check(Store.new(path).latest("run")==record,"fresh process state")
	var bytes:=FileAccess.get_file_as_bytes(path+"/run.sav")
	var f:=FileAccess.open(path+"/run.sav",FileAccess.WRITE)
	f.store_buffer(bytes.slice(0,112))
	f.close()
	check(Store.new(path).latest("run")==one,"standalone backup")
	f=FileAccess.open(path+"/run.sav.tmp",FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	check(Store.new(path).latest("run")==record,"staged file recovery")
	record.layout=Plan.new().generate(112403)
	record.pos=record.layout.spawn
	record.revision=3
	check(cache.write("run",record) and not is_same(cache._terrain_blob,shared),"next world")
	check(Store.new(path).latest("run")==record,"different plan")
	record.layout={"version":6,"tiles":[{"id":1}]}
	record.revision=4
	check(cache.write("run",record) and Store.new(path).latest("run")==record,"plain legacy")
	cache.clear("run")
	check(cache._terrain_layout.is_empty() and cache.latest("run").is_empty(),"clear")
	DirAccess.remove_absolute(path)
	print("terrain save checks=",checks," failures=",faults)
	quit(int(faults>0))
