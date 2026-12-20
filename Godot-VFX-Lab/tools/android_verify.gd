extends SceneTree
## Executed by the host Godot against a ZIP of the APK's actual assets after export.
## This checks data dependencies and Godot remaps without a device or GPU.
func _initialize():
	verify.call_deferred()

func verify():
	var app = load("res://scenes/VFXPreview.tscn")
	if not app:
		quit(1)
		return
	var viewer = app.instantiate()
	root.add_child(viewer)
	await process_frame
	viewer.free()
	var showcase = load("res://scripts/showcase.gd")
	var samples := 0
	for id in range(1, 11):
		for q in range(3):
			for variant in ([0, 1, 2] if id in [1, 2, 6, 10] else [1]):
				var effect = showcase.new()
				root.add_child(effect)
				effect.setup(id, q, variant)
				effect.sample(showcase.PEAK[id], 1.0 / 30.0)
				effect.free()
				samples += 1
	await process_frame
	print("APK_ASSET_SAMPLES ", samples)
	quit(0 if samples == 54 else 1)
