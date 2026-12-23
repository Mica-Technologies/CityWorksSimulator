extends RefCounted
## The headquarters: rigs in the bays, police cars and the radio tower in the yard, the radio shop, and the dispatch
## floor upstairs with its consoles and the wall they look at.

const UP := 4.2                     # the floor of the dispatch room
## Consoles: [x, z, what its four screens show]. The front row leaves the middle free for the player's own.
const DESKS := [[32.9, 29.05, ["calls", "map", "radio", "phones"]], [39.1, 29.05, ["units", "calls", "map", "radio"]], [32.2, 25.2, ["phones", "calls", "map", "units"]], [36.0, 25.2, ["calls", "units", "map", "radio"]], [39.8, 25.2, ["map", "calls", "radio", "phones"]], [36.0, 21.75, ["units", "calls", "map", "weather"]]]
## Screens on the walls: [tile, x, up, z, yaw, width].
const WALL := [["map", 30.62, 1.78, 31.80, 0.0, 2.30], ["calls", 33.05, 1.92, 31.80, 0.0, 2.30], ["city", 38.72, 1.92, 31.80, 0.0, 3.50], ["weather", 41.62, 1.92, 31.80, 0.0, 2.10], ["clock", 36.0, 2.78, 31.80, 0.0, 1.40], ["system", 29.20, 1.92, 24.2, -90.0, 2.0]]


func fit(s: Stage) -> void:
	load("res://scripts/bases/station.gd").rigs(s, s.place.map.base.rigs, ["1", "5"], "1")
	if not await s.breathe():
		return
	_bay(s)
	_radio_shop(s)
	if not await s.breathe():
		return
	_yard(s)
	if not await s.breathe():
		return
	_floor(s)
	_glass(s)


func _bay(s: Stage) -> void:
	s.zone("shop", true, 95.0)
	for x: float in [9.67, 15.0, 20.33]:
		s.stamp("bay_lines:4.3:18", x, 36.2)
	s.stamp("tool_wall:3.0", 7.17, 35.4, -90.0, 1.35)
	s.stand("bottles:1.6", 7.48, 35.4, -90.0, Vector3(1.6, 1.25, 0.42))
	s.stamp("flag:1.9", 7.16, 31.4, -90.0, 3.95)
	s.stamp("hose_hang:8:3.4", 13.9, 26.85)
	s.stamp("fan", 17.6, 26.85, 160.0)
	s.block(17.6, 26.85, 0.0, Vector3(0.75, 1.0, 0.7))
	for q: Array in [[12.35, 45.5], [17.68, 45.5]]:
		s.stand("cones:7", q[0], q[1], 10.0, Vector3(0.38, 1.0, 0.38))


func _radio_shop(s: Stage) -> void:
	s.zone("shop", true, 95.0)
	s.stamp("bay_lines:3.6:5.0", 12.0, 15.0)
	s.stand("radio_rack:2.1", 16.52, 12.75, 90.0, Vector3(0.6, 2.1, 0.55))
	s.stand("radio_rack:2.1", 16.52, 13.42, 90.0, Vector3(0.6, 2.1, 0.55))
	s.stand("cavities:4", 16.60, 14.32, 90.0, Vector3(0.8, 1.1, 0.26))
	s.stamp("antennas:1.5", 7.16, 12.95, -90.0, 1.35)
	s.stand("reel:0.42:0.36:0.7:jacket", 7.75, 18.35, -80.0, Vector3(0.45, 0.85, 0.85))
	s.zone("bench", true, 34.0)
	var y := 0.905
	s.stamp("charger:6", 8.05, 19.52, 0.0, y)
	s.stamp("charger:6", 8.68, 19.52, 0.0, y)
	s.stamp("scope", 9.36, 19.56, 0.0, y)
	s.stamp("supply", 9.86, 19.56, 0.0, y)
	s.stamp("mobile:open", 10.42, 19.40, 8.0, y)
	s.stamp("meter", 10.72, 19.34, -14.0, y)
	s.stamp("solder", 11.05, 19.54, 0.0, y)
	s.stamp("mobile", 11.46, 19.56, -6.0, y)
	s.stamp("mobile", 11.47, 19.55, 3.0, y + 0.055)
	s.stamp("portable", 11.78, 19.42, 25.0, y)
	s.stamp("portable:yard_yellow", 11.90, 19.40, -10.0, y)


func _yard(s: Stage) -> void:
	s.zone("yard", false, 260.0)
	var n := 11
	for q: Array in [[14.6, "police:%d"], [17.4, "police:%d"], [20.2, "police:%d"], [25.8, "police:%d"], [28.6, "vehicle:suv:#20262e"]]:
		s.stand(q[1] % n if "%d" in q[1] else q[1], q[0], 3.25, 0.0 if n % 3 else 180.0, Vector3(1.9, 1.5, 4.8))
		n += 3
	s.put(0, 0)
	for i in 7:
		s.k.box("collar", Vector3(13.15 + i * 2.8, 0.002, 0.7), Vector3(13.25 + i * 2.8, 0.008, 5.9), 0.0)
	for i in 6:
		s.stamp("bumper", 14.6 + i * 2.8, 0.75)
	# The sally port keeps one ready.
	s.zone("shop", true, 95.0)
	s.stand("police:7", 39.5, 17.2, 0.0, Vector3(1.9, 1.5, 4.8))
	# The tower, its cabin and its generator behind their own fence.
	s.zone("tower", false, 900.0)
	s.stamp("tower:38", 41.0, 2.8)
	s.block(41.0, 2.8, 0.0, Vector3(2.0, 6.0, 2.0))
	s.zone("yard", false, 260.0)
	s.stand("shelter:3.0:2.7:2.2", 36.6, 2.1, 180.0, Vector3(3.9, 2.8, 2.3))
	s.stand("generator:2.6", 33.3, 2.4, 0.0, Vector3(1.1, 1.5, 2.7))
	s.fence([Vector2(31.8, 0.5), Vector2(44.5, 0.5), Vector2(44.5, 5.0), Vector2(39.6, 5.0)])
	s.fence([Vector2(39.6, 5.0), Vector2(38.4, 5.0)], 2.1, true)
	s.fence([Vector2(38.4, 5.0), Vector2(31.8, 5.0), Vector2(31.8, 0.5)])
	s.fence([Vector2(7.4, 0.5), Vector2(31.8, 0.5)])
	for x: float in [10.05, 13.95, 37.35, 41.65]:
		s.stand("bollard", x, 11.3, 0.0, Vector3(0.2, 1.05, 0.2))
	for q: Array in [[8.4, 3.1], [17.0, 5.4], [22.0, 3.1], [30.0, 5.4], [43.0, 5.4]]:
		s.lamp(q[0], 12.0, q[1], 0.0)


func _floor(s: Stage) -> void:
	s.zone("dispatch", true, 60.0)
	for d: Array in DESKS:
		s.stand("console", d[0], d[1], 0.0, Vector3(2.1, 1.0, 0.85), UP)
		s.desk_seats(d[0] - 1.0, d[1] - 0.42, d[0] + 1.0, d[1] + 0.4, UP, "n")
		s.stamp("chair", d[0], d[1] - 0.90, 180.0 + sin(d[0] * 5.0 + d[1]) * 9.0, UP)
	# Frames of the screens on the walls.
	for w: Array in WALL:
		var h := _high(w)
		s.put(w[1], w[3], w[4], UP + w[2])
		s.k.box("dark", Vector3(-w[5] / 2 - 0.02, -h / 2 - 0.025, 0.004), Vector3(w[5] / 2 + 0.02, h / 2 + 0.02, 0.05), 0.006)
	# Along the back wall: files, a printer, spare chairs.
	for x: float in [38.4, 39.5, 40.6]:
		s.put(x, 20.42, 180.0, UP)
		s.k.box("ivory", Vector3(-0.53, 0.0, -0.24), Vector3(0.53, 0.98, 0.24), 0.006)
		for i in 3:
			s.k.box("body_alu", Vector3(-0.50, 0.04 + i * 0.31, -0.252), Vector3(0.50, 0.33 + i * 0.31, -0.24), 0.003)
			s.k.box("dark", Vector3(-0.09, 0.22 + i * 0.31, -0.262), Vector3(0.09, 0.24 + i * 0.31, -0.25), 0.002)
	s.solid(37.85, 20.17, 41.15, 20.67, 0.98, UP)
	s.stamp("printer", 38.5, 20.44, 180.0, UP + 0.98)
	s.stamp("charger:8", 39.6, 20.42, 180.0, UP + 0.98)
	s.stamp("chair", 42.2, 21.2, 215.0, UP)
	s.block(42.2, 21.2, 0.0, Vector3(0.6, 1.2, 0.6), UP)


static func _high(w: Array) -> float:
	var t: Rect2 = DispatchScreens.TILE[w[0]]
	return w[5] * t.size.y / t.size.x


## One mesh for every lit glass of the room: each shows its part of the one picture.
func _glass(s: Stage) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d: Array in DESKS:
		for i in 4:
			var g: Array = Stock.CONSOLE_GLASS[i]
			_pane(st, d[2][i], Transform3D(Basis(), Vector3(d[0], UP, d[1])) * Transform3D(Basis(Vector3.UP, deg_to_rad(g[3])), Vector3(g[0], g[1], g[2] - 0.0005)), g[4], g[5])
	for w: Array in WALL:
		_pane(st, w[0], Transform3D(Basis(Vector3.UP, deg_to_rad(w[4])), Vector3(w[1], UP + w[2], w[3])), w[5], _high(w))
	var port := SubViewport.new()
	port.size = DispatchScreens.SIZE
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	var face := DispatchScreens.new(s.main())
	port.add_child(face)
	s.root.add_child(port)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.01, 0.01, 0.012)
	m.roughness = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color.BLACK
	m.emission_texture = port.get_texture()
	m.emission_energy_multiplier = 1.0
	s.screens = [port, face, m]
	s.add(st.commit(), true, 60.0, "Glass", m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _pane(st: SurfaceTool, tile: String, at: Transform3D, w: float, h: float) -> void:
	var r: Rect2 = DispatchScreens.TILE[tile]
	var full := Vector2(DispatchScreens.SIZE)
	# Seen from -z, +x is on the left.
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0), Vector2(0, 1), Vector2(1, 1)]:
		st.set_normal(at.basis * Vector3(0, 0, -1))
		st.set_uv((r.position + r.size * q) / full)
		st.add_vertex(at * Vector3((0.5 - q.x) * w, (0.5 - q.y) * h, 0))
