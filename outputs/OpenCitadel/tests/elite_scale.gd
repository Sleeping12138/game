extends SceneTree
## Exercise live enemy rigs without loading a save or requiring a GPU.
const Stats=preload("res://data/enemies.gd")
const Cave=preload("res://scripts/combat/abyss_actor.gd")
const Ember=preload("res://scripts/combat/ember/actor.gd")
const Furnace=preload("res://scripts/combat/ember/roster.gd")
const Court=preload("res://scripts/combat/crimson/actor.gd")
const Rites=preload("res://scripts/combat/crimson/rites.gd")
var errors:=0
var checked:=0

func _initialize():
	verify.call_deferred()

func check(ok:bool,message:String):
	if not ok:
		errors+=1
		printerr("FAIL ",message)

func inspect_unit(n:int,key:String):
	var row:=Stats.stats(key)
	var factor:=Stats.visual_scale(key)
	if row.rank!=1:
		check(factor==1.,key+" non-elite")
		return
	checked+=1
	check(factor>1.,key+" should be enlarged")
	var holder:=Node3D.new()
	root.add_child(holder)
	var e:={"kind":key,"rank":1,"lift":.2,"hp":75.,"max_hp":100.,"face":Vector3.BACK,
		"flash":0.,"wind":0.,"phase":1,"clock":.5,"stun":0.,"down":0.,"mode":"idle",
		"stagger_pose":0.,"action_code":0,"false_time":0.,"black":Vector3.LEFT*1.6,"white":Vector3.RIGHT*1.6}
	var model:Node3D
	var bar:MeshInstance3D
	match n:
		2:
			var a:=Cave.new()
			holder.add_child(a)
			a.start(row.id,1,row,Vector3(7.,3.,-2.),Vector3.BACK)
			a.lift=e.lift
			a.visible_pose("idle",.25,null)
			a.mount_strip(holder)
			a.update_strip(e)
			model=a.model
			bar=a.bar
			if row.id==19:
				a.mode="action"
				a.a={"k":1}
			var parts:=[]
			a.hit_parts(parts)
			var body:Dictionary=parts.back()
			check(body.shape.r==row.r and body.shape.h==row.h,key+" body dimensions")
			if row.id in [19,21]:
				var bone_name:="heart" if row.id==21 else "hips"
				var y:float=(a.pin(bone_name).y-a.global_position.y)/factor
				var want:float=maxf(0.,e.lift+y-row.h*.52) if row.id==21 else e.lift+maxf(0.,e.lift+y-1.65)
				check(is_equal_approx(body.lift,want),key+" unscaled lift")
			if row.id==17:
				a.a={"needle":a.p+Vector3.BACK*2.5}
				a.visible_pose("embedded",.5,null)
				check(a.pin("needle_tip").distance_to(a.a.needle+Vector3.UP*.064)<.01,key+" tail strike anchor")
			if row.id==21:
				var target:=Transform3D(Basis.IDENTITY,a.p+Vector3.LEFT*3.)
				a.mode="action"
				a.a={"mirrors":[target]}
				a.visible_pose("idle",.3,null)
				var panel:Node3D=a.mirrors[0]
				check(panel.visible and panel.global_position.is_equal_approx(target.origin),key+" detached mirror path")
				check(is_equal_approx(panel.global_basis.get_scale().x,factor),key+" detached mirror scale")
		3:
			var a:=Ember.new()
			holder.add_child(a)
			a.mount(e,row)
			e["inherit"]=true
			a.present(e,Vector3.ZERO)
			model=a.model
			bar=a.strip
			if row.id==18:
				check(bar.material_override.get_shader_parameter("rear_extent")>0.,key+" tail clearance")
			if a.twin_gear:
				check(a.twin_gear.visible and not a.right_hand.visible,key+" weapon handoff")
				check(is_equal_approx(a.twin_gear.global_basis.get_scale().x,factor),key+" inherited weapon size")
		4:
			var a:=Court.new()
			holder.add_child(a)
			a.setup(key,row.h,row.r,true)
			a.pose(e.face,e.clock,e.lift,0.,0.,0.,0.,e,{})
			model=a.figure
			bar=a.bar
			if row.id==18:
				for side in ["black","white"]:
					var bone:=a.rig.find_bone(side+"body")
					var point:Vector3=a.rig.global_transform*a.rig.get_bone_global_pose(bone).origin
					check(Vector2(point.x,point.z).distance_to(Vector2(e[side].x,e[side].z))<.001,key+" "+side)
			if row.id==17:
				var fx:=Rites.new()
				holder.add_child(fx)
				fx._figure("gown",17,Vector3.ZERO,e.face,"idle",.12,1,1.)
				check(is_equal_approx(fx.live.gown.node.scale.x,factor),key+" decoy")
			check(model.scale.is_equal_approx(Vector3.ONE*factor),key+" pose scale")
			e.stagger_pose=.31
			e.fall_pose="kneel"
			a.pose(e.face,e.clock,e.lift,0.,0.,0.,0.,e,{})
			check(is_equal_approx(a.figure.scale.y,.58*factor),key+" stagger")
			a.fall(.5)
	check(model.scale.is_equal_approx(Vector3.ONE*factor),key+" mesh scale")
	check(bar.position.y>row.h*factor and bar.scale==Vector3.ONE,key+" overhead bar")
	holder.free()

func verify():
	for key in Stats.TYPES:
		check(Stats.visual_scale(key)==[1.,1.7,2.][Stats.TYPES[key].rank],key+" forest size")
	for id in Stats.AbyssRoster.IDS:inspect_unit(2,"abyss_%02d"%id)
	for id in Furnace.ROWS:inspect_unit(3,Furnace.slug(id))
	for key in Stats.Crimson:inspect_unit(4,key)
	check(checked==20,"missing an elite rig")
	print("elite_scale rigs=",checked," errors=",errors)
	quit(int(errors>0))
