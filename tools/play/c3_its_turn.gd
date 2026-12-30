## Plano: hide (se esconde ou é achado), outcome (0 a 2) e watch_doll (olha o
## boneco na sala de visitas). Nas rodadas 2 e 3, style diz como se joga:
## moves (troca de lugar e usa a água), dry (fica no mesmo lugar, sem água), salt
## (cospe nela), early (solta a água cedo) ou open (nunca se esconde). tub fica
## na banheira com água de sobra. blind: procura de armário em armário, sem saber
## onde ela está. peeks_early: olha o armário certo enquanto ela ainda se esconde.
extends "res://tools/play/bot.gd"

const BRANCHES := {
	"ela_passa": {"outcome": 0, "watch_doll": true},
	"ela_fica": {"outcome": 1},
	"ja_estava_dentro": {"outcome": 2, "flags": {"said_come": true}},
	"achado": {"hide": false},
	"r2_escondido": {"flags": {"round": 2, "hideouts": ["GuestWardrobeSpot"]}, "found": false},
	"r2_sem_sal": {"flags": {"round": 2}, "style": "dry", "found": true},
	"r2_sal": {"flags": {"round": 2}, "style": "salt", "found": false},
	"r2_solta_cedo": {"flags": {"round": 2}, "style": "early", "found": true},
	"r2_sai_cedo": {"flags": {"round": 2}, "style": "leaves", "found": true},
	"r2_no_aberto": {"flags": {"round": 2}, "style": "open", "found": true},
	"r2_trocado": {"flags": {"round": 2, "swapped": true}, "blind": true, "found": true},
	"r2_espia_cedo": {"flags": {"round": 2, "swapped": true}, "peeks_early": true, "found": true},
	"r3_escondido": {"flags": {"round": 3, "hideouts": ["GuestWardrobeSpot", "KidsWardrobeSpot"]}, "found": false},
	"r3_banheira": {"flags": {"round": 3, "gulps": 6, "hideouts": ["TubSpot"]}, "style": "tub", "found": false},
	"r3_nao_olha": {"flags": {"round": 3, "gulps": 1}, "looks": false, "found": false},
	"r3_sem_agua": {"flags": {"round": 3, "gulps": 0}, "style": "dry", "found": true},
	"r3_no_aberto": {"flags": {"round": 3}, "style": "open", "found": true},
	"r3_fechado": {"flags": {"round": 3, "gulps": 0, "hideouts": ["GuestWardrobeSpot", "KidsWardrobeSpot"]}, "style": "dry", "found": true},
	"r3_trocado": {"flags": {"round": 3, "swapped": true}, "blind": true, "found": true},
	"r3_trocado_sal": {"flags": {"round": 3, "swapped": true}, "style": "salt", "found": true},
}


## Passos por que esta rodada passou.
var _seen: Array[String] = []
var _started := 0
var glimpses := 0
var photos := 0
## O maior tempo que um vulto ficou à vista nesta rodada, em segundos.
var shown := 0.0
## Vezes em que ela esperou, parada, quem saiu do armário.
var waited := 0
## Armários que o ramo blind ainda não olhou.
var _unseen: Array[Marker3D] = []


func play() -> void:
	_watch_her()
	var laughs := count_plays(LaughSounds.held())
	if plan.get("flags", {}).get("round", 1) == 1:
		await _first_round()
		await _changing_house()
	await _until_round_starts()
	for number in range(maxi(game.flags.round, 2), 4):
		await _hunt_round(number)
	check(laughs[0] == int("susto" in _seen), "o riso preso só vem antes do susto ao lado: %d" % laughs[0])
	for spot in game.hideouts.get_children():
		check(spot.global_position.length() < 20.0, "esconderijo devolvido: " + spot.name)
	check(game._spots.all(func(s: Dictionary) -> bool: return not s.id.begins_with("fresta_") and not s.id.begins_with("linha_")), "sem pontos esquecidos")
	check(not game.find_spot("banheira").is_empty(), "a banheira volta a ser um ponto")
	check(not game.player.is_hidden or not game.must_stay_hidden, "o jogador fica livre no fim")
	if game.player.is_hidden:
		await tap(KEY_E)
		await secs(0.3)
	check(not game.player.is_hidden and game.player.can_walk and game.player.can_look, "anda e olha no fim")
	await check_light("fim das rodadas")
	await route(near("pc"))


## Vigia: fora do armário e dos vultos, ela nunca muda de pose à vista. E fotografa
## o que passa depressa demais para o resto do robô.
func _watch_her() -> void:
	var doll := game.doll
	var last := []
	var passing := 0.0
	while is_instance_valid(doll):
		var pose := [doll._head.rotation, doll._arm_left.rotation, doll.global_position]
		var showing := doll.is_seen()
		if not last.is_empty() and showing and last[3] and not doll.awake and not doll.still:
			check(pose[0].is_equal_approx(last[0]) and pose[1].is_equal_approx(last[1]) and pose[2].is_equal_approx(last[2]), "ela não se mexe à vista")
		last = pose + [showing and not doll.awake and not doll.still]
		if doll.visible and doll.still:
			passing += 1.0 if showing else 0.0
			shown = maxf(shown, passing / 60.0)
			if passing == 14.0 and showing:
				glimpses += 1
				await shot("vulto%d" % glimpses)
		else:
			passing = 0.0
		if doll.awake and showing and game.player.is_hidden and Engine.get_process_frames() % 45 == 0 and photos < 14:
			photos += 1
			await shot("ripas%02d" % photos)
		await game.next_frame()


func _first_round() -> void:
	var hides: bool = plan.get("hide", true)
	if plan.has("outcome"):
		game.memory.outcome = (int(plan.outcome) + 2) % 3
	await until(func() -> bool: return game.step == "esconder", 5.0, "a rodada começou")
	check("se esconder" in game._notes.text, "o objetivo aparece: " + game._notes.text)
	await secs(0.2)
	if plan.get("watch_doll", false):
		await route(game.house.at("hall"))
		await aim(game.doll.global_position)
		await shot("do_outro_lado")
		await secs(0.3)
		game.player.rotation.y += PI
		await secs(1.0)
		check(not game.doll.visible, "o boneco some quando ninguém olha")
	if hides:
		var spot: Marker3D = game.hideouts.get_node("GuestWardrobeSpot")
		await route(spot.get_node("Front").global_position)
		await aim(spot.global_position)
		await tap(KEY_E)
		await secs(0.3)
		check(game.player.is_hidden, "escondeu-se")
	var time := 0.0
	var seen := false
	while game.step != "mudar" and time < 70.0:
		await secs(0.5)
		time += 0.5
		if game.step == "escuro" and hides and time > 26.0 and not seen:
			await tap(KEY_E)
			check(game.player.is_hidden, "não sai do esconderijo antes da hora")
		if game.doll.visible and game.step == "escuro" and not seen:
			seen = true
			await shot("no_escuro")
	check(game.flags.swapped == not hides, "troca de papéis só para quem é achado")
	check(game.flags.outcome == (int(plan.get("outcome", game.flags.outcome)) if hides else -1), "desfecho pedido")
	check(game.flags.hideouts == (["GuestWardrobeSpot"] if hides else []), "esconderijo guardado")
	check(seen == (game.flags.outcome in [0, 1]), "ela passa ou para na frente, menos no desfecho 2")


func _changing_house() -> void:
	if game.player.is_hidden:
		await tap(KEY_E)
		await secs(0.3)
	await secs(0.3)
	if plan.get("hide", true):
		check(game.step == "mudar" and "Ela não me achou" in game._thought.text, "quem sai sabe que passou: " + game._thought.text)
		await secs(5.0)
		check(game.step == "mudar" and game.room_light > 0.0, "a casa espera antes de mudar")
	if game.step == "mudar":
		await route(game.house.at("guest_room"))
	await until(func() -> bool: return game.step == "labirinto", 25.0, "os cômodos trocarem")
	await through_rooms()
	check(game.doll._arm_left.visible == game.flags.swapped, "o braço só fica para quem se escondeu")


# --- Rodadas 2 e 3 ----------------------------------------------------------

func _hunt() -> Hunt:
	for child in game.get_children():
		if child is Hunt and not child.is_queued_for_deletion():
			return child
	return null


## Atravessa o respiro, exista ele ou não: apaga a luminária, se houver.
func _until_round_starts() -> void:
	var time := 0.0
	while _hunt() == null and game.chapter == 3 and time < 60.0:
		await secs(0.5)
		time += 0.5
		if _hunt() != null or game.busy or not game.player.can_walk:
			continue
		if game.player.is_hidden:
			await tap(KEY_E)
		elif not game.find_spot("respiro").is_empty():
			await use("respiro")
	check(_hunt() != null, "a rodada seguinte começou")


## Joga uma rodada reagindo ao passo em que ela está.
func _hunt_round(number: int) -> void:
	if _hunt() == null:
		await _until_round_starts()
	var hunt := _hunt()
	if hunt == null:
		return
	_seen.clear()
	_started = Engine.get_physics_frames()
	var was_swapped: bool = game.flags.swapped
	var salt_before: bool = game.flags.salt_used_on_her
	var saved: Dictionary = Memory.load_all().saves["3"].flags
	check(int(saved.round) == number and saved.swapped == was_swapped, "a rodada %d ficou salva: %s" % [number, saved])
	while is_instance_valid(hunt) and not hunt.is_queued_for_deletion():
		if _seen.is_empty() or _seen[-1] != game.step:
			_seen.append(game.step)
		if _minutes() > 14.0:
			check(false, "a rodada %d não acaba: %s" % [number, _seen])
			return
		await _react(hunt)
		await secs(0.1)
	await secs(0.3)
	print("      vultos: %d, à vista por %.2f s; ela esperou: %d" % [glimpses, shown, waited])
	if not was_swapped and not game.flags.swapped and plan.get("style", "moves") == "moves":
		check(shown >= Round.GLIMPSE_TIME.x * 0.75, "um vulto que dá para ver na rodada %d: %.2f s" % [number, shown])
		check(game.flags.was_there and waited <= 1, "ela esperou fora do armário uma vez: %d" % waited)
	shown = 0.0
	print("      rodada %d: %.1f min, %s" % [number, _minutes(), "trocado" if game.flags.swapped else "escondido"])
	var style: String = plan.get("style", "moves")
	check(_minutes() < 8.0, "a rodada %d durou %.1f min" % [number, _minutes()])
	check(game.flags.swapped or not game.flags.hideouts.is_empty(), "o capítulo 4 sabe onde ele se escondeu")
	check(game.flags.salt_used_on_her == (salt_before or (style == "salt" and ("na_porta" in _seen or "encontro" in _seen))), "o uso do sal fica guardado")
	if plan.has("found") and number == plan.flags.round:
		check(game.flags.swapped == plan.found, "trocou de papel: %s" % game.flags.swapped)
	check(("contar" in _seen) == game.flags.swapped, "só quem trocou conta e procura")
	if number == 3:
		check(("susto" in _seen) == not game.flags.swapped and _seen.count("susto") <= 1, "o susto do armário, uma vez")
		check(("encontro" in _seen) == game.flags.swapped, "o encontro invertido")
	if was_swapped:
		check("na_porta" not in _seen and "achado" not in _seen, "quem procura não é procurado")
	check(not game.house.changed, "a casa voltou")


func _minutes() -> float:
	return (Engine.get_physics_frames() - _started) / 3600.0


func _react(hunt: Hunt) -> void:
	match game.step:
		"copo":
			if not game.find_spot("copo").is_empty() and game.room_light > 0.0:
				check("copo" in game._notes.text, "o objetivo do copo aparece")
				await secs(0.5)
				await route(_stand_near(hunt.table))
				await aim(hunt.table)
				await shot("copo")
				await use("copo")
				await secs(0.6)
				await shot("copo_na_mao")
		"porta":
			if game.doll.visible:
				var before := hunt.radar.wanted_level()
				await aim(game.doll.global_position + Vector3.UP * 0.8)
				await secs(1.0)
				await shot("na_porta_da_sala")
				check(hunt.radar.level > 0.4, "perto dele a TV pulsa")
				game.player.rotation.y += PI
				await secs(4.0)
				check(not game.doll.visible and hunt.radar.wanted_level() < before, "longe dele a TV sossega")
		"contando", "longe", "ultima_espera":
			await _choose_place(hunt)
		"vindo":
			if plan.get("style", "") == "leaves" and game.player.is_hidden:
				await _leave_while_she_comes()
		"na_porta":
			await _at_the_door(hunt)
		"achado":
			if game.doll.visible and _seen.count("foto_achado") == 0:
				_seen.append("foto_achado")
				await secs(1.0)
				await shot("achado")
		"ao_lado":
			await _beside()
		"contar":
			if game.player.is_hidden:
				await tap(KEY_E)
				await secs(0.2)
			elif not game.find_spot("contar").is_empty():
				await use("contar")
		"olhos_fechados":
			await tap(KEY_E)
		"se_escondendo", "atras":
			if plan.get("peeks_early", false) and _seen.count("espiou_" + game.step) == 0:
				_seen.append("espiou_" + game.step)
				await _peek_early()
		"procurando", "ultimo_lugar":
			await _seek()
		"encontro":
			await secs(1.2)
			await shot("encontro")
			if plan.get("style", "") == "salt" and hunt.water.gulps > 0:
				await _spit(hunt)
			await secs(9.0)


func _choose_place(hunt: Hunt) -> void:
	var style: String = plan.get("style", "moves")
	# Quem já cuspiu uma vez passa a trocar de lugar.
	if style == "salt" and game.flags.salt_used_on_her:
		style = "moves"
	if style == "open" or not game.can_hide:
		return
	if game.player.is_hidden and (style != "moves" or game.hideout != hunt.haunt or game.must_stay_hidden):
		return
	var places := hunt.open_places().filter(func(s: Marker3D) -> bool: return s != hunt.haunt and s.name != "TubSpot")
	# Fechado com linha não abre: aí ele escolhe outro, como qualquer pessoa.
	if style != "moves" and hunt.haunt in hunt.open_places():
		places = [hunt.haunt]
	if places.is_empty():
		return
	if game.player.is_hidden:
		await tap(KEY_E)
		await secs(0.2)
		await _meet_outside(hunt)
	var here := game.player.global_position
	places.sort_custom(func(a: Marker3D, b: Marker3D) -> bool: return a.global_position.distance_to(here) < b.global_position.distance_to(here))
	var spot: Marker3D = places[0]
	# Diante da banheira ela para longe do braço de quem joga.
	await route(near("banheira") if spot.name == "TubSpot" else hunt.front_of(spot))
	await aim(spot.global_position)
	await tap(KEY_E)
	await secs(0.2)
	check(game.player.is_hidden, "escondeu-se em " + spot.name)


## Com ela a caminho, o primeiro [E] só avisa. O segundo sai, e ela o acha.
func _leave_while_she_comes() -> void:
	check(not game.leave_warning.is_empty(), "o aviso espera quem quer sair")
	await tap(KEY_E)
	check(game.player.is_hidden and "Ela está vindo" in game._thought.text, "o primeiro [E] avisa")
	await secs(0.5)
	await tap(KEY_E)
	check(not game.player.is_hidden, "o segundo [E] sai")


## Quem sai e a encontra ali olha um instante, desvia o olhar, e ela não está mais.
func _meet_outside(hunt: Hunt) -> void:
	if not hunt.is_there:
		return
	waited += 1
	# De cara para a parede, ela está de lado: vira-se para sair e ela está ali.
	if not game.doll.is_seen():
		await aim(game.doll.global_position + Vector3.UP * 0.8)
	check(game.doll.is_seen() and hunt.is_in_beam(game.doll.global_position + Vector3.UP), "quem sai a vê, na luz da lanterna")
	check(hunt.radar.quiet == 1.0, "a TV se cala com ela ali")
	await secs(0.3)
	await shot("ela_esta_la")
	await secs(0.5)
	check(game.doll.visible, "ela fica enquanto se olha")
	game.player.rotation.y += PI
	await secs(0.5)
	check(not game.doll.visible, "ela some quando se desvia o olhar")
	await until(func() -> bool: return not hunt.is_there, 5.0, "a rodada seguir")


func _at_the_door(hunt: Hunt) -> void:
	var style: String = plan.get("style", "moves")
	if style == "dry" or hunt.water.gulps == 0:
		await secs(1.0)
		return
	if style == "salt" and not game.flags.salt_used_on_her:
		await until(func() -> bool: return game.doll.visible, 6.0, "ela parou na frente")
		await secs(0.4)
		await shot("ripas")
		await _spit(hunt)
		await until(func() -> bool: return game.step != "na_porta", 12.0, "ela foi embora")
		return
	# Antes da água: com ela na boca, [E] cospe.
	await tap(KEY_E)
	check(game.player.is_hidden, "não sai com ela na porta")
	var before := hunt.water.gulps
	key(KEY_Q, true)
	await secs(0.3)
	check(hunt.water.in_mouth and hunt.water.gulps == before - 1, "a água está na boca")
	if style == "early":
		await secs(1.0)
		key(KEY_Q, false)
		await until(func() -> bool: return game.step != "na_porta", 12.0, "soltar cedo gasta")
		check(game.step == "achado", "soltou cedo e foi achado")
		return
	await secs(3.0)
	await shot("agua_na_boca")
	await until(func() -> bool: return game.step != "na_porta", 14.0, "ela passou direto")
	key(KEY_Q, false)
	check(game.step != "achado", "com a água na boca, ela passa direto")


func _spit(hunt: Hunt) -> void:
	key(KEY_Q, true)
	await secs(1.0)
	check(hunt.water.can_spit(), "dá para cuspir nela")
	await tap(KEY_E)
	key(KEY_Q, false)
	check(game.flags.salt_used_on_her, "cuspiu nela")


func _beside() -> void:
	check(game.doll.visible and not game.doll.is_seen(), "ele aparece fora da vista")
	check(_hunt().radar.level < 0.05, "a TV diz que não há ninguém")
	await secs(1.0)
	await shot("silencio")
	if plan.get("looks", true):
		var offset := game.doll.global_position - game.player.global_position
		var target := atan2(-offset.x, -offset.z)
		for i in 60:
			if game.step != "ao_lado":
				break
			game.player.look(Vector2(-signf(angle_difference(game.player.rotation.y, target)) * 0.04, 0.0))
			await secs(0.03)
	await until(func() -> bool: return game.step == "susto", 20.0, "o susto veio")
	_seen.append("susto")
	await secs(0.25)
	await shot("susto")


func _seek() -> void:
	var search: Search
	for child in game.get_children():
		if child is Search:
			search = child
	if search == null:
		return
	var place := search.place
	check(place.global_position.length() < 20.0, "ela se esconde onde dá para chegar: %s" % place.name)
	if plan.get("blind", false):
		if _unseen.is_empty():
			_unseen = search._wardrobes()
			_unseen.shuffle()
		place = _unseen.pop_back()
	if not await route(place.get_node("Front").global_position):
		return
	if (search.place != place and not plan.get("blind", false)) or game.step not in ["procurando", "ultimo_lugar"]:
		return
	await shot("procura")
	await aim(place.global_position)
	await tap(KEY_E)
	await secs(0.5)
	await shot("fresta")
	await secs(1.0)


## Olha no armário para onde ela está indo, antes de a procura começar. Não pode prender.
func _peek_early() -> void:
	var search: Search
	for child in game.get_children():
		if child is Search:
			search = child
	var place := search.place
	game.player.place_at(place.get_node("Front").global_position, 0.0)
	await secs(0.1)
	await aim(place.global_position)
	await tap(KEY_E)
	await secs(0.3)
	check(game.busy, "espiou cedo em " + place.name)
	await secs(4.0)
	check(not game.busy and game.player.can_walk, "a fresta devolve quem espiou cedo")
