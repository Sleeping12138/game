extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var actor=load("res://scripts/gold_warrior.gd").new()
	root.add_child(actor)
	var rig=actor.bones
	var library=load(OS.get_environment("ARM_DIR")+"/Combat.res")
	var fail=0
	for mode in ["Idle","Walking_B","Guard","Charge","ChargeLoop","Heavy","Spear"]:
		var sample=library.get_animation(mode) if library.has_animation(mode) else null
		var start=[]
		var moved=false
		var drift=0.
		var wrist=rig.find_bone("Hand.R")
		var grip=rig.find_bone("Weapon.R")
		for f in 61:
			if sample:
				rig.set_bone_pose_position(1,sample.position_track_interpolate(0,f/60.))
				for k in range(1,rig.get_bone_count()):
					rig.set_bone_pose_rotation(k,sample.rotation_track_interpolate(k,f/60.))
			else:
				actor.animate(1./60.,mode=="Walking_B",false,0.,-1.,0.)
			var gap=rig.get_bone_global_pose(grip).origin.distance_to(rig.get_bone_global_pose(wrist).origin)
			drift=maxf(drift,absf(gap-rig.get_bone_rest(grip).origin.length()))
			for i in rig.get_bone_count():
				var pose=rig.get_bone_global_pose(i)
				if f==0:start.append(pose)
				elif not pose.is_equal_approx(start[i]):moved=true
		print(mode," 61 samples, pose moves=",moved," max grip drift=",drift)
		if not moved or drift>.0001:fail+=1
	actor.free()
	quit(fail)
