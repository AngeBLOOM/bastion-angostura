extends SceneTree
func _init() -> void:
	for f in DirAccess.get_files_at("res://assets/sonidos"):
		if f.ends_with(".import"):
			continue
		var s: AudioStream = load("res://assets/sonidos/" + f)
		print("DUR %-20s %.2f s" % [f, s.get_length()])
	quit()
