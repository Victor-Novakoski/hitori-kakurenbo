class_name Chapter
extends Node
## Um capítulo ou parte dele (costura, rodada, noite de 2007). Guia e exemplo em
## docs/plano-jogo.md, "Como escrever um capítulo".

var game: Game


## Conta o capítulo do começo ao fim. O capítulo acaba quando ela termina, e
## o que ele deixou rodando (esperas, sinais, pontos) acaba junto.
func play() -> void:
	pass


## O que supor ao começar direto neste capítulo: só o que o anterior decidiria,
## porque as dos capítulos de antes também são somadas.
func fake_flags() -> Dictionary:
	return {}


## Deixa a casa como fica no fim deste capítulo, sem jogá-lo e sem await. Só é
## chamada ao continuar ou começar direto num capítulo seguinte, e lê game.flags.
func settle() -> void:
	pass


## Joga outra parte por dentro desta (await) e a remove no fim.
func run_part(path: String) -> void:
	var part := game.make_part(path)
	await part.play()
	game.drop_part(part)
