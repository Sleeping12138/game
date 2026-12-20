extends SceneTree
func _initialize():
	print(Engine.get_version_info().string,"  ",OS.get_executable_path()," csharp=",ClassDB.class_exists("CSharpScript"))
	print("method=",RenderingServer.get_current_rendering_method()," driver=",RenderingServer.get_current_rendering_driver_name()," GPU=",RenderingServer.get_video_adapter_name()," platform=",OS.get_name())
	print("gpu_particles_class=",ClassDB.class_exists("GPUParticles3D")," target=",ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")," autoload=",ProjectSettings.get_setting("autoload/ManekiVfx","none"))
	quit()
