extends Node3D
const MV=preload("res://addons/maneki_vfx/maneki_vfx.gd")
var entries={}
var spare={}
var profile={}
var quality=2
var frozen=false
var prepared=""
func configure(q,params):
	var signature=JSON.stringify([q,params])
	if signature==prepared:return
	prepared=signature
	quality=q
	profile=params.duplicate()
	entries.clear()
	spare.clear()
	for fx in get_children():
		fx.hide()
		fx.queue_free()
func make_entry(key):
	if entries.has(key):return entries[key]
	var path="res://vfx/"+key+".vfx.json"
	var raw=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not raw is Dictionary:
		push_error("Cannot read warrior effect "+path)
		return null
	var style=MV.Style.load_style(raw.style,"res://vfx")
	if not style.ok:
		push_error("Cannot load warrior style "+str(raw.style))
		return null
	var bright=profile.bright
	var weight=[.32,.65,1.][quality]
	for layer in raw.layers:
		if layer.type=="burst":
			layer.count=clampi(roundi(layer.count*weight),1,52)
			layer.emission=layer.get("emission",1.)*bright
		else:
			layer.material.emission=layer.material.get("emission",1.)*bright
	var res=MV.Spec.check(raw,path)
	if not res.ok:
		push_error(str(res.errors))
		return null
	entries[key]={"spec":res.spec,"style":style.style,"made":{}}
	return entries[key]
func instance(key):
	var entry=make_entry(key)
	if entry==null:return null
	var fx=MV.Player3D.new()
	fx.autofree=false
	fx.setup(entry.spec,entry.style,entry.made)
	fx.set_meta("mvfx_seed",36+get_child_count())
	fx.set_meta("fragment",key)
	add_child(fx)
	fx.stop()
	fx.hide()
	fx.set_process(false)
	return fx
func preheat(key):
	if spare.has(key) and spare[key]:return
	var fx=instance(key)
	if fx:release(fx)
func launch(key,tr):
	var fx=spare[key].pop_back() if spare.has(key) and spare[key] else instance(key)
	if not fx:return null
	fx.transform=tr
	fx.visible=true
	fx.speed=0. if frozen else 1.
	fx.set_process(false) # Advanced only from the simulation step.
	fx.play()
	return fx
func release(fx):
	fx.stop()
	fx.set_process(false)
	fx.hide()
	var key=fx.get_meta("fragment")
	if not spare.has(key):spare[key]=[]
	if spare[key].size()<16:spare[key].append(fx)
	else:fx.queue_free()
func hold(fx,on):
	frozen=on
	fx.speed=0. if on else 1.
