extends SceneTree
const ROOT="res://assets/warrior/"
func _initialize():run.call_deferred()
func run():
	var output:=OS.get_environment("ARM_DIR")
	if not output.is_absolute_path() or not FileAccess.file_exists(output.path_join("pose.json")):
		push_error("Set ARM_DIR to an absolute directory containing pose.json")
		quit(1)
		return
	var actor=load(ROOT+"Warrior_Axe_Idle.glb").instantiate()
	root.add_child(actor)
	var rig:Skeleton3D=actor.get_node("Vanguard/Skeleton3D")
	var lib=AnimationLibrary.new()
	var data=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("ARM_DIR").path_join("pose.json")))
	for label in data:
		var a=Animation.new()
		a.length=1.
		a.resource_name=label
		a.step=1./60.
		a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D),"Vanguard/Skeleton3D:Hips")
		for i in range(1,rig.get_bone_count()):
			a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D),"Vanguard/Skeleton3D:"+rig.get_bone_name(i))
		var prev={}
		for f in data[label].size():
			var frame=data[label][f]
			var h=frame[0]
			var t=f/60.
			a.position_track_insert_key(0,t,Vector3(h[0],h[1],h[2]))
			for i in range(1,rig.get_bone_count()):
				var r=frame[1][rig.get_bone_name(i)]
				var world=Basis(Quaternion(r[0],r[1],r[2],r[3]).normalized())*rig.get_bone_global_rest(i).basis
				var parent=rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
				var q=(parent.inverse()*world).orthonormalized().get_rotation_quaternion()
				if f and q.dot(prev[i])<0.:q=-q
				prev[i]=q
				rig.set_bone_pose_rotation(i,q)
				a.rotation_track_insert_key(i,t,q)
		lib.add_animation(label,a)
	print(lib.get_animation_list())
	var result=ResourceSaver.save(lib,output.path_join("Combat.res"),ResourceSaver.FLAG_COMPRESS)
	actor.free()
	quit(result)
