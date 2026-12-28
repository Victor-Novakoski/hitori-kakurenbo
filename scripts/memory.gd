class_name Memory
## O que o jogo lembra entre uma partida e outra. Fica só neste computador.

const PATH := "user://memory.json"

static var path := PATH


static func load_all() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func save_all(data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
