extends Node3D
const ROOT="res://assets/warrior_fx/efx/"
var library={}
var spare=[]
var quality=2
var profile={}
var frozen=false
func configure(q,params):
	quality=q
	profile=params.duplicate()
func preheat(key):
	var path=ROOT+key+str(quality)+".efkefc"
	if not library.has(path):
		var r=load(path)
		if r==null:
			push_error("Failed to load "+path)
			return
		library[path]=r
	return library[path]
func launch(key,tr):
	var src=preheat(key)
	if src==null:return null
	var fx
	if spare:
		fx=spare.pop_back()
	else:
		fx=EffekseerEmitter3D.new()
		fx.autoplay=false
		fx.autofree=false
		add_child(fx)
	fx.effect=src
	fx.transform=tr
	apply_tint(fx,key)
	fx.paused=frozen
	fx.show()
	fx.play()
	return fx
func apply_tint(fx,key):
	fx.color=Color.from_hsv(profile.get("tint",0.),profile.get("saturation",0.),profile.get("bright",1.),profile.get("opacity",1.))
	fx.speed=(1./profile.get("echo",1.)) if key=="wake" else 1.
func hold(fx,on):
	frozen=on
	fx.paused=on
func release(fx):
	if fx.is_playing():fx.stop()
	fx.hide()
	if spare.size()<48:spare.append(fx)
	else:fx.queue_free()
