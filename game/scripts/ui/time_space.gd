class_name TimeSpace
extends Control
## The time-space diagram: time runs right, the street runs up. Each signal is a line of red with its greens
## cut in it, one edge for each way. A car is a slanted line; the bands are where one can go through without
## a stop. Drag a signal sideways to change its offset.

signal dragged(i: int)
signal dropped

const LEFT := 190.0
const RIGHT := 14.0
const TOP := 14.0
const FOOT := 26.0
const RED_TALL := 1.5
const GREEN_TALL := 5.0
var UP := UI.ACCENT
var DOWN := Color("1f5f99") if UI.light else Color("7cc4f2")        # blue: far from the orange, for every eye

var street: Corridor
var plans: Array
var result := {}               # a simulation, whose cars are drawn faintly
var runs: Array = []           # drives, drawn boldly
var fixed := false             # a study that is over: look only
var _grab := -1
var _from := 0.0
var _was := 0.0


func _init(c: Corridor, p: Array) -> void:
	street = c
	plans = p
	custom_minimum_size = Vector2(620, 96.0 + 54.0 * c.sites.size())
	mouse_default_cursor_shape = Control.CURSOR_HSIZE


func _span() -> float:
	return maxf(plans[0].cycle, 40.0) * 2.5


func _x(t: float) -> float:
	return LEFT + t / _span() * (size.x - LEFT - RIGHT)


func _y(m: float) -> float:
	return size.y - FOOT - 14.0 - m / street.length() * (size.y - FOOT - TOP - 34.0)


func _gui_input(e: InputEvent) -> void:
	if fixed:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_grab = -1
			for i in street.sites.size():
				if absf(e.position.y - _y(street.at[i])) < 15.0:
					_grab = i
					_from = e.position.x
					_was = plans[i].offset
		elif _grab >= 0:
			_grab = -1
			dropped.emit()
		accept_event()
	elif e is InputEventMouseMotion and _grab >= 0:
		var sec: float = (e.position.x - _from) / (size.x - LEFT - RIGHT) * _span()
		plans[_grab].offset = roundf(fposmod(_was + sec, plans[_grab].cycle))
		dragged.emit(_grab)
		queue_redraw()
		accept_event()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.BG)
	var c: float = plans[0].cycle
	var font := UI.display_font()
	var small := get_theme_default_font()
	# Every ten seconds, and heavier at each new cycle.
	for t in range(0, int(_span()) + 1, 10):
		draw_line(Vector2(_x(t), TOP), Vector2(_x(t), size.y - FOOT), Color(UI.TEXT, 0.06), 1.0)
		if t % 20 == 0:
			draw_string(small, Vector2(_x(t) - 12, size.y - 8), str(t), HORIZONTAL_ALIGNMENT_CENTER, 24, 14, UI.MUTED)
	draw_string(small, Vector2(12, size.y - 8), "seconds", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.MUTED)
	for k in 3:
		draw_line(Vector2(_x(k * c), TOP), Vector2(_x(k * c), size.y - FOOT), Color(UI.TEXT, 0.2), 1.0)
	_bands(c)
	_cars()
	for i in street.sites.size():
		var y := _y(street.at[i])
		var name_ := street._cross(i)
		draw_string(font, Vector2(12, y + 5), name_, HORIZONTAL_ALIGNMENT_LEFT, LEFT - 22, 15, UI.TEXT if i != _grab else UI.ACCENT)
		for way in 2:
			var top := y - 6.0 if way == 0 else y + 1.0
			# Red is a thin line and green a thick one, for whoever can't tell the two colors apart.
			draw_rect(Rect2(LEFT, top + 1.75, size.x - LEFT - RIGHT, RED_TALL), UI.RED.darkened(0.25))
			var w := street.window(i, plans[i], street.up[i] if way == 0 else street.down[i])
			var own: float = maxf(plans[i].cycle, 30.0)
			for k in range(-1, int(_span() / own) + 1):
				var a := clampf(w[0] + k * own, 0.0, _span())
				var b := clampf(w[0] + w[1] + k * own, 0.0, _span())
				if b > a:
					draw_rect(Rect2(_x(a), top, _x(b) - _x(a), GREEN_TALL), UI.GREEN)
	_runs()


func _bands(c: float) -> void:
	var b := street.bands(plans)
	for way in 2:
		var wide: float = b[way * 2]
		if wide < 1.0:
			continue
		var from: float = b[way * 2 + 1]
		var n := street.sites.size()
		for k in range(-2, 3):
			var near := PackedVector2Array()
			var far := PackedVector2Array()
			var t := from + k * c
			for j in n:
				var i := j if way == 0 else n - 1 - j
				if j > 0:
					var p := i - 1 if way == 0 else i + 1
					t += absf(street.at[i] - street.at[p]) / street.speed[mini(i, p)]
				near.append(Vector2(t, street.at[i]))
				far.append(Vector2(t + wide, street.at[i]))
			for j in n - 1:
				_quad(near[j], far[j], far[j + 1], near[j + 1], Color(UP if way == 0 else DOWN, 0.2))


## A slanted piece of band, cut off at the sides of the picture.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var poly := PackedVector2Array([a, b, c, d])
	var box := PackedVector2Array([Vector2(0, -9e4), Vector2(_span(), -9e4), Vector2(_span(), 9e4), Vector2(0, 9e4)])
	for q: PackedVector2Array in Geometry2D.intersect_polygons(poly, box):
		var out := PackedVector2Array()
		for p in q:
			out.append(Vector2(_x(p.x), _y(p.y)))
		if out.size() > 2:
			draw_colored_polygon(out, col)


## Simulated cars over the last cycles of the run, laid on the same clock.
func _cars() -> void:
	if result.is_empty() or not result.has("traces"):
		return
	var c: float = plans[0].cycle
	var start: float = result.start
	var t0 := CorridorSim.SPAN - _span() - 100.0
	t0 -= fposmod(start + t0, c)
	for q: Array in result.traces:
		var pts := PackedVector2Array()
		for p: Vector2 in q[1]:
			var m: float = p.y if q[0] == 0 else street.length() - p.y
			if p.x >= t0 and p.x <= t0 + _span() and m > -20.0 and m < street.length() + 20.0:
				pts.append(Vector2(_x(p.x - t0), _y(m)))
		if pts.size() > 1:
			draw_polyline(pts, Color(UP if q[0] == 0 else DOWN, 0.55), 1.0, true)


func _runs() -> void:
	var c: float = plans[0].cycle
	for r: Dictionary in runs:
		var t0: float = floorf(r.trace[0].x / c) * c
		var pts := PackedVector2Array()
		for p: Vector2 in r.trace:
			# A long run wraps round to the left edge.
			var t := fposmod(p.x - t0, floorf(_span() / c) * c)
			if not pts.is_empty() and _x(t) < pts[-1].x - 4.0:
				if pts.size() > 1:
					draw_polyline(pts, Color.WHITE, 2.5, true)
				pts = PackedVector2Array()
			pts.append(Vector2(_x(t), _y(p.y)))
		if pts.size() > 1:
			draw_polyline(pts, Color.WHITE, 2.5, true)
