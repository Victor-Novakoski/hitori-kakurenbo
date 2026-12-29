class_name Radar
extends Node
## A TV como radar. Longe, o chiado é liso; conforme ela chega perto do jogador,
## ele engrossa e pulsa cada vez mais depressa, e a luz da tela pulsa junto. Nada
## na tela explica: quem ouve aprende.

## A partir daqui a TV não sente nada.
const RANGE := 12.0
## Colada no jogador.
const TOUCH := 1.6
const CALM_VOLUME := -19.0
const LOUD_VOLUME := -10.0
## Quanto a distância pode somar ao volume. Sem este teto, ao lado da TV o chiado
## chegava ao máximo e nem pulsava mais: só se ouvia barulho.
const NEAR_GAIN := 4.0

var game: Game
## Onde ela está.
var source := Vector3.INF
## 0 (longe) a 1 (aqui).
var level := 0.0
## De 0 a 1: cala a TV sem desligar a tela.
var quiet := 0.0

var _phase := 0.0

@onready var _sound: AudioStreamPlayer3D = game.tv_sound
@onready var _light: OmniLight3D = game.house.get_node("Lights/Tv")
@onready var _screen: ShaderMaterial = game.house.get_node("TvScreen").material_override
@onready var _unit_size := _sound.unit_size
@onready var _ceiling := _sound.max_db


func _ready() -> void:
	# Do outro lado da casa também se ouve.
	_sound.unit_size = 15.0
	if not _sound.playing:
		_sound.play()


func _exit_tree() -> void:
	_screen.set_shader_parameter("unrest", 0.0)
	if is_instance_valid(_sound):
		_sound.unit_size = _unit_size
		_sound.max_db = _ceiling
		_sound.pitch_scale = 1.0
		_sound.volume_db = -12.0


## O que a TV mostraria com ela em [member source].
func wanted_level() -> float:
	if not source.is_finite():
		return 0.0
	var offset := source - game.player.global_position
	offset.y = 0.0
	return clampf(1.0 - (offset.length() - TOUCH) / (RANGE - TOUCH), 0.0, 1.0)


func _process(delta: float) -> void:
	level = move_toward(level, wanted_level(), delta * 0.55)
	_phase = fmod(_phase + delta * TAU * lerpf(0.25, 5.0, level * level), TAU)
	var gap := pow(0.5 + 0.5 * sin(_phase), 2.0) * level
	_sound.volume_db = lerpf(CALM_VOLUME, LOUD_VOLUME, level) - 20.0 * gap - 60.0 * quiet
	_sound.max_db = maxf(_sound.volume_db + NEAR_GAIN, -24.0)
	_sound.pitch_scale = lerpf(1.0, 0.5, level)
	_screen.set_shader_parameter("unrest", level)
	# O núcleo já escreveu a luz deste quadro; aqui ela só pulsa.
	_light.light_energy *= lerpf(1.4, 2.6, level) * (1.0 - 0.85 * gap)
