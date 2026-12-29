## Gera as cenas da casa, do boneco e do jogo. Sobrescreve scenes/*.tscn e
## as teclas em project.godot: ajuste feito à mão no editor se perde.
## Uso: godot --headless --path . --script tools/build_scenes.gd
extends SceneTree
var root_node: Node3D
func mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m
func add(parent: Node, n: Node, nm: String, pos := Vector3.ZERO) -> Node:
	n.name = nm; parent.add_child(n); n.owner = root_node
	if n is Node3D: n.position = pos
	return n
func box(parent: Node, nm: String, pos: Vector3, size: Vector3, m: Material, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = size; mi.mesh = b; mi.material_override = m
	add(parent, mi, nm, pos)
	if solid:
		var body := StaticBody3D.new(); add(mi, body, "Body")
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; add(body, cs, "Shape")
	return mi
# parede pelo retangulo x0..x1, z0..z1, y0..y1
## Contorno escuro: a legenda branca some sobre a luz da lanterna na parede.
func outlined(label: Control) -> void:
	label.add_theme_color_override("font_outline_color",Color(0,0,0,.7)); label.add_theme_constant_override("outline_size",6)


func wall(p: Node, nm: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, m: Material) -> void:
	box(p, nm, Vector3((x0+x1)/2,(y0+y1)/2,(z0+z1)/2), Vector3(x1-x0,y1-y0,z1-z0), m)
func save(path: String) -> void:
	var ps := PackedScene.new(); assert(ps.pack(root_node) == OK); print(path, " ", ResourceSaver.save(ps, path))
func key(action: String, codes: Array) -> void:
	var ev := []
	for c in codes:
		var e := InputEventKey.new(); e.physical_keycode = c; e.device = -1; ev.append(e)
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": ev})
func _init() -> void:
	house(); new_house(); make_doll(); game(); menu()
	key("move_forward", [KEY_W, KEY_UP]); key("move_back", [KEY_S, KEY_DOWN]); key("move_left", [KEY_A, KEY_LEFT]); key("move_right", [KEY_D, KEY_RIGHT])
	key("interact", [KEY_E]); key("restart", [KEY_R]); key("light", [KEY_F])
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/menu.tscn")
	print("proj ", ProjectSettings.save()); quit()
func omni(p: Node, nm: String, pos: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new(); l.light_color = c; l.light_energy = e; l.omni_range = r; l.shadow_enabled = true; add(p,l,nm,pos)
const D := .48
func seg(p: Node, nm: String, along_x: bool, at: float, a: float, c: float, y0: float, y1: float, m: Material) -> void:
	if c - a < .02: return
	if along_x: wall(p,nm,a,c,at-.05,at+.05,y0,y1,m)
	else: wall(p,nm,at-.05,at+.05,a,c,y0,y1,m)
func doored(p: Node, nm: String, along_x: bool, at: float, a: float, c: float, doors: Array, m: Material, lintel: Material) -> void:
	var from := a; var n := 0
	for d in doors:
		seg(p,"%s%d"%[nm,n],along_x,at,from,d-D,0,2.4,m); seg(p,"%sTop%d"%[nm,n],along_x,at,d-D,d+D,1.95,2.4,lintel); from = d+D; n += 1
	seg(p,"%s%d"%[nm,n],along_x,at,from,c,0,2.4,m)
# movel feito em tools/blender/furniture.py ou props.py; a colisao continua sendo uma caixa simples
func model(p: Node, nm: String, file: String, pos: Vector3, yaw := 0.0) -> void:
	var m: Node3D = load("res://assets/furniture/%s.glb" % file).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); add(p,m,nm,pos); m.rotation.y = yaw
func solid(p: Node, nm: String, pos: Vector3, size: Vector3, layer := 1) -> void:
	var b := StaticBody3D.new(); add(p,b,nm,pos); b.collision_layer = layer
	var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; add(b,c,"Shape")
func wardrobe(h: Node, nm: String, pos: Vector3, yaw: float) -> void:
	var w := add(h,Node3D.new(),nm,pos); w.rotation.y = yaw
	model(w,"Model","wardrobe",Vector3.ZERO)
	solid(w,"Left",Vector3(-.54,.95,0),Vector3(.04,1.9,.7)); solid(w,"Right",Vector3(.54,.95,0),Vector3(.04,1.9,.7)); solid(w,"Top",Vector3(0,1.92,0),Vector3(1.12,.04,.7)); solid(w,"Front",Vector3(0,.95,.35),Vector3(1.06,1.9,.03),2)
	var out := Vector3(0,0,1).rotated(Vector3.UP,yaw)
	hide_spot(h.get_node("Hideouts"),nm+"Spot",pos+Vector3(0,1.02,0),yaw+PI,pos+out*1.15,pos)
func glass(h: Node, nm: String, along_x: bool, at: float, a: float, c: float, gm: Material, wood: Material) -> void:
	var mid := (a+c)/2; var len := c-a
	var g := box(h,nm,Vector3(mid,1.1,at) if along_x else Vector3(at,1.1,mid),Vector3(len,2.1,.02) if along_x else Vector3(.02,2.1,len),gm)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.get_node("Body").collision_layer = 2
	var n := int(round(len/1.0))
	for i in n+1:
		var t := a+len*i/n; box(h,"%sPost%d"%[nm,i],Vector3(t,1.2,at) if along_x else Vector3(at,1.2,t),Vector3(.06,2.4,.06),wood,false)
	for y in [.06,.8,2.12]: box(h,"%sRail%d"%[nm,int(y*100)],Vector3(mid,y,at) if along_x else Vector3(at,y,mid),Vector3(len,.04,.05) if along_x else Vector3(.05,.04,len),wood,false)
func surf(c: Color, rough: float, kind: int) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/surface.gdshader"); m.set_shader_parameter("base_color",c); m.set_shader_parameter("base_roughness",rough); m.set_shader_parameter("kind",kind); return m
func house() -> void:
	root_node = Node3D.new(); root_node.name = "House"; var h := root_node; h.set_script(load("res://scripts/changing_house.gd"))
	var plaster := surf(Color(0.46,0.42,0.34),.95,0); var wood := surf(Color(0.2,0.115,0.07),.65,1); var plank := surf(Color(0.3,0.19,0.115),.5,3); var tatami := surf(Color(0.5,0.48,0.29),.9,2); var cm := surf(Color(0.24,0.17,0.11),.85,3); var tile := surf(Color(0.4,0.48,0.48),.3,4); var stone := surf(Color(.34,.35,.35),.95,5); var soil := surf(Color(.12,.14,.09),1,5);
	var gm := mat(Color(.6,.75,.85,.07),.05); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add(h,Node3D.new(),"Hideouts")
	# pisos: anel de comodos e varanda interna (engawa)
	wall(h,"FloorN",-8.3,8.3,-8.3,-4.3,-.1,0,tatami); wall(h,"FloorS",-8.3,8.3,4.3,8.3,-.1,0,tatami); wall(h,"FloorW",-8.3,-4.3,-4.3,4.3,-.1,0,tatami); wall(h,"FloorE",4.3,8.3,-4.3,4.3,-.1,0,tatami)
	wall(h,"EngawaN",-4.3,4.3,-4.3,-3,-.1,0,plank); wall(h,"EngawaS",-4.3,4.3,3,4.3,-.1,0,plank); wall(h,"EngawaW",-4.3,-3,-3,3,-.1,0,plank); wall(h,"EngawaE",3,4.3,-3,3,-.1,0,plank)
	wall(h,"BathFloor",4.35,8.25,-8.25,-4.35,0,.004,tile); wall(h,"KitchenFloor",.05,4.25,-8.25,-4.35,0,.004,plank); wall(h,"LaundryFloor",-8.25,-4.35,-8.25,-4.35,0,.004,tile); wall(h,"StoreFloor",4.35,8.25,4.35,8.25,0,.004,plank); wall(h,"Garden",-3,3,-3,3,-.12,-.01,soil)
	wall(h,"CeilN",-8.4,8.4,-8.4,-3,2.4,2.5,cm); wall(h,"CeilS",-8.4,8.4,3,8.4,2.4,2.5,cm); wall(h,"CeilW",-8.4,-3,-3,3,2.4,2.5,cm); wall(h,"CeilE",3,8.4,-3,3,2.4,2.5,cm)
	seg(h,"OutN",true,-8.35,-8.4,8.4,0,2.4,plaster); seg(h,"OutS",true,8.35,-8.4,8.4,0,2.4,plaster); seg(h,"OutW",false,-8.35,-8.3,8.3,0,2.4,plaster); seg(h,"OutE",false,8.35,-8.3,8.3,0,2.4,plaster)
	doored(h,"LineN",true,-4.3,-8.3,8.3,[-6.3,-2.2,2.2,6.3],plaster,wood); doored(h,"LineS",true,4.3,-8.3,8.3,[-6.3,-2.2,2.2,6.3],plaster,wood)
	doored(h,"LineW",false,-4.3,-8.3,8.3,[-6.3,-2.2,2.2,6.3],plaster,wood); doored(h,"LineE",false,4.3,-8.3,8.3,[-6.3,-2.2,2.2,6.3],plaster,wood)
	doored(h,"SplitN",false,0,-8.3,-4.3,[-7.2],plaster,wood); doored(h,"SplitS",false,0,4.3,8.3,[7.2],plaster,wood); doored(h,"SplitW",true,0,-8.3,-4.3,[-7.2],plaster,wood); doored(h,"SplitE",true,0,4.3,8.3,[7.2],plaster,wood)
	# paineis de papel virados para a varanda
	var paper := mat(Color(0.35,0.4,0.45)); paper.emission_enabled = true; paper.emission = Color(0.55,0.7,0.9); paper.emission_energy_multiplier = .28
	var first := true
	for sx in [-1.0,1.0]:
		var nm := "ShojiPaper" if first else "ShojiPaperB"; first = false
		box(h,nm,Vector3(sx*4.24,.97,0),Vector3(.02,1.9,3.2),paper,false)
		for i in 9: box(h,"%sV%d"%[nm,i],Vector3(sx*4.22,.97,-1.6+i*.4),Vector3(.02,1.9,.03),wood,false)
		for i in 6: box(h,"%sH%d"%[nm,i],Vector3(sx*4.22,.05+i*.37,0),Vector3(.02,.02,3.2),wood,false)
	glass(h,"GlassN1",true,-3,-3,-.6,gm,wood); glass(h,"GlassN2",true,-3,.6,3,gm,wood); glass(h,"GlassS1",true,3,-3,-.6,gm,wood); glass(h,"GlassS2",true,3,.6,3,gm,wood); glass(h,"GlassW",false,-3,-3,3,gm,wood); glass(h,"GlassE",false,3,-3,3,gm,wood)
	# jardim
	model(h,"GardenModel","garden",Vector3.ZERO)
	model(h,"TreeModel","tree",Vector3(1.6,0,-1.4)); solid(h,"Trunk",Vector3(1.6,1.1,-1.4),Vector3(.24,2.4,.24))
	model(h,"LanternModel","stone_lantern",Vector3(1.7,0,1.5)); solid(h,"LanternBase",Vector3(1.7,.35,1.5),Vector3(.2,.7,.2))
	# sala da TV
	model(h,"Tv","tv",Vector3(-2.6,0,-8.0)); solid(h,"TvStand",Vector3(-2.6,.2,-8.0),Vector3(.9,.4,.5)); solid(h,"TvBody",Vector3(-2.6,.68,-8.02),Vector3(.68,.56,.5)); model(h,"LowTableModel","low_table",Vector3(-3.5,0,-5.3)); solid(h,"LowTable",Vector3(-3.5,.2,-5.3),Vector3(.9,.4,.7))
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/tv_static.gdshader")
	var tv := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.54,.4); tv.mesh = q; tv.material_override = sm; add(h,tv,"TvScreen",Vector3(-2.6,.7,-7.765))
	var st := AudioStreamPlayer3D.new(); st.unit_size = 5.0; st.volume_db = -12; add(tv,st,"Static")
	# cozinha, banheiro, quartos, deposito, altar, entrada, escritorio, costura, lavanderia
	model(h,"CounterModel","counter",Vector3(2.7,0,-7.98)); solid(h,"Counter",Vector3(2.7,.42,-7.98),Vector3(2.8,.84,.55)); model(h,"FridgeModel","fridge",Vector3(3.95,0,-5.0),-PI/2); solid(h,"Fridge",Vector3(3.95,.85,-5.0),Vector3(.55,1.7,.6))
	# borda baixa e agua quase nela: da para ver o rosto do boneco, e a colisao acompanha por causa de Doll.is_seen()
	model(h,"Tub","ofuro",Vector3(7.63,0,-7.38),-PI/2); solid(h,"TubFront",Vector3(7.0,.215,-7.38),Vector3(.08,.43,1.74)); solid(h,"TubSide",Vector3(7.65,.215,-6.55),Vector3(1.3,.43,.08)); box(h,"TubWater",Vector3(7.63,.335,-7.38),Vector3(1.24,.02,1.64),mat(Color(.02,.03,.035),.05),false)
	hide_spot(h.get_node("Hideouts"),"TubSpot",Vector3(7.65,.86,-7.35),PI/2,Vector3(6.3,0,-7.1),Vector3(7.5,.3,-7.35))
	wardrobe(h,"KidsWardrobe",Vector3(7.95,0,-3.3),-PI/2); model(h,"KidsDeskModel","kids_desk",Vector3(5.0,0,-3.95)); solid(h,"KidsDesk",Vector3(5.0,.35,-3.95),Vector3(1.0,.7,.5)); model(h,"KidsFuton","futon",Vector3(5.2,0,-.9)); model(h,"KidsFutonFolded","futon_folded",Vector3(5.2,0,-.9)); h.get_node("KidsFutonFolded").visible = false
	wardrobe(h,"ParentsWardrobe",Vector3(7.95,0,2.8),-PI/2); model(h,"ParentsFuton","futon_double",Vector3(5.3,0,1.1),PI)
	wardrobe(h,"StoreWardrobe",Vector3(6.6,0,7.95),PI); for i in 4:
		var cp := Vector3(7.95-.1*(i%2),.25+.5*(i/2),5.2+.55*(i%2)); model(h,"CrateModel%d"%i,"crate" if i in [0,3] else "carton",cp-Vector3(0,.25,0),-PI/2+[.0,.06,-.09,.05][i]); solid(h,"Crate%d"%i,cp,Vector3(.5,.5,.5))
	model(h,"AltarModel","altar",Vector3(2.9,0,8.0),PI); solid(h,"Altar",Vector3(2.9,.6,8.0),Vector3(.9,1.2,.5)); model(h,"Cushion","cushion",Vector3(2.9,0,6.9))
	model(h,"FrontDoorModel","front_door",Vector3(-2.6,0,8.27),PI); solid(h,"FrontDoor",Vector3(-2.6,1,8.27),Vector3(1.6,2,.06)); box(h,"Step",Vector3(-2.6,.03,7.6),Vector3(1.8,.06,.5),stone,false)
	# deixados com o bico para a porta; o par menor e o unico torto
	model(h,"ShoesMan","shoes_man",Vector3(-3.15,.06,7.6)); model(h,"ShoesWoman","shoes_woman",Vector3(-2.86,.06,7.61)); model(h,"ShoesChild","shoes_child",Vector3(-2.60,.06,7.57),PI+.12)
	model(h,"Computer","computer",Vector3(-7.0,0,7.95),PI); solid(h,"StudyDesk",Vector3(-7.0,.36,7.95),Vector3(1.3,.72,.6)); model(h,"ShelfModel","bookshelf",Vector3(-8.1,0,5.6),PI/2); solid(h,"Shelf",Vector3(-8.1,.95,5.6),Vector3(.4,1.9,1.4))
	wardrobe(h,"GuestWardrobe",Vector3(-7.95,0,2.8),PI/2); model(h,"GuestFuton","futon_double",Vector3(-5.3,0,1.1),PI)
	model(h,"SewMachine","sewing",Vector3(-7.95,0,-3.2),PI/2); solid(h,"SewTable",Vector3(-7.95,.35,-3.2),Vector3(.6,.7,1.2))
	model(h,"MannequinModel","mannequin",Vector3(-4.9,0,-3.7),-.5); solid(h,"MannequinPole",Vector3(-4.9,.4,-3.7),Vector3(.05,.8,.05))
	wardrobe(h,"LaundryWardrobe",Vector3(-5.3,0,-7.95),0.0)
	model(h,"Clothesline","clothesline",Vector3(-6.325,0,-7.4)); model(h,"WasherModel","washer",Vector3(-7.98,0,-5.15),PI/2); solid(h,"Washer",Vector3(-7.98,.4,-5.15),Vector3(.52,.8,.52))
	model(h,"WashtubModel","washtub",Vector3(-7.25,0,-4.72),PI); solid(h,"Washtub",Vector3(-7.25,.11,-4.72),Vector3(.5,.22,.5)); model(h,"BasketModel","laundry_basket",Vector3(-4.72,0,-4.75)); solid(h,"Basket",Vector3(-4.72,.15,-4.75),Vector3(.44,.3,.44))
	var cs := MeshInstance3D.new(); var cq := QuadMesh.new(); cq.size = Vector2(.32,.25); cs.mesh = cq; var cmm := mat(Color(.02,.05,.045)); cmm.emission_enabled = true; cmm.emission = Color(.25,.6,.5); cmm.emission_energy_multiplier = 1.2; cs.material_override = cmm; add(h,cs,"ComputerScreen",Vector3(-7.0,.94,7.775)); cs.rotation.y = PI
	var seat := Marker3D.new(); add(h,seat,"ComputerSeat",Vector3(-7.0,1.08,7.25)); seat.rotation.y = PI
	model(h,"ItemDoll","empty_doll",Vector3(-7.93,.701,-2.73),PI/2); model(h,"ItemRice","rice",Vector3(2.0,.841,-7.9)); model(h,"ItemThread","spool",Vector3(5.0,.701,-3.9))
	model(h,"Knife","knife",Vector3(7.0,.434,-7.2))
	# a casa que muda: o jardim vira parede e as portas da varanda somem
	var mz := add(h,Node3D.new(),"Maze")
	for a in [-1.0,1.0]:
		seg(mz,"Inner%dZ"%int(a),true,a*2.96,-3.0,3.0,0,2.4,plaster); seg(mz,"Inner%dX"%int(a),false,a*2.96,-3.0,3.0,0,2.4,plaster)
		for c in [-2.2,2.2]:
			seg(mz,"PlugZ%d_%d"%[int(a),int(c)],true,a*4.29,c-.5,c+.5,0,2.0,plaster); seg(mz,"PlugX%d_%d"%[int(a),int(c)],false,a*4.29,c-.5,c+.5,0,2.0,plaster)
	var ls := add(h,Node3D.new(),"Lights")
	omni(ls,"Tv",Vector3(-2.6,.9,-7.3),Color(.6,.75,1),1.5,6); omni(ls,"Kitchen",Vector3(2.4,2.1,-6.4),Color(.75,.85,.75),.35,5); omni(ls,"Bath",Vector3(5.6,2.1,-6.2),Color(.55,.8,.85),.4,5); omni(ls,"Kids",Vector3(5.2,.6,-2.0),Color(1,.6,.3),.45,5); omni(ls,"Parents",Vector3(6.0,1.9,2.4),Color(.55,.6,.9),.22,5); omni(ls,"Store",Vector3(5.2,2.1,5.4),Color(.8,.6,.4),.18,5); omni(ls,"Altar",Vector3(2.9,1.35,7.3),Color(1,.2,.1),.5,5); omni(ls,"Genkan",Vector3(-2.2,2.0,6.4),Color(1,.78,.52),.4,5.5); omni(ls,"Study",Vector3(-6.6,1.2,7.2),Color(.4,.8,.6),.3,5); omni(ls,"Guest",Vector3(-6.0,1.9,2.2),Color(.55,.65,.95),.25,5); omni(ls,"Sewing",Vector3(-6.6,1.7,-2.6),Color(1,.75,.45),.3,5); omni(ls,"Laundry",Vector3(-6.0,2.0,-5.6),Color(.6,.7,.8),.2,5)
	omni(ls,"Lantern",Vector3(1.7,.88,1.5),Color(1,.6,.28),.9,7)
	for a in [-1.0,1.0]: omni(ls,"Hall%d"%int(a),Vector3(a*3.65,2.0,a*3.65),Color(.5,.62,.9),.3,6)
	var moon := DirectionalLight3D.new(); moon.light_color = Color(.5,.62,.95); moon.light_energy = .3; moon.shadow_enabled = true; add(ls,moon,"Moon"); moon.rotation = Vector3(-1.0,.6,0)
	for at in [-4.3,4.3]:
		for side in [-1.0,1.0]:
			for ax in [true,false]:
				var o: float = at+side*.065
				for y in [1.99,.05]:
					if y < 1.0: continue
					box(h,"Beam%d_%d_%s"%[int(at),int(side),ax],Vector3(0,y,o) if ax else Vector3(o,y,0),Vector3(16.5,.1,.03) if ax else Vector3(.03,.1,16.5),wood,false)
		for d in [-6.3,-2.2,2.2,6.3]:
			for e in [-.45,.45]:
				box(h,"FrameZ%d_%d_%d"%[int(at),int(d*10),int(e*10)],Vector3(d+e,.98,at),Vector3(.06,1.95,.17),wood,false); box(h,"FrameX%d_%d_%d"%[int(at),int(d*10),int(e*10)],Vector3(at,.98,d+e),Vector3(.17,1.95,.06),wood,false)
	for i in 9:
		box(h,"RafterN%d"%i,Vector3(-8+i*2,2.36,-6.3),Vector3(.12,.1,4),wood,false); box(h,"RafterS%d"%i,Vector3(-8+i*2,2.36,6.3),Vector3(.12,.1,4),wood,false)
	for i in 4:
		box(h,"RafterW%d"%i,Vector3(-6.3,2.36,-3+i*2),Vector3(4,.1,.12),wood,false); box(h,"RafterE%d"%i,Vector3(6.3,2.36,-3+i*2),Vector3(4,.1,.12),wood,false)
	# luminarias de papel onde ha luz de teto
	var lp := mat(Color(.3,.27,.2)); lp.emission_enabled = true; lp.emission = Color(1,.86,.62)
	var first_lamp := true
	for l in ls.get_children():
		if l is OmniLight3D and l.position.y > 1.5:
			var p := Vector3(l.position.x,2.16,l.position.z); box(h,"PaperLamp" if first_lamp else "PaperLamp_"+l.name,p,Vector3(.26,.2,.26),lp,false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; first_lamp = false
			model(h,"LampFrame_"+l.name,"lamp_frame",p); l.position.y = 1.9
	# o monitor ilumina o escritorio: e o farol do jogador
	var cl := OmniLight3D.new(); cl.light_color = Color(.35,.85,.7); cl.light_energy = 1.1; cl.omni_range = 6.5; cl.shadow_enabled = true; add(h,cl,"ComputerLight",Vector3(-7.0,1.1,7.3))
	# objetos pequenos
	model(h,"Drawings","wall_drawings",Vector3(4.365,0,-1.1),PI/2); model(h,"Calendar","calendar",Vector3(1.0,1.5,-8.285))
	places(h)
	save("res://scenes/house.tscn")
# a casa japonesa, ainda ao lado da antiga: so aparece com --house=new. Ver docs/plano-casa-japonesa.md
func new_house() -> void:
	root_node = load("res://tools/house_plan.gd").new().build()
	save("res://scenes/new_house.tscn")
# nome: [onde, giro]. O giro e o do movel: +z sai dele para dentro do comodo; o das
# portas aponta para dentro do comodo. Ver at() em scripts/changing_house.gd
const PLACES := {
	"computer": [Vector3(-7.0,0,7.95),PI], "beside_computer": [Vector3(-6.6,0,6.7),.6], "bookshelf": [Vector3(-8.1,0,5.6),PI/2],
	"tv": [Vector3(-2.6,0,-8.0),0.0], "low_table": [Vector3(-3.5,0,-5.3),0.0], "counting_wall": [Vector3(-4.3,0,-7.55),PI/2], "wall_clock": [Vector3(-.115,0,-5.6),-PI/2],
	"counter": [Vector3(2.7,0,-7.98),0.0], "fridge": [Vector3(3.95,0,-5.0),-PI/2],
	"tub": [Vector3(7.63,0,-7.38),-PI/2],
	"kids_wardrobe": [Vector3(7.95,0,-3.3),-PI/2], "kids_desk": [Vector3(5.0,0,-3.95),0.0], "kids_futon": [Vector3(5.2,0,-.9),0.0], "drawings": [Vector3(4.365,0,-1.1),PI/2],
	"parents_wardrobe": [Vector3(7.95,0,2.8),-PI/2], "parents_futon": [Vector3(5.3,0,1.1),PI],
	"store_wardrobe": [Vector3(6.6,0,7.95),PI], "crates": [Vector3(7.95,0,5.2),-PI/2],
	"altar": [Vector3(2.9,0,8.0),PI], "cushion": [Vector3(2.9,0,6.9),0.0],
	"front_door": [Vector3(-2.6,0,8.27),PI], "step": [Vector3(-2.6,0,7.6),PI],
	"guest_wardrobe": [Vector3(-7.95,0,2.8),PI/2], "guest_futon": [Vector3(-5.3,0,1.1),PI],
	"sewing": [Vector3(-7.95,0,-3.2),PI/2], "mannequin": [Vector3(-4.9,0,-3.7),-.5],
	"laundry_wardrobe": [Vector3(-5.3,0,-7.95),0.0], "clothesline": [Vector3(-6.325,0,-7.4),0.0], "washtub": [Vector3(-7.25,0,-4.72),PI],
	"garden": [Vector3.ZERO,0.0], "lantern": [Vector3(1.7,0,1.5),0.0], "veranda": [Vector3(0,0,3.6),0.0],
	"door_tv_room": [Vector3(-2.2,0,-4.3),PI], "door_kitchen": [Vector3(2.2,0,-4.3),PI], "door_kids": [Vector3(4.3,0,-2.2),PI/2], "door_parents": [Vector3(4.3,0,2.2),PI/2],
	"door_altar": [Vector3(2.2,0,4.3),0.0], "door_genkan": [Vector3(-2.2,0,4.3),0.0], "door_guest": [Vector3(-4.3,0,2.2),-PI/2], "door_sewing": [Vector3(-4.3,0,-2.2),-PI/2],
	"door_kids_parents": [Vector3(7.2,0,0),0.0],
	"tv_room": [Vector3(-2.2,0,-6.3),0.0], "kitchen": [Vector3(2.2,0,-6.3),0.0], "bath": [Vector3(6.3,0,-6.3),0.0], "laundry": [Vector3(-6.3,0,-6.3),0.0],
	"kids_room": [Vector3(6.3,0,-2.2),0.0], "parents_room": [Vector3(6.3,0,2.2),0.0], "store": [Vector3(6.3,0,6.3),0.0], "altar_room": [Vector3(2.2,0,6.3),0.0],
	"genkan": [Vector3(-2.2,0,6.3),0.0], "study": [Vector3(-6.3,0,6.3),0.0], "guest_room": [Vector3(-6.3,0,2.2),0.0], "sewing_room": [Vector3(-6.3,0,-2.2),0.0],
}
func places(h: Node3D) -> void:
	var group := add(h,Node3D.new(),"Places")
	for nm: String in PLACES:
		add(group,Marker3D.new(),nm,PLACES[nm][0]).rotation.y = PLACES[nm][1]
	const F := StepSounds.Floor
	h.floors = [[Rect2(-3,-3,6,6),F.EARTH],[Rect2(-4.3,-4.3,8.6,8.6),F.WOOD],[Rect2(-9,-9,4.7,4.7),F.TILE],[Rect2(4.3,-9,4.7,4.7),F.TILE],[Rect2(0,-9,4.3,4.7),F.WOOD],[Rect2(4.3,4.3,4.7,4.7),F.WOOD]]
	# as quatro quinas, na varanda e nos comodos de canto
	for n in 4:
		for span: Array in [[3.05,4.35],[4.35,9.0]]:
			var size: float = span[1]-span[0]
			h.wings.append([Rect2(span[0] if n%2 else -span[1],span[0] if n>1 else -span[1],size,size),n])
	h.soft_floor.assign([Rect2(4.6,-1.8,1.2,1.8),Rect2(4.5,.1,1.6,2.0),Rect2(-6.1,.1,1.6,2.0),Rect2(2.55,6.55,.7,.7),Rect2(-2.5,0,2.0,1.8)])
	const R := ChangingHouse.RING
	h.way_points = PackedVector3Array([Vector3(-R,0,-R),Vector3(R,0,-R),Vector3(R,0,R),Vector3(-R,0,R)]); h.way_links = PackedInt32Array([0,1,1,2,2,3,3,0])
	add(group,Marker3D.new(),"tub_water",PLACES.tub[0]+Vector3(0,.335,0)).rotation.y = PLACES.tub[1]; add(group,Marker3D.new(),"tub_rim",PLACES.tub[0]+Vector3(-.63,.43,0)).rotation.y = PLACES.tub[1]
	h.bounds = Rect2(-8,-8,16,16); h.garden = Rect2(-2.8,-2.8,5.6,5.6)
func hide_spot(p: Node, nm: String, pos: Vector3, yaw: float, front: Vector3, seat: Vector3) -> void:
	var m := Marker3D.new(); add(p,m,nm,pos)
	add(m,Marker3D.new(),"Front",front-pos); add(m,Marker3D.new(),"Seat",seat-pos)
	# filhos em coordenadas da casa: gira o marcador e desfaz nos filhos
	m.rotation.y = yaw
	for c in m.get_children(): c.position = c.position.rotated(Vector3.UP,-yaw)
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
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/night_sky.gdshader"); m.set_shader_parameter("moon_direction",Basis.from_euler(Vector3(-1.0,.6,0)).z)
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
	var c := Camera3D.new(); c.fov = 52; c.cull_mask = 1; c.near = .03; add(r,c,"Camera",Vector3(2.9,.95,2.75)); c.current = true
	c.basis = Basis.looking_at(Vector3(-.2,1.2,-1.6)-c.position).rotated(Vector3.UP,.46)
	var dr := AudioStreamPlayer.new(); dr.volume_db = -50; add(r,dr,"Drone")
	var ui := CanvasLayer.new(); add(r,ui,"Ui"); film_and_black(ui); ui.get_node("Black").color.a = 1.0
	save("res://scenes/menu.tscn")
func game() -> void:
	root_node = Node3D.new(); root_node.name = "Game"; var r := root_node
	r.set_script(load("res://scripts/game.gd"))
	night(r)
	inst("res://scenes/house.tscn","House",Vector3.ZERO)
	inst("res://scenes/doll.tscn","Doll",Vector3(2.2,0,6.0))
	var start := Marker3D.new(); add(r,start,"Start",Vector3(-2.6,.02,6.7)); start.rotation.y = 0.0
	var p := CharacterBody3D.new(); p.set_script(load("res://scripts/player.gd")); p.collision_mask = 3; add(r,p,"Player",Vector3(-2.6,.02,6.7))
	var c := Camera3D.new(); c.fov = 70; c.cull_mask = 1; c.near = .03; add(p,c,"Camera",Vector3(0,1.45,0)); c.current = true
	var pl := SpotLight3D.new(); pl.light_color = Color(.85,.92,1); pl.light_energy = 1.6; pl.spot_range = 8; pl.spot_angle = 34; pl.spot_attenuation = 1.1; pl.shadow_enabled = true; pl.visible = false; add(c,pl,"PhoneLight",Vector3(.12,-.16,0))
	var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new(); cap.radius = .24; cap.height = 1.6; cs.shape = cap; add(p,cs,"Shape",Vector3(0,.8,0))
	var ps := AudioStreamPlayer.new(); ps.volume_db = -16; add(p,ps,"Steps")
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
	var rc := Camera3D.new(); rc.fov = 62; add(sv,rc,"Camera",Vector3(-7.0,1.1,7.7))
	var you: Node3D = load("res://assets/furniture/you.glb").instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); add(sv,you,"You",Vector3(-7.12,-.13,6.9))
	var fl := OmniLight3D.new(); fl.light_energy = .55; fl.shadow_enabled = true; fl.omni_range = 1.6; fl.light_color = Color(.45,.95,.75); fl.visible = false; add(sv,fl,"FaceLight",Vector3(-6.7,.78,7.35))
	var pg := AudioStreamPlayer3D.new(); pg.unit_size = 7; add(r,pg,"Ping",Vector3(-7.0,1,7.8))
	var es := AudioStreamPlayer3D.new(); es.unit_size = 4; add(r,es,"EchoSteps")
	save("res://scenes/game.tscn")
