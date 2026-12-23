extends SceneTree
## ResourceSaver can change subresource IDs. Compare animation data directly.
func _initialize():
	var candidate=load(OS.get_environment("ARM_DIR").path_join("Combat.res"))
	var shipped=load("res://assets/warrior/Combat.res")
	var checks=0
	var errors=0
	for label in shipped.get_animation_list():
		if not candidate.has_animation(label):
			errors+=1
			continue
		var a=shipped.get_animation(label)
		var b=candidate.get_animation(label)
		if a.length!=b.length or a.loop_mode!=b.loop_mode or a.get_track_count()!=b.get_track_count():
			errors+=1
			continue
		for i in a.get_track_count():
			if a.track_get_path(i)!=b.track_get_path(i) or a.track_get_type(i)!=b.track_get_type(i) or a.track_get_key_count(i)!=b.track_get_key_count(i) or a.track_get_interpolation_type(i)!=b.track_get_interpolation_type(i):
				errors+=1
				continue
			for j in a.track_get_key_count(i):
				checks+=1
				if a.track_get_key_value(i,j)!=b.track_get_key_value(i,j) or a.track_get_key_time(i,j)!=b.track_get_key_time(i,j):errors+=1
	if shipped.get_animation_list()!=candidate.get_animation_list():errors+=1
	print("Compared ",shipped.get_animation_list().size()," clips, ",checks," keys, differences=",errors)
	quit(int(errors>0))
