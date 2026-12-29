class_name Round
extends Chapter
## O que as rodadas do capítulo 3 têm em comum. Cada rodada é um Chapter: play()
## conta a rodada, settle() deixa a casa como ela termina.

## O tamanho dela diante do armário: o olho cai na fresta, e não atrás da ripa.
const AT_SLATS := 1.41

var _tub_note := {}


## O jogador pode se esconder enquanto ela conta até dez (await), e a contagem
## acaba em [param seconds]. Depois, quem se escondeu não sai mais, e o lugar vai
## para game.flags.hideouts. Para soltar: release().
func count_down(seconds: float) -> void:
	game.step = "esconder"
	game.think("Ela vai contar até dez.\nUm armário, a banheira: qualquer lugar em que você caiba.", 7.0)
	game.call_to_hide("Você ainda não se escondeu.")
	game.show_goal("se esconder num armário ou na banheira")
	allow_hiding(true)
	await game.wait(maxf(seconds - 8.0, 2.0))
	await count_aloud(Game.COUNT_WORDS)
	game.set_notes("")
	game.step = "escuro"
	allow_hiding(false)
	game.must_stay_hidden = true
	if game.player.is_hidden:
		game.flags.hideouts.append(String(game.hideout.name))


## Abre ou fecha os esconderijos. Com eles abertos, a banheira deixa de ser um ponto
## de olhar, que responderia a [E] no lugar do esconderijo.
func allow_hiding(value: bool) -> void:
	game.can_hide = value
	if value and _tub_note.is_empty():
		_tub_note = game.find_spot("banheira")
		game.remove_spot("banheira")
	elif not value and not _tub_note.is_empty():
		game.add_spot("banheira", _tub_note.at, _tub_note.label, _tub_note.action)
		_tub_note = {}


## Ela conta, na tela.
func count_aloud(words: Array[String], gap := 0.8) -> void:
	for word in words:
		game.say(word)
		await game.wait(gap)
	game.say("")


## Sorteia sem repetir a escolha da partida passada, guardada em game.memory[key].
func fresh(key: String, options: Array) -> Variant:
	var last := int(game.memory.get(key, -1))
	var picks := range(options.size()).filter(func(i: int) -> bool: return i != last)
	var pick: int = picks.pick_random()
	game.memory[key] = pick
	return options[pick]


## O boneco à vista some quando o jogador o vê e desvia o olhar.
func forget_when_unseen() -> void:
	var doll := game.doll
	while doll.visible and not doll.is_seen():
		await game.next_frame()
	await game.wait(0.4)
	while doll.visible and doll.is_seen():
		await game.next_frame()
	doll.vanish()


## A rodada acabou: o jogador já pode sair do esconderijo.
func release() -> void:
	game.must_stay_hidden = false


# --- Ela diante do esconderijo ----------------------------------------------

## De um lado de [param front] ao outro, até onde o chão é livre: [de onde ela vem,
## para onde vai]. Vem do lado com mais espaço. As pontas ficam fora das ripas. Na casa
## japonesa elas já vêm marcadas, de uma porta à outra.
func sides_of(front: Vector3, spot: Marker3D) -> Array[Vector3]:
	var ends: Array[Vector3] = []
	if spot.has_node("From"):
		# [param front] já desconta a mudança de um esconderijo fechado.
		var moved: Vector3 = front - spot.get_node("Front").global_position
		for end: String in ["From", "To"]:
			ends.append(spot.get_node(end).global_position + moved)
		return ends
	for side: float in [-1.0, 1.0]:
		var way := spot.global_basis.x * side
		var from := front + Vector3.UP * 0.5
		var query := PhysicsRayQueryParameters3D.create(from, from + way * 2.5, 3, [game.player.get_rid()])
		var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
		var clear := 2.5 if hit.is_empty() else from.distance_to(hit.position)
		ends.append(front + way * clampf(clear - 0.3, 0.3, 2.0))
	if ends[1].distance_to(front) > ends[0].distance_to(front):
		ends.reverse()
	return ends


## Ela anda de [param from] a [param to] à vista de quem está escondido (await).
func she_walks(from: Vector3, to: Vector3, speed: float, sounds := true) -> void:
	var doll := game.doll
	if not doll.visible:
		doll.appear(from, AT_SLATS)
		doll.rotation.y = atan2(to.x - from.x, to.z - from.z)
	doll.awake = true
	doll.watching = false
	doll.lit = false
	var step := func() -> void: game.footstep(doll.global_position + Vector3.UP * 0.1)
	await doll.walk_to(to, speed, step if sounds else Callable())


## Ela chega, para, e só depois vira para as ripas (await).
func she_stops_at(from: Vector3, front: Vector3) -> void:
	await she_walks(from, front, 0.62)
	await game.wait(0.5)
	game.doll.watching = true
	game.doll.lit = true
	await game.doll.turn_to_player(1.3)


## Ela sai andando e some fora das ripas (await).
func she_leaves(to: Vector3, sounds := true) -> void:
	await she_walks(game.doll.global_position, to, 0.7, sounds)
	if game.doll.is_seen():
		var light := game.mood
		await game.blackout(0.25)
		game.set_mood(light)
	game.doll.vanish()


# --- Vulto ------------------------------------------------------------------

## Por onde um vulto pode cruzar o canto do olho: [de onde, para onde], os dois fora da
## vista. Vazio se daqui não há por onde.
func glimpse_way() -> Array[Vector3]:
	var camera := game.player.camera
	var ahead := -camera.global_basis.z
	var yaw := atan2(ahead.x, ahead.z)
	for i in 5:
		# Nunca no meio da tela.
		var turn := (1.0 if randf() < 0.5 else -1.0) * randf_range(0.38, 0.75)
		var middle := game.player.global_position + Vector3.BACK.rotated(Vector3.UP, yaw + turn) * randf_range(2.6, 6.5)
		middle.y = 0.0
		if not _shows_at(middle):
			continue
		var line := Vector3.RIGHT if randf() < 0.5 else Vector3.BACK
		var from := _out_of_sight(middle, line)
		var to := _out_of_sight(middle, -line)
		if from != Vector3.INF and to != Vector3.INF and _is_open(from, to):
			var way: Array[Vector3] = [from, to]
			if randf() < 0.5:
				way.reverse()
			return way
	return []


## O primeiro ponto nessa direção em que ela não aparece, ou INF.
func _out_of_sight(from: Vector3, way: Vector3) -> Vector3:
	for i in range(1, 10):
		var spot := from + way * i * 0.25
		if not _shows_at(spot):
			# Um pouco além: ela tem largura.
			return spot + way * 0.3
	return Vector3.INF


func _shows_at(spot: Vector3) -> bool:
	return can_see(spot + Vector3.UP * 0.2) or can_see(spot + Vector3.UP * 0.7) or can_see(spot + Vector3.UP * 1.15)


## Se o corpo dela cabe em todo o caminho.
func _is_open(from: Vector3, to: Vector3) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = 0.2
	body.height = 1.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 3
	query.exclude = [game.player.get_rid()]
	var count := ceili(from.distance_to(to) / 0.3)
	for i in count + 1:
		query.transform.origin = from.lerp(to, float(i) / count) + Vector3.UP * 0.75
		if not game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return false
	return true


## Se o ponto está à vista do jogador, sem parede no meio.
func can_see(point: Vector3) -> bool:
	var camera := game.player.camera
	if not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, Doll.SIGHT_MASK, [game.player.get_rid()])
	return game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Quanto de chão livre há a partir do jogador nessa direção, até 3 m.
func clear_distance(direction: Vector3) -> float:
	var from := game.player.global_position + Vector3.UP * 0.25
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * 3.0, 3, [game.player.get_rid()])
	var hit := game.get_world_3d().direct_space_state.intersect_ray(query)
	var clear := 3.0 if hit.is_empty() else from.distance_to(hit.position)
	for i in 30:
		var spot := from + direction * i * 0.1
		if game.house.soft_floor.any(func(area: Rect2) -> bool: return area.has_point(Vector2(spot.x, spot.z))):
			return minf(clear, i * 0.1)
	return clear


## O lado com mais chão livre, de preferência perto de [param wanted].
func clearest_direction(wanted: Vector3) -> Vector3:
	var best := wanted
	var best_score := -INF
	for i in 16:
		var direction := wanted.rotated(Vector3.UP, i * TAU / 16.0)
		var score := clear_distance(direction) + 0.8 * direction.dot(wanted)
		if score > best_score:
			best = direction
			best_score = score
	return best


## Quem não se esconde é achado. Os passos chegam, a luz falha, e no chão
## ficam pegadas molhadas que param nos pés de quem joga. Ela não aparece.
## Pública por causa de tools/photo.gd.
func finds_you() -> void:
	var player := game.player
	game.flags.swapped = true
	var from := clearest_direction(player.global_basis.z)
	for i in 9:
		game.footstep(player.global_position + from * lerpf(5.0, 0.9, i / 8.0) + Vector3.UP * 0.1)
		await game.wait(0.62)
	await game.wait(1.6)
	player.can_walk = false
	player.can_look = false
	await game.blackout(0.3)
	# No escuro, a cabeça vira para o lado de onde os passos vieram.
	from = clearest_direction(from)
	player.rotation.y = atan2(-from.x, -from.z)
	player.camera.rotation.x = -0.62
	game.house.put_wet_steps(player.global_position, from, clear_distance(from))
	await game.wait(0.5)
	game.set_mood(Game.Mood.DARK)
	game.phone.visible = true
	await game.wait(1.8)
	player.can_look = true
	game.say("achei você.")
	await game.wait(2.8)
	game.say("agora é a minha vez de me esconder.")
	await game.wait(3.8)
	game.say("")
	player.can_walk = true
