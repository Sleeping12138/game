extends SceneTree
const Effects = preload("res://scripts/combat/effects.gd")
func _initialize(): bench.call_deferred()
func bench():
	var fx=Effects.new()
	root.add_child(fx)
	var samples=[]
	for n in 400:
		var t=Time.get_ticks_usec()
		fx.begin()
		if n%22==0:
			for i in 13:
				fx.burst(Vector3.ZERO,Effects.STEEL)
				fx.damage(Vector3.ZERO,24.0,Effects.STEEL)
		for i in 13:
			fx.arc(Vector3.ZERO,2.,.16,Effects.STEEL,Vector3.BACK,.48)
		fx.beam(Vector3.ZERO,Vector3.BACK*1.8,.48,Color(Effects.STEEL,.5))
		fx.bolt(Vector3.ZERO,Vector3.RIGHT,"wave")
		fx.end(1./60.)
		samples.append(Time.get_ticks_usec()-t)
		await process_frame
	samples.sort()
	print("FX median=%.2f p95=%.2f p99=%.2f peak=%.2f us"%[samples[200],samples[380],samples[396],samples[399]])
	fx.free()
	quit()
