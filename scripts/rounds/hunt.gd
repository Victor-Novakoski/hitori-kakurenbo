class_name Hunt
extends Round
## O que as rodadas 2 e 3 têm em comum: ela anda pela casa sem ser vista, a TV
## diz a que distância (Radar) e o copo segura uma visita (SaltWater). Ela não
## persegue: vai aonde encontrou o jogador da última vez. Quem ouve troca de lugar
## enquanto ela está longe; quem fica paga com um gole, ou é achado.

## O que cada visita tem de próprio.
enum Visit {
	OLD_PLACE,  # vai direto aonde você estava
	YOUR_PLACE,  # dessa vez ela sabe
	TURNS_BACK,  # chega perto, volta, e aí vem
	LINGERS,  # para no meio do caminho, perto de você, e espera
}

const WORDS := "mou ii kai?\n[font_size=22]já posso ir?[/font_size]"
const PACE := 0.62
## O mais depressa que ela anda, em m/s. O caminho pode ser comprido.
const FASTEST := 1.5
## Tempo para pôr a água na boca depois da primeira batida, em segundos.
const GRACE := 4.6
## Longe do alcance da mão: um esconderijo fechado fica aqui.
const AWAY := Vector3(0.0, 0.0, 500.0)

var radar := Radar.new()
var water := SaltWater.new()
## Onde ela está.
var at := Vector3.ZERO:
	set(value):
		at = value
		radar.source = value
## Aonde ela vai procurar: o último lugar em que ela soube de você.
var haunt: Marker3D
## Vezes em que você foi achado nesta rodada.
var finds := 0
## Se o esconderijo usado fica fechado depois (rodada 3).
var seals := false

var _sealed: Array[Marker3D] = []
var _threads: Array[Node3D] = []
var _omens: Array[Callable] = [_knocks_far, _steps_on_roof, _tv_stops]
var _told_old_place := false
## Já se sabe que, sem água, ser achado troca os papéis.
var _told_dry := false
var _resting := false
## Se ela já fingiu ir embora nesta rodada.
var _teased := false
## Visitas que já acabaram nesta rodada.
var _visits_done := 0
## Está parada à vista de quem acabou de sair do armário: ver _waits_outside().
var is_there := false
## Foi vista agora há pouco: nunca duas aparições seguidas.
var _seen_lately := false


func _exit_tree() -> void:
	game.leave_warning = ""
	_open_all()


## Liga a TV e deixa ela longe. Primeira coisa de cada rodada.
func begin() -> void:
	radar.game = game
	water.game = game
	add_child(radar)
	add_child(water)
	at = game.house.far_from(game.player.global_position)
	_omens.shuffle()
	var places := open_places()
	haunt = places.pick_random()
	if not game.flags.hideouts.is_empty():
		var last := game.hideouts.get_node_or_null(String(game.flags.hideouts[-1])) as Marker3D
		haunt = last if last != null else haunt


## Joga as visitas em ordem (await). Devolve false se o jogador virou quem procura.
func hunt(visits: Array) -> bool:
	game.can_hide = true
	game.set_mood(Game.Mood.DARK)
	_glimpse()
	_waits_outside(visits.size())
	for i in visits.size():
		game.step = "longe"
		_omen_in_a_while()
		await stay_far(randf_range(15.0, 23.0) + (16.0 if _resting else 0.0))
		_resting = false
		while is_there:
			await game.next_frame()
		if not await _visit(visits[i]):
			return false
		_visits_done += 1
	game.step = "longe"
	return true


## Quem trocou de papel conta e procura (await). Ver Search.
func search(moves: int, meets_her: bool) -> void:
	game.can_hide = false
	var had_threads := not _threads.is_empty()
	_open_all()
	if had_threads:
		game.think("As linhas vermelhas sumiram dos armários.", 4.5)
		await game.wait(4.5)
	var part := game.make_part("res://scripts/rounds/search.gd") as Search
	part.radar = radar
	part.water = water
	await part.search(moves, meets_her)
	game.drop_part(part)


## Ela se afasta do jogador, sem pressa, por [param seconds].
func stay_far(seconds: float) -> void:
	var time := 0.0
	var path: Array[Vector3] = []
	var gone := 0.0
	var until_new_way := 0.0
	while time < seconds:
		var delta := get_process_delta_time()
		until_new_way -= delta
		if until_new_way <= 0.0:
			until_new_way = 0.5
			path = game.house.way_away(game.player.global_position, at)
			gone = 0.0
		gone += 1.6 * delta
		at = ChangingHouse.along(path, gone)
		time += delta
		await game.next_frame()


## O lugar mais longe do jogador a que ela chega sem passar por ele.
func far_point() -> Vector3:
	return game.house.way_away(game.player.global_position, at)[-1]


## Os esconderijos que ainda aceitam alguém.
func open_places() -> Array[Marker3D]:
	var places: Array[Marker3D] = []
	for spot: Marker3D in game.hideouts.get_children():
		if spot not in _sealed:
			places.append(spot)
	return places


## O chão diante de [param spot], mesmo fechado.
func front_of(spot: Marker3D) -> Vector3:
	var front: Vector3 = spot.get_node("Front").global_position
	return front - AWAY if spot in _sealed else front


## Fecha um esconderijo com a linha vermelha até o fim da rodada.
## Dois ficam sempre abertos: o de onde ele sai e outro.
func seal(spot: Marker3D) -> void:
	if spot in _sealed or open_places().size() <= 2:
		return
	var wardrobe: Node3D = game.house.get_node(String(spot.name).trim_suffix("Spot"))
	var thread: Node3D = (load("res://assets/furniture/thread_seal.glb") as PackedScene).instantiate()
	add_child(thread)
	_threads.append(thread)
	thread.global_transform = wardrobe.global_transform
	game.add_spot("linha_" + spot.name, spot.global_position, "Olhar", _look_at_thread)
	spot.position += AWAY
	_sealed.append(spot)


## Desfaz todos os bloqueios. Sem isto, quem passa a procurar nunca chegaria aos
## armários fechados, e ela poderia estar num deles.
func _open_all() -> void:
	seals = false
	for spot in _sealed:
		if is_instance_valid(spot):
			spot.position -= AWAY
			game.remove_spot("linha_" + spot.name)
	_sealed.clear()
	for thread in _threads:
		if is_instance_valid(thread):
			thread.queue_free()
	_threads.clear()


func _look_at_thread() -> void:
	game.think("Linha vermelha, de um puxador ao outro.\nEu já me escondi aqui.", 4.5)


func has_hidden_in(spot: Marker3D) -> bool:
	return game.player.is_hidden and game.hideout == spot


# --- Uma visita -------------------------------------------------------------

func _visit(kind: Visit) -> bool:
	game.step = "vindo"
	game.leave_warning = "Ela está vindo.\nSe eu sair agora, ela me ouve."
	match kind:
		Visit.TURNS_BACK:
			await _walk(game.house.on_way(front_of(haunt)), 8.0, 0.6)
			await game.wait(1.5)
			await _walk(far_point(), 7.0, 0.8)
			await game.wait(randf_range(2.0, 5.0))
		Visit.LINGERS:
			await _walk(game.house.on_way(game.player.global_position), 11.0, 0.9)
			game.say("está quente.")
			await game.wait(3.0)
			game.say("")
			await game.wait(randf_range(4.0, 7.0))
	var target := haunt
	if kind == Visit.YOUR_PLACE and game.player.is_hidden:
		target = game.hideout
	await _walk(_arrival(target), randf_range(11.0, 15.0))
	if not game.player.is_hidden:
		# Ela ouviu os seus passos. Ainda dá para se esconder, mas ela vai junto.
		await _walk(game.player.global_position, 3.0)
		if not game.player.is_hidden:
			return not await caught()
		target = game.hideout
		await _walk(_arrival(target), 2.5)
	var goes_on := true
	game.leave_warning = ""
	if has_hidden_in(target):
		goes_on = await _at_your_door()
	else:
		await _at_empty_place(target)
	if goes_on:
		if game.player.is_hidden:
			haunt = game.hideout
			if seals:
				_seal_after_leaving(haunt)
		game.step = "indo"
		await _walk(far_point(), 7.0)
	return goes_on


## Três batidas na madeira do lugar onde você não está mais.
func _at_empty_place(spot: Marker3D) -> void:
	game.step = "no_lugar_antigo"
	var front := front_of(spot)
	game.say(WORDS)
	await game.knock(front + Vector3.UP, 3, 0.7)
	await game.wait(1.8)
	game.say("")
	_leave_steps(spot, front)
	await game.wait(randf_range(1.5, 3.0))
	if not _told_old_place and String(spot.name) in game.flags.hideouts:
		_told_old_place = true
		game.say("você não está mais %s." % game.hideout_name(String(spot.name)))
	else:
		game.say("está frio.")
	await game.wait(3.2)
	game.say("")


## Dois pés molhados diante do armário, virados para ele.
func _leave_steps(spot: Marker3D, front: Vector3) -> void:
	var inward := front.direction_to(Vector3(spot.global_position.x, front.y, spot.global_position.z) - (AWAY if spot in _sealed else Vector3.ZERO))
	var across := inward.cross(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var place := front + inward * 0.45 + across * 0.07 * side
		place.y = game.house.ground_under(place) + 0.005
		game.house.put_model("wet_foot_right" if side > 0.0 else "wet_foot_left", place, atan2(inward.x, inward.z))


## O lado por onde ela chega à frente de [param spot].
func _arrival(spot: Marker3D) -> Vector3:
	return sides_of(front_of(spot), spot)[0]


## Ela cruza as ripas como quem não sabe, e os passos vão embora. Depois volta, sem
## barulho. Uma vez por rodada, e nem sempre: a esperança tem que poder ser verdade.
func _pretends_to_leave(sides: Array[Vector3]) -> void:
	_teased = true
	await she_walks(sides[0], sides[1], 0.8)
	game.doll.vanish()
	for i in 4:
		at = sides[1].lerp(game.house.on_way(sides[1]), i / 4.0)
		game.footstep(at + Vector3.UP * 0.1)
		await game.wait(PACE)
	await game.wait(randf_range(2.5, 4.5))
	at = sides[1]
	await she_walks(sides[1], game.hideout_front(), 0.45, false)
	game.doll.watching = true
	game.doll.lit = true
	await game.doll.turn_to_player(1.0)


## Ela chega andando e para diante das ripas. Com água na boca, espera e vai embora. Devolve false
## se o jogador virou quem procura.
func _at_your_door() -> bool:
	game.must_stay_hidden = true
	var front := game.hideout_front()
	var sides := sides_of(front, game.hideout)
	water.spat = false
	if not _teased and randf() < 0.6:
		await _pretends_to_leave(sides)
	else:
		await she_stops_at(sides[0], front)
	at = front
	game.step = "na_porta"
	if not water.spat:
		game.say(WORDS)
		await game.knock(front.lerp(game.player.global_position, 0.6) + Vector3.UP, 3, 0.7)
	var time := 2.1
	var patience := GRACE + randf_range(5.0, 6.5)
	while time < patience and not water.spat:
		if time > 4.0:
			game.say("")
		if time > GRACE and not water.in_mouth:
			return not await caught()
		time += get_process_delta_time()
		await game.next_frame()
	if water.spat:
		await _driven_off()
	else:
		game.say("")
		await she_leaves(sides[1])
		at = sides[1]
	game.say("")
	game.must_stay_hidden = false
	if water.gulps == 0 and not _told_dry:
		_told_dry = true
		game.think("Era o último gole.\nSe ela me achar agora, quem procura sou eu.", 5.0)
	return true


## O sal afasta de verdade: ela some por mais tempo. E dói.
func _driven_off() -> void:
	await game.blackout(0.4)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
	at = game.house.on_way(at)
	for point in game.house.steps_between(at, far_point(), 5):
		game.footstep(point)
		await game.wait(0.26)
	at = far_point()
	await game.wait(1.6)
	game.say("arde.")
	await game.wait(3.0)
	_resting = true


## Achado (await). Enquanto há água, ela custa o copo; sem água, os papéis trocam,
## e isto devolve true.
func caught() -> bool:
	finds += 1
	game.leave_warning = ""
	game.step = "achado"
	game.must_stay_hidden = true
	if water.gulps == 0:
		await _switch_roles()
		return true
	game.say("")
	var inside := game.player.is_hidden
	if inside and game.doll.visible:
		# Sem pressa: ela vem até encostar nas ripas.
		game.doll.watching = true
		game.doll.lit = true
		await game.doll.walk_to(_against_slats(), 0.4)
	else:
		await game.blackout(0.6)
	if inside and game.doll.visible:
		pass
	elif inside:
		game.doll.appear(_against_slats(), AT_SLATS)
	else:
		game.player.can_walk = false
		var from := clearest_direction(game.player.global_basis.z)
		game.player.rotation.y = atan2(-from.x, -from.z)
		game.player.camera.rotation.x = -0.62
		game.house.put_wet_steps(game.player.global_position, from, clear_distance(from))
	water.spill()
	game.set_mood(Game.Mood.DARK)
	await game.wait(1.2)
	game.say("achei você.")
	await game.wait(3.0)
	await game.blackout(0.4)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
	game.say("mais uma vez.")
	_told_dry = true
	game.think("O copo virou. Não sobrou água.\nSe ela me achar de novo, quem procura sou eu.", 6.0)
	at = game.house.on_way(game.player.global_position)
	await game.wait(3.0)
	game.say("")
	game.player.can_walk = true
	release()
	return false


## Encostada nas ripas, abaixada para olhar pela fresta.
func _against_slats() -> Vector3:
	return game.hideout_front().lerp(game.player.global_position, 0.42) + Vector3.DOWN * 0.1


func _switch_roles() -> void:
	if not game.player.is_hidden:
		await finds_you()
		release()
		return
	# Escondido, sem água: as batidas vêm de dentro da madeira.
	game.flags.swapped = true
	game.say("")
	await game.blackout(0.4)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
	game.breath.stop()
	await game.wait(3.0)
	await game.knock(game.player.camera.global_position + game.player.global_basis.z * 0.3, 2, 0.9)
	game.say("achei você.")
	await game.wait(3.0)
	game.say("agora é a minha vez de me esconder.")
	await game.wait(3.6)
	game.say("")
	release()


## Fecha o esconderijo depois que o jogador se afasta dele.
func _seal_after_leaving(spot: Marker3D) -> void:
	while has_hidden_in(spot) or spot.global_position.distance_to(game.player.global_position) < 3.0 or can_see(spot.global_position):
		await game.next_frame()
	if game.can_hide:
		seal(spot)


# --- Andar ------------------------------------------------------------------

## Ela anda pela casa até [param target] em [param seconds], ou só
## [param part] do caminho. Só o som.
func _walk(target: Vector3, seconds: float, part := 1.0) -> void:
	var path := game.house.way(at, target)
	var total := ChangingHouse.length_of(path)
	seconds = maxf(seconds, total * part / FASTEST)
	var time := 0.0
	var next_step := 0.0
	while time < seconds:
		at = ChangingHouse.along(path, total * part * time / seconds)
		if time >= next_step:
			# Parada à vista de quem joga, ela não anda noutro lugar.
			if not is_there:
				game.footstep(at + Vector3.UP * 0.1)
			next_step += PACE
		time += get_process_delta_time()
		await game.next_frame()
	at = ChangingHouse.along(path, total * part)


# --- Entre as visitas -------------------------------------------------------

## Um vulto na rodada, só enquanto ela está longe. Ela está mesmo ali: a TV pulsa junto, e
## um passo molhado fica depois dela. O que ninguém viu não conta, e ela tenta de novo.
func _glimpse() -> void:
	await game.wait(randf_range(4.0, 12.0))
	while true:
		await game.next_frame()
		if game.step != "longe" or game.player.is_hidden or game.doll.visible or is_there or _seen_lately:
			continue
		var way := glimpse_way()
		if way.is_empty():
			continue
		at = way[0]
		game.doll.cross(way[0], way[1], 1.25, glimpse_speed(way))
		var seen := 0.0
		while game.doll.visible and game.doll.still:
			seen += get_process_delta_time() if game.doll.is_seen() else 0.0
			await game.next_frame()
		if seen > 0.0:
			_rest_from_her()
			game.footstep(way[1] + Vector3.UP * 0.1)
		if seen >= GLIMPSE_TIME.x * 0.75:
			return
		await game.wait(randf_range(2.0, 5.0))


## Uma vez por partida, quem sai do armário depois de uma visita a encontra ali, parada,
## na luz da lanterna. Nenhum som: a TV se cala. Some quando se desvia o olhar. Não vem
## depois da última das [param visits] visitas, para não gastar o silêncio do fim.
func _waits_outside(visits: int) -> void:
	var after := randi_range(1, 2)
	var was_hidden := game.player.is_hidden
	while not game.flags.was_there and _visits_done < visits - 1:
		await game.next_frame()
		var left := was_hidden and not game.player.is_hidden
		was_hidden = game.player.is_hidden
		# Os passos indo embora também contam: a visita já acabou.
		if not left or _visits_done + int(game.step == "indo") < after or game.step not in ["indo", "longe"]:
			continue
		# Com a água no rosto, ela não volta logo.
		if _resting or _seen_lately or game.doll.visible or not game.phone.visible:
			continue
		var spot := waiting_spot()
		if spot != Vector3.INF:
			await _stands_at(spot)


func _stands_at(spot: Vector3) -> void:
	var doll := game.doll
	game.flags.was_there = true
	is_there = true
	radar.quiet = 1.0
	doll.appear(spot, 1.25)
	var time := 0.0
	var unseen := 0.0
	var was_seen := false
	# Depois de vista, um instante sem olhar já basta, mas não o tranco de quem vira a cabeça.
	while (unseen < 0.25 or not was_seen) and time < 12.0 and not game.player.is_hidden and game.player.global_position.distance_to(spot) > 1.3:
		time += get_process_delta_time()
		unseen = 0.0 if doll.is_seen() else unseen + get_process_delta_time()
		was_seen = was_seen or doll.is_seen()
		await game.next_frame()
	if doll.is_seen():
		await game.blackout(0.3)
		game.set_mood(Game.Mood.DARK)
	doll.vanish()
	# Quem saiu sem a ver ainda pode encontrá-la noutra vez.
	game.flags.was_there = was_seen
	at = far_point()
	await game.wait(2.5)
	create_tween().tween_property(radar, "quiet", 0.0, 2.0)
	is_there = false
	_rest_from_her()


func _rest_from_her() -> void:
	_seen_lately = true
	await game.wait(10.0)
	_seen_lately = false


## Uma coisa estranha por intervalo, e nem sempre.
func _omen_in_a_while() -> void:
	if _omens.is_empty() or randf() < 0.25:
		return
	var omen: Callable = _omens.pop_back()
	await game.wait(randf_range(4.0, 9.0))
	if game.step == "longe" and not is_there:
		omen.call()


func _knocks_far() -> void:
	game.knock(at + Vector3.UP, 3, 0.9)


func _steps_on_roof() -> void:
	var over := game.player.global_position + Vector3.UP * 2.7
	for i in 6:
		game.footstep(over + Vector3(-2.0 + i * 0.8, 0.0, 0.6), 0.7)
		await game.wait(0.8)


## A TV engasga. O silêncio é pior do que o chiado.
func _tv_stops() -> void:
	radar.quiet = 1.0
	await game.wait(3.5)
	if not is_there:
		radar.quiet = 0.0
