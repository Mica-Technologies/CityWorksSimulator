class_name StreetMap
extends Control
## The whole map with its signals, for the tablet. Drag to move, wheel to zoom, click a signal.

signal picked(site: SignalSite)

var game: Game
var mid := Vector2.ZERO        # metres
var scale_ := 0.12             # pixels to a metre
var chosen: SignalSite
var _img: Texture2D
var _drag := false
var _moved := 0.0


func _init(g: Game) -> void:
	game = g
	clip_contents = true
	var im := Image.load_from_file(g.main.map.dir.path_join("map.png"))
	im.generate_mipmaps()
	_img = ImageTexture.create_from_image(im)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func centre(p: Vector3, z := 0.22) -> void:
	mid = Vector2(p.x, p.z)
	scale_ = z


func _to(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) - mid) * scale_ + size / 2.0


func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			var under: Vector2 = (e.position - size / 2.0) / scale_ + mid
			scale_ = clampf(scale_ * (1.2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2), 0.05, 1.6)
			mid = under - (e.position - size / 2.0) / scale_
			accept_event()
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
			if e.pressed:
				_moved = 0.0
			elif _moved < 6.0:
				var best := 16.0
				for s in game.signals.sites:
					var d := _to(s.at).distance_to(e.position)
					if d < best:
						best = d
						chosen = s
						picked.emit(s)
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
		if calls.has(s):
			_flag(p, UI.AMBER)
		if game.jobs.active.get("site") == s:
			_flag(p, UI.RED)
		if s == chosen or scale_ > 0.75:
			draw_string_outline(font, p + Vector2(11, 5), s.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color.WHITE)
			draw_string(font, p + Vector2(11, 5), s.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.1, 0.1, 0.12))
	_arrow(_to(game.truck.global_position), -game.truck.global_basis.z, Color(0.93, 0.5, 0.08))
	if game.player.truck == null:
		_arrow(_to(game.player.global_position), -game.player.global_basis.z, Color(0.1, 0.35, 0.85))


func _flag(p: Vector2, c: Color) -> void:
	draw_circle(p, 11, Color(0.08, 0.08, 0.1))
	draw_circle(p, 9, c)
	draw_string(UI.display_font(), p + Vector2(-3, 6), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.08, 0.08, 0.1))


func _arrow(p: Vector2, dir: Vector3, c: Color) -> void:
	var f := Vector2(dir.x, dir.z).normalized()
	var s := Vector2(-f.y, f.x)
	draw_colored_polygon([p + f * 15, p - f * 11 + s * 10, p - f * 5, p - f * 11 - s * 10], Color.WHITE)
	draw_colored_polygon([p + f * 11, p - f * 8 + s * 7, p - f * 4, p - f * 8 - s * 7], c)
