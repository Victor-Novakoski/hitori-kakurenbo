class_name Diary
extends Node
## O diário dela no quarto das crianças e seis folhas arrancadas pela casa, achadas
## fora de ordem do capítulo 1 ao 3. Quem lê todas consegue montar o nome dela, que
## não está escrito em lugar nenhum: é para o jogador escrever, no final secreto.
## Folha achada vai para game.flags.pages, por id, e passa a ser relida no diário.
## Não há marcador, contagem nem aviso do que falta, e nada depende de achar.
## As folhas são desenhadas em tools/blender/diary.py.

const TOTAL := 6
## id: [capítulo em que aparece, lugar, desvio, giro]. O giro em y é em relação ao
## lugar. As de rodada só chegam com rest().
const PAGES := {
	# Em pé na beira da estante do escritório.
	"ultima": [1, "bookshelf", Vector3(-0.12, 1.045, 0.155), Vector3(1.36, 0.0, 0.0)],
	# Na almofada diante do altar.
	"luz": [1, "cushion", Vector3(-0.04, 0.112, -0.02), Vector3(0.0, 2.85, 0.0)],
	# No balcão da cozinha, ao lado do arroz.
	"cabana": [2, "counter", Vector3(-0.34, 0.843, 0.16), Vector3(0.0, 0.25, 0.0)],
	# No futon das visitas.
	"lenco": [3, "guest_futon", Vector3(-0.25, 0.15, 0.15), Vector3(0.0, 2.2 - PI, 0.0)],
	# Na mesa baixa da sala da TV.
	"achou": [3, "low_table", Vector3(0.08, 0.402, 0.18), Vector3(0.0, 0.35, 0.0)],
	# No tatame, diante da TV.
	"convite": [3, "tv", Vector3(-0.02, 0.004, 1.25), Vector3(0.0, -0.2, 0.0)],
}
## Na casa japonesa o futon das visitas está dobrado: a folha fica em cima, ao lado do travesseiro.
const ON_FOLDED_FUTON := Vector3(0.32, 0.26, 0.05)
## A folha que cada respiro traz.
const REST_PAGES: Array[String] = ["achou", "convite"]
## [lugar, desvio, giro]
const BOOK_AT := ["kids_room", Vector3(-0.9, 0.002, 0.2), Vector3(0.0, 0.35, 0.0)]
const LAMP_AT := ["low_table", Vector3(0.3, 0.4, -0.18), Vector3(0.0, 0.3, 0.0)]

var game: Game

var _sheets := {}
## Guardados para a folha recolhida não levar o material junto antes de sair da cena.
var _papers := {}
var _book: Node3D
var _lamp: Node3D
## Nada disto existia em 2007: some quando o jogador senta para a última conversa.
var _leaves_when_seated := false


func _process(_delta: float) -> void:
	if _leaves_when_seated and game.seated:
		_leaves_when_seated = false
		_clear()


## Chamada no começo de cada capítulo, inclusive ao continuar ou começar direto
## nele. Põe na casa o diário e as folhas que já teriam aparecido até [param chapter]
## e não foram achadas. O capítulo 5 é jogado como ela, noutros anos: não há nada.
func prepare(chapter: int) -> void:
	_leaves_when_seated = chapter == 4
	if chapter == 5:
		_clear()
		return
	_put_book()
	for id: String in PAGES:
		if PAGES[id][0] < chapter or PAGES[id][0] == chapter and id not in REST_PAGES:
			_put_page(id)


## Respiro na sala da TV depois da rodada 1 ou 2 (await até o jogador apagar a
## luminária, o ponto "respiro"). Devolve o som como estava e não mexe na luz da casa.
func rest(after_round: int) -> void:
	# Quem começou direto na terceira rodada ainda acha a folha do primeiro respiro.
	for i in clampi(after_round, 0, REST_PAGES.size()):
		_put_page(REST_PAGES[i])
	if _lamp == null:
		_lamp = _put_model("night_lamp", LAMP_AT[0], LAMP_AT[1], LAMP_AT[2])
	var part := game.make_part("res://scripts/diary/rest.gd") as DiaryRest
	part.lamp = _lamp
	part.after_round = after_round
	await part.play()
	game.drop_part(part)


## Quantas páginas e desenhos já foram achados, de TOTAL.
func found() -> int:
	return game.flags.pages.size()


func _put_book() -> void:
	if _book != null:
		return
	_book = _put_model("diary_book", BOOK_AT[0], BOOK_AT[1], BOOK_AT[2], "diary")
	game.add_spot("diario", _book.global_position + Vector3.UP * 0.02, "Ler", _read_book)


func _put_page(id: String) -> void:
	if _sheets.has(id) or id in game.flags.pages:
		return
	_sheets[id] = _put_model("diary_page", PAGES[id][1], PAGES[id][2], PAGES[id][3], id)
	game.add_spot("pagina_" + id, _sheets[id].global_position, "Olhar", _take_page.bind(id))


func _take_page(id: String) -> void:
	game.remove_spot("pagina_" + id)
	_sheets[id].queue_free()
	_sheets.erase(id)
	game.flags.pages.append(id)
	_save_found()
	_read([id], "Guardar")


## O diário e, depois dele, as folhas já achadas, na ordem em que foram achadas.
func _read_book() -> void:
	_read(["diary"] + game.flags.pages.filter(func(id: String) -> bool: return PAGES.has(id)), "Fechar")


func _read(ids: Array, last: String) -> void:
	var textures: Array[Texture2D] = []
	for id: String in ids:
		textures.append(_texture(id))
	var reader := DiaryReader.new()
	game.clear_thought()
	game.ui.add_child(reader)
	# A pausa para o jogo, mas não o ambiente: silêncio de repente seria um susto.
	var ambient: Array[Node] = [game.tv_sound, game.drone]
	for source in ambient:
		source.process_mode = PROCESS_MODE_ALWAYS
	await reader.read(textures, last)
	for source in ambient:
		source.process_mode = PROCESS_MODE_INHERIT


## Fechar o jogo no meio do capítulo não perde a folha: ela entra no salvamento já
## feito no começo dele.
func _save_found() -> void:
	var save: Dictionary = game.memory.get("saves", {}).get(str(game.chapter), {})
	if not save.is_empty():
		save.flags.pages = game.flags.pages.duplicate()
		Memory.save_all(game.memory)


func _clear() -> void:
	game.remove_spot("diario")
	for id: String in _sheets:
		game.remove_spot("pagina_" + id)
	for item: Node3D in _sheets.values() + [_book, _lamp]:
		if item != null:
			item.queue_free()
	_sheets.clear()
	_book = null
	_lamp = null


func _texture(id: String) -> Texture2D:
	return load("res://assets/diary/%s.webp" % id)


func _put_model(file: String, place: String, offset: Vector3, turn: Vector3, page := "") -> Node3D:
	var item: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate()
	game.house.add_child(item)
	if place == "guest_futon" and not game.house.rooms.is_empty():
		offset = ON_FOLDED_FUTON
	item.global_position = game.house.at(place, offset)
	item.rotation = Vector3(turn.x, game.house.facing(place, turn.y), turn.z)
	for part: MeshInstance3D in item.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in part.mesh.get_surface_count():
			if part.mesh.surface_get_material(i).resource_name == "Page":
				part.set_surface_override_material(i, _paper(page))
	return item


func _paper(page: String) -> StandardMaterial3D:
	if _papers.has(page):
		return _papers[page]
	var material := StandardMaterial3D.new()
	_papers[page] = material
	material.albedo_texture = _texture(page)
	material.roughness = 0.95
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
