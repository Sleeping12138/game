extends "res://tests/sprint_pose_test.gd"
func play():
	app.start(354)
	await frames(10)
	var p = app.player
	var a = p.avatar
	var low := INF
	var high := 0.
	var slide_mode: String
	var flex_mode: String
	for mode in ["swing","start","walk","jump"]:
		for seed in 24:
			var prev := Vector3.ZERO
			for i in (46 if mode=="swing" else 22):
				var weight := i/21.
				a.stride = fmod(TAU*seed/24. + 18.5*i/60., TAU)
				a.gait = weight if mode=="start" else 1.
				a.sprint = weight if mode in ["start","walk"] else 1.
				a.lift = weight if mode=="jump" else 0.
				a.animate(0., true, mode=="jump", -2., i/60. if mode=="swing" else -1., 0., true)
				var grip:=bone("Weapon.R")
				var dir:=grip.basis.y.normalized()
				var y:float=(grip.origin + grip.basis.y*1.20916).y
				if y<low:
					low=y
					slide_mode="%s seed=%d frame=%d" % [mode,seed,i]
				if prev!=Vector3.ZERO:
					var speed := rad_to_deg(dir.angle_to(prev))
					if speed>high:
						high=speed
						flex_mode="%s seed=%d frame=%d" % [mode,seed,i]
				prev=dir
	print("min=",low," @ ",slide_mode," max angle=",high," @ ",flex_mode)
	check(low>0., "blade clears ground across 24 initial phases")
	check(high<45., "no sudden blade reversal")
	completed=true
