class_name LaughSounds
## As únicas vozes do jogo: três risadas de criança, uma vez cada. Ninguém comenta, e
## nenhuma toca quando ela acha você.
##
## São gravações, em assets/laughs/: origem, licença e tratamento em assets/laughs/origem.md.


## Crianças rindo juntas, na tela preta de abril de 2007.
static func together() -> AudioStreamWAV:
	return _file("together")


## Uma criança só, do outro lado de uma porta do labirinto. Já vem abafada.
static func behind_door() -> AudioStreamWAV:
	return _file("behind_door")


## Alguém segurando o riso, longe, com quem joga escondido.
static func held() -> AudioStreamWAV:
	return _file("held")


static func _file(name: String) -> AudioStreamWAV:
	return Sfx.recorded("laugh_" + name, 1, "res://assets/laughs/%s_%%d.wav" % name)
