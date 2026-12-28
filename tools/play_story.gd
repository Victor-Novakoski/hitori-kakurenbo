## Joga a história inteira com teclas simuladas e confere luz e lanterna.
## Uso: godot --headless --path . --fixed-fps 60 --script tools/play_story.gd -- <memória.json> <plano 0|1|2> <pasta de fotos ou ->
## A memória é um arquivo de teste: nunca aponte para a do jogador.
extends SceneTree
# uso: -- <arquivo memoria> <plano> <pasta de fotos ou ->
var g: Node; var plan := 0; var shots := ""; var n := 0; var t0 := 0; var log_step := ""
var pts: Array[Vector3] = []
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); Memory.path = a[0]; plan = int(a[1]); shots = a[2]; run()
func key(c: int, down: bool, u := 0) -> void:
	var e := InputEventKey.new(); e.physical_keycode = c; e.keycode = c; e.unicode = u; e.pressed = down; Input.parse_input_event(e)
func secs(s: float) -> void: await create_timer(s, true, true).timeout
func tap(c: int) -> void:
	key(c,true); await secs(.07); key(c,false); await secs(.05)
func shot(nm: String) -> void:
	if shots == "-": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%02d_%s.png" % [shots,n,nm]); n += 1
func clear(a: Vector3, b: Vector3) -> bool:
	a.y = .3; b.y = .3
	if a.distance_to(b) < .05: return true
	var side := (b-a).normalized().cross(Vector3.UP)*.25
	for s in [side,-side]:
		if not g.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a+s,b+s,3,[g.player.get_rid()])).is_empty(): return false
	return true
func route(t: Vector3, stop := .25) -> bool:
	var a := AStar3D.new(); var all := pts.duplicate(); all.append(g.player.global_position); all.append(t)
	for i in all.size(): a.add_point(i,Vector3(all[i].x,0,all[i].z))
	for i in all.size():
		for j in range(i): if clear(all[i],all[j]): a.connect_points(i,j)
	var path := a.get_point_path(all.size()-2,all.size()-1)
	if path.is_empty(): print("  SEM CAMINHO para ", t, " de ", g.player.global_position); return false
	for q in path:
		if not await walk(q, stop if q == path[-1] else .15): print("  TRAVOU em ", g.player.global_position, " indo a ", q); return false
	return true
func check_light(where: String) -> void:
	await secs(.6); g._phone.visible = true; await secs(.1)
	print("  luz em ", where, ": casa=%.2f ambiente=%.2f lanterna=%.2f " % [g._light[0], g._light[1], g._phone.light_energy], "OK" if g._light[0] > 0 and g._phone.light_energy > 0 else "ESCURO!")
	g._phone.visible = false; await tap(KEY_F); await secs(.1); print("  F liga a lanterna: ", "OK" if g._phone.visible else "NAO LIGOU")
func walk(t: Vector3, stop := .2, limit := 14.0) -> bool:
	var p: Player = g.player; key(KEY_W,true); var ok := false; var time := 0.0
	while time < limit:
		var o := t-p.global_position; o.y = 0
		if o.length() < stop: ok = true; break
		if p.can_look: p.rotation.y = atan2(-o.x,-o.z)
		if not Input.is_action_pressed("move_forward"): key(KEY_W,true)
		await physics_frame; time += 1.0/60
	key(KEY_W,false); return ok
func aim(t: Vector3) -> void:
	var o: Vector3 = t-g.player.camera.global_position
	g.player.rotation.y = atan2(-o.x,-o.z); g.player.camera.rotation.x = atan2(o.y,Vector2(o.x,o.z).length()); await secs(.1)
func use(id: String) -> bool:
	for s in g._spots:
		if s.id == id:
			var to: Vector3 = s.at; var near := {"pc":Vector3(-7,0,6.9),"boneco":Vector3(-7.2,0,-2.7),"costura":Vector3(-7.2,0,-3.1),"arroz":Vector3(2.0,0,-7.2),"linha":Vector3(5.0,0,-3.2),"banheira":Vector3(6.6,0,-7.2),"furar":Vector3(6.6,0,-7.2),"tv":Vector3(-2.6,0,-7.1),"porta":Vector3(-2.6,0,7.1)}
			if not await route(near[id]): return false
			await aim(to); var r: Dictionary = g._spot_in_reach()
			if r.is_empty() or r.id != id: print("  ALVO ERRADO ", id, " -> ", r.get("id","nada"))
			await tap(KEY_E); return true
	print("  SEM PONTO ", id); return false
func talk(until: Callable) -> void:
	var t: Terminal = g.terminal; var time := 0.0
	while not until.call() and time < 90:
		await secs(.1); time += .1
		if not t.visible: continue
		if t._input_line.visible:
			if t._forced != "":
				for i in 3: await tap(KEY_K)
			else:
				t._input_line.text = ("Bia" if plan != 1 else "vc não sabe nem eu") if g.your_name == "" else ("Momo" if g.doll_name == "" else "não sei"); await secs(.3); await shot("digitando"); t._input_line.text_submitted.emit(t._input_line.text)
		elif t._choices.get_child_count() > 1:
			await secs(.2); await tap(KEY_1 if plan % 2 == 0 else KEY_2); await secs(.3)
		if plan == 1 and t.visible and not t._lines.is_empty() and "não olha para trás" in t._lines[-1]:
			await shot("nao_olha"); await tap(KEY_TAB); await secs(.5); await shot("olhou"); await secs(1.6); await shot("eu_pedi")
	if time >= 90: print("  CONVERSA PAROU"); quit()
func run() -> void:
	seed(plan); change_scene_to_file("res://scenes/story_slice.tscn"); await secs(.4); g = current_scene; g.terminal.haste = .35
	for a in [-1.0,1.0]:
		for v in [[a*6.3,-2.2],[a*6.3,2.2],[a*2.2,-6.1],[a*2.2,6.1],[a*6.1,-6.1],[a*6.1,6.1],[a*3.6,-3.6],[a*3.6,3.6],[a*3.6,-2.2],[a*3.6,2.2],[a*2.2,-3.6],[a*2.2,3.6],[a*4.9,-2.2],[a*4.9,2.2],[a*2.2,-4.9],[a*2.2,4.9],[a*4.9,-6.3],[a*4.9,6.3],[a*3.7,-6.3],[a*3.7,6.3],[a*6.3,-4.9],[a*6.3,4.9],[a*6.3,-3.7],[a*6.3,3.7],[a*.7,-7.2],[a*.7,7.2],[a*7.2,-.7],[a*7.2,.7],[a*7.2,-1.6],[a*3.6,0],[0,a*3.6]]: pts.append(Vector3(v[0],0,v[1]))
	await secs(3); await shot("chegada")
	if plan != 1: await use("porta")
	await use("pc"); await talk(func(): return g.terminal.can_leave and g.step == "itens"); await secs(.5); await shot("conversa1"); print("pc1 ok nome=", g.your_name); await tap(KEY_ESCAPE)
	for i in ["boneco","arroz","linha"]: await use(i); await secs(.2)
	await shot("itens"); await use("costura"); await talk(func(): return g.step == "banheira"); print("costura ok boneco=", g.doll_name, " unha_propria=", g.used_own_nail)
	await use("banheira"); await secs(.5); await shot("na_agua"); await use("tv"); await secs(3); await shot("tv_ligada")
	var c := 0.0
	while g.step == "contando" and c < 40: await tap(KEY_E); await secs(.6); c += .75
	print("contagem ok ", g.step); await use("furar"); await secs(.3)
	for i in [1,5,3][plan]: await tap(KEY_E); await secs(.2)
	await check_light("banheiro"); await shot("furou"); await route(Vector3(2.2,0,-6.1)); await secs(.5); await route(Vector3(-2.2,0,6.1)); print("furadas=", g.stabs, " passo=", g.step)
	await use("pc"); await talk(func(): return g.step == "esconder"); await secs(.2); print("pc2 ok olhou=", g.looked)
	if plan == 0: await route(Vector3(-3.6,0,3.6)); await aim(g.doll.global_position); await shot("do_outro_lado"); await secs(.3); print("viu=", g.doll.is_seen()); g.player.rotation.y += PI; await secs(1); print("sumiu=", not g.doll.visible)
	if plan != 2:
		var h: Marker3D = g._hideouts.get_node("GuestWardrobeSpot"); await route(h.get_node("Front").global_position); await aim(h.global_position); await tap(KEY_E); await secs(.3); print("escondido=", g.player.is_hidden)
	var w := 0.0
	while g.step != "mudar" and w < 70:
		await secs(.5); w += .5
		if g.doll.visible and g.step == "escuro" and n < 90: await shot("no_escuro"); await secs(3)
	print("desfecho=", g.outcome, " passo=", g.step); await tap(KEY_E); await secs(.3); await route(Vector3(-4.9,0,2.2)); await walk(Vector3(-3.6,0,2.2)); await secs(1.0); print("labirinto=", g.step, " mudou=", g.house.changed); await check_light("corredor"); await shot("corredor")
	var ring := [Vector3(-3.6,0,-3.6),Vector3(3.6,0,-3.6),Vector3(3.6,0,3.6),Vector3(-3.6,0,3.6)]; var i := 0
	while g.step == "labirinto" and i < 14:
		if not await walk(ring[i%4], .3): print("  PRESO no corredor ", g.player.global_position); break
		await aim(ring[(i+1)%4]+Vector3.UP); await secs(.3); await shot("quina%d" % g.house.corridors); i += 1
	await check_light("volta"); await aim(Vector3(g.player.global_position.x*.3,1.2,g.player.global_position.z)); await shot("volta"); print("corredores=", g.house.corridors, " passo=", g.step)
	await use("pc"); await talk(func(): return g.step == "reflexo"); print("pc3 ok"); await secs(9.5); await shot("reflexo"); w = 0.0
	while g.step != "fim" and w < 20: await secs(.5); w += .5
	print("FIM passo=", g.step, " tempo=%.0fs memoria=" % (Time.get_ticks_msec()/1000.0), Memory.load_all()); await shot("fim"); quit()
