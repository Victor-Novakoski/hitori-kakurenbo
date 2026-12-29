## Joga com teclas simuladas e sai com erro se algo falhar. A memória é um
## arquivo temporário, nunca a do jogador.
## Uso: godot --headless --path . --fixed-fps 60 --script tools/play/run.gd -- [o que jogar ...] [--shots=<pasta>] [--measure] [--half=0|1] [--seed=1]
## O que jogar: core, places, rooms, diary, menu, sound, um capítulo (c3_its_turn), um ramo dele (c3_its_turn:achado),
## full (partida inteira, um plano por final, 0 a 4), full:1, continue. Sem nada, joga tudo.
## Com janela e --shots, tira fotos (--disable-vsync --audio-driver Dummy): olhe as
## imagens, o teste não enxerga. O tempo de quadro que vale é o de --measure, uma cópia por vez. Capítulo novo entra em CHAPTERS.
extends SceneTree

const FOLDER := "res://tools/play/"
const CHAPTERS: Array[String] = ["c1_return", "c2_your_turn", "c3_its_turn", "c4_who_writes", "c5_doll_eyes", "c6_ending"]
const FULL := {
	"0": {"choice": 0, "stabs": 1, "outcome": 0, "watch_doll": true, "ending": "won"},
	"1": {"choice": 1, "stabs": 5, "outcome": 2, "lock": false, "look_back": true, "name": "vc não sabe nem eu", "ending": "burned"},
	"2": {"choice": 0, "stabs": 3, "hide": false, "ending": "swapped_place"},
	"3": {"choice": 1, "stabs": 4, "outcome": 1, "ending": "too_late", "way": "relogio"},
	"4": {"choice": 0, "stabs": 2, "outcome": 0, "ending": "unplayed", "gathers": true},
}

## "casa_antiga" continua de um salvamento feito antes da casa japonesa.
const CONTINUE := {"": {}, "casa_antiga": {}}
const OLD_SAVE := FOLDER + "old_house_save.json"


## Erro de script no meio da partida também é falha.
class ErrorCatcher extends Logger:
	var errors: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		# Janela sem foco não prende o mouse: é do ambiente, não do jogo.
		# E o renderizador fictício de --headless reclama de material ao soltar a cena.
		if type != ERROR_TYPE_WARNING and "rendering/dummy" not in file and rationale != "NO GRAB" and code != "NO GRAB":
			errors.append("%s (%s:%d, %s)" % [rationale if not rationale.is_empty() else code, file, line, function])


var _catcher := ErrorCatcher.new()
var _shots := ""
var _measures := false
## Só os ramos pares (0) ou ímpares (1), para dividir em dois processos; -1 joga todos.
var _half := -1
var _failed := 0
## Outro número sorteia outro jogo: serve para caçar falha rara.
var _seed := 1


func _initialize() -> void:
	var wanted: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg == "--measure":
			_measures = true
		elif arg.begins_with("--shots="):
			_shots = arg.trim_prefix("--shots=")
		elif arg.begins_with("--half="):
			_half = int(arg.trim_prefix("--half="))
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		else:
			wanted.append(arg)
	if wanted.is_empty():
		wanted.assign(["core", "places", "rooms", "diary", "menu", "sound"] + CHAPTERS + ["full", "continue"])
	OS.add_logger(_catcher)
	# Sem foco, a janela não recebe o teclado de quem está usando o computador: um [Esc] de
	# verdade já pausou uma partida do robô no meio.
	root.unfocusable = true
	# Só as fotos precisam da casa desenhada: ver shot() em bot.gd.
	root.disable_3d = true
	Memory.path = "%s/hitori_test_%d.json" % [OS.get_temp_dir(), OS.get_process_id()]
	Settings.path = Memory.path.replace(".json", ".cfg")
	_run(wanted)


func _run(wanted: Array[String]) -> void:
	var number := -1
	for entry in wanted:
		var what := entry.get_slice(":", 0)
		var only := entry.get_slice(":", 1) if ":" in entry else ""
		var bot := _load_bot(what) if what not in ["continue", "full"] else null
		if bot == null and what not in ["continue", "full"]:
			_failed += 1
			continue
		var branches: Dictionary = CONTINUE if what == "continue" else FULL if what == "full" else bot.BRANCHES
		if not only.is_empty() and not branches.has(only):
			printerr("ramo que não existe: ", entry)
			_failed += 1
		for branch: String in branches:
			if not only.is_empty() and branch != only:
				continue
			number += 1
			if _half == -1 or number % 2 == _half:
				await _play(what, branch, branches[branch])
	print("TUDO OK" if _failed == 0 else "FALHARAM %d" % _failed)
	quit(mini(_failed, 1))


func _play(what: String, branch: String, plan: Dictionary) -> void:
	var clock := Time.get_ticks_msec()
	seed(_seed)
	_catcher.errors.clear()
	Memory.save_all(plan.get("memory", {}))
	var failures: Array[String] = []
	var number := CHAPTERS.find(what) + 1
	match what:
		"core":
			Game.start = {}
			await _play_chapters([what], branch, plan, failures)
		"full":
			Game.start = {}
			await _play_chapters(CHAPTERS, branch, plan, failures)
			_check_end(failures)
		"continue":
			if branch == "casa_antiga":
				await _continue_old_save(failures)
			else:
				await _play_and_continue(failures)
		_:
			Game.start = {"chapter": number, "flags": plan.get("flags", {})}
			await _play_chapters([what], branch, plan, failures)
	failures.append_array(_catcher.errors)
	print("%s %s:%s  %.1f s" % ["ok   " if failures.is_empty() else "FALHA", what, branch, (Time.get_ticks_msec() - clock) / 1000.0])
	for failure in failures:
		printerr("      ", failure)
	_failed += int(not failures.is_empty())
	DirAccess.remove_absolute(Memory.path)
	if FileAccess.file_exists(Settings.path):
		DirAccess.remove_absolute(Settings.path)


## Abre a cena como Game.start pede e joga [param names] em sequência.
func _play_chapters(names: Array, branch: String, plan: Dictionary, failures: Array[String]) -> void:
	change_scene_to_file("res://scenes/game.tscn")
	await create_timer(0.4).timeout
	var game: Game = current_scene
	game.terminal.haste = 0.35
	# A abertura é do capítulo 1; os outros testes começam com o jogador já solto.
	while names[0] != "c1_return" and game.step in ["antes", "deitado"]:
		await create_timer(0.1).timeout
	var folder := ""
	if not _shots.is_empty():
		folder = "%s/%s_%s" % [_shots, names[0] if names.size() == 1 else "full", branch]
		DirAccess.make_dir_recursive_absolute(folder)
	var shot_count := 0
	for name: String in names:
		var bot := _load_bot(name)
		if bot == null:
			failures.append("o teste %s não carregou" % name)
			return
		bot.tree = self
		bot.game = game
		bot.plan = plan
		bot.shots = folder
		bot.measures = _measures
		bot.shot_count = shot_count
		var number := CHAPTERS.find(name) + 1
		if number > 0:
			await bot.until(func() -> bool: return game.chapter >= number, 5.0, "começar " + name)
		if number > 1 and names.size() == 1 and not folder.is_empty():
			await create_timer(2.0).timeout
			await bot.shot("comeco")
		await bot.play()
		# O teste pode ter trocado de cena: daqui em diante vale o jogo que ele deixou
		# aberto, se deixou algum.
		if not is_instance_valid(bot.game) or not bot.game.is_inside_tree():
			failures.append_array(bot.failures)
			return
		game = bot.game
		if number > 0:
			await bot.until(func() -> bool: return game.chapter > number or game.ended, 30.0, "acabar " + name)
		if game.ended and name == names[-1]:
			await bot.shot("fim")
		shot_count = bot.shot_count
		failures.append_array(bot.failures)
		if not bot.failures.is_empty():
			return


func _check_end(failures: Array[String]) -> void:
	var game: Game = current_scene
	var memory := Memory.load_all()
	if not game.ended or memory.get("unfinished", true) or memory.get("runs", 0) != 1 or Game.has_save(memory):
		failures.append("a partida não acabou direito: %s" % memory)


## Joga até o capítulo 3, fecha, continua do que ficou salvo e vai até o fim.
func _play_and_continue(failures: Array[String]) -> void:
	var plan: Dictionary = FULL["1"]
	Game.start = {}
	await _play_chapters(CHAPTERS.slice(0, 2), "antes", plan, failures)
	var before: Dictionary = (current_scene as Game).flags.duplicate(true)
	Game.start = {"resume": 0}
	await _play_chapters(CHAPTERS.slice(2, 3), "depois", {"outcome": 1}, failures)
	var after: Dictionary = (current_scene as Game).flags
	for flag: String in ["your_name", "doll_name", "stabs", "used_own_nail", "looked_back", "lies", "said_come"]:
		if not is_same(typeof(before[flag]), typeof(after[flag])) or before[flag] != after[flag]:
			failures.append("%s era %s e voltou %s" % [flag, before[flag], after[flag]])
	Game.start = {"resume": 0}
	await _play_chapters(CHAPTERS.slice(3), "fim", plan, failures)
	_check_end(failures)


## Um salvamento da casa antiga abre no capítulo 4 com o que guardou, e chega ao fim.
func _continue_old_save(failures: Array[String]) -> void:
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OLD_SAVE))
	Memory.save_all(old)
	Game.start = {"resume": 0}
	await _play_chapters(CHAPTERS.slice(3, 4), "casa_antiga", FULL["1"], failures)
	var game: Game = current_scene
	var saved: Dictionary = old.saves["4"].flags
	for flag: String in ["your_name", "doll_name", "stabs", "outcome", "hideouts"]:
		if str(game.flags[flag]) != str(Game._as_flag(flag, saved[flag])):
			failures.append("%s era %s e voltou %s" % [flag, saved[flag], game.flags[flag]])
	for spot: String in saved.hideouts:
		if not game.hideouts.has_node(spot) or game.hideout_name(spot).is_empty():
			failures.append("o esconderijo %s sumiu" % spot)
	Game.start = {"resume": 0}
	await _play_chapters(CHAPTERS.slice(4), "casa_antiga_fim", FULL["1"], failures)
	_check_end(failures)


## O teste pronto para jogar, ou null se o arquivo não existe ou tem erro de sintaxe:
## chamar new() nele pararia este script no meio, e o Godot ficaria aberto para sempre.
func _load_bot(name: String) -> RefCounted:
	var script := load(FOLDER + name + ".gd") as GDScript
	if script == null or not script.can_instantiate():
		printerr("FALHA ", name, ": o teste não carrega (erro de sintaxe?)")
		return null
	return script.new()
