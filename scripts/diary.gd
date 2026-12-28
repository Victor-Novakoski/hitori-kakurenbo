class_name Diary
extends Node
## Diário dela, páginas arrancadas e desenhos. Vive a partida inteira.
## Ponto de encaixe: o núcleo e o capítulo 3 já chamam as funções daqui, que por
## enquanto não fazem nada.
## Página achada: game.flags.pages.append(id). A flag é salva a cada capítulo.

const TOTAL := 6

var game: Game


## Chamada no começo de cada capítulo, inclusive ao continuar ou começar direto
## nele. Põe na casa o que dá para achar em [param _chapter], fora o que já está em
## game.flags.pages. Os pontos criados aqui continuam até serem removidos aqui.
func prepare(_chapter: int) -> void:
	pass


## Respiro (await) na sala da TV depois da rodada 1 ou 2, com uma página ou desenho.
func rest(_after_round: int) -> void:
	pass


## Quantas páginas e desenhos já foram achados, de TOTAL.
func found() -> int:
	return game.flags.pages.size()
