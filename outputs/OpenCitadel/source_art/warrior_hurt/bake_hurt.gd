extends SceneTree
## Run from the OpenCitadel project, passing the absolute path to WarriorHurt.glb.
## Reuse the game's skin and skeleton. Ship six clips and a small eyelid mesh.
const FPS := 30.
const OUTPUT := "res://assets/warrior/Hurt.res"
const NAMES := [&"HitLight", &"HitHeavy", &"Stagger", &"Knockdown", &"StandUp", &"Death"]

func _initialize():
	bake.call_deferred()

func bake():
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(OS.get_cmdline_user_args()[0], state) != OK:
		quit(1)
		return
	var scene := doc.generate_scene(state, FPS)
	var hero := preload("res://assets/warrior/Warrior_Axe_Idle.glb").instantiate()
	root.add_child(scene)
	root.add_child(hero)
	var skel: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var rig: Skeleton3D = hero.get_node("Vanguard/Skeleton3D")
	var mixer: AnimationPlayer = scene.get_node("AnimationPlayer")
	mixer.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := AnimationLibrary.new()
	var bones: Array[int] = []
	var labels: Array[String] = []
	var hips := skel.find_bone("Hips")
	for i in rig.get_bone_count():
		var label := rig.get_bone_name(i)
		var idx := skel.find_bone(label)
		if idx < 0 or not rig.get_bone_global_rest(i).origin.is_equal_approx(skel.get_bone_global_rest(idx).origin):
			printerr("Rest position mismatch ",label)
			quit(2)
			return
		if label == "Root" or label.begins_with("Weapon"): continue
		bones.append(idx)
		labels.append(label)
	for clip in NAMES:
		if not mixer.has_animation(clip):
			printerr("Missing clip ", clip)
			quit(3)
			return
		skel.reset_bone_poses()
		mixer.play(clip)
		mixer.advance(0.)
		var a := Animation.new()
		a.resource_name = clip
		a.length = mixer.current_animation_length
		a.loop_mode = Animation.LOOP_NONE
		var prefix := "Vanguard/Skeleton3D:"
		a.track_set_path(a.add_track(Animation.TYPE_POSITION_3D), prefix + "Hips")
		for label in labels:
			a.track_set_path(a.add_track(Animation.TYPE_ROTATION_3D), prefix + label)
		var frames := roundi(a.length * FPS)
		var peak := 0.
		for f in frames + 1:
			var t := a.length*f/frames
			mixer.seek(t, true)
			a.position_track_insert_key(0, t, skel.get_bone_global_pose(hips).origin)
			for j in bones.size():
				var src := bones[j]
				var dst := rig.find_bone(labels[j])
				# Retain the game rig's joint axes even if GLB bone rolls changed.
				var delta := skel.get_bone_global_pose(src).basis * skel.get_bone_global_rest(src).basis.inverse()
				var model := delta * rig.get_bone_global_rest(dst).basis
				var parent := rig.get_bone_global_pose(rig.get_bone_parent(dst)).basis
				var q := (parent.inverse()*model).orthonormalized().get_rotation_quaternion()
				rig.set_bone_pose_rotation(dst, q)
				if f > 0:
					var prev: Quaternion = a.track_get_key_value(j+1, f-1)
					if q.dot(prev) < 0.: q = -q
					peak = maxf(peak, rad_to_deg(prev.angle_to(q)))
				a.rotation_track_insert_key(j+1, t, q)
		print(clip," duration=",a.length," keys per joint=",frames+1," max step (deg)=",peak)
		lib.add_animation(clip, a)
	lib.set_meta(&"lids",closed_lids())
	var err := ResourceSaver.save(lib, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Baked ",lib.get_animation_list()," into ",OUTPUT," ",error_string(err))
	hero.free()
	scene.free()
	quit(err)

# The original skin has sculpted eyes. Match the ellipses and face curvature
# from GoldWarrior/Source/portrait.py in rest space, without editing that skin.
func eye_point(x: float, y: float, depth: float) -> Vector3:
	var z := 108.*pow(1.-pow(absf(x)/112.,2./.88),.88/2.)+.041*(y-544.)+depth
	return Vector3(x,y,z)*(1.8/788.)

func lid_point(side: float, ring: float, angle: float) -> Vector3:
	return eye_point(side*57.4+21.5*ring*sin(angle),544.+23.6*ring*cos(angle),10.2-5.7*ring*ring)

func lash_point(side: float, t: float, sign_y: float) -> Vector3:
	var y := 539.+6.*t*t+sign_y*(3.7-1.9*t*t)
	return eye_point(side*57.4+23.*t,y,11.4-5.25*t*t)

func closed_lids() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [-1.,1.]:
		st.set_color(Color("ffb575"))
		var prev := 0.
		for r in [.45,.91,1.30]:
			for i in 16:
				var a := TAU*i/16.
				var b := TAU*(i+1)/16.
				var p := lid_point(side,prev,a)
				var q := lid_point(side,r,a)
				var u := lid_point(side,r,b)
				var v := lid_point(side,prev,b)
				for pos in ([p,q,u,p,u,v] if prev>0. else [p,q,u]):
					st.set_normal(Vector3(pos.x*4.,-.04,1.).normalized())
					st.add_vertex(pos)
			prev=r
		st.set_color(Color("4d2519"))
		for i in 8:
			var a := i/4.-1.
			var b := a+.25
			var p := lash_point(side,a,1.)
			var q := lash_point(side,b,1.)
			var u := lash_point(side,b,-1.)
			var v := lash_point(side,a,-1.)
			for pos in [p,q,u,p,u,v]:
				st.set_normal(Vector3(pos.x*4.,-.04,1.).normalized())
				st.add_vertex(pos)
	st.index()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 1.
	mesh.surface_set_material(0,mat)
	return mesh
