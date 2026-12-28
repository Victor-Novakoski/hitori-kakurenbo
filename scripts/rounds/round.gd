class_name Round
extends Chapter
## O que as rodadas do capítulo 3 têm em comum. Cada rodada é um Chapter: play()
## conta a rodada, settle() deixa a casa como ela termina.

## Futons, almofada e lago: não barram o passo, mas esconderiam as pegadas.
const SOFT_FLOOR: Array[Rect2] = [
	Rect2(4.6, -1.8, 1.2, 1.8), Rect2(4.5, 0.1, 1.6, 2.0), Rect2(-6.1, 0.1, 1.6, 2.0),
	Rect2(2.55, 6.55, 0.7, 0.7), Rect2(-2.5, 0.0, 2.0, 1.8),
]

var _tub_note := {}


## O jogador pode se esconder enquanto ela conta até dez (await), e a contagem
## acaba em [param seconds]. Depois, quem se escondeu não sai mais, e o lugar vai
## para game.flags.hideouts. Para soltar: release().
func count_down(seconds: float) -> void:
	game.step = "esconder"
	game.think("Ela vai contar até dez.\nUm armário, a banheira: qualquer lugar em que você caiba.", 7.0)
	game.call_from(Vector3.ZERO, Callable(), "Você ainda não se escondeu.")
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
		if SOFT_FLOOR.any(func(area: Rect2) -> bool: return area.has_point(Vector2(spot.x, spot.z))):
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
