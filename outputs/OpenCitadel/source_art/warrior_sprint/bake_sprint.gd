extends SceneTree
## Bake a local-rotation library for the existing game mesh. The carrier GLB stays outside the game.
const FPS := 120.
const FRAMES := 40
const OUTPUT := "res://assets/warrior/Sprint.res"
const CLIP := &"SwordSprint"
const WALK := preload("res://assets/warrior/KayKit.res")

func _initialize():
	bake.call_deferred()

func bake():
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(OS.get_cmdline_user_args()[0],state) != OK:
		quit(1)
		return
	var source := doc.generate_scene(state,FPS)
	var hero := preload("res://assets/warrior/Warrior_Axe_Idle.glb").instantiate()
	root.add_child(source)
	root.add_child(hero)
	var skel: Skeleton3D = source.find_children("*","Skeleton3D",true,false)[0]
	var rig: Skeleton3D = hero.get_node("Vanguard/Skeleton3D")
	var mixer: AnimationPlayer = source.get_node("AnimationPlayer")
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if not mixer.has_animation(CLIP) or not is_equal_approx(mixer.get_animation(CLIP).length,FRAMES/FPS):
		printerr("Unexpected sprint clip ",mixer.get_animation_list())
		quit(2)
		return
	skel.reset_bone_poses()
	mixer.play(CLIP)
	mixer.advance(0.)
	var a := Animation.new()
	a.resource_name = CLIP
	a.length = FRAMES/FPS
	a.step = 1./FPS
	a.loop_mode = Animation.LOOP_LINEAR
	# Retain the shared walk track order for the fast runtime blend.
	var walk := WALK.get_animation(&"Walking_B")
	for i in walk.get_track_count():
		a.track_set_path(a.add_track(walk.track_get_type(i)),walk.track_get_path(i))
	for extra in ["Neck","Clavicle.L","Clavicle.R"]:
		a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D),"Vanguard/Skeleton3D:"+extra)
	var joints := {}
	for i in rig.get_bone_count():
		var label := rig.get_bone_name(i)
		var src := skel.find_bone(label)
		if src < 0 or not rig.get_bone_global_rest(i).origin.is_equal_approx(skel.get_bone_global_rest(src).origin):
			printerr("Rest mismatch ",label)
			quit(3)
			return
		if label == "Root" or label.begins_with("Weapon"): continue
		joints[i] = src
	if joints.size()+1 != a.get_track_count():
		quit(4)
		return
	var peak := 0.
	var hips := skel.find_bone("Hips")
	for f in FRAMES+1:
		var t := a.length*f/FRAMES
		mixer.seek(t,true)
		a.position_track_insert_key(0,t,skel.get_bone_global_pose(hips).origin)
		# Convert in parent-first order. Blender and Godot may choose different bone rolls.
		for dst in joints:
			var src: int = joints[dst]
			var delta := skel.get_bone_global_pose(src).basis * skel.get_bone_global_rest(src).basis.inverse()
			var model := delta * rig.get_bone_global_rest(dst).basis
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(dst)).basis
			rig.set_bone_pose_rotation(dst,(parent.inverse()*model).orthonormalized().get_rotation_quaternion())
		for i in range(1,a.get_track_count()):
			var idx := rig.find_bone(a.track_get_path(i).get_subname(0))
			var q := rig.get_bone_pose_rotation(idx)
			if f > 0:
				var prev: Quaternion = a.track_get_key_value(i,f-1)
				if q.dot(prev)<0.: q = -q
				peak = maxf(peak,rad_to_deg(prev.angle_to(q)))
			if f==FRAMES and q.angle_to(a.track_get_key_value(i,0))>.002:
				printerr("Loop mismatch ",a.track_get_path(i))
				quit(5)
				return
			a.rotation_track_insert_key(i,t,q)
	var lib := AnimationLibrary.new()
	lib.add_animation(CLIP,a)
	lib.set_meta("sole_contacts",boot_contacts(rig))
	var err := ResourceSaver.save(lib,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	print(CLIP," duration=",a.length," tracks=",a.get_track_count()," keys=",FRAMES+1," max step (deg)=",peak," ",error_string(err))
	hero.free()
	source.free()
	quit(err)

# Include the original contact points and probe both edges of the sole. The new
# leg swing rolls the boot sideways, including during the blend from walking.
func boot_contacts(rig:Skeleton3D) -> Dictionary:
	var contacts:Dictionary = WALK.get_meta("sole_contacts").duplicate(true)
	var verts:PackedVector3Array = rig.get_node("Warrior").mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for side in ["L","R"]:
		var label: String = "Foot."+side
		var inv := rig.get_bone_global_rest(rig.find_bone(label)).affine_inverse()
		var points := PackedVector3Array()
		for v in verts:
			if v.y<.14 and (v.x>0.)==(side=="L") and not points.has(v): points.append(v)
		for pitch in range(-60,97,3):
			for roll in range(-24,25,4):
				var down := Vector3.DOWN.rotated(Vector3.RIGHT,deg_to_rad(pitch)).rotated(Vector3.BACK,deg_to_rad(roll))
				var extreme := points[0]
				for v in points:
					if v.dot(down)>extreme.dot(down): extreme=v
				if not contacts[label].has(inv*extreme): contacts[label].append(inv*extreme)
		print(label," contact vertices=",contacts[label].size())
	return contacts
