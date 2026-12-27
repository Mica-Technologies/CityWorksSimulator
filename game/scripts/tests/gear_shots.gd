extends Node3D
## Pictures of devices, cars and people in a plain studio: --gear=<file.json>, a list of
## {name, ids: [device ids, "id|variant", "car:kind", "person:number|role", "bike:kind|number" or "rig:name"], turn (degrees), from: [x, y, z], to: [x, y, z], fov, gap}.
## A rig is one with its lettering on, as the player has it: forty, thirty, police, engine, ambulance, stop or medic. With --map=<id>
## it has the colors of that map. tools/world/liveries.json is a sheet of all that a map can paint.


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
	var floor_ := MeshInstance3D.new()
	floor_.mesh = PlaneMesh.new()
	floor_.mesh.size = Vector2(60, 60)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.22, 0.22, 0.23)
	floor_.material_override = fm
	add_child(floor_)
	var cam := Camera3D.new()
	cam.near = 0.01
	add_child(cam)
	cam.current = true
	Mats.setup()
	RenderingServer.global_shader_parameter_set("detail", 2.0)
	for s: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(GameState.args.gear)):
		var holder := Node3D.new()
		floor_.visible = s.get("floor", false)
		sun.directional_shadow_max_distance = 40.0 if floor_.visible else 8.0
		add_child(holder)
		var ids: Array = s.ids
		for i in ids.size():
			var id := String(ids[i]).split("|")
			if id[0].begins_with("bike:"):
				var b := Bicycle.make(id[0].substr(5), int(id[1]))
				b.rotation_degrees.y = s.get("turn", 0.0)
				b.position.x = ((ids.size() - 1) / 2.0 - i) * float(s.get("gap", 0.4))
				holder.add_child(b)
				for n in 60:
					b.ride(0.05, 0.0 if s.get("do", "") == "wait" else 3.0 + 0.3 * i, true, 0.0, 0.0, true, s.get("do", "") == "wait")
				continue
			if id[0].begins_with("person:"):
				var h := Human.make(int(id[0].substr(7)), id[1] if id.size() > 1 else "")
				h.rotation_degrees.y = s.get("turn", 0.0)
				h.position.x = ((ids.size() - 1) / 2.0 - i) * float(s.get("gap", 0.4))
				holder.add_child(h)
				h.umbrella = s.get("do", "") == "umbrella"
				h.phone = s.get("do", "") == "phone"
				for n in 40:
					match s.get("do", "stand"):
						"walk", "umbrella": h.walk(1.4, 0.02 + 0.004 * i)
						"run": h.walk(3.4, 0.02 + 0.004 * i)
						"sit": h.sit(0.1)
						_: h.stand(0.1)
				continue
			if id[0].begins_with("rig:"):
				var n := _rig(id[0].substr(4))
				holder.add_child(n)
				if n is Truck and n is not EngineTruck and n is not PoliceCar and n is not CityBus:
					AmbulanceRig.fit(n)
				n.set_physics_process(false)
				n.rotation_degrees.y = s.get("turn", 0.0)
				n.position.x = ((ids.size() - 1) / 2.0 - i) * float(s.get("gap", 0.4))
				continue
			var mi := MeshInstance3D.new()
			if id[0].begins_with("car:"):
				mi.mesh = Vehicles.mesh(id[0].substr(4))
				var paint: StandardMaterial3D = Vehicles.mat("paint").duplicate()
				paint.vertex_color_use_as_albedo = false
				paint.albedo_color = Vehicles.PAINT[(i * 3 + 3) % Vehicles.PAINT.size()] if id[0] != "car:service" else Color(0.8, 0.8, 0.78)
				mi.set_surface_override_material(0, paint)
			else:
				mi.mesh = Catalogue.mesh(id[0], id[1] if id.size() > 1 else "")
			mi.rotation_degrees.y = s.get("turn", 0.0)
			mi.position.x = ((ids.size() - 1) / 2.0 - i) * float(s.get("gap", 0.4))
			holder.add_child(mi)
			print(id[0], "  ", mi.mesh.get_aabb() if mi.mesh else "MISSING", "  ", mi.mesh.get_faces().size() / 3 if mi.mesh else 0, " triangles")
		cam.fov = s.get("fov", 40.0)
		cam.look_at_from_position(Vector3(s.from[0], s.from[1], s.from[2]), Vector3(s.to[0], s.to[1], s.to[2]))
		for i in 10:
			await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/%s.jpg" % s.name, 0.92)
		holder.free()
	get_tree().quit()


func _rig(what: String) -> Node3D:
	match what:
		"forty", "thirty": return CityBus.make(what, int(Maps.livery("fleet", BusTrade.FLEET)[what]))
		"police": return PoliceCar.make()
		"engine": return EngineTruck.make(int(Maps.number(Maps.yours("Engine"), "4")))
		"medic": return MedicKit.crew(3)
		"stop":
			var n := Node3D.new()
			StopArt.stop(n, {"t": Maps.street(0), "r": ["4", "11"], "n": 212})
			return n
	return Truck.new()                  # the ambulance is built on it
