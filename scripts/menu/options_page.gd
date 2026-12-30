class_name OptionsPage
extends MenuPage
## As opções, iguais no menu inicial e na pausa. Cada mudança já vale e já é salva.

signal changed

const LABEL_WIDTH := 300.0
const CONTROL_WIDTH := 250.0
const CHOICES := {
	"loud": ["Normal", "Baixo", "Muito baixo"],
	"quality": ["Baixa", "Média", "Alta"],
	"text_size": ["Normal", "Grande", "Muito grande"],
}

## Controle de cada opção, pelo nome em Settings.
var controls := {}


func _init() -> void:
	super()
	add_theme_constant_override("separation", 2)
	add_title("Opções", 30)
	_add_slider("volume", "Volume geral")
	_add_choice("loud", "Volume máximo dos sustos")
	_add_slider("sensitivity", "Sensibilidade do mouse")
	_add_choice("invert_y", "Inverter o mouse na vertical")
	_add_slider("fov", "Campo de visão")
	_add_slider("brightness", "Brilho")
	_add_choice("fullscreen", "Tela cheia")
	_add_choice("quality", "Qualidade da imagem")
	_add_choice("text_size", "Tamanho do texto")
	_add_choice("less_bob", "Reduzir o balanço da câmera")
	add_gap(8)
	add_item("Voltar", func() -> void: on_back.call())


func _add_row(key: String, text: String, control: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34.0
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = LABEL_WIDTH
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	label.modulate.a = 0.6
	row.add_child(label)
	control.custom_minimum_size.x = CONTROL_WIDTH
	control.size_flags_vertical = SIZE_SHRINK_CENTER
	control.focus_entered.connect(func() -> void: label.modulate.a = 1.0)
	control.focus_exited.connect(func() -> void: label.modulate.a = 0.6)
	row.add_child(control)
	add_child(row)
	controls[key] = control
	return row


func _add_slider(key: String, text: String) -> void:
	var slider := HSlider.new()
	var limits: Array = Settings.RANGES[key]
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = limits[2]
	slider.value = Settings.values[key]
	slider.scrollable = false
	var line := StyleBoxFlat.new()
	line.bg_color = Color(TEXT_COLOR, 0.25)
	line.content_margin_top = 2.0
	line.content_margin_bottom = 2.0
	slider.add_theme_stylebox_override("slider", line)
	for state: String in ["grabber_area", "grabber_area_highlight"]:
		var filled := line.duplicate() as StyleBoxFlat
		filled.bg_color = Color(CHOSEN_COLOR, 0.6 if state == "grabber_area" else 1.0)
		slider.add_theme_stylebox_override(state, filled)
	watch_mouse(slider)
	var number := Label.new()
	number.text = _shown(key)
	number.add_theme_font_size_override("font_size", 19)
	number.add_theme_color_override("font_color", Color(TEXT_COLOR, 0.75))
	slider.value_changed.connect(func(value: float) -> void:
		_put(key, value)
		number.text = _shown(key))
	var row := _add_row(key, text, slider)
	row.add_theme_constant_override("separation", 16)
	row.add_child(number)


## Enter ou clique passa para a seguinte; as setas dos lados vão e voltam.
func _add_choice(key: String, text: String) -> void:
	var button := make_button(_shown(key))
	button.add_theme_font_size_override("font_size", 19)
	var turn := func(step: int) -> void:
		var now: Variant = Settings.values[key]
		_put(key, not now if now is bool else posmod(now + step, CHOICES[key].size()))
		button.text = _shown(key)
	button.pressed.connect(turn.bind(1))
	button.gui_input.connect(func(event: InputEvent) -> void:
		var step := int(event.is_action_pressed("ui_right")) - int(event.is_action_pressed("ui_left"))
		if step != 0:
			button.accept_event()
			turn.call(step))
	_add_row(key, text, button).add_theme_constant_override("separation", 0)


func _put(key: String, value: Variant) -> void:
	Settings.put(key, value)
	changed.emit()


func _shown(key: String) -> String:
	var value: Variant = Settings.values[key]
	if value is bool:
		return "Sim" if value else "Não"
	if CHOICES.has(key):
		return CHOICES[key][value]
	return "%d°" % value if key == "fov" else "%d%%" % roundi(value * 100.0)
