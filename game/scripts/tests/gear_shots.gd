extends Node3D
## Pictures of the building devices in a plain studio: --gear=<file.json>, a list of
## {name, ids: [device ids, or "id|variant"], from: [x, y, z], to: [x, y, z], fov, gap}.


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.42, 0.44, 0.47)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 205, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.7
	sun.directional_shadow_max_distance = 8.0
	add_child(sun)
	var cam := Camera3D.new()
	cam.near = 0.01
	add_child(cam)
	cam.current = true
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(GameState.args.gear)):
		var holder := Node3D.new()
		add_child(holder)
		var ids: Array = s.ids
		for i in ids.size():
			var id := String(ids[i]).split("|")
			var mi := MeshInstance3D.new()
			mi.mesh = Catalogue.mesh(id[0], id[1] if id.size() > 1 else "")
			mi.position.x = ((ids.size() - 1) / 2.0 - i) * float(s.get("gap", 0.4))
			holder.add_child(mi)
			print(id[0], "  ", mi.mesh.get_aabb() if mi.mesh else "MISSING", "  ", mi.mesh.get_faces().size() / 3 if mi.mesh else 0, " triangles")
		cam.fov = s.get("fov", 40.0)
		cam.look_at_from_position(Vector3(s.from[0], s.from[1], s.from[2]), Vector3(s.to[0], s.to[1], s.to[2]))
		for i in 10:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.92)
		holder.free()
	get_tree().quit()
