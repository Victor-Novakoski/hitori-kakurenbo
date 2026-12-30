class_name LostRooms
extends Round
## Entre a primeira e a segunda rodada, os cômodos trocam de lugar.
## Oito portas, e a última dá no banho, onde tudo começou. Cresce a cada porta: passos
## atrás, pegadas, o nome de quem joga, arroz, o boneco parado, nenhum som. Quem para
## ouve batidas atrás de uma porta. O mecanismo é ShuffledRooms.

## A luz de cada cômodo, do começo ao banho.
const BRIGHTNESS: Array[float] = [1.7, 1.7, 1.7, 1.5, 1.4, 1.3, 1.4, 0.9, 1.6]
const INK := Color(0.16, 0.02, 0.015, 0.95)
## Segundos parado até baterem numa porta.
const PATIENCE := 14.0
## Quem se escondeu sai e a casa fica quieta: ele passou. Os cômodos só trocam depois deste
## tempo, em segundos, e com ele a esta distância do armário, em metros.
const RELIEF := 7.0
const RELIEF_AWAY := 3.0
## Quem não sai de perto do armário não espera para sempre.
const RELIEF_LIMIT := 20.0
## O rolo do tokonoma: antes "esperar"; depois que a casa muda, "estar aqui".
const SCROLL := "居"

var rooms: ShuffledRooms
var has_laughed := false

var _until_knock := PATIENCE
var _until_laugh := 1.0


func play() -> void:
	game.step = "mudar"
	# Só as batidas chamam.
	game.set_notes("")
	if not game.flags.swapped:
		await _relief()
	_call_inside()
	var start := ""
	while start == "":
		await game.next_frame()
		if not game.player.is_hidden and not game.doll.visible:
			start = ShuffledRooms.room_for(game.house, game.player.global_position)
	# A luz falha um instante. Quando volta, todas as portas estão fechadas.
	game.step = "labirinto"
	rooms = ShuffledRooms.new()
	rooms.game = game
	rooms.dress = _dress
	rooms.opened.connect(_on_opened)
	rooms.entered.connect(_on_entered)
	add_child(rooms)
	await game.blackout(0.2)
	leave_signs(game)
	game.house.changed = true
	game.suspend_spots()
	game.tv_sound.stop()
	game.drone.play()
	await rooms.begin(start)
	await game.wait(0.3)
	game.set_mood(Game.Mood.MAZE)
	while not (rooms.current.number == ShuffledRooms.LAST and rooms.current.was_entered):
		_knock_for_who_waits(get_process_delta_time())
		_laugh_once(get_process_delta_time())
		await game.next_frame()
	await _at_the_bath()


func _exit_tree() -> void:
	_set_silence(false)


## O que fica trocado na casa, e ninguém comenta: o kanji do rolo, e os chinelos do sanitário
## do leste, virados para dentro, como se houvesse alguém lá.
static func leave_signs(of: Game) -> void:
	(of.house.get_node("ScrollInk") as Label3D).text = SCROLL
	of.add_note("rolo", of.house.get_node("ScrollInk").global_position, "Olhar", "Não é mais \"esperar\".\nAgora está escrito \"estar aqui\".")
	(of.house.get_node("ToiletSlippers") as Node3D).rotation.y = PI / 2.0 + 0.04


## Sem isto, a luz falha no instante em que ele sai, e parece que ela o achou.
func _relief() -> void:
	while game.player.is_hidden:
		await game.next_frame()
	var closet := game.player.global_position
	game.think("Acabou.\nEla não me achou.", 4.5)
	var time := 0.0
	while time < RELIEF or (time < RELIEF_LIMIT and game.player.global_position.distance_to(closet) < RELIEF_AWAY):
		time += get_process_delta_time()
		await game.next_frame()


## Batidas no cômodo mais perto, para quem está na varanda ou onde os cômodos não trocam.
func _call_inside() -> void:
	await game.wait(2.5)
	while game.step == "mudar":
		var here := game.player.global_position
		var best := Vector3.INF
		for room: String in game.house.loose_rooms:
			var spot := game.house.at(room)
			if room != ShuffledRooms.BATH and spot.distance_to(here) < best.distance_to(here):
				best = spot
		await game.knock(best + Vector3.UP)
		await game.wait(5.0)


## Uma criança ri atrás de uma porta fechada, no cômodo com o nome de quem joga, ou no
## seguinte para quem passou correndo. Quem abre não acha ninguém.
func _laugh_once(delta: float) -> void:
	var here := rooms.current_room()
	if has_laughed or here == null or here.number not in [4, 5]:
		return
	var doors := rooms.closed_doors(here)
	if doors.is_empty():
		return
	_until_laugh -= delta
	if _until_laugh > 0.0:
		return
	has_laughed = true
	_until_knock = PATIENCE
	game.play_at(LaughSounds.behind_door(), here.to_world(doors.pick_random()) * Vector3(0.0, 1.0, 0.5), -9.0)


func _knock_for_who_waits(delta: float) -> void:
	_until_knock -= delta
	if _until_knock > 0.0 or rooms.count >= ShuffledRooms.LAST:
		return
	_until_knock = PATIENCE * 0.8
	var doors := rooms.current.doors.filter(func(door: ShuffledRooms.Door) -> bool: return door != rooms.way)
	if doors.is_empty() or rooms.count == 7:
		return
	game.knock(rooms.current.to_world(doors.pick_random()) * Vector3(0.0, 1.0, 0.3), 3, 0.7)


# --- A cada porta -------------------------------------------------------------

func _on_opened(count: int) -> void:
	_until_knock = PATIENCE
	if count == 6 and not game.flags.swapped:
		# Parado no fundo, já à vista quando a folha corre.
		var room := rooms.beyond
		game.house.props_parent = room.node
		game.doll.appear(room.node.transform * rooms.far_spot(room), 1.35)
		game.vanish_doll_when_near(2.3, true)
	elif game.doll.visible:
		game.doll.vanish()


func _on_entered(number: int) -> void:
	_until_knock = PATIENCE
	# Quem se escondeu fica quieta: sem passos atrás.
	game.echo_steps = number in [2, 3, 4] and not game.flags.swapped
	_set_silence(number == 7)


## Nem os passos de quem joga.
func _set_silence(value: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(Game.WORLD_BUS), value)
	if is_instance_valid(game):
		game.drone.volume_db = -80.0 if value else -24.0


## O que há em cada cômodo, posto antes de a porta abrir.
func _dress(room: ShuffledRooms.Room) -> void:
	room.brightness = BRIGHTNESS[room.number]
	match room.number:
		3:
			_put_steps(room, _another_door(room), 0.45)
		4:
			# Nome comprido: menos vezes e menor, para dar para ler.
			var your_name: String = game.flags.your_name
			var fit := clampf(6.0 / maxi(your_name.length(), 1), 0.3, 1.0)
			_write(room, your_name.to_lower(), maxi(int(22 * fit), 9), 110 * fit)
		5:
			_write(room, "eu não me chamo %s" % game.flags.doll_name.to_lower(), 1, 72)
			_scatter_rice(room, 420)
		7:
			_put_steps(room, _another_door(room), 0.0)
		8:
			_put_steps(room, null, 0.0)


func _another_door(room: ShuffledRooms.Room) -> ShuffledRooms.Door:
	return room.doors.filter(func(door: ShuffledRooms.Door) -> bool: return door != room.entry).pick_random()


## Pés pequenos e descalços, da entrada até [param to], por baixo da folha fechada; sem
## porta, até a borda da banheira. [param dry] é quanto já secaram.
func _put_steps(room: ShuffledRooms.Room, to: ShuffledRooms.Door, dry: float) -> void:
	var path: Array[Vector3] = [room.entry.frame * Vector3(0.0, 0.0, 0.1)]
	var end := rooms.inside(to) if to != null else game.house.at("tub", Vector3(0.1, 0.0, 0.72))
	path.append_array(rooms.path_in(room, rooms.inside(room.entry), end))
	if to != null:
		path.append(to.frame * Vector3(0.0, 0.0, 0.08))
	# O braço pode cair no cômodo de agora enquanto este ainda espera.
	var before: Node3D = game.house.props_parent if is_instance_valid(game.house.props_parent) else null
	game.house.props_parent = room.node
	var total := ChangingHouse.length_of(path)
	var gone := 0.06
	var foot := 0
	while gone < total:
		var here := ChangingHouse.along(path, gone)
		var ahead := ChangingHouse.along(path, minf(gone + 0.3, total)) - ChangingHouse.along(path, maxf(gone - 0.15, 0.0))
		var side := ahead.normalized().cross(Vector3.UP) * (0.07 if foot % 2 == 0 else -0.07)
		if not game.house.is_low(here):
			var yaw := atan2(ahead.x, ahead.z) + room.node.transform.basis.get_euler().y + randf_range(-0.08, 0.08)
			var print_node := game.house.put_model("wet_foot_right" if foot % 2 == 0 else "wet_foot_left", room.node.transform * (here + side + Vector3.UP * 0.005), yaw)
			for part: GeometryInstance3D in print_node.find_children("*", "GeometryInstance3D", true, false):
				part.transparency = dry
		gone += 0.27
		foot += 1
	game.house.props_parent = before if is_instance_valid(before) else null


## Escreve nas paredes e no papel, só onde nenhum móvel cobre.
func _write(room: ShuffledRooms.Room, text: String, times: int, size: float) -> void:
	var space := game.get_world_3d().direct_space_state
	var taken: Array[Vector3] = []
	var written := 0
	for attempt in times * 14:
		if written == times:
			return
		var side := randi() % 4
		# Uma frase inteira não se lê por cima da grade do papel da varanda.
		if times == 1 and side == 2 and room.name in ShuffledRooms.WIDE:
			continue
		var reach := (room.area.size.x if side in [0, 2] else room.area.size.y) / 2.0
		# Meia largura do texto, a 4 mm por ponto da letra.
		var half := text.length() * size * 0.004 * 0.27
		if reach - 0.12 < half:
			continue
		var center := room.area.get_center().x if side in [0, 2] else room.area.get_center().y
		# A frase fica acima do azulejo da cozinha, que cobriria metade dela.
		var height := randf_range(0.35, 1.62) if times > 1 else 1.5
		var frame := rooms._side_frame(room.area, side, center + randf_range(-1.0, 1.0) * (reach - 0.12 - half))
		var is_clear := true
		var spot := Vector3.ZERO
		for shift: float in [-half, 0.0, half]:
			var from := room.node.transform * frame * Vector3(shift, height, -0.6)
			var to := room.node.transform * frame * Vector3(shift, height, 0.2)
			var query := PhysicsRayQueryParameters3D.create(from, to, 3)
			query.hit_from_inside = true
			var hit := space.intersect_ray(query)
			# Parede, e não móvel nem a folha da porta, que vai correr.
			if hit.is_empty() or from.distance_to(hit.position) < 0.52 or from.distance_to(hit.position) > 0.602:
				is_clear = false
				break
			if shift == 0.0:
				spot = room.node.transform.affine_inverse() * hit.position
		if not is_clear or taken.any(func(other: Vector3) -> bool: return absf(other.y - height) < 0.16 and other.distance_to(spot) < half * 2.1):
			continue
		taken.append(spot)
		written += 1
		var label := Label3D.new()
		label.text = text
		label.font_size = int(size * randf_range(0.75, 1.1)) if times > 1 else int(size)
		label.pixel_size = 0.004
		label.outline_size = 0
		label.modulate = INK
		label.double_sided = false
		room.node.add_child(label)
		label.basis = frame.basis * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, randf_range(-0.14, 0.14) if times > 1 else -0.03)
		label.position = spot - frame.basis.z * 0.008


## Grãos espalhados da entrada para dentro, num desenho só.
func _scatter_rice(room: ShuffledRooms.Room, count: int) -> void:
	var from := rooms.inside(room.entry, 0.2)
	var to := rooms.far_spot(room)
	var along := (to - from).normalized()
	var across := along.cross(Vector3.UP)
	var inner := room.area.grow(-0.12)
	var spots: Array[Vector3] = []
	for i in count:
		var spot := from.lerp(to, randf()) + across * clampf(randfn(0.0, 0.2), -0.6, 0.6)
		if inner.has_point(Vector2(spot.x, spot.z)) and not rooms.is_soft(spot) and not game.house.is_low(spot):
			spots.append(spot + Vector3.UP * 0.0035)
	var grains := ChangingHouse.rice_mesh(spots)
	room.node.add_child(grains)


# --- O banho --------------------------------------------------------------------

## A banheira cheia, como no começo, e as pegadas que acabam na borda dela. A luz falha, e
## a casa volta ao normal com quem joga ainda ali.
func _at_the_bath() -> void:
	game.step = "banho"
	var tub := game.house.at("tub", Vector3(0.0, 0.45, 0.2))
	var time := 0.0
	while rooms.beyond != null and time < 6.0:
		time += get_process_delta_time()
		await game.next_frame()
	if rooms.beyond != null:
		await rooms.close_behind()
	time = 0.0
	while time < 6.0:
		time += get_process_delta_time()
		await game.next_frame()
		if time > 1.2 and can_see(rooms.current.node.transform * tub):
			break
	await game.wait(2.2)
	game.play_at(RoundSounds.splash(), rooms.current.node.transform * tub, -4.0)
	await game.wait(0.5)
	await game.blackout(0.7)
	game.echo_steps = false
	rooms.finish()
	game.house.changed = false
	game.resume_spots()
	if not game.flags.swapped and game.doll._arm_left.visible:
		game.doll.lose_arm().free()
	await game.wait(0.4)
	game.set_mood(Game.Mood.MAZE)
