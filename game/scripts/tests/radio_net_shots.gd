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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/radio_%s.jpg" % name_, 0.92)


func _handhelds(h: Node3D) -> void:
	var i := 0
	for m: Array in [["TH-100", {}], ["TH-80", {"color": "hivis"}], ["TH-80", {}], ["QT-5", {}], ["TH-100", {}]]:
		var r := RadioArt.handheld(m[0], m[1])
		r.position.x = 0.22 - i * 0.11
		h.add_child(r)
		RadioArt.show_radio(r, net, [7100401, 7100450, 7100470, 7100461, 7100402][i])
		if i == 4:
			r.rotation.y = PI
		i += 1
	await shot("handhelds", Vector3(0.10, 0.22, -0.75), Vector3(0, 0.135, 0), 30)


func _close(h: Node3D) -> void:
	var r := RadioArt.handheld("TH-100")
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
	RadioArt.on_belt(list[0], RadioArt.handheld("TH-100"))
	RadioArt.on_belt(list[1], RadioArt.handheld("TH-80", {"color": "hivis"}))
	var held := RadioArt.handheld("TH-100")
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
