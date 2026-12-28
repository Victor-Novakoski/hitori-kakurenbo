class_name PauseMenu
extends CanvasLayer
## A pausa, com Esc. A árvore inteira para: relógio, esperas, sons. A folha do
## diário também pausa e fecha com Esc; aberta, ela pega a tecla antes, e o jogo
## parado por ela não chega a pedir esta pausa.

var game: Game

var _screen := MenuScreen.new()
var _mouse_before := Input.MOUSE_MODE_CAPTURED
var _focus_before: Control
var _hidden_texts: Array[Control] = []


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	layer = 10
	visible = false
	add_child(_screen)
	_screen.settings_changed.connect(game.apply_settings)


## Só o computador engole o Esc sem deixar passar: enquanto não dá para levantar
## da cadeira, a tecla pausa. Nas outras horas quem chama open() é o Game.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and game.terminal.visible and not game.terminal.can_leave and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open()


func open() -> void:
	get_tree().paused = true
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_focus_before = get_viewport().gui_get_focus_owner()
	# Os textos do jogo ficariam por trás das opções; os do computador, só apagados.
	for item in game.ui.get_children():
		if (item is Label or item is RichTextLabel) and item.visible:
			item.visible = false
			_hidden_texts.append(item)
	_screen.set_dim(0.93 if game.terminal.visible else 0.5)
	visible = true
	_home()


func close() -> void:
	_screen.close()
	visible = false
	for item in _hidden_texts:
		item.visible = true
	_hidden_texts.clear()
	Input.mouse_mode = _mouse_before
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()
	get_tree().paused = false


func _home() -> void:
	var page := MenuPage.new()
	page.on_back = close
	page.add_title("Pausa")
	page.add_item("Continuar", close)
	page.add_item("Opções", _screen.open_options.bind(_home))
	page.add_item("Sair para o menu", game.leave_to_menu)
	_screen.open(page)
