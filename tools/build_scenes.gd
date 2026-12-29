## Gera as cenas da casa, do boneco e do jogo. Sobrescreve scenes/*.tscn e
## as teclas em project.godot: ajuste feito à mão no editor se perde.
## Uso: godot --headless --path . --script tools/build_scenes.gd
extends SceneTree
var root_node: Node3D
const HousePlan := preload("res://tools/house_plan.gd")
func add(parent: Node, n: Node, nm: String, pos := Vector3.ZERO) -> Node:
	n.name = nm; parent.add_child(n); n.owner = root_node
	if n is Node3D: n.position = pos
	return n
## Contorno escuro: a legenda branca some sobre a luz da lanterna na parede.
func outlined(label: Control) -> void:
	label.add_theme_color_override("font_outline_color",Color(0,0,0,.7)); label.add_theme_constant_override("outline_size",6)

func save(path: String) -> void:
	var ps := PackedScene.new(); assert(ps.pack(root_node) == OK); print(path, " ", ResourceSaver.save(ps, path))
func key(action: String, codes: Array) -> void:
	var ev := []
	for c in codes:
		var e := InputEventKey.new(); e.physical_keycode = c; e.device = -1; ev.append(e)
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": ev})
func _init() -> void:
	house(); make_doll(); game(); menu()
	key("move_forward", [KEY_W, KEY_UP]); key("move_back", [KEY_S, KEY_DOWN]); key("move_left", [KEY_A, KEY_LEFT]); key("move_right", [KEY_D, KEY_RIGHT])
	key("interact", [KEY_E]); key("restart", [KEY_R]); key("light", [KEY_F])
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/menu.tscn")
	print("proj ", ProjectSettings.save()); quit()
# a planta e a montagem da casa estao em tools/house_plan.gd
func house() -> void:
	root_node = HousePlan.new().build(); save("res://scenes/house.tscn")
# poe um no medido a partir de um lugar da casa, com o giro dele. Ver at() em scripts/changing_house.gd
func beside(n: Node3D, place: String, offset: Vector3, turn := 0.0) -> void:
	var to: Node3D = root_node.get_node("House/Places/"+place); n.position = to.transform*offset; n.rotation.y = wrapf(to.rotation.y+turn,-PI,PI)
# O modelo sai de tools/blender/doll.py; Head, ArmLeft e ArmRight ja vem com o pivo
# no lugar. Texto e nao PackedScene.pack(): o pack copiaria a malha para a cena.
func make_doll() -> void:
	var path := "res://scenes/doll.tscn"; var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("""[gd_scene format=3]

[ext_resource type="PackedScene" path="res://assets/doll/doll.glb" id="1_model"]
[ext_resource type="Script" path="res://scripts/doll.gd" id="2_script"]

[node name="Doll" instance=ExtResource("1_model")]
script = ExtResource("2_script")
"""); file.close()
	var d: Node = load(path).instantiate()
	for part in ["Head","ArmLeft","ArmRight"]: assert(d.get_node(part) is Node3D)
	d.free(); print(path)
func inst(p: String, nm: String, pos: Vector3) -> Node3D:
	var n: Node3D = load(p).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); return add(root_node,n,nm,pos)
func full(c: Control) -> void: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
# a lua do ceu fica de onde vem a luz "Moon"
func night_sky() -> Sky:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/night_sky.gdshader"); m.set_shader_parameter("moon_direction",Basis.looking_at(HousePlan.MOON_WAY).z)
	var s := Sky.new(); s.sky_material = m; s.radiance_size = Sky.RADIANCE_SIZE_32; return s
func night(r: Node) -> void:
	var e := Environment.new(); e.background_mode = Environment.BG_SKY; e.sky = night_sky(); e.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.3,.4,.6); e.ambient_light_energy = .13; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.7; e.ssao_enabled = true; e.ssao_intensity = 2.5; e.glow_enabled = true; e.glow_intensity = .5; e.glow_bloom = .05; e.volumetric_fog_enabled = true; e.volumetric_fog_density = .018; e.volumetric_fog_albedo = Color(.6,.65,.7); e.volumetric_fog_length = 20; e.volumetric_fog_sky_affect = .25
	var we := WorldEnvironment.new(); we.environment = e; add(r,we,"WorldEnvironment")
func film_and_black(ui: Node) -> void:
	var fm := ColorRect.new(); var fs := ShaderMaterial.new(); fs.shader = load("res://shaders/film.gdshader"); fm.material = fs; add(ui,fm,"Film"); full(fm)
	var bl := ColorRect.new(); bl.color = Color(0,0,0,0); add(ui,bl,"Black"); full(bl)
# a tela inicial: a casa vista do jardim, sem jogador nem boneco
func menu() -> void:
	root_node = Node3D.new(); root_node.name = "Menu"; var r := root_node
	r.set_script(load("res://scripts/menu/main_menu.gd"))
	night(r); inst("res://scenes/house.tscn","House",Vector3.ZERO)
	var c := Camera3D.new(); c.fov = 52; c.cull_mask = 1; c.near = .03; add(r,c,"Camera"); c.current = true; beside(c,"garden",Vector3(1.0,1.7,3.0))
	# vira para a esquerda: a casa fica do lado livre do texto
	c.basis = Basis.looking_at(Vector3(-2.5,0,-7.3)).rotated(Vector3.UP,.4)
	var dr := AudioStreamPlayer.new(); dr.volume_db = -50; add(r,dr,"Drone")
	var ui := CanvasLayer.new(); add(r,ui,"Ui"); film_and_black(ui); ui.get_node("Black").color.a = 1.0
	save("res://scenes/menu.tscn")
func game() -> void:
	root_node = Node3D.new(); root_node.name = "Game"; var r := root_node
	r.set_script(load("res://scripts/game.gd"))
	night(r)
	inst("res://scenes/house.tscn","House",Vector3.ZERO)
	inst("res://scenes/doll.tscn","Doll",Vector3.ZERO)
	var start := Marker3D.new(); add(r,start,"Start"); beside(start,"front_door",Vector3(0,.02,1.57),PI)
	var p := CharacterBody3D.new(); p.set_script(load("res://scripts/player.gd")); p.collision_mask = 3; add(r,p,"Player"); beside(p,"front_door",Vector3(0,.02,1.57),PI)
	var c := Camera3D.new(); c.fov = 70; c.cull_mask = 1; c.near = .03; add(p,c,"Camera",Vector3(0,1.45,0)); c.current = true
	var pl := SpotLight3D.new(); pl.light_color = Color(.85,.92,1); pl.light_energy = 1.6; pl.spot_range = 8; pl.spot_angle = 34; pl.spot_attenuation = 1.1; pl.shadow_enabled = true; pl.visible = false; add(c,pl,"PhoneLight",Vector3(.12,-.16,0))
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = .24; cap.height = 1.6; cs.shape = cap; add(p,cs,"Shape",Vector3(0,.8,0))
	var ps := AudioStreamPlayer.new(); ps.volume_db = -13; add(p,ps,"Steps")
	var v := AudioStreamPlayer3D.new(); v.unit_size = 5; v.volume_db = -4; add(r,v,"Knock")
	var dr := AudioStreamPlayer.new(); dr.volume_db = -50; add(r,dr,"Drone")
	var b := AudioStreamPlayer.new(); b.volume_db = -20; add(r,b,"Breath")
	var g := AudioStreamPlayer.new(); g.volume_db = 0; add(r,g,"Sting")
	var ui := CanvasLayer.new(); add(r,ui,"Ui")
	film_and_black(ui)
	var t := RichTextLabel.new(); t.bbcode_enabled = true; t.scroll_active = false; t.add_theme_font_size_override("normal_font_size",38); t.add_theme_color_override("default_color",Color(.85,.8,.75,.92)); outlined(t); add(ui,t,"HerText"); full(t); t.anchor_top = .74
	var th := Label.new(); th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; th.add_theme_font_size_override("font_size",24); th.modulate = Color(1,1,1,0); outlined(th); add(ui,th,"Thought"); full(th); th.anchor_top = .78; th.offset_left = 200; th.offset_right = -200
	var nt := Label.new(); nt.add_theme_font_size_override("font_size",19); nt.modulate = Color(1,1,1,.6); outlined(nt); add(ui,nt,"Notes"); nt.position = Vector2(40,34)
	var hi := Label.new(); hi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hi.add_theme_font_size_override("font_size",20); outlined(hi); add(ui,hi,"Hint"); full(hi); hi.anchor_top = .9
	var en := Label.new(); en.text = "Fim do trecho\n\n[R] De novo     [Esc] Sair"; en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; en.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; en.add_theme_font_size_override("font_size",24); en.visible = false; add(ui,en,"Ending"); full(en)
	var tm := Control.new(); tm.set_script(load("res://scripts/terminal.gd")); add(ui,tm,"Terminal"); ui.move_child(tm,2)
	# reflexo do monitor apagado: uma camera onde fica a tela
	var sv := SubViewport.new(); sv.size = Vector2i(1280,720); sv.render_target_update_mode = SubViewport.UPDATE_DISABLED; add(r,sv,"Reflection")
	var rc := Camera3D.new(); rc.fov = 62; add(sv,rc,"Camera"); beside(rc,"computer",Vector3(0,1.1,.25),PI)
	var you: Node3D = load("res://assets/furniture/you.glb").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); add(sv,you,"You"); beside(you,"computer",Vector3(.12,-.13,1.05),PI)
	var fl := OmniLight3D.new(); fl.light_energy = .55; fl.shadow_enabled = true; fl.omni_range = 1.6; fl.light_color = Color(.45,.95,.75); fl.visible = false; add(sv,fl,"FaceLight"); beside(fl,"computer",Vector3(-.3,.78,.6))
	var pg := AudioStreamPlayer3D.new(); pg.unit_size = 7; add(r,pg,"Ping"); beside(pg,"computer",Vector3(0,1,.15))
	var es := AudioStreamPlayer3D.new(); es.unit_size = 4; add(r,es,"EchoSteps")
	save("res://scenes/game.tscn")
