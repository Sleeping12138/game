extends SceneTree
const Show=preload("res://scripts/showcase.gd")
const Rig=preload("res://scripts/rig.gd")

func _initialize(): check.call_deferred()

func _process(delta:float)->bool:
	if not DisplayServer.window_can_draw() and DisplayServer.get_name()!="headless":
		RenderingServer.force_draw(false,delta)
	return false

func check():
	var camera:=Rig.new()
	root.add_child(camera)
	camera.reset()
	await process_frame
	var baseline:=get_node_count()
	print("BASELINE ",baseline)
	for pass_id in 2:
		var count:=0
		for id in range(1,11):
			for q in 3:
				var tests:=[0,1,2] if id in [1,2,6,10] else [1]
				for v in tests:
					var subject:=Show.new()
					root.add_child(subject)
					subject.setup(id,q,v)
					for cycle in 2:
						subject.restart()
						for frame in [0.,.22,.28,Show.PEAK[id],Show.LENGTH[id]]:
							subject.sample(frame,1./30.,true)
							await process_frame
						if (subject.fx and subject.fx.visible) or (subject.native and subject.native.visible):
							push_error("Visible emitter after release %d %d %d"%[id,q,v])
							quit(2)
							return
						if subject.continuous:
							var period:float=Show.LENGTH[id]
							for edge in [-.017,.017]:
								subject.sample(40.*period+edge,.034,false)
								await process_frame
								if (subject.fx and not subject.fx.visible) or (subject.native and not subject.native.visible):
									push_error("Missing loop %d %d %d"%[id,q,v])
									quit(2)
									return
					subject.free()
					count+=1
		for i in 8: await process_frame
		var orphans:=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		print("PASS ",pass_id+1," CONFIGS ",count," REMAINING ",get_node_count()," ORPHANS ",orphans," STATIC_MIB ",snappedf(OS.get_static_memory_usage()/1048576.,.1))
		if get_node_count()!=baseline or orphans>0 or count!=54:
			quit(1)
			return
	print("REPLAY_OK")
	quit()
