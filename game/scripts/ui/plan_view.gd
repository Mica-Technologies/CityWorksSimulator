class_name PlanView
extends Control
## The signal plan from the door pouch: lanes with their phases, heads, loops, poles and the cabinet.

const INK := Color(0.12, 0.14, 0.20)
const RED_INK := Color(0.70, 0.12, 0.10)

var site: SignalSite
var view: SiteView
var k := 8.0


func _init(s: SignalSite, v: SiteView) -> void:
	site = s
	view = v
	clip_contents = true


func _to(x: float, z: float) -> Vector2:
	return Vector2(x - site.at.x, z - site.at.z) * k + size / 2.0


func _text(p: Vector2, t: String, n := 14, c := INK) -> void:
	draw_string(UI.display_font(), p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.965, 0.955, 0.925))
	k = size.y / 86.0
	for c: Dictionary in site.d.crosswalks:
		var a := _to(c.a[0], c.a[2])
		var b := _to(c.b[0], c.b[2])
		var side := (b - a).orthogonal().normalized() * 1.5 * k
		draw_line(a + side, b + side, INK, 1.2, true)
		draw_line(a - side, b - side, INK, 1.2, true)
		_text((a + b) / 2.0 - Vector2(12, -5), "P%d" % int(c.phase), 13, RED_INK)
	for a: Dictionary in site.approaches:
		var h := Vector2(a.heading[0], a.heading[1])
		var r := Vector2(-h.y, h.x)
		var s := Vector2(a.stop[0], a.stop[2])
		var lo := 99.0
		var hi := -99.0
		for l: Dictionary in a.lanes:
			lo = minf(lo, l.o - 1.65)
			hi = maxf(hi, l.o + 1.65)
			var p := s + r * float(l.o) - h * 6.0
			var q := _to(p.x, p.y)
			_turns(q, h, r, str(l.mv))
			var m := s + r * float(l.o) - h * 13.0
			draw_arc(_to(m.x, m.y), 9.0, 0, TAU, 24, INK, 1.2, true)
			_text(_to(m.x, m.y) + Vector2(-4, 5), str(int(l.phase)), 14)
			var e := s + r * (float(l.o) - 1.65)
			draw_line(_to(e.x, e.y), _to(e.x - h.x * 26.0, e.y - h.y * 26.0), INK, 1.0, true)
		var end := s + r * hi
		draw_line(_to(end.x, end.y), _to(end.x - h.x * 40.0, end.y - h.y * 40.0), INK, 2.0, true)
		var start := s + r * lo
		draw_line(_to(start.x, start.y), _to(start.x - h.x * 40.0, start.y - h.y * 40.0), Color(0.75, 0.55, 0.05), 1.6, true)
		draw_line(_to(start.x, start.y), _to(end.x, end.y), INK, 3.0, true)
		var t := s - h * 34.0 + r * (hi + 2.0)
		_text(_to(t.x, t.y), a.street, 14)
		_text(_to(t.x, t.y) + Vector2(0, 15), "%s, %d mph" % [a.bound, int(a.mph)], 12)
		for q: Dictionary in a.detectors:
			for l: Dictionary in a.lanes:
				if int(l.id) == int(q.lane):
					var f := s + r * float(l.o) + h * float(q.at)
					var g := f + h * float(q.len)
					var w := r * 0.9
					var pts := PackedVector2Array([_to(f.x - w.x, f.y - w.y), _to(f.x + w.x, f.y + w.y), _to(g.x + w.x, g.y + w.y), _to(g.x - w.x, g.y - w.y), _to(f.x - w.x, f.y - w.y)])
					draw_polyline(pts, Color(0.1, 0.35, 0.65), 1.2, true)
	for p: Dictionary in site.d.poles:
		var q := _to(p.p[0], p.p[2])
		for m: Dictionary in p.get("arms", []):
			draw_line(q, q + Vector2(m.dir[0], m.dir[1]) * float(m.len) * k, INK, 2.0, true)
		draw_circle(q, 4.5, INK)
	for hi in site.d.heads.size():
		var q: Dictionary = site.d.heads[hi]
		if view == null or hi >= view.head_at.size():
			continue
		var p: Vector3 = view.head_at[hi]
		var h := Vector2(q.h[0], q.h[1])
		var a := _to(p.x, p.z)
		var s := h.orthogonal()
		var rides := SignalSite.is_bike(q)
		var tri := PackedVector2Array([a - h * 8.0, a + h * 4.0 + s * 6.0, a + h * 4.0 - s * 6.0])
		if rides:
			draw_polyline(tri + PackedVector2Array([tri[0]]), RED_INK, 1.6, true)
		else:
			draw_colored_polygon(tri, RED_INK)
		_text(a + h * 16.0 + Vector2(-4, 5), "B" if rides else str(int(q.phase)), 12, RED_INK)
	var c := _to(site.d.cabinet.p[0], site.d.cabinet.p[2])
	draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), INK, false, 2.0)
	_text(c + Vector2(10, 5), "CABINET", 12)
	var n := Vector2(size.x - 44, 62)
	draw_line(n, n - Vector2(0, 36), INK, 2.0, true)
	draw_colored_polygon([n - Vector2(0, 46), n + Vector2(-7, -30), n + Vector2(7, -30)], INK)
	_text(n + Vector2(-5, 18), "N", 17)
	_text(Vector2(18, 28), site.d.name, 21)
	_text(Vector2(18, size.y - 16), "Triangles are signal heads, by phase%s. Circles are lane phases. Blue is %s. Not to scale." % [" (B: bicycles)" if site.d.has("bike") else "", "loops" if site.sees == "loop" else "where it looks for cars"], 13)


func _turns(q: Vector2, h: Vector2, r: Vector2, mv: String) -> void:
	if "T" in mv:
		_arrow(q - h * 10.0, q + h * 12.0)
	if "L" in mv:
		draw_line(q - h * 10.0, q, INK, 1.6, true)
		_arrow(q, q - r * 11.0)
	if "R" in mv:
		draw_line(q - h * 10.0, q, INK, 1.6, true)
		_arrow(q, q + r * 11.0)


func _arrow(a: Vector2, b: Vector2) -> void:
	var f := (b - a).normalized()
	var s := f.orthogonal()
	draw_line(a, b, INK, 1.6, true)
	draw_colored_polygon([b + f * 4.0, b - f * 4.0 + s * 4.0, b - f * 4.0 - s * 4.0], INK)
