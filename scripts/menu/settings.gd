class_name Settings
## As opções de quem joga, em user://settings.cfg. A memória da história
## (Memory) é outro arquivo: apagar um não mexe no outro.

const PATH := "user://settings.cfg"
const SECTION := "options"
const DEFAULTS := {
	"volume": 1.0,
	"loud": 0,  # limite para sons fortes: posição em CEILINGS_DB
	"sensitivity": 1.0,  # multiplica Player.MOUSE_SENSITIVITY
	"invert_y": false,
	"fov": 70.0,
	"brightness": 1.0,
	"fullscreen": false,
	"quality": 2,  # posição em QUALITY
	"text_size": 0,  # posição em TEXT_SCALES
	"less_bob": false,
	"notice_seen": false,  # o aviso da primeira abertura já apareceu
}
## [mínimo, máximo, passo] das que são número.
const RANGES := {
	"volume": [0.0, 1.0, 0.05],
	"loud": [0, 2, 1],
	"sensitivity": [0.2, 3.0, 0.1],
	"fov": [55.0, 90.0, 1.0],
	"brightness": [0.5, 2.0, 0.1],
	"quality": [0, 2, 1],
	"text_size": [0, 2, 1],
}
const CEILINGS_DB: Array[float] = [-3.0, -9.0, -15.0]
const TEXT_SCALES: Array[float] = [1.0, 1.2, 1.4]
## [escala da imagem 3D, sombra de contato, neblina]. A alta é a do jogo como feito.
const QUALITY := [[0.6, false, false], [0.77, false, true], [1.0, true, true]]
## Exposição da imagem com brilho 1, a mesma de tools/build_scenes.gd.
const EXPOSURE := 1.7

## Os testes trocam, para nunca tocar nas opções de quem joga.
static var path := PATH
static var values := DEFAULTS.duplicate()


static func load_all() -> void:
	values = DEFAULTS.duplicate()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	for key: String in DEFAULTS:
		values[key] = _clean(key, file.get_value(SECTION, key, DEFAULTS[key]))


static func put(key: String, value: Variant) -> void:
	values[key] = _clean(key, value)
	var file := ConfigFile.new()
	for each: String in values:
		file.set_value(SECTION, each, values[each])
	file.save(path)


## Põe em uso tudo o que não é do jogador. O campo de visão é de
## Game.apply_settings(); sensibilidade e balanço o Player lê na hora.
static func apply(root: Window) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(values.volume))
	AudioServer.set_bus_mute(0, values.volume <= 0.0)
	_limiter().ceiling_db = CEILINGS_DB[values.loud]
	var is_full := root.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if values.fullscreen != is_full:
		root.mode = Window.MODE_FULLSCREEN if values.fullscreen else Window.MODE_WINDOWED
	root.content_scale_factor = TEXT_SCALES[values.text_size]
	var quality: Array = QUALITY[values.quality]
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if quality[0] == 1.0 else Viewport.SCALING_3D_MODE_FSR
	root.scaling_3d_scale = quality[0]
	var environment := root.find_world_3d().environment
	if environment != null:
		environment.tonemap_exposure = EXPOSURE * values.brightness
		environment.ssao_enabled = quality[1]
		environment.volumetric_fog_enabled = quality[2]


## O teto de todos os sons, no fim do canal principal.
static func _limiter() -> AudioEffectHardLimiter:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectHardLimiter:
			return AudioServer.get_bus_effect(0, i)
	var limiter := AudioEffectHardLimiter.new()
	AudioServer.add_bus_effect(0, limiter)
	return limiter


## Arquivo editado à mão não pode quebrar o jogo: valor estranho vira o padrão.
static func _clean(key: String, value: Variant) -> Variant:
	var default: Variant = DEFAULTS[key]
	if default is bool:
		return value if value is bool else default
	if not (value is float or value is int) or is_nan(value):
		return default
	var limits: Array = RANGES[key]
	if default is int:
		return clampi(int(value), limits[0], limits[1])
	return clampf(value, limits[0], limits[1])
