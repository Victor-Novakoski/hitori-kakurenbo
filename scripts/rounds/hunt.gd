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
## Tempo para pôr a água na boca depois da primeira batida, em segundos.
const GRACE := 4.6
const RING := ChangingHouse.RING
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
var _resting := false
## Se ela já fingiu ir embora nesta rodada.
var _teased := false


func _exit_tree() -> void:
	_open_all()


## Liga a TV e deixa ela longe. Primeira coisa de cada rodada.
func begin() -> void:
	radar.game = game
	water.game = game
	add_child(radar)
	add_child(water)
	at = far_point()
	_omens.shuffle()
	var places := open_places()
	haunt = places.pick_random()
	if not game.flags.hideouts.is_empty():
		var last := game.hideouts.get_node_or_null(String(game.flags.hideouts[-1])) as Marker3D
		haunt = last if last != null else haunt


## Joga as visitas em ordem (await). Devolve false se o jogador virou quem procura.
func hunt(visits: Array) -> bool:
	allow_hiding(true)
	game.set_mood(Game.Mood.DARK)
	_glimpses(2)
	for i in visits.size():
		game.step = "longe"
		_omen_in_a_while()
		await stay_far(randf_range(15.0, 23.0) + (16.0 if _resting else 0.0))
		_resting = false
		if not await _visit(visits[i]):
			return false
	game.step = "longe"
	return true


## Quem trocou de papel conta e procura (await). Ver Search.
func search(moves: int, meets_her: bool) -> void:
	allow_hiding(false)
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
	while time < seconds:
		var delta := get_process_delta_time()
		at = at.move_toward(far_point(), 1.6 * delta)
		time += delta
		await game.next_frame()


## O canto da varanda mais longe do jogador.
func far_point() -> Vector3:
	var here := game.player.global_position
	return Vector3(-RING if here.x > 0.0 else RING, 0.0, -RING if here.z > 0.0 else RING)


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


## Fecha um esconderijo com a linha vermelha até o fim da rodada. A banheira não fecha.
func seal(spot: Marker3D) -> void:
	if spot in _sealed or spot.name == "TubSpot" or open_places().size() <= 3:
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
	match kind:
		Visit.TURNS_BACK:
			await _walk(_on_ring(front_of(haunt)), 8.0, 0.6)
			await game.wait(1.5)
			await _walk(far_point(), 7.0, 0.8)
			await game.wait(randf_range(2.0, 5.0))
		Visit.LINGERS:
			await _walk(_on_ring(game.player.global_position), 11.0, 0.9)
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
		game.say("você não está mais %s." % Game.HIDEOUT_NAMES[String(spot.name)])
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
		place.y = 0.005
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
		at = sides[1].lerp(_on_ring(sides[1]), i / 4.0)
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
	return true


## O sal afasta de verdade: ela some por mais tempo. E dói.
func _driven_off() -> void:
	await game.blackout(0.4)
	game.doll.vanish()
	game.set_mood(Game.Mood.DARK)
	at = _on_ring(at)
	for i in 5:
		game.footstep(at.lerp(far_point(), i / 5.0))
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
	game.think("O copo virou. Não sobrou água.", 4.5)
	at = _on_ring(game.player.global_position)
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

## Ela anda pela varanda até [param target] em [param seconds], ou só
## [param part] do caminho. Só o som.
func _walk(target: Vector3, seconds: float, part := 1.0) -> void:
	var path := _path(at, target)
	var total := 0.0
	for i in path.size() - 1:
		total += path[i].distance_to(path[i + 1])
	var time := 0.0
	var next_step := 0.0
	while time < seconds:
		at = _along(path, total * part * time / seconds)
		if time >= next_step:
			game.footstep(at + Vector3.UP * 0.1)
			next_step += PACE
		time += get_process_delta_time()
		await game.next_frame()
	at = _along(path, total * part)


func _along(path: Array[Vector3], distance: float) -> Vector3:
	for i in path.size() - 1:
		var length := path[i].distance_to(path[i + 1])
		if distance <= length and length > 0.0:
			return path[i].lerp(path[i + 1], distance / length)
		distance -= length
	return path[-1]


## Contorna o jardim pelo lado mais curto.
func _path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var enter := _on_ring(from)
	var leave := _on_ring(to)
	var start := _turn(enter)
	var end := _turn(leave)
	var ahead := fposmod(end - start, 4.0)
	var step := 1 if ahead <= 2.0 else -1
	var path: Array[Vector3] = [from, enter]
	var corner := (floorf(start) + 1.0) if step > 0 else (ceilf(start) - 1.0)
	while (corner - start) * step < (ahead if step > 0 else 4.0 - ahead):
		path.append(_corner(int(corner)))
		corner += step
	path.append_array([leave, to] as Array[Vector3])
	return path


func _on_ring(point: Vector3) -> Vector3:
	var flat := Vector3(clampf(point.x, -RING, RING), 0.0, clampf(point.z, -RING, RING))
	if absf(flat.x) < RING and absf(flat.z) < RING:
		if absf(flat.x) > absf(flat.z):
			flat.x = RING if flat.x > 0.0 else -RING
		else:
			flat.z = RING if flat.z > 0.0 else -RING
	return flat


## A volta da varanda de 0 a 4, um número inteiro em cada quina.
func _turn(point: Vector3) -> float:
	var x := (point.x / RING + 1.0) / 2.0
	var z := (point.z / RING + 1.0) / 2.0
	if z <= 0.001:
		return x
	if x >= 0.999:
		return 1.0 + z
	if z >= 0.999:
		return 3.0 - x
	return fposmod(4.0 - z, 4.0)


func _corner(number: int) -> Vector3:
	return [Vector3(-RING, 0, -RING), Vector3(RING, 0, -RING), Vector3(RING, 0, RING), Vector3(-RING, 0, RING)][posmod(number, 4)]


# --- Entre as visitas -------------------------------------------------------

## Até [param count] vultos na rodada, só enquanto ela está longe e quem joga anda.
## Ela está mesmo ali: a TV pulsa junto.
func _glimpses(count: int) -> void:
	while count > 0:
		await game.wait(randf_range(6.0, 14.0))
		var time := 0.0
		while time < 20.0:
			time += get_process_delta_time()
			await game.next_frame()
			if game.step != "longe" or game.player.is_hidden or game.doll.visible or game.player.velocity.length() < 0.5:
				continue
			var way := glimpse_way()
			if way.is_empty():
				continue
			at = way[0]
			count -= 1
			await game.doll.cross(way[0], way[1], 1.25, 2.3)
			break


## Uma coisa estranha por intervalo, e nem sempre.
func _omen_in_a_while() -> void:
	if _omens.is_empty() or randf() < 0.25:
		return
	var omen: Callable = _omens.pop_back()
	await game.wait(randf_range(4.0, 9.0))
	if game.step == "longe":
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
	radar.quiet = 0.0
