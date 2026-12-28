class_name Round
extends Chapter
## O que as rodadas do capítulo 3 têm em comum. Cada rodada é um Chapter: play()
## conta a rodada, settle() deixa a casa como ela termina.

## Futons, almofada e lago: não barram o passo, mas esconderiam as pegadas.
const SOFT_FLOOR: Array[Rect2] = [
	Rect2(4.6, -1.8, 1.2, 1.8), Rect2(4.5, 0.1, 1.6, 2.0), Rect2(-6.1, 0.1, 1.6, 2.0),
	Rect2(2.55, 6.55, 0.7, 0.7), Rect2(-2.5, 0.0, 2.0, 1.8),
]


## O jogador pode se esconder enquanto ela conta até dez (await), e a contagem
## acaba em [param seconds]. Depois, quem se escondeu não sai mais, e o lugar vai
## para game.flags.hideouts. Para soltar: release().
func count_down(seconds: float) -> void:
	game.step = "esconder"
	game.set_notes("- esconder-se")
	game.can_hide = true
	await game.wait(maxf(seconds - 8.0, 2.0))
	for word in Game.COUNT_WORDS:
		game.say(word)
		await game.wait(0.8)
	game.say("")
	game.set_notes("")
	game.step = "escuro"
	game.can_hide = false
	game.must_stay_hidden = true
	if game.player.is_hidden:
		game.flags.hideouts.append(String(game.hideout.name))


## A rodada acabou: o jogador já pode sair do esconderijo.
func release() -> void:
	game.must_stay_hidden = false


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
