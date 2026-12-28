class_name Terminal
extends Control
## Tela do computador antigo e das escolhas do ritual.
## As funções com await contam a conversa na ordem em que ela acontece.

signal looked_back
signal left_chair

signal _answered(value: Variant)

const HER_COLOR := "d8b8a8"
const YOUR_COLOR := "8fb8a0"
const OLD_COLOR := "6f7f78"

var can_leave := false
## Hora no canto do fórum: a da história, posta pelo núcleo.
var hour := func() -> String: return ""
## Encurta as esperas da conversa nos testes automáticos.
var haste := 1.0

var _lines: Array[String] = []
var _status := ""
var _forced := ""
var _forced_index := 0
var _background := ColorRect.new()
var _title := Label.new()
var _clock := Label.new()
var _log := RichTextLabel.new()
var _input_line := LineEdit.new()
var _choices := HBoxContainer.new()
var _footer := Label.new()
var _key_sound := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_background)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		box.set("offset_" + side, 190 if side == "left" else -190)
	box.offset_top = 50
	box.offset_bottom = -36
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var header := HBoxContainer.new()
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_title)
	header.add_child(_clock)
	_log.bbcode_enabled = true
	_log.scroll_following = true
	_log.size_flags_vertical = SIZE_EXPAND_FILL
	_log.add_theme_font_size_override("normal_font_size", 21)
	_log.add_theme_constant_override("line_separation", 7)
	_input_line.max_length = 40
	_input_line.text_submitted.connect(_on_text_submitted)
	_input_line.text_changed.connect(func(_t: String) -> void: _click())
	_input_line.gui_input.connect(_on_input_line_key)
	_choices.add_theme_constant_override("separation", 16)
	_footer.modulate = Color(1, 1, 1, 0.4)
	for item: Control in [header, _log, _input_line, _choices, _footer]:
		box.add_child(item)
	add_child(_key_sound)
	_key_sound.stream = Sfx.key_click()
	_key_sound.volume_db = -14.0
	_input_line.visible = false


func _process(_delta: float) -> void:
	if not visible:
		return
	_clock.text = hour.call()
	_footer.text = "[Tab] Olhar para trás" + ("     [Esc] Levantar" if can_leave else "") if _title.visible else ""


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.physical_keycode == KEY_TAB and _title.visible:
		get_viewport().set_input_as_handled()
		looked_back.emit()
	elif event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if can_leave:
			left_chair.emit()
	elif _choices.get_child_count() > 0 and event.physical_keycode - KEY_1 in range(_choices.get_child_count()):
		get_viewport().set_input_as_handled()
		choose(event.physical_keycode - KEY_1)


func open(forum: bool, title := "") -> void:
	visible = true
	can_leave = false
	_background.color = Color(0.015, 0.03, 0.028, 1.0) if forum else Color(0, 0, 0, 0.72)
	_title.text = title
	_title.visible = forum
	_clock.visible = forum
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_lines.clear()
	_refresh()


func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func note(text: String, color := OLD_COLOR) -> void:
	_lines.append("[color=#%s]%s[/color]" % [color, text])
	_refresh()


func her(text: String, wait := 0.7) -> void:
	await pause(0.35)
	_status = "digitando..."
	_refresh()
	await pause(0.5 + text.length() * 0.035)
	_status = ""
	_lines.append("[color=#%s]%s[/color]" % [HER_COLOR, text])
	_click()
	_refresh()
	await pause(wait)


## Começa a digitar, desiste, e não manda nada.
func hesitate(seconds: float) -> void:
	_status = "digitando..."
	_refresh()
	await pause(seconds)
	_status = ""
	_refresh()
	await pause(1.0)


func rewrite_last(text: String) -> void:
	_lines[-1] = "[color=#%s]%s[/color]" % [HER_COLOR, text]
	_refresh()


func ask_text(placeholder := "") -> String:
	_input_line.visible = true
	_input_line.text = ""
	_input_line.placeholder_text = placeholder
	_input_line.grab_focus()
	var answer: String = await _answered
	_input_line.visible = false
	note(_escape(answer), YOUR_COLOR)
	return answer


func ask_choice(options: Array[String]) -> int:
	for i in options.size():
		var button := Button.new()
		button.text = "%d. %s" % [i + 1, options[i]]
		button.focus_mode = FOCUS_NONE
		button.pressed.connect(choose.bind(i))
		_choices.add_child(button)
	var index: int = await _answered
	for button in _choices.get_children():
		button.queue_free()
	note(options[index], YOUR_COLOR)
	return index


## Qualquer tecla escreve a próxima letra de [param target], não a apertada.
func force_text(target: String) -> void:
	_forced = target
	_forced_index = 0
	_input_line.visible = true
	_input_line.text = ""
	_input_line.placeholder_text = ""
	_input_line.grab_focus()
	await _answered
	_forced = ""
	_input_line.visible = false
	note(target, YOUR_COLOR)


func choose(index: int) -> void:
	if _choices.get_child_count() > index:
		_click()
		_answered.emit(index)


## Espera (await) que para junto com a pausa do jogo.
func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds * haste, false).timeout


func _on_text_submitted(text: String) -> void:
	var clean := text.strip_edges()
	if _forced.is_empty() and not clean.is_empty():
		_answered.emit(clean)


func _on_input_line_key(event: InputEvent) -> void:
	if _forced.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	_input_line.accept_event()
	if _forced_index < _forced.length():
		_forced_index += 1
		_input_line.text = _forced.substr(0, _forced_index)
		_input_line.caret_column = _forced_index
		_click()
		if _forced_index == _forced.length():
			await pause(1.4)
			_answered.emit(_forced)


func _click() -> void:
	_key_sound.pitch_scale = randf_range(0.9, 1.15)
	_key_sound.play()


func _refresh() -> void:
	_log.text = "\n".join(_lines) + ("\n[color=#%s]%s[/color]" % [OLD_COLOR, _status] if not _status.is_empty() else "")


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")
