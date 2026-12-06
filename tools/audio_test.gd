extends SceneTree
func _init() -> void:
	print("DRIVER DE AUDIO: ", AudioServer.get_driver_name() if AudioServer.has_method("get_driver_name") else "?", "  dispositivos: ", AudioServer.get_output_device_list(), "  actual: ", AudioServer.output_device, "  mix: ", AudioServer.get_mix_rate())
	quit()
