extends SceneTree
## Comprueba que cada línea de diálogo tiene su voz (y cuánto dura).
func _init() -> void:
	await process_frame
	var sfx = root.get_node("Sfx")
	for l in ["TTE. MARCANO: Aguantaron los motores. Estamos en la Base Aérea El Libertador, en Maracay.",
			"RIVAS (radio): Maracay está tomada desde ayer. Consigan combustible y salgan rápido.",
			"JOLUIN: ¡Le di!", "Caracas. Una noche cualquiera."]:
		print("VOZ %.2f s  %s" % [sfx.voz(l), l.left(50)])
	print("trozos de zombi: ", sfx.trozos_zombi.size(), "  gruñido1 real: ", not (sfx.streams["gruñido1"] is AudioStreamWAV))
	quit()
