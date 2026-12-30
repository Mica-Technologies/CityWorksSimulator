extends Node3D
## Pictures of the radio gear in a plain studio or a bare yard:
##   res://scenes/radio_net_shots.tscn -- --test --what=handhelds,desk   (all when left out)

var cam := Camera3D.new()
var sun := DirectionalLight3D.new()
var env := Environment.new()
var ground: MeshInstance3D
var net := RadioNet.new()


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.44, 0.47)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	env.glow_intensity = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.rotation_degrees = Vector3(-38, 205, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.7
	sun.directional_shadow_max_distance = 8.0
	add_child(sun)
	ground = MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(900, 900)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.16, 0.19, 0.11)
	fm.roughness = 1.0
	ground.material_override = fm
	ground.visible = false
	add_child(ground)
	cam.near = 0.01
	cam.far = 2000.0
	add_child(cam)
	cam.current = true
	Mats.setup()
	RenderingServer.global_shader_parameter_set("detail", 2.0)
	net.setup(Maps.find(GameState.map_id).dir)
	_people()
	var what: PackedStringArray = String(GameState.args.get("what", "handhelds,close,belt,mobile,desk,console,voter")).split(",")
	for w in what:
		var h := Node3D.new()
		add_child(h)
		await call("_" + w, h)
		h.free()
	get_tree().quit()


func _people() -> void:
	for i in 6:
		net.enroll(7100401 + i, "UNIT %d" % (11 + i), "police", [1001, 1011, 1012, 1013, 1001, 6001][i])
	net.enroll(7100450, "ENGINE 11", "fire", 2001)
	net.enroll(7100461, "WORKS 4", "works", 4001)
	net.enroll(7100470, "RADIO 1", "shop", 9001)
	var i := 0
	for k: int in net.radios:
		net.move(k, Vector3(-3000 + i * 720.0, 0, -2500 + (i * 977) % 5200))
		i += 1
	for k: int in [7100403, 7100450, 7100461, 7100404, 7100470, 7100402, 7100401]:
		net.key_up(k)
		net.key_down(k)
		net.tick(6.0)
	net.key_up(7100401)
	net.key_up(7100450)


func shot(name_: String, from: Vector3, to: Vector3, fov := 35.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	for i in 10:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw():
			RenderingServer.force_draw()      # behind other windows it is not drawn by itself
	RenderingServer.force_draw()
	print("%s: %d triangles, %d draws, %.0f MB" % [name_, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/radio_%s.jpg" % name_, 0.92)


func _handhelds(h: Node3D) -> void:
	var i := 0
	for m: Array in [["TB-41", {}], ["TB-38", {"color": "hivis"}], ["TB-38", {}], ["QT-5", {}], ["TB-41", {}]]:
		var r := RadioArt.handheld(m[0], m[1])
		r.position.x = 0.22 - i * 0.11
		h.add_child(r)
		RadioArt.show_radio(r, net, [7100401, 7100450, 7100470, 7100461, 7100402][i])
		if i == 4:
			r.rotation.y = PI
		i += 1
	await shot("handhelds", Vector3(0.10, 0.22, -0.75), Vector3(0, 0.135, 0), 30)


func _close(h: Node3D) -> void:
	var r := RadioArt.handheld("TB-41")
	h.add_child(r)
	net.radios[7100470].pos = Vector3(4900, 0, -4900)
	RadioArt.show_radio(r, net, 7100470)
	r.add_child(RadioArt.speaker_mic(Vector3(-0.12, 0.10, 0), Vector3(-0.034, 0.09, 0)))
	await shot("close", Vector3(0.12, 0.17, -0.27), Vector3(-0.02, 0.085, 0), 32)


func _belt(h: Node3D) -> void:
	ground.visible = true
	var list := []
	for i in 3:
		var p := Human.make([4, 9, 14][i])
		p.position.x = 0.8 - i * 0.8
		p.rotation.y = [0.0, 0.7, 0.0][i]
		h.add_child(p)
		list.append(p)
	for i in 30:
		await get_tree().process_frame
	RadioArt.on_belt(list[0], RadioArt.handheld("TB-41"))
	RadioArt.on_belt(list[1], RadioArt.handheld("TB-38", {"color": "hivis"}))
	var held := RadioArt.handheld("TB-41")
	h.add_child(held)
	list[2].phone = true
	for i in 40:
		for p: Human in list:
			p.stand(0.1)
		await get_tree().process_frame
		if list[2]._phone:
			list[2]._phone.visible = false
		RadioArt.in_hand(list[2], held)
	await shot("belt", Vector3(0.5, 1.35, -3.3), Vector3(0, 1.05, 0), 38)
	ground.visible = false


func _mobile(h: Node3D) -> void:
	var m := RadioArt.mobile()
	h.add_child(m)
	RadioArt.show_radio(m, net, 7100461)
	var w := RadioArt.whip()
	w.position = Vector3(-0.17, -0.05, 0)
	h.add_child(w)
	sun.rotation_degrees.y = 25
	await shot("mobile", Vector3(-0.10, 0.12, 0.50), Vector3(0.02, -0.03, 0), 38)
	sun.rotation_degrees.y = 205


func _desk(h: Node3D) -> void:
	ground.visible = true
	var d := RadioArt.desk()
	h.add_child(d)
	RadioFaults.inject(net, "gps", "northeast")
	RadioArt.show_desk(d, net)
	sun.rotation_degrees.y = 25
	await shot("desk", Vector3(-0.75, 1.55, 1.55), Vector3(0, 0.80, -0.1), 48)
	await shot("console", Vector3(-0.30, 1.10, 0.36), Vector3(-0.325, 1.055, -0.24), 34)
	await shot("voter", Vector3(0.30, 1.10, 0.36), Vector3(0.325, 1.055, -0.24), 34)
	sun.rotation_degrees.y = 205
	ground.visible = false


func _console(_h: Node3D) -> void:
	pass


func _voter(_h: Node3D) -> void:
	pass


func _outside() -> void:
	ground.visible = true
	ground.position.y = -0.12
	env.background_mode = Environment.BG_SKY
	sun.directional_shadow_max_distance = 120.0
	sun.rotation_degrees = Vector3(-40, 215, 0)


func _place(h: Node3D, id: String) -> SiteArt:
	_outside()
	var a := SiteArt.build(net, id)
	a.position = Vector3.ZERO
	a.rotation = Vector3.ZERO
	h.add_child(a)
	return a


func _lattice(h: Node3D) -> void:
	_place(h, "southwest")
	await shot("site_lattice", Vector3(15, 3.0, -30), Vector3(-1, 17, 0), 68)
	await shot("site_yard", Vector3(-5.5, 3.6, -15), Vector3(0.6, 1.5, 0), 55)
	await shot("site_back", Vector3(9.5, 4.2, 12), Vector3(1.5, 1.6, 2), 55)


func _monopole(h: Node3D) -> void:
	_place(h, "northeast")
	await shot("site_monopole", Vector3(15, 3.0, -30), Vector3(-1, 17, 0), 68)
	await shot("site_top", Vector3(5, 33, -9), Vector3(-2.4, 38.5, 1.6), 62)


func _roof(h: Node3D) -> void:
	_place(h, "central")
	await shot("site_roof", Vector3(-8, 4.5, -11), Vector3(0.5, 2.6, 1), 60)


func _inside(h: Node3D) -> void:
	var a := _place(h, "southwest")
	a.work("keypad", "turn")
	a._nodes.door.rotation.y = 1.6
	await shot("in_door", Vector3(3.0, 1.85, -4.1), Vector3(3.4, 1.3, 2), 60)
	await shot("in_racks", Vector3(2.45, 1.75, -2.1), Vector3(4.0, 1.15, 0.6), 72)
	await shot("in_rack12", Vector3(2.75, 1.65, -0.85), Vector3(4.2, 1.45, -0.85), 62)
	await shot("in_stations", Vector3(2.75, 1.55, 0.35), Vector3(4.2, 1.30, 0.35), 62)
	await shot("in_combiner", Vector3(2.95, 1.75, 1.05), Vector3(4.2, 1.25, 1.28), 60)
	await shot("in_entry", Vector3(3.5, 1.75, 1.2), Vector3(2.2, 2.05, 1.95), 60)
	await shot("in_wall", Vector3(3.7, 1.65, -0.9), Vector3(2.2, 1.45, -1.25), 75)
	await shot("in_battery", Vector3(3.0, 1.7, 0.7), Vector3(3.3, 0.95, 3.0), 68)


func _faults(h: Node3D) -> void:
	RadioFaults.inject(net, "arrestor", "southwest")
	RadioFaults.inject(net, "ground_bar", "southwest")
	RadioFaults.inject(net, "wet_jumper", "southwest")
	RadioFaults.inject(net, "rectifier", "southwest")
	RadioFaults.inject(net, "battery", "southwest")
	RadioFaults.inject(net, "cavity", "southwest")
	var a := _place(h, "southwest")
	a.work("keypad", "turn")
	await shot("bad_entry", Vector3(3.3, 1.75, 1.4), Vector3(2.2, 2.05, 1.95), 60)
	await shot("bad_rack1", Vector3(2.95, 1.45, -1.15), Vector3(4.2, 1.30, -1.15), 62)


func _tools(h: Node3D) -> void:
	ground.visible = false
	RadioFaults.inject(net, "crushed_coax", "southeast")
	var m := RadioArt.monitor_set()
	m.position.x = 0.19
	h.add_child(m)
	m.get_meta("face").show_data(RadioBench.monitor_data(net.site("southeast"), 2))
	var a := RadioArt.analyser()
	a.position.x = -0.19
	h.add_child(a)
	var d := RadioTools.distance(net.site("southeast"), "tx")
	a.get_meta("face").show_data({"x": d.m, "y": d.db, "pass": false, "note": "Largest: %.0f dB at %.1f m" % [d.peak_db, d.peak_m]})
	await shot("tools", Vector3(0.05, 0.27, -0.85), Vector3(-0.01, 0.12, 0), 36)


func _pages(h: Node3D) -> void:
	RadioFaults.inject(net, "wrong_tone", 7100461)
	var list := [RadioBench.for_radio(net, 7100461), RadioBench.for_radio(net, 7100450), RadioBench.for_site(net, "southeast", "distance"), RadioBench.for_site(net, "southwest", "monitor"), RadioBench.for_site(net, "southwest", "sweep"), RadioBench.for_site(net, "southwest", "watts")]
	RadioFaults.inject(net, "plug_group", 7100450)
	var layer := CanvasLayer.new()
	h.add_child(layer)
	for i in list.size():
		var b: RadioBench = list[i]
		layer.add_child(b)
		b.position = Vector2(260, 100)
		if i < 2:
			b.page = ["Conventional", "Talkgroups"][i]
			b.read_radio()
		await shot("page%d" % (i + 1), Vector3(0, 1, -3), Vector3(0, 1, 0))
		b.free()


## Held up in front of the player, with a yard to look at.
func _hand(h: Node3D) -> void:
	_place(h, "southwest")
	var r := RadioArt.handheld("TB-41")
	cam.add_child(r)
	RadioArt.show_radio(r, net, 7100402)
	RadioArt.in_view(r)
	await shot("hand", Vector3(-1.5, 1.7, -13), Vector3(0.5, 2.6, 0), 70)
	RadioArt.in_view(r, true)
	await shot("hand_talk", Vector3(-1.5, 1.7, -13), Vector3(0.5, 2.6, 0), 70)
	r.free()


func _tower(h: Node3D, id: String) -> CellArt:
	_outside()
	var cells := CellNet.new()
	cells.setup(Maps.find(GameState.map_id).dir)
	var s: CellSite = cells.site(id) if id != "" else cells.sites.filter(func(q: RadioSite) -> bool: return q.kind == "monopole")[0]
	var a := CellArt.stand(cells, s.id)
	h.add_child(a)
	a.position = Vector3.ZERO
	a.rotation = Vector3.ZERO
	return a


## The phone carrier's cabinets, and a sector as somebody on the tower sees it.
func _cell(h: Node3D) -> void:
	var a := _tower(h, "")
	await shot("cell_yard", Vector3(1.2, 1.7, -4.2), Vector3(3.9, 1.1, 0.8), 60)
	await shot("cell_far", Vector3(60, 2.0, -90), Vector3(0, 18, 0), 40)
	for k: String in ["cab_r", "cab_p"]:
		a.work(k, "swing")
		a._nodes[k].rotation.y = a._nodes[k].get_meta("open")
	await shot("cell_cab_r", Vector3(3.15, 1.65, -0.95), Vector3(3.15, 1.25, 0.6), 62)
	await shot("cell_cab_p", Vector3(4.62, 1.65, -0.95), Vector3(4.62, 1.25, 0.6), 62)
	await shot("cell_cab_r_low", Vector3(3.15, 1.15, -0.55), Vector3(3.15, 0.75, 0.6), 62)
	var n: Node3D = a._nodes.sec_a
	var at := n.global_transform
	await shot("cell_sector", at * Vector3(-0.78, 0.30, 0.85), at * Vector3(0.3, -0.35, 0.0), 65)
	await shot("cell_jumper", at * Vector3(-0.35, -0.55, 0.75), at * Vector3(0.18, -0.80, 0.0), 50)
	await shot("cell_platform", at * Vector3(-3.5, 1.2, -3.5), at * Vector3(0.0, 0.0, 1.2), 50)


## The box and the radio on a street light.
func _small(h: Node3D) -> void:
	_outside()
	var r := {"id": "s7", "street": "Mill Street", "at": Vector3.ZERO, "front": Vector3(0, 0, 1), "pole": "light_cobra", "breaker": true, "modem": true}
	var s := SmallCell.on(r)
	h.add_child(s)
	var kit := {}
	Hardware.tube(kit, "galv", [Vector3.ZERO, Vector3(0, 9, 0)], [0.09, 0.07], 18)
	RadioArt.put(s, kit)
	var b := s.global_transform
	await shot("small_shut", b * Vector3(-0.5, 1.6, -1.4), b * Vector3(0, 1.35, -0.2), 45)
	await shot("small_up", b * Vector3(-1.2, 1.7, -3.0), b * Vector3(0, 6.3, -0.2), 30)
	s.work("sc_door", "swing")
	await shot("small_open", b * Vector3(-0.15, 1.55, -1.0), b * Vector3(0, 1.35, -0.2), 45)
