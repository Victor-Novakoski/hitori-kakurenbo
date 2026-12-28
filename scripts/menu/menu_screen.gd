class_name MenuScreen
extends Control
## O fundo e a coluna onde as páginas aparecem, uma de cada vez. Continua
## funcionando com o jogo pausado.

## Mudou alguma opção.
signal settings_changed

const SHADE := Color(0.012, 0.011, 0.014)

var page: MenuPage

var _column := ScrollContainer.new()
var _footer := Label.new()
var _cover := ColorRect.new()
var _dim := 0.0


## [param dim] escurece a tela toda, além da sombra atrás do texto.
func _init(dim := 0.0) -> void:
	process_mode = PROCESS_MODE_ALWAYS
	set_dim(dim)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(SHADE, 0.94))
	gradient.set_color(1, Color(SHADE, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var shade := TextureRect.new()
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	for item: Control in [_cover, shade, _column, _footer]:
		add_child(item)
	_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.anchor_right = 0.75
	_column.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_column.offset_left = 80.0
	_column.offset_right = -40.0
	_column.offset_top = 56.0
	_column.offset_bottom = -56.0
	_column.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.follow_focus = true
	_footer.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_footer.offset_left = 96.0
	_footer.offset_top = -46.0
	_footer.modulate = Color(1, 1, 1, 0.4)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func set_dim(dim: float) -> void:
	_dim = dim
	_cover.color = Color(SHADE, dim)


## Troca a página à vista.
func open(next: MenuPage) -> void:
	close()
	page = next
	# As opções vão até o meio da tela, onde a sombra da esquerda já acabou.
	_cover.color.a = maxf(_dim, 0.6 if page is OptionsPage else 0.0)
	page.custom_minimum_size.x = 660.0
	page.size_flags_vertical = SIZE_EXPAND | SIZE_SHRINK_CENTER
	_column.add_child(page)
	_footer.text = "[Setas] Escolher     [Enter] Confirmar" + ("     [Esc] Voltar" if page.on_back.is_valid() else "")
	page.focus_first()


func close() -> void:
	if page != null:
		page.visible = false
		page.set_process_input(false)
		page.queue_free()
		page = null


func open_options(back: Callable) -> void:
	var options := OptionsPage.new()
	options.on_back = back
	options.changed.connect(settings_changed.emit)
	open(options)
