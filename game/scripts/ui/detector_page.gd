class_name DetectorPage
extends VBoxContainer
## What a detector card sees, on a small monitor or a laptop: the live picture with its zones, the radar's
## plan, the wireless sensors' batteries, or the loops' tuning. The zones can be moved here.

const STEP_M := 0.5
const SIZE := Vector2i(960, 600)
const HALF := 1.396                  # how far from straight down the overhead lens sees, in radians

var site: SignalSite
var game: Game
var sensor := -1
var dead := ""                       # why there is nothing to see
var _vp: SubViewport
var _cam: Camera3D
var _over: Control
var _zones: Array = []               # [detector, four corners]
var _rows: VBoxContainer
var _note: Label
var _t := 0.0
var _saved := Vector2.ZERO           # where the zones are on file; those only moved go back there


static func open(g: Game, s: SignalSite, card: int) -> DetectorPage:
	var p := DetectorPage.new()
	p.game = g
	p.site = s
	p.add_theme_constant_override("separation", 12)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not s.sensors.is_empty():
		p.sensor = 0 if s.sees in ["fisheye", "puck"] else card - 1
	var c: Dictionary = s.cab.cards[card]
	if not c.in:
		p.dead = "NO CARD"
	elif c.bad.has("dead"):
		p.dead = "CARD NOT ANSWERING"
	elif s.cab.filtered_v() < 80.0 or s.cab.dc_v() < 18.0:
		p.dead = "NO POWER"
	return p


func _exit_tree() -> void:
	if sensor >= 0:
		site.sensors[sensor].shift = _saved


func _ready() -> void:
	if sensor >= 0:
		_saved = site.sensors[sensor].shift
	var type: String = site.sensors[sensor].type if sensor >= 0 else "loop"
	if type in Sensors.PICTURE:
		_picture(type)
	elif type in ["radar", "advance"]:
		_plan()
	else:
		_table()
	_note = UI.label("", 17, UI.MUTED)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)
	_process(0.0)


func _process(delta: float) -> void:
	_t -= delta
	if _over:
		_over.queue_redraw()
	if _t <= 0.0:
		_t = 0.25
		if _rows:
			_fill()
		_note.text = _says()


## The line under the picture: what the card itself reports. It never says what is wrong, only what it knows.
func _says() -> String:
	if dead != "":
		return "The card isn't answering."
	if sensor < 0:
		return "Frequency falls and ΔL rises as metal comes over a loop. A loop with a broken wire has no frequency, and the card calls until it's fixed."
	var q: Dictionary = site.sensors[sensor]
	match q.type:
		"puck": return "Each sensor feels a car bend the earth's magnetic field and reports it by radio. Its battery lasts about ten years. When it runs out, the sensor goes silent."
		"motion": return "It listens for its own echo changing pitch off something that moves. It can't see a car that's standing still."
		"radar", "advance":
			return "NO DATA FROM THE UNIT. The card holds a call on every lane." if q.bad == "dead" else "Dots are what the radar is tracking, with their speed in mph. Boxes are the zones. The two should line up."
	if q.bad == "dead":
		return "VIDEO LOSS. The card holds a call on every zone."
	if q.bad == "dirty":
		return "LOW CONTRAST. The card can't tell cars from road, so it holds a call on every zone."
	return "A zone lights when the card sees a car in it."


# ---------------------------------------------------------------- pictures

func _picture(type: String) -> void:
	var q: Dictionary = site.sensors[sensor]
	var lost: bool = dead != "" or q.bad == "dead"
	var frame := AspectRatioContainer.new()
	frame.ratio = float(SIZE.x) / SIZE.y
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(frame)
	var hold := Control.new()
	frame.add_child(hold)
	if not lost:
		_vp = SubViewport.new()
		_vp.size = Vector2i(1500, 1500) if type == "fisheye" else SIZE
		_vp.world_3d = game.get_viewport().world_3d
		_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_vp.positional_shadow_atlas_size = 1024
		add_child(_vp)
		_cam = Camera3D.new()
		_cam.near = 0.3
		_cam.far = 400.0
		_vp.add_child(_cam)
		_cam.current = true
		var from: Vector3 = q.at + q.out * 0.35
		if type == "fisheye":
			_cam.fov = rad_to_deg(HALF) * 2.0
			_cam.look_at_from_position(q.at - Vector3(0, 0.16, 0), q.at - Vector3(0, 9, 0), Vector3(0, 0, -1))
		else:
			_cam.fov = 38.0
			var ap: Dictionary = site.approaches[q.approach]
			var to: Vector3 = Vector3(ap.stop[0], ap.stop[1], ap.stop[2]) + q.out * 9.0
			_cam.look_at_from_position(from, to)
			if q.bad == "aim":
				_cam.rotate_y(0.62)
				_cam.rotate_object_local(Vector3.RIGHT, 0.22)
		var tr := TextureRect.new()
		tr.texture = _vp.get_texture()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/detector_picture.gdshader")
		m.set_shader_parameter("kind", {"thermal": 1, "fisheye": 2}.get(type, 0))
		m.set_shader_parameter("dirt", 1.0 if q.bad == "dirty" else 0.0)
		m.set_shader_parameter("half_view", HALF)
		m.set_shader_parameter("aspect", frame.ratio)
		tr.material = m
		hold.add_child(tr)
		_lay_zones()
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.clip_contents = true
	_over.draw.connect(_draw_picture.bind(type, lost))
	hold.add_child(_over)
	if not lost:
		_movers()


func _mine() -> Array:
	return range(site.ctl.detectors.size()).filter(func(i: int) -> bool: return site.ctl.detectors[i].sensor == sensor)


func _lay_zones() -> void:
	_zones.clear()
	var v: SiteView = game.signals.views.get(site.id)
	if v == null:
		return
	var by: Vector2 = site.sensors[sensor].shift
	for i: int in _mine():
		var d: Dictionary = site.ctl.detectors[i]
		var ring := []
		for k: Array in [[-1.45, 0.0], [1.45, 0.0], [1.45, 0.5], [1.45, 1.0], [-1.45, 1.0], [-1.45, 0.5]]:
			ring.append(v.det_point(d, k[0], k[1], by) + Vector3(0, 0.1, 0))
		_zones.append([i, ring])


## Where a place in the world is on the picture, or null when it is not on it.
func _on_screen(p: Vector3) -> Variant:
	if _cam.is_position_behind(p):
		return null
	var u := _cam.unproject_position(p) / Vector2(_vp.size)
	if _cam.fov > 100.0:
		var a := float(SIZE.x) / SIZE.y
		var q := (u - Vector2(0.5, 0.5)) * 2.0
		var r := q.length()
		if r > 0.0001:
			q *= minf(0.985, atan(r * tan(HALF)) / HALF) / r
		u = q / Vector2(a, 1.0) * 0.5 + Vector2(0.5, 0.5)
	return u * _over.size


func _draw_picture(type: String, lost: bool) -> void:
	var o := _over
	var f := UI.mono_font()
	if o.size.y < 40.0:
		return
	if lost:
		o.draw_rect(Rect2(Vector2.ZERO, o.size), Color(0.02, 0.05, 0.36))
		var text := dead if dead != "" else "NO VIDEO"
		o.draw_string(f, Vector2(0, o.size.y * 0.52), text, HORIZONTAL_ALIGNMENT_CENTER, o.size.x, int(o.size.y / 13.0), Color(0.92, 0.94, 1.0))
		return
	if type == "thermal":
		_heat()
	for z: Array in _zones:
		var pts := PackedVector2Array()
		for p: Vector3 in z[1]:
			var q: Variant = _on_screen(p)
			if q != null:
				pts.append(q)
		if pts.size() < 6:
			continue
		var on: bool = site.ctl.detectors[z[0]].on
		var c := Color(1.0, 0.25, 0.15) if on else Color(0.35, 1.0, 0.45)
		if on and Geometry2D.triangulate_polygon(pts).size() > 0:
			o.draw_colored_polygon(pts, Color(c, 0.30))
		pts.append(pts[0])
		o.draw_polyline(pts, c, 2.0, true)
		var mid := Vector2.ZERO
		for i in 6:
			mid += pts[i] / 6.0
		o.draw_string(f, mid + Vector2(-8, 6), str(site.ctl.detectors[z[0]].phase), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	var q: Dictionary = site.sensors[sensor]
	o.draw_string(f, Vector2(14, 26), str(q.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.9))
	o.draw_string(f, Vector2(14, o.size.y - 14), "%02d:%02d:%02d" % [int(game.signals.clock / 3600.0) % 24, int(game.signals.clock / 60.0) % 60, int(game.signals.clock) % 60], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(1, 1, 1, 0.9))


## Warm things on a thermal picture: the engine and the tyres of every car, and what the car hides behind it.
func _heat() -> void:
	for id in game.main.traffic.lanes_near(site):
		for c: Traffic.Car in game.main.traffic.lane(id).cars:
			var mid: Variant = _on_screen(c.pos + Vector3(0, 0.6, 0))
			var up: Variant = _on_screen(c.pos + Vector3(0, 1.6, 0))
			if mid == null or up == null or not Rect2(Vector2.ZERO, _over.size).has_point(mid):
				continue
			var k: float = (mid as Vector2).distance_to(up)
			for r: Array in [[1.9, 0.10], [1.4, 0.16], [0.9, 0.26]]:
				_over.draw_circle(mid, k * r[0], Color(1, 1, 0.96, r[1]))


## Keys that move the zones. A card that is set up right needs none of them.
func _movers() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(UI.label("Move the zones", 18, UI.MUTED))
	for q: Array in [["Nearer", Vector2(STEP_M, 0)], ["Farther", Vector2(-STEP_M, 0)], ["Left", Vector2(0, -1)], ["Right", Vector2(0, 1)]]:
		var b := Button.new()
		b.text = q[0]
		b.pressed.connect(func() -> void:
			var by: Vector2 = q[1]
			if by.y != 0.0 and sensor >= 0 and site.sees != "fisheye":
				by.y *= -STEP_M          # it looks at the lanes from ahead, so their right is its left
			else:
				by.y *= STEP_M
			site.sensors[sensor].shift += by
			_lay_zones())
		row.add_child(b)
	var s := Button.new()
	s.text = "Save zones"
	UI.lead(s)
	s.pressed.connect(func() -> void:
		var good := Sensors.save_zones(site, sensor)
		_saved = site.sensors[sensor].shift
		GameState.deed.emit("zones_set", site, sensor)
		GameState.toast.emit("Zones saved, on the lanes." if good else "Zones saved, but they aren't on the lanes.", "good" if good else "warn"))
	row.add_child(s)
	add_child(row)


# ---------------------------------------------------------------- radar

func _plan() -> void:
	_over = Control.new()
	_over.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_over.clip_contents = true
	add_child(_over)
	_over.draw.connect(_draw_plan)


func _draw_plan() -> void:
	var o := _over
	var f := UI.mono_font()
	var q: Dictionary = site.sensors[sensor]
	o.draw_rect(Rect2(Vector2.ZERO, o.size), Color(0.015, 0.045, 0.05))
	if dead != "" or q.bad == "dead":
		o.draw_string(f, Vector2(0, o.size.y * 0.52), dead if dead != "" else "NO DATA", HORIZONTAL_ALIGNMENT_CENTER, o.size.x, 40, Color(0.75, 0.9, 0.9))
		return
	var ap: Dictionary = site.approaches[q.approach]
	var far := 125.0 if q.type == "advance" else 62.0
	var from: Vector3 = q.at
	var out: Vector3 = q.out
	var right := out.cross(Vector3.UP)
	var k := (o.size.x - 80.0) / far
	# Range runs to the right, as the unit draws it.
	var to := func(p: Vector3, turn := 0.0) -> Vector2:
		var d := (p - from).rotated(Vector3.UP, turn)
		return Vector2(40.0 + d.dot(out) * k, o.size.y / 2.0 + d.dot(right) * k)
	for ft in range(50, int(far / 0.3048), 50):
		var r := ft * 0.3048
		o.draw_arc(Vector2(40, o.size.y / 2.0), r * k, -0.5, 0.5, 40, Color(0.1, 0.32, 0.33), 1.0, true)
		o.draw_string(f, Vector2(44 + r * k, o.size.y - 10), "%d ft" % ft, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.3, 0.6, 0.6))
	var stop := Vector3(ap.stop[0], from.y, ap.stop[2])
	for l: Dictionary in ap.lanes:
		for e: float in [-1.65, 1.65]:
			var a := stop - out.cross(Vector3.UP) * (float(l.o) + e)
			o.draw_line(to.call(a), to.call(a + out * far), Color(0.16, 0.42, 0.42), 1.0, true)
	for i: int in _mine():
		var d: Dictionary = site.ctl.detectors[i]
		for l: Dictionary in ap.lanes:
			if int(l.id) == int(d.lane):
				var a: Vector3 = stop - right * float(l.o) - out * float(d.at)
				var b := a - out * float(d.len)
				var pts := PackedVector2Array([to.call(a + right * 1.4), to.call(a - right * 1.4), to.call(b - right * 1.4), to.call(b + right * 1.4)])
				var c := Color(1.0, 0.3, 0.2) if d.on else Color(0.35, 1.0, 0.5)
				if d.on:
					o.draw_colored_polygon(pts, Color(c, 0.35))
				pts.append(pts[0])
				o.draw_polyline(pts, c, 2.0, true)
	var turn := 0.30 if q.bad == "aim" else 0.0
	for l: Dictionary in ap.lanes:
		for c: Traffic.Car in game.main.traffic.lane(int(l.id)).cars:
			var p: Vector2 = to.call(Vector3(c.pos.x, from.y, c.pos.z), turn)
			if p.x > 40.0 and p.x < o.size.x:
				o.draw_circle(p, 6.0, Color(1.0, 0.85, 0.3))
				o.draw_string(f, p + Vector2(9, -7), str(roundi(c.v * 2.237)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.9, 0.5))
	o.draw_colored_polygon(PackedVector2Array([Vector2(24, o.size.y / 2.0 - 12), Vector2(40, o.size.y / 2.0), Vector2(24, o.size.y / 2.0 + 12)]), Color(0.8, 0.95, 0.95))
	o.draw_string(f, Vector2(14, 26), str(q.name).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.8, 0.95, 0.95))


# ---------------------------------------------------------------- lists

func _table() -> void:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(s)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 6)
	s.add_child(_rows)


func _fill() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	if dead != "":
		_line([dead], UI.RED)
		return
	var hub: bool = site.sees == "puck"
	var lost: bool = hub and site.sensors[0].bad == "dead"
	if lost:
		_line(["NO ANSWER FROM THE HUB. The card holds a call on every lane."], UI.RED)
	_line(["No.", "Lane", "Phase"] + (["Battery", "Signal", "Last heard"] if hub else (["Frequency", "ΔL/L", "State"] if site.sees == "loop" else ["", "", "State"])), UI.MUTED)
	for i in site.ctl.detectors.size():
		var d: Dictionary = site.ctl.detectors[i]
		var a: Dictionary = site.approaches[d.approach]
		var h := absi(hash("%d of signal %d in the road" % [i * 37 + site.id, site.id]))
		var cells := [str(i + 1), "%s %s, %s" % [a.street, a.bound, "advance" if d.mode == "pulse" else "stop line"], str(d.phase)]
		var c := UI.TEXT
		if hub:
			var flat: bool = d.get("flat", false)
			cells += ["%.2f V" % (2.31 if flat else 3.42 + (h % 23) / 100.0), "none" if flat or lost else "-%d dBm" % (62 + h % 21), "11 days ago" if flat else ("lost" if lost else ("car" if d.on else "now"))]
			c = UI.RED if flat else c
		elif site.sees == "loop":
			var open: bool = d.get("open_loop", false)
			cells += ["none" if open else "%.1f kHz" % (31.0 + (h % 190) / 10.0 + (0.6 if d.on else 0.0)), "none" if open else ("%.2f %%" % (1.2 + (h % 90) / 100.0) if d.on else "0.00 %"), "OPEN LOOP" if open else ("CALL" if d.on else "clear")]
			c = UI.RED if open else c
		else:
			cells += ["", "", "CALL" if d.on else "clear"]
		_line(cells, c)


func _line(cells: Array, c: Color) -> void:
	var row := HBoxContainer.new()
	for i in cells.size():
		var l := UI.label(str(cells[i]), 18, c)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.size_flags_stretch_ratio = 4.0 if i == 1 or cells.size() == 1 else (0.6 if i in [0, 2] else 1.3)
		row.add_child(l)
	_rows.add_child(row)
