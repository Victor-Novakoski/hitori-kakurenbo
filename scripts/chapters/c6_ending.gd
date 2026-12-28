extends Chapter
## 6. O encerramento. Esqueleto: passa direto para a tela de fim.
## Antes de terminar, deixar em game.flags.ending o id do final (vai para
## memory.endings) e em game.end_title o texto da tela.


func play() -> void:
	game.advance_clock_to(100.0)
