extends Chapter
## A costura, chamada pelo capítulo 2 quando o jogador usa a mesa com os três itens.
## Ponto de encaixe: hoje é texto na tela. Quem termina esta parte só precisa
## deixar em game.flags: used_own_nail e doll_name (diferente de your_name), e
## devolver o jogador livre (end_scene).


func play() -> void:
	var terminal := game.terminal
	game.begin_scene()
	terminal.open(false)
	terminal.note("Você enche o boneco de arroz. Ele fica pesado como um bicho dormindo.", "cccccc")
	await terminal.pause(2.5)
	terminal.note("Falta a unha. É ela que liga vocês dois.", "cccccc")
	await terminal.pause(2.0)
	terminal.note("Na caixa de costura há um lenço dobrado. Dentro, uma unha pequena, antiga.", "cccccc")
	await terminal.pause(1.5)
	game.flags.used_own_nail = await terminal.ask_choice(["Cortar a sua", "Usar a do lenço"]) == 0
	terminal.note("Dói mais do que devia." if game.flags.used_own_nail else "Mais fácil assim. Foi mais fácil da outra vez também.", "cccccc")
	await terminal.pause(2.5)
	terminal.note("Ele precisa de um nome. Não pode ser o seu.", "cccccc")
	var doll_name := await terminal.ask_text("nome do boneco")
	while doll_name.to_lower() == game.flags.your_name.to_lower():
		terminal.note("Não pode ser o seu.", "cccccc")
		doll_name = await terminal.ask_text("nome do boneco")
	game.flags.doll_name = doll_name
	terminal.note("Você fecha o último ponto. O fio era do tamanho exato.", "cccccc")
	await terminal.pause(2.8)
	terminal.close()
	game.end_scene()
