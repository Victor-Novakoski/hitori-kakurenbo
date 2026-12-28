class_name DiaryReader
extends Control
## A folha na mão de quem joga, na tela inteira. O jogo fica pausado enquanto se
## lê: ninguém é achado por ter parado para ler, e o relógio não anda.

const SHADE := Color(0.012, 0.011, 0.014, 0.88)

var _sheets: Array[Texture2D] = []
var _last := ""
var _index := 0
var _ready_for_key := false

var _sheet := TextureRect.new()
var _hint := Label.new()
var _sound := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = SHADE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sheet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet.offset_top = 14.0
	_sheet.offset_bottom = -46.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	add_child(_hint)
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_hint.offset_top = -38.0
	_sound.volume_db = -10.0
	add_child(_sound)


## Mostra as folhas, uma de cada vez (await até sair da última). [param last] é o
## que a tecla faz nela.
func read(sheets: Array[Texture2D], last: String) -> void:
	_sheets = sheets
	_last = last
	get_tree().paused = true
	_show(0)
	await tree_exited


func _unhandled_input(event: InputEvent) -> void:
	var closes := event.is_action_pressed("ui_cancel")
	if not closes and not event.is_action_pressed("interact"):
		return
	get_viewport().set_input_as_handled()
	# O mesmo [E] que abriu não pode fechar.
	if not _ready_for_key:
		return
	if closes or _index == _sheets.size() - 1:
		get_tree().paused = false
		queue_free()
	else:
		_show(_index + 1)


func _show(index: int) -> void:
	_index = index
	_ready_for_key = false
	_sheet.texture = _sheets[index]
	_sound.stream = DiarySound.paper()
	_sound.play()
	_hint.text = "[E] " + _last if index == _sheets.size() - 1 else "[E] Virar     [Esc] Fechar"
	_sheet.pivot_offset = get_viewport_rect().size * Vector2(0.5, 1.2)
	_sheet.rotation = -0.06
	_sheet.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Nunca fica reta de todo: quem segura é uma mão.
	tween.tween_property(_sheet, "rotation", randf_range(-0.012, 0.012), 0.4)
	tween.tween_property(_sheet, "modulate:a", 1.0, 0.25)
	await tween.finished
	_ready_for_key = true
