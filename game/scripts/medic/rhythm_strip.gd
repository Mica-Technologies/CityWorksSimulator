class_name RhythmStrip
extends Control
## The face of the cardiac monitor: the trace that runs across it, and the numbers of what has been put on the
## patient. Drawn from the Patient's own numbers; what is not attached shows dashes.

const SPAN := 5.0                   # seconds across the glass

var trade: MedicTrade
var small := false                  # on the box itself, not on a page
var _t := 0.0


## Height of the trace at a time, in millivolts, near enough. `hr` beats a minute.
static func wave(rhythm: String, t: float, hr: float, raised := false) -> float:
	match rhythm:
		"asystole": return 0.02 * sin(t * 1.3) + 0.01 * sin(t * 3.7)
		"vf": return (0.34 * sin(t * 27.0) + 0.26 * sin(t * 38.3 + 1.7 * sin(t * 2.1)) + 0.2 * sin(t * 19.1 + 0.6)) * (0.75 + 0.35 * sin(t * 1.9))
	var beat := 60.0 / maxf(hr, 20.0)
	var n := floorf(t / beat)
	var u := t - n * beat
	var y := 0.0
	if rhythm == "afib":
		# No two beats are the same distance apart, and there is no small wave before them.
		u += 0.13 * beat * (sin(n * 2.4) + 0.7 * sin(n * 5.1))
		y += 0.035 * sin(t * 41.0) + 0.025 * sin(t * 53.0)
	else:
		y += _hump(u, 0.10, 0.022, 0.13)
	y += _hump(u, 0.235, 0.008, -0.12) + _hump(u, 0.26, 0.010, 1.0) + _hump(u, 0.285, 0.009, -0.22)
	y += _hump(u, 0.46 if beat > 0.5 else 0.41, 0.040, 0.26)
	if raised:
		y += 0.30 * smoothstep(0.285, 0.31, u) * (1.0 - smoothstep(0.42, 0.52, u))
	return y


static func _hump(u: float, at: float, wide: float, high: float) -> float:
	return high * exp(-pow((u - at) / wide, 2.0) * 0.5)


func _process(delta: float) -> void:
	_t += delta
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.015, 0.02, 0.022))
	var p: Patient = trade.patient if trade else null
	if p == null or trade.active.is_empty():
		return
	var info: Dictionary = trade.active.info
	var on := func(what: String) -> bool: return info.got.has(what)
	var trace := Rect2(0, h * 0.08, w * 0.68, h * 0.62)
	for i in range(1, int(SPAN * 5.0)):
		draw_line(Vector2(trace.size.x * i / (SPAN * 5.0), trace.position.y), Vector2(trace.size.x * i / (SPAN * 5.0), trace.end.y), Color(0.10, 0.22, 0.18, 0.7 if i % 5 == 0 else 0.3))
	var font := UI.meter_font()
	var k := h / 300.0
	if on.call("rhythm") or p.has("pads"):
		var pts := PackedVector2Array()
		var n := int(trace.size.x / 1.5)
		var gap := fposmod(_t, SPAN) / SPAN
		var base := floorf(_t / SPAN) * SPAN
		for i in n + 1:
			var u := float(i) / n
			if u > gap and u < gap + 0.03:
				if pts.size() > 1:
					draw_polyline(pts, Color(0.35, 1.0, 0.55), maxf(1.5, 2.4 * k), true)
				pts.clear()
				continue
			var at := base + u * SPAN - (SPAN if u > gap else 0.0)
			var y := wave(p.rhythm, at, p.now.hr, info.get("twelve", false) and p.kind == "chest")
			if p.pressing and p.stopped:
				y = y * 0.4 + 0.55 * sin(at * TAU * 1.83)
			pts.append(Vector2(u * trace.size.x, trace.position.y + trace.size.y * (0.66 - 0.46 * y)))
		if pts.size() > 1:
			draw_polyline(pts, Color(0.35, 1.0, 0.55), maxf(1.5, 2.4 * k), true)
	var rows := [["HR", str(roundi(p.now.hr)) if not p.stopped else "---", on.call("rhythm") or on.call("spo2"), Color(0.35, 1.0, 0.55)], ["SpO2 %", str(roundi(p.now.spo2)) if not p.stopped else "---", on.call("spo2"), Color(0.35, 0.8, 1.0)], ["BP", info.got.bp[-1][1] if on.call("bp") else "", on.call("bp"), Color(1.0, 0.85, 0.35)]]
	for i in rows.size():
		var q: Array = rows[i]
		var y := h * (0.10 + 0.30 * i)
		draw_string(font, Vector2(w * 0.71, y + 20.0 * k), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(8, int(18 * k)), Color(q[3], 0.75))
		draw_string(font, Vector2(w * 0.71, y + 72.0 * k), q[1] if q[2] else "--", HORIZONTAL_ALIGNMENT_LEFT, w * 0.28, maxi(10, int((34 if q[0] == "BP" else 50) * k)), q[3])
	if on.call("rhythm") or p.has("pads"):
		var said := p.rhythm_name()
		if p.stopped and p.pressing:
			said = "Compressions"
		elif p.stopped:
			said += ", SHOCK ADVISED" if p.shockable() else ", NO SHOCK ADVISED"
		draw_string(font, Vector2(12 * k, h * 0.86), said, HORIZONTAL_ALIGNMENT_LEFT, w * 0.68, maxi(9, int(24 * k)), Color(0.9, 0.95, 0.92))
