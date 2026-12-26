extends SceneTree
## Offline resampling for the single-handed ground combo. No level, run or save file.
## Set ARM_DIR to an existing output directory, then run this file with --headless -s.
const Hero=preload("res://scripts/knight.gd")
const Base=preload("res://assets/warrior/Combat.res")
const Animator=preload("res://scripts/warrior_skills/single_hand.gd")
const HZ=120
var anim
var hero
var sk:Skeleton3D

func _initialize():
	bake.call_deferred()

func bake():
	var folder=OS.get_environment("ARM_DIR")
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		push_error("Set ARM_DIR to an existing output directory")
		quit(1)
		return
	hero=Hero.new()
	root.add_child(hero)
	hero.outfit({"weapon":{"id":"rust"}})
	sk=hero.avatar.bones
	anim=Animator.new(hero)
	var combo:=AnimationLibrary.new()
	var base=Base.get_animation("Thrust")
	for label in ["ReturnCut","CloseStab","Sundering"]:
		var take=Animation.new()
		take.length=1.
		take.resource_name=label
		take.step=1./HZ
		take.track_set_path(take.add_track(Animation.TYPE_POSITION_3D),base.track_get_path(0))
		for i in range(1,sk.get_bone_count()):
			take.track_set_path(take.add_track(Animation.TYPE_ROTATION_3D),base.track_get_path(i))
		var last={}
		for f in HZ+1:
			var t=float(f)/HZ
			pose(label,t)
			hero.avatar._ground_feet()
			hero.avatar.melee._clear_ground()
			take.position_track_insert_key(0,t,sk.get_bone_pose_position(1))
			for i in range(1,sk.get_bone_count()):
				var q=sk.get_bone_pose_rotation(i)
				if f and q.dot(last[i])<0.:q=-q
				last[i]=q
				take.rotation_track_insert_key(i,t,q)
		combo.add_animation(label,take)
	var path=folder.path_join("GroundCombo.res")
	var err=ResourceSaver.save(combo,path,ResourceSaver.FLAG_COMPRESS)
	print("Ground combo ",combo.get_animation_list()," -> ",path," ",error_string(err))
	hero.free()
	quit(0 if err==OK else 1)

func ph(t,keys):return anim.phase(keys,t)
func bend(t,a,b,c,d):return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))
func pose(label,t):
	match label:
		"ReturnCut":
			# Keep the backswing below the shoulder and guide the back edge across the ribs.
			var phase=ph(t,[[0.,.0],[.16,.221],[.40,.46],[.61,.63],[.72,.674],[.90,.722],[1.,1.]])
			anim.clip("DiagonalR",phase)
			anim.level_cut(.89-.24*t,bend(t,.0,.15,.565,.74))
		"CloseStab":
			# Drive forward, start gathering the weapon towards the crown during recovery.
			anim.clip("Thrust",ph(t,[[0.,.0],[.205,.238],[.32,.315],[.5,.55],[.61,.612],[.72,.64],[1.,1.]]))
			anim.level_cut(.97,bend(t,.025,.25,.63,.88))
			if t>.59:
				anim.clip("Heavy",ph(t,[[.59,.356],[.72,.327],[.87,.253],[1.,.213]]),bend(t,.59,.748,.806,1.))
		"Sundering":
			# Return along the vertical plane with one short check at the top.
			anim.clip("Heavy",ph(t,[[0.,.319],[.125,.248],[.264,.18],[.34,.192],[.422,.265],[.51,.36],[.566,.423],[.69,.606],[1.,1.]]))
