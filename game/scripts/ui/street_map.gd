class_name StreetMap
extends Control
## The whole map with its signals, for the tablet. Drag to move, wheel to zoom, click a signal, or do it all
## with the arrows, plus, minus and Enter.

signal picked(site: Variant)          # a SignalSite, or a place of Roadside
signal placed(at: Vector3)       # in free roam: any spot at all

var game: Game
var mid := Vector2.ZERO        # metres
var scale_ := 0.12             # pixels to a metre
var chosen: Variant
var free := false              # any spot can be picked, not only a signal
var spot := Vector3.INF        # the one that is
var _img: Texture2D
static var _sheet: Texture2D   # the picture is read from disk once, for every page that has a map
static var _path := ""
var _drag := false
var _moved := 0.0


func _init(g: Game) -> void:
	game = g
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	focus_exited.connect(queue_redraw)
	var path: String = g.main.map.dir.path_join("map.png")
	if path != _path:
		var im := Image.load_from_file(path)
		im.generate_mipmaps()
		_sheet = ImageTexture.create_from_image(im)
		_path = path
	_img = _sheet
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func centre(p: Vector3, z := 0.22) -> void:
	mid = Vector2(p.x, p.z)
	scale_ = z


func _to(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - mid) * scale_ + size / 2.0


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## With the keyboard on the map the arrows move it, plus and minus bring it closer and farther, and Enter picks the
## signal nearest the cross in the middle.
func _typed(e: InputEventKey) -> bool:
	var way: Vector2 = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}.get(e.keycode, Vector2.ZERO)
	if way != Vector2.ZERO:
		mid += way * 60.0 / scale_
	elif e.keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		scale_ = clampf(scale_ * (1.0 / 1.2 if e.keycode in [KEY_MINUS, KEY_KP_SUBTRACT] else 1.2), 0.05, 1.6)
	elif e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not e.echo:
		_pick_at(size / 2.0, 60.0)
	else:
		return false
	return true


func _pick_at(p: Vector2, near: float) -> void:
	if free:
		var at := (p - size / 2.0) / scale_ + mid
		placed.emit(Vector3(at.x, 0.0, at.y))
		return
	var best: Variant = null
	for s: Variant in game.signals.sites + Roadside.places():
		var d := _to(s.at).distance_to(p)
		if d < near:
			near = d
			best = s
	if best:
		chosen = best
		picked.emit(best)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and _typed(e):
		accept_event()
	elif e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var under: Vector2 = (e.position - size / 2.0) / scale_ + mid
			var far: float = e.factor * (Scrolling.ZOOM if Scrolling.fingers else 1.0)
			scale_ = clampf(scale_ * pow(1.2, far if e.button_index == MOUSE_BUTTON_WHEEL_UP else -far), 0.05, 1.6)
			mid = under - (e.position - size / 2.0) / scale_
			accept_event()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed:
				_moved = 0.0
			elif _moved < 6.0:
				_pick_at(e.position, 16.0)
	elif e is InputEventMouseMotion and _drag:
		mid -= e.relative / scale_
		_moved += e.relative.length()
	var h: float = game.main.map.half
	mid = mid.clamp(Vector2(-h, -h), Vector2(h, h))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.42, 0.52, 0.40))
	var h: float = game.main.map.half
	draw_texture_rect(_img, Rect2(_to(Vector3(-h, 0, -h)), Vector2(h, h) * 2.0 * scale_), false)
	for o: Vector4 in GameState.outages:
		draw_circle(_to(Vector3(o.x, 0, o.y)), o.z * scale_, Color(0.06, 0.07, 0.16, 0.45))
	for q: Array in game.crew.ribbons() if game.crew else []:
		var line := PackedVector2Array()
		for v: Vector3 in q[0]:
			line.append(_to(v))
		draw_polyline(line, Color(0.1, 0.1, 0.12), clampf(scale_ * 16.0, 6.0, 14.0))
		var wide := clampf(scale_ * 11.0, 3.5, 10.0)
		match str(q[2]) if q.size() > 2 else "":
			"dashes": draw_multiline(dashes(line, wide * 2.2), q[1], wide)
			"thin": draw_polyline(line, q[1], wide * 0.4)
			_: draw_polyline(line, q[1], wide)
	var hit := {}
	for r: Dictionary in game.storms.active.get("sites", []):
		hit[r.site] = Storms.state(r.site)
	var calls := {}
	for j in game.jobs.open:
		calls[j.site] = true
	var font := UI.display_font()
	for s in game.signals.sites:
		var p := _to(s.at)
		if not Rect2(-20, -20, size.x + 40, size.y + 40).has_point(p):
			continue
		var r := clampf(scale_ * 14.0, 2.5, 6.0)
		draw_circle(p, r + 1.2, Color(0.1, 0.1, 0.12))
		draw_circle(p, r, UI.GREEN.darkened(0.15))
		if hit.has(s):
			draw_circle(p, r + 5.0, Color(0.05, 0.05, 0.08))
			draw_circle(p, r + 3.0, {"dark": UI.RED, "signs": UI.AMBER, "flash": UI.AMBER, "normal": UI.GREEN}[hit[s]])
			# In letters too, for whoever can't tell the colors apart.
			draw_string(font, p + Vector2(-4, 5), {"dark": "X", "signs": "S", "flash": "F", "normal": ""}[hit[s]], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.05, 0.08))
		if calls.has(s):
			_flag(p, UI.AMBER)
		if game.jobs.active.get("site") == s:
			_flag(p, UI.RED, true)
		if s == chosen or scale_ > 0.75:
			draw_string_outline(font, p + Vector2(11, 5), s.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color.WHITE)
			draw_string(font, p + Vector2(11, 5), s.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.1, 0.1, 0.12))
	# Flashers over STOP signs and school beacons are smaller, and pointed.
	for b: Variant in Roadside.places():
		var p := _to(b.at)
		if not Rect2(-20, -20, size.x + 40, size.y + 40).has_point(p):
			continue
		var r := clampf(scale_ * 14.0, 2.5, 6.0)
		for q: Array in [[r + 1.6, Color(0.1, 0.1, 0.12)], [r, Roadside.of(b).COLOR]]:
			draw_colored_polygon(PackedVector2Array([p + Vector2(0, -q[0]), p + Vector2(q[0], 0), p + Vector2(0, q[0]), p + Vector2(-q[0], 0)]), q[1])
		if calls.has(b):
			_flag(p, UI.AMBER)
		if is_same(game.jobs.active.get("site"), b):
			_flag(p, UI.RED, true)
		if is_same(b, chosen) or scale_ > 0.75:
			draw_string_outline(font, p + Vector2(11, 5), b.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color.WHITE)
			draw_string(font, p + Vector2(11, 5), b.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.1, 0.1, 0.12))
	for q in game.main.premises.places:
		var p := _to(q.at(q.d.size[0] / 2.0, 0.0, q.d.size[1] / 2.0))
		draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), Color(0.1, 0.1, 0.12))
		draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color("b23a30"))
		if scale_ > 0.28 or q.d.get("trade", "") == game.trade or game.trade == "fire":
			draw_string_outline(font, p + Vector2(14, 5), q.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color.WHITE)
			draw_string(font, p + Vector2(14, 5), q.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.12))
	game.upkeep.mark(self)
	game.fueling.mark(self)
	if game.crew:
		for m: Array in game.crew.marks():
			_spot(_to(m[0]), m[2], str(m[3]) if m.size() > 3 else "")
		for j: Dictionary in game.crew.open:
			_flag(_to(game.crew.spot(j).at), UI.AMBER)
		if not game.crew.active.is_empty():
			_flag(_to(game.crew.spot(game.crew.active).at), UI.RED, true)
	for m: Mate in Party.mates.values():
		var at := _to(m.place())
		draw_circle(at, 7.0, Color(0.1, 0.1, 0.12))
		draw_circle(at, 5.0, UI.GREEN)
		draw_string_outline(font, at + Vector2(11, 5), m.name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color.WHITE)
		draw_string(font, at + Vector2(11, 5), m.name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.12))
	if game.asked_at != Vector3.INF:
		_flag(_to(game.asked_at), UI.GREEN, false, "?")
	if spot != Vector3.INF:
		_flag(_to(spot), UI.GREEN, true, "+")
	# The truck is square and you are round, so nobody has to tell them by colour.
	_mark(_to(game.truck.global_position), -game.truck.global_basis.z, UI.DARK.BG, true)
	# The bicycle is a ring, like a wheel.
	if not game.bikes.bike.stowed and game.player.bike == null:
		var at := _to(game.bikes.bike.global_position)
		draw_circle(at, 7.0, Color.WHITE, true, -1.0, true)
		draw_circle(at, 5.5, UI.DARK.BG, true, -1.0, true)
		draw_circle(at, 2.5, Color.WHITE, true, -1.0, true)
	if game.player.truck == null:
		_mark(_to(game.player.global_position), -game.player.global_basis.z, UI.LIGHT.ACCENT, false)
	_draw_here(font)
	if has_focus():
		var c := size / 2.0
		for d: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(c - d * 14.0, c + d * 14.0, Color(0.1, 0.1, 0.12), 5.0)
			draw_line(c - d * 13.0, c + d * 13.0, Color.WHITE, 2.0)


## Where they are, in words, in the corner.
func _draw_here(font: Font) -> void:
	var here: String = game.hud.map.here.text
	if here == "":
		return
	here = "You're here: " + here
	var wide := font.get_string_size(here, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var room := minf(wide, size.x - 36.0)
	draw_rect(Rect2(8, 8, room + 20.0, 32), Color(UI.DARK.BG, 0.92))
	draw_string(font, Vector2(18, 30), here, HORIZONTAL_ALIGNMENT_LEFT, -1, int(18.0 * room / maxf(1.0, wide)), Color.WHITE)


## A line cut into dashes, as pairs of points. The dashes run on round its bends.
static func dashes(line: PackedVector2Array, long: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := long
	var on := true
	for i in range(1, line.size()):
		var a := line[i - 1]
		var far := a.distance_to(line[i])
		var way := a.direction_to(line[i])
		while far > 0.0:
			var by := minf(left, far)
			if on:
				out.append(a)
				out.append(a + way * by)
			a += way * by
			far -= by
			left -= by
			if left <= 0.0:
				left = long
				on = not on
	return out


## A place of the trade. `shape` tells it from others where its color does: a letter, or "ring" for one that is done with.
func _spot(p: Vector2, c: Color, shape: String) -> void:
	if shape.length() == 1:
		draw_circle(p, 8.0, Color(0.1, 0.1, 0.12))
		draw_circle(p, 6.5, c)
		var f := UI.display_font()
		var at := p + Vector2(-f.get_string_size(shape, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x / 2.0, 4.0)
		draw_string_outline(f, at, shape, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 4, Color(0.1, 0.1, 0.12))
		draw_string(f, at, shape, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
		return
	draw_circle(p, 5.5, Color(0.1, 0.1, 0.12))
	draw_circle(p, 4.0, c)
	if shape == "ring":
		draw_circle(p, 2.0, Color(0.1, 0.1, 0.12))


## A call. Yours has a white ring round it as well, so the color isn't all there is to tell it by.
func _flag(p: Vector2, c: Color, mine := false, letter := "!") -> void:
	if mine:
		draw_circle(p, 15, Color(0.08, 0.08, 0.1))
		draw_circle(p, 13.5, Color.WHITE)
	draw_circle(p, 11, Color(0.08, 0.08, 0.1))
	draw_circle(p, 9, c)
	draw_string(UI.display_font(), p + Vector2(-3 if letter == "!" else -4, 6), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.08, 0.08, 0.1))


func _mark(p: Vector2, dir: Vector3, c: Color, square: bool) -> void:
	var f := Vector2(dir.x, dir.z).normalized()
	var s := Vector2(-f.y, f.x)
	for k: Array in [[3.0, Color.WHITE], [0.0, c]]:
		var g: float = k[0]
		if square:
			draw_colored_polygon([p + (f + s) * (8.0 + g), p + (f - s) * (8.0 + g), p - (f + s) * (8.0 + g), p - (f - s) * (8.0 + g)], k[1])
		else:
			draw_circle(p, 9.0 + g, k[1], true, -1.0, true)
	draw_colored_polygon([p + f * 7.0, p - f * 4.0 + s * 5.0, p - f * 4.0 - s * 5.0], Color.WHITE)
