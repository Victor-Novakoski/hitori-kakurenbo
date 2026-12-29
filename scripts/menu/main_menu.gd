class_name MainMenu
extends Node3D
## A tela inicial: a casa parada, vista do jardim, e a lista. É a primeira cena;
## com --chapter ou --continue, passa direto para o jogo.

## Título provisório. Só existe aqui: vale para o menu e para a janela.
const TITLE := "Mou ii kai?"
const GAME := "res://scenes/game.tscn"
## Capítulo do encerramento, em Game.CHAPTERS.
const ENDING_CHAPTER := 6
## Uma pista para cada final que falta, sem dizer o que acontece nele.
const ENDING_HINTS := {
	"won": "O sal na boca, e a mesma frase três vezes.",
	"burned": "Quem vence ainda pode voltar por ele. No jardim tem fogo.",
	"swapped_place": "Dentro dele há uma unha. Podia ser a sua.",
	"too_late": "Às cinco horas a noite acaba, com ou sem você.",
	"unplayed": "Seis folhas, a linha desfeita, e o sal guardado.\nEla tem um nome.",
}

## A câmera na casa japonesa, medida do lugar "garden", e quanto ela vira.
const NEW_CAMERA := Vector3(1.0, 1.7, 3.0)
const NEW_TARGET := Vector3(-1.5, 1.7, -4.3)
const NEW_TURN := 0.4

## A linha de comando vale uma vez: voltar do jogo ao menu não a repete.
static var _read_arguments := false

var memory := {}
var screen := MenuScreen.new()

var _starting := false

@onready var _black: ColorRect = $Ui/Black
@onready var _drone: AudioStreamPlayer = $Drone


func _ready() -> void:
	get_tree().auto_accept_quit = true
	get_window().title = TITLE
	Settings.load_all()
	Settings.apply(get_window())
	if not _read_arguments:
		_read_arguments = true
		var options := Game.read_options(OS.get_cmdline_user_args())
		if options.has("chapter") or options.has("resume"):
			_change_scene.call_deferred(options)
			return
	memory = Memory.load_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_light_house()
	_drone.stream = Sfx.drone()
	_drone.volume_db = -30.0
	_drone.play()
	$Ui.add_child(screen)
	$Ui.move_child(screen, _black.get_index())
	screen.settings_changed.connect(Settings.apply.bind(get_window()))
	if Settings.values.notice_seen:
		_home()
	else:
		_notice()
	create_tween().tween_property(_black, "color:a", 0.0, 1.5)


## Troca a casa da cena pela japonesa, com --house=new, e põe a câmera no jardim dela.
## Sai com a casa antiga.
func _use_new_house() -> void:
	var old: ChangingHouse = $House
	var new: ChangingHouse = (load(Game.NEW_HOUSE) as PackedScene).instantiate()
	var index := old.get_index()
	remove_child(old)
	old.free()
	add_child(new)
	move_child(new, index)
	# A lua do céu fica de onde vem a luz.
	var sky: ShaderMaterial = $WorldEnvironment.environment.sky.sky_material
	sky.set_shader_parameter("moon_direction", (new.get_node("Lights/Moon") as Node3D).basis.z)
	var camera: Camera3D = $Camera
	camera.position = new.at("garden", NEW_CAMERA)
	camera.look_at(new.at("garden", NEW_TARGET))
	# Vira para a esquerda: a casa fica do lado livre do texto.
	camera.rotate_y(NEW_TURN)


## A casa segura do começo, um pouco mais escura e sem nada do ritual.
func _light_house() -> void:
	if "--house=new" in OS.get_cmdline_user_args():
		_use_new_house()
	for light: Light3D in $House/Lights.get_children():
		light.light_energy *= 2.4
	$House/Lights/Tv.visible = false
	$House/TvScreen.visible = false
	$House/Knife.visible = false


func _notice() -> void:
	var page := MenuPage.new()
	page.add_title("Antes de começar")
	page.add_text("Use fones de ouvido.")
	page.add_text("Há sustos e sons repentinos. Em Opções dá para baixar o teto dos sons fortes.")
	page.add_text("O jogo salva sozinho no começo de cada capítulo.")
	page.add_gap(14)
	page.add_item("Entendi", func() -> void:
		Settings.put("notice_seen", true)
		_home())
	screen.open(page)


func _home() -> void:
	var page := MenuPage.new()
	page.add_title(TITLE, 60)
	if Game.has_save(memory):
		page.add_item("Continuar", start.bind({"resume": 0}))
	page.add_item("Começar", _start_or_ask.bind("Começar do início?", {"new_game": true}))
	if can_replay_ending(memory):
		page.add_item("Voltar ao encerramento", _start_or_ask.bind("Voltar ao encerramento?", {"resume": ENDING_CHAPTER}))
	if not memory.get("endings", []).is_empty():
		page.add_item("Finais", _endings)
	page.add_item("Opções", screen.open_options.bind(_home))
	page.add_item("Sair", get_tree().quit)
	screen.open(page)


## Os finais já vistos, com a frase que os fechou, e uma pista para os outros.
func _endings() -> void:
	var seen: Array = memory.endings
	var last_words: Dictionary = load("res://scripts/chapters/c6_ending.gd").LAST_WORDS
	var page := MenuPage.new()
	page.on_back = _home
	page.add_title("Finais: %d de %d" % [seen.size(), ENDING_HINTS.size()])
	for id: String in ENDING_HINTS:
		page.add_text(last_words[id] if id in seen else ENDING_HINTS[id], 19, 1.0 if id in seen else 0.5)
		page.add_gap(4)
	page.add_gap(10)
	if can_replay_ending(memory):
		page.add_item("Voltar ao encerramento", _start_or_ask.bind("Voltar ao encerramento?", {"resume": ENDING_CHAPTER}))
	page.add_item("Voltar", _home)
	screen.open(page)


## Depois do primeiro final, enquanto o começo do último capítulo estiver salvo.
static func can_replay_ending(from: Dictionary) -> bool:
	return from.get("finished", false) and from.get("saves", {}).has(str(ENDING_CHAPTER))


## Com uma partida no meio, pergunta antes de perder o lugar dela.
func _start_or_ask(question: String, options: Dictionary) -> void:
	if not Game.has_save(memory):
		start(options)
		return
	var page := MenuPage.new()
	page.on_back = _home
	page.add_title(question)
	page.add_text("Você parou no capítulo %d. Esse ponto se perde." % int(memory.chapter))
	page.add_gap(14)
	page.add_item("Não, voltar", _home)
	page.add_item("Sim", start.bind(options))
	screen.open(page)


## Escurece e abre o jogo como [param options] pede (ver Game.start).
func start(options: Dictionary) -> void:
	if _starting:
		return
	_starting = true
	screen.close()
	var tween := create_tween().set_parallel()
	tween.tween_property(_black, "color:a", 1.0, 0.8)
	tween.tween_property(_drone, "volume_db", -60.0, 0.8)
	await tween.finished
	_change_scene(options)


func _change_scene(options: Dictionary) -> void:
	Game.start = options
	get_tree().change_scene_to_file(GAME)
