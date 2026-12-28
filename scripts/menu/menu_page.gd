class_name MenuPage
extends VBoxContainer
## Uma página de menu: título, textos e itens, de cima para baixo. Serve ao menu
## inicial e à pausa. Setas e Enter ou mouse; o mouse por cima também escolhe.

const TEXT_COLOR := Color(0.85, 0.8, 0.75)
const CHOSEN_COLOR := Color("d8b8a8")

## O que o Esc faz nesta página. Sem nada, o Esc não faz nada.
var on_back: Callable

var _first: Control
var _sound := AudioStreamPlayer.new()


func _init() -> void:
	add_theme_constant_override("separation", 6)
	_sound.stream = Sfx.key_click()
	_sound.volume_db = -14.0
	add_child(_sound)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and on_back.is_valid():
		get_viewport().set_input_as_handled()
		on_back.call()


func add_title(text: String, size := 34) -> void:
	add_text(text, size, 1.0)
	add_gap(14)


func add_text(text: String, size := 20, alpha := 0.75) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(TEXT_COLOR, alpha))
	add_child(label)


func add_gap(height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	add_child(gap)


func add_item(text: String, action: Callable) -> Button:
	var button := make_button(text)
	button.pressed.connect(action)
	add_child(button)
	return button


## Botão só de texto; o escolhido ganha um traço à esquerda.
func make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 24)
	var plain := StyleBoxFlat.new()
	plain.bg_color = Color.TRANSPARENT
	plain.content_margin_left = 16.0
	plain.content_margin_right = 16.0
	plain.content_margin_top = 3.0
	plain.content_margin_bottom = 3.0
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, plain)
	var chosen := plain.duplicate() as StyleBoxFlat
	chosen.border_width_left = 2
	chosen.border_color = CHOSEN_COLOR
	button.add_theme_stylebox_override("focus", chosen)
	button.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.6))
	for state: String in ["font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, CHOSEN_COLOR)
	button.pressed.connect(_sound.play)
	watch_mouse(button)
	return button


## O controle entra na escolha por teclado e também quando o mouse passa.
func watch_mouse(control: Control) -> void:
	control.mouse_entered.connect(control.grab_focus)
	if _first == null:
		_first = control


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
