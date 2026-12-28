## Gera as cenas da casa, do boneco e do trecho. Sobrescreve scenes/*.tscn e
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
func wall(p: Node, nm: String, x0: float, x1: float, z0: float, z1: float, y0: float, y1: float, m: Material) -> void:
	box(p, nm, Vector3((x0+x1)/2,(y0+y1)/2,(z0+z1)/2), Vector3(x1-x0,y1-y0,z1-z0), m)
func save(path: String) -> void:
	var ps := PackedScene.new(); assert(ps.pack(root_node) == OK); print(path, " ", ResourceSaver.save(ps, path))
func ball(p: Node, nm: String, pos: Vector3, r: float, m: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = r; s.height = r*2; mi.mesh = s; mi.material_override = m
	add(p, mi, nm, pos); mi.scale = sc; return mi
func limb(p: Node, nm: String, pos: Vector3, r: float, h: float, rot: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new(); var c := CapsuleMesh.new(); c.radius = r; c.height = h; mi.mesh = c; mi.material_override = m
	add(p, mi, nm, pos); mi.rotation = rot
func key(action: String, codes: Array) -> void:
	var ev := []
	for c in codes:
		var e := InputEventKey.new(); e.physical_keycode = c; e.device = -1; ev.append(e)
	ProjectSettings.set_setting("input/" + action, {"deadzone": 0.2, "events": ev})
func _init() -> void:
	house(); make_doll(); proto()
	key("move_forward", [KEY_W, KEY_UP]); key("move_back", [KEY_S, KEY_DOWN]); key("move_left", [KEY_A, KEY_LEFT]); key("move_right", [KEY_D, KEY_RIGHT])
	key("interact", [KEY_E]); key("restart", [KEY_R]); key("light", [KEY_F])
	ProjectSettings.set_setting("application/run/main_scene", "res://scenes/story_slice.tscn")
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
func wardrobe(h: Node, nm: String, pos: Vector3, yaw: float, wood: Material) -> void:
	var w := add(h,Node3D.new(),nm,pos); w.rotation.y = yaw
	box(w,"Left",Vector3(-.54,.95,0),Vector3(.04,1.9,.7),wood); box(w,"Right",Vector3(.54,.95,0),Vector3(.04,1.9,.7),wood); box(w,"Top",Vector3(0,1.92,0),Vector3(1.12,.04,.7),wood)
	for i in 14: box(w,"Slat%d"%i,Vector3(0,.08+i*.135,.35),Vector3(1.06,.062,.02),wood,false)
	var b := StaticBody3D.new(); add(w,b,"Front",Vector3(0,.95,.35)); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(1.06,1.9,.03); c.shape = s; add(b,c,"Shape")
	b.collision_layer = 2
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
	var plaster := surf(Color(0.46,0.42,0.34),.95,0); var wood := surf(Color(0.2,0.115,0.07),.65,1); var plank := surf(Color(0.3,0.19,0.115),.5,3); var tatami := surf(Color(0.5,0.48,0.29),.9,2); var cm := surf(Color(0.24,0.17,0.11),.85,3); var futon := surf(Color(0.5,0.48,0.52),1,6); var dark := mat(Color(0.05,0.04,0.04),.5); var tile := surf(Color(0.4,0.48,0.48),.3,4); var stone := surf(Color(.34,.35,.35),.95,5); var soil := surf(Color(.12,.14,.09),1,5); var leaf := surf(Color(.06,.11,.06),1,5); var sheet := surf(Color(.5,.5,.52),1,6)
	var gm := mat(Color(.6,.75,.85,.07),.05); gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add(h,Node3D.new(),"Hideouts")
	# pisos: anel de comodos e varanda interna (engawa)
	wall(h,"FloorN",-8.3,8.3,-8.3,-4.3,-.1,0,tatami); wall(h,"FloorS",-8.3,8.3,4.3,8.3,-.1,0,tatami); wall(h,"FloorW",-8.3,-4.3,-4.3,4.3,-.1,0,tatami); wall(h,"FloorE",4.3,8.3,-4.3,4.3,-.1,0,tatami)
	wall(h,"EngawaN",-4.3,4.3,-4.3,-3,-.1,0,plank); wall(h,"EngawaS",-4.3,4.3,3,4.3,-.1,0,plank); wall(h,"EngawaW",-4.3,-3,-3,3,-.1,0,plank); wall(h,"EngawaE",3,4.3,-3,3,-.1,0,plank)
	wall(h,"BathFloor",4.35,8.25,-8.25,-4.35,0,.004,tile); wall(h,"KitchenFloor",.05,4.25,-8.25,-4.35,0,.004,plank); wall(h,"StoreFloor",4.35,8.25,4.35,8.25,0,.004,plank); wall(h,"Garden",-3,3,-3,3,-.12,-.01,soil)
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
	box(h,"Pond",Vector3(-1.5,.0,.9),Vector3(1.6,.02,1.5),mat(Color(.01,.02,.03),.03),false)
	for i in 10: ball(h,"PondStone%d"%i,Vector3(-1.5+cos(i*.63)*.95,.03,.9+sin(i*.63)*.9),.13,stone,Vector3(1.2,.6,1))
	for i in 6: box(h,"Path%d"%i,Vector3(.12*(i%2),.005,-2.5+i),Vector3(.55,.03,.4),stone,false)
	box(h,"Trunk",Vector3(1.6,1.1,-1.4),Vector3(.24,2.4,.24),wood)
	for i in 5: ball(h,"Leaf%d"%i,Vector3(1.6+cos(i*1.3)*.6,2.5+.15*(i%3),-1.4+sin(i*1.3)*.6),.6,leaf,Vector3(1,.6,1))
	box(h,"LanternBase",Vector3(1.7,.35,1.5),Vector3(.2,.7,.2),stone); box(h,"LanternTop",Vector3(1.7,1.05,1.5),Vector3(.5,.1,.5),stone,false); box(h,"LanternPlate",Vector3(1.7,.72,1.5),Vector3(.4,.06,.4),stone,false)
	# sala da TV
	box(h,"TvStand",Vector3(-2.6,.2,-8.0),Vector3(.9,.4,.5),wood); box(h,"TvBody",Vector3(-2.6,.68,-8.02),Vector3(.68,.56,.5),dark); box(h,"LowTable",Vector3(-3.5,.2,-5.3),Vector3(.9,.4,.7),wood)
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/tv_static.gdshader")
	var tv := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.54,.4); tv.mesh = q; tv.material_override = sm; add(h,tv,"TvScreen",Vector3(-2.6,.7,-7.765))
	var st := AudioStreamPlayer3D.new(); st.unit_size = 5.0; st.volume_db = -12; add(tv,st,"Static")
	# cozinha, banheiro, quartos, deposito, altar, entrada, escritorio, costura, lavanderia
	box(h,"Counter",Vector3(2.7,.42,-7.98),Vector3(2.8,.84,.55),wood); box(h,"Fridge",Vector3(3.95,.85,-5.0),Vector3(.55,1.7,.6),sheet)
	box(h,"TubFront",Vector3(7.0,.36,-7.4),Vector3(.08,.72,1.7),tile); box(h,"TubSide",Vector3(7.65,.36,-6.55),Vector3(1.3,.72,.08),tile); box(h,"TubWater",Vector3(7.65,.3,-7.42),Vector3(1.2,.02,1.65),mat(Color(.02,.03,.035),.05),false)
	hide_spot(h.get_node("Hideouts"),"TubSpot",Vector3(7.65,.86,-7.35),PI/2,Vector3(6.3,0,-7.1),Vector3(7.5,.3,-7.35))
	wardrobe(h,"KidsWardrobe",Vector3(7.95,0,-3.3),-PI/2,wood); box(h,"KidsDesk",Vector3(5.0,.35,-3.95),Vector3(1.0,.7,.5),wood); box(h,"KidsFuton",Vector3(5.2,.04,-.9),Vector3(.9,.08,1.5),futon,false)
	wardrobe(h,"ParentsWardrobe",Vector3(7.95,0,2.8),-PI/2,wood); box(h,"ParentsFuton",Vector3(5.3,.04,1.1),Vector3(1.4,.08,1.7),futon,false)
	wardrobe(h,"StoreWardrobe",Vector3(6.6,0,7.95),PI,wood); for i in 4: box(h,"Crate%d"%i,Vector3(7.95-.1*(i%2),.25+.5*(i/2),5.2+.55*(i%2)),Vector3(.5,.5,.5),wood)
	box(h,"Altar",Vector3(2.9,.6,8.0),Vector3(.9,1.2,.5),dark); box(h,"AltarGold",Vector3(2.9,.85,7.74),Vector3(.5,.5,.02),mat(Color(.5,.36,.12),.4),false); box(h,"Cushion",Vector3(2.9,.05,6.9),Vector3(.6,.1,.6),mat(Color(.25,.05,.08)),false)
	box(h,"FrontDoor",Vector3(-2.6,1,8.27),Vector3(1.6,2,.06),wood); box(h,"Step",Vector3(-2.6,.03,7.6),Vector3(1.8,.06,.5),stone,false)
	for i in 6: box(h,"Shoe%d"%i,Vector3(-3.2+i*.13+.1*(i/2),.09,7.6),Vector3(.09,.06,.24 if i<4 else .15),dark if i<4 else mat(Color(.4,.04,.05)),false)
	box(h,"StudyDesk",Vector3(-7.0,.36,7.95),Vector3(1.3,.72,.6),wood); box(h,"Computer",Vector3(-7.0,.92,7.98),Vector3(.42,.4,.4),plaster,false); box(h,"Shelf",Vector3(-8.1,.95,5.6),Vector3(.4,1.9,1.4),wood)
	wardrobe(h,"GuestWardrobe",Vector3(-7.95,0,2.8),PI/2,wood); box(h,"GuestFuton",Vector3(-5.3,.04,1.1),Vector3(1.3,.08,1.6),futon,false)
	box(h,"SewTable",Vector3(-7.95,.35,-3.2),Vector3(.6,.7,1.2),wood); box(h,"SewMachine",Vector3(-7.95,.83,-3.2),Vector3(.2,.26,.42),dark,false)
	limb(h,"MannequinBody",Vector3(-4.9,1.15,-3.7),.15,.7,Vector3.ZERO,mat(Color(.42,.38,.32),1)); box(h,"MannequinPole",Vector3(-4.9,.4,-3.7),Vector3(.05,.8,.05),wood)
	wardrobe(h,"LaundryWardrobe",Vector3(-5.3,0,-7.95),0.0,wood)
	for i in 2: box(h,"Sheet%d"%i,Vector3(-7.3,1.15,-7.4+i*1.3),Vector3(1.5,1.5,.02),sheet,false)
	var cs := MeshInstance3D.new(); var cq := QuadMesh.new(); cq.size = Vector2(.32,.25); cs.mesh = cq; var cmm := mat(Color(.02,.05,.045)); cmm.emission_enabled = true; cmm.emission = Color(.25,.6,.5); cmm.emission_energy_multiplier = 1.2; cs.material_override = cmm; add(h,cs,"ComputerScreen",Vector3(-7.0,.94,7.775)); cs.rotation.y = PI
	var seat := Marker3D.new(); add(h,seat,"ComputerSeat",Vector3(-7.0,1.08,7.25)); seat.rotation.y = PI
	box(h,"ItemDoll",Vector3(-7.85,.78,-2.75),Vector3(.12,.16,.3),mat(Color(.44,.4,.34)),false); box(h,"ItemRice",Vector3(2.0,.95,-7.9),Vector3(.2,.22,.16),sheet,false); box(h,"ItemThread",Vector3(5.0,.73,-3.95),Vector3(.09,.06,.09),mat(Color(.6,.02,.02)),false)
	box(h,"Knife",Vector3(7.0,.735,-7.2),Vector3(.03,.012,.22),mat(Color(.6,.62,.65),.2),false)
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
			box(h,"Cord_"+l.name,p+Vector3(0,.17,0),Vector3(.012,.16,.012),dark,false); l.position.y = 1.9
	# o monitor ilumina o escritorio: e o farol do jogador
	var cl := OmniLight3D.new(); cl.light_color = Color(.35,.85,.7); cl.light_energy = 1.1; cl.omni_range = 6.5; cl.shadow_enabled = true; add(h,cl,"ComputerLight",Vector3(-7.0,1.1,7.3))
	# objetos pequenos
	for i in 5: box(h,"Bowl%d"%i,Vector3(3.0+.16*(i%3),.88+.03*(i/3),-7.95),Vector3(.13,.05,.13),stone,false)
	for i in 14: box(h,"Book%d"%i,Vector3(-7.88,1.0+.42*(i/7),5.1+.09*(i%7)),Vector3(.03,.24+.02*(i%3),.07),mat(Color(.12+.05*(i%4),.08+.03*(i%3),.07)),false)
	for i in 4: box(h,"Drawing%d"%i,Vector3(4.37,1.1+.05*(i%2),-1.7+i*.33),Vector3(.004,.2,.26),mat(Color(.62,.59,.5)),false)
	box(h,"Calendar",Vector3(1.4,1.5,-8.28),Vector3(.32,.42,.01),mat(Color(.6,.58,.52)),false)
	save("res://scenes/house.tscn")
func hide_spot(p: Node, nm: String, pos: Vector3, yaw: float, front: Vector3, seat: Vector3) -> void:
	var m := Marker3D.new(); add(p,m,nm,pos)
	add(m,Marker3D.new(),"Front",front-pos); add(m,Marker3D.new(),"Seat",seat-pos)
	# filhos em coordenadas da casa: gira o marcador e desfaz nos filhos
	m.rotation.y = yaw
	for c in m.get_children(): c.position = c.position.rotated(Vector3.UP,-yaw)
func make_doll() -> void:
	root_node = Node3D.new(); root_node.name = "Doll"; var d := root_node; d.set_script(load("res://scripts/doll.gd"))
	var cloth := mat(Color(.44,.4,.34),1); var dress := mat(Color(.16,.13,.13),1); var btn := mat(Color(.005,.005,.005),.12); var thread := mat(Color(.5,.02,.02)); var hair := mat(Color(.012,.011,.012),.4)
	limb(d,"LegLeft",Vector3(-.06,.18,0),.035,.38,Vector3.ZERO,cloth); limb(d,"LegRight",Vector3(.06,.18,0),.035,.38,Vector3.ZERO,cloth)
	var sk := MeshInstance3D.new(); var cy := CylinderMesh.new(); cy.top_radius = .085; cy.bottom_radius = .17; cy.height = .5; sk.mesh = cy; sk.material_override = dress; add(d,sk,"Dress",Vector3(0,.5,0))
	for i in 7: box(d,"Seam%d"%i,Vector3(0,.42+i*.045,.145-i*.0085),Vector3(.05,.006,.008),thread,false)
	for side in [["ArmLeft",-1.0],["ArmRight",1.0]]:
		var a := add(d,Node3D.new(),side[0],Vector3(.1*side[1],.71,0)); limb(a,"Limb",Vector3(.02*side[1],-.24,0),.026,.52,Vector3(0,0,.08*side[1]),cloth)
	var hd := add(d,Node3D.new(),"Head",Vector3(0,.76,0))
	ball(hd,"Face",Vector3(0,.08,0),.08,cloth,Vector3(.9,1.1,.9)); ball(hd,"Hair",Vector3(0,.145,-.02),.125,hair,Vector3(.95,1.08,.95))
	hair.roughness = .75; hair.metallic_specular = 0.35
	var hc := MeshInstance3D.new(); var hy := CylinderMesh.new(); hy.top_radius = .116; hy.bottom_radius = .15; hy.height = .46; hc.mesh = hy; hc.material_override = hair; add(hd,hc,"HairCurtain",Vector3(0,-.08,.0))
	limb(hd,"FaceGap",Vector3(.022,-.03,.121),.0105,.3,Vector3(-.07,0,.03),mat(Color(.3,.27,.23),1))
	limb(hd,"HairBack",Vector3(0,-.02,-.075),.085,.5,Vector3.ZERO,hair)
	ball(hd,"Eye",Vector3(.022,.045,.121),.0125,btn,Vector3(.9,1,.7))
	save("res://scenes/doll.tscn")
func inst(p: String, nm: String, pos: Vector3) -> Node3D:
	var n: Node3D = load(p).instantiate(PackedScene.GEN_EDIT_STATE_INSTANCE); return add(root_node,n,nm,pos)
func full(c: Control) -> void: c.set_anchors_preset(Control.PRESET_FULL_RECT); c.mouse_filter = Control.MOUSE_FILTER_IGNORE
func proto() -> void:
	root_node = Node3D.new(); root_node.name = "StorySlice"; var r := root_node
	r.set_script(load("res://scripts/story_slice.gd"))
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(.3,.4,.6); e.ambient_light_energy = .13; e.tonemap_mode = Environment.TONE_MAPPER_ACES; e.tonemap_exposure = 1.7; e.ssao_enabled = true; e.ssao_intensity = 2.5; e.glow_enabled = true; e.glow_intensity = .5; e.glow_bloom = .05; e.volumetric_fog_enabled = true; e.volumetric_fog_density = .018; e.volumetric_fog_albedo = Color(.6,.65,.7); e.volumetric_fog_length = 20
	var we := WorldEnvironment.new(); we.environment = e; add(r,we,"WorldEnvironment")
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
	var fm := ColorRect.new(); var fs := ShaderMaterial.new(); fs.shader = load("res://shaders/film.gdshader"); fm.material = fs; add(ui,fm,"Film"); full(fm)
	var bl := ColorRect.new(); bl.color = Color(0,0,0,0); add(ui,bl,"Black"); full(bl)
	var t := RichTextLabel.new(); t.bbcode_enabled = true; t.scroll_active = false; t.add_theme_font_size_override("normal_font_size",38); t.add_theme_color_override("default_color",Color(.85,.8,.75,.92)); add(ui,t,"HerText"); full(t); t.anchor_top = .74
	var th := Label.new(); th.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; th.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; th.add_theme_font_size_override("font_size",24); th.modulate = Color(1,1,1,0); add(ui,th,"Thought"); full(th); th.anchor_top = .78; th.offset_left = 200; th.offset_right = -200
	var nt := Label.new(); nt.add_theme_font_size_override("font_size",19); nt.modulate = Color(1,1,1,.6); add(ui,nt,"Notes"); nt.position = Vector2(40,34)
	var hi := Label.new(); hi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; hi.add_theme_font_size_override("font_size",20); add(ui,hi,"Hint"); full(hi); hi.anchor_top = .9
	var en := Label.new(); en.text = "Fim do trecho\n\n[R] De novo     [Esc] Sair"; en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; en.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; en.add_theme_font_size_override("font_size",24); en.visible = false; add(ui,en,"Ending"); full(en)
	var tm := Control.new(); tm.set_script(load("res://scripts/terminal.gd")); add(ui,tm,"Terminal"); ui.move_child(tm,2)
	# reflexo do monitor apagado: uma camera onde fica a tela
	var sv := SubViewport.new(); sv.size = Vector2i(1280,720); sv.render_target_update_mode = SubViewport.UPDATE_DISABLED; add(r,sv,"Reflection")
	var rc := Camera3D.new(); rc.fov = 62; add(sv,rc,"Camera",Vector3(-7.0,1.1,7.7))
	var rh := MeshInstance3D.new(); var rs := SphereMesh.new(); rs.radius = .085; rs.height = .22; rh.mesh = rs; rh.layers = 2; rh.material_override = mat(Color(.03,.03,.035)); add(sv,rh,"YourHead",Vector3(-7.12,1.0,6.95))
	var rb := MeshInstance3D.new(); var rq := CapsuleMesh.new(); rq.radius = .2; rq.height = .7; rb.mesh = rq; rb.layers = 2; rb.material_override = rh.material_override; add(sv,rb,"YourBody",Vector3(-7.12,.56,6.9))
	var fl := OmniLight3D.new(); fl.light_energy = .5; fl.omni_range = 1.6; fl.light_color = Color(.6,.8,.9); fl.visible = false; add(sv,fl,"FaceLight",Vector3(-6.2,1.5,7.1))
	var pg := AudioStreamPlayer3D.new(); pg.unit_size = 7; add(r,pg,"Ping",Vector3(-7.0,1,7.8))
	var es := AudioStreamPlayer3D.new(); es.unit_size = 4; add(r,es,"EchoSteps")
	save("res://scenes/story_slice.tscn")
