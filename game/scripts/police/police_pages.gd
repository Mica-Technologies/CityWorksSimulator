class_name PolicePages
extends CrewPages
## The traffic unit's pages: the roll call with the day's details, and the report with its diagram.


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Report":
		_report(v)
		return true
	if name_ == "Jobs" and crew.active.is_empty() and not crew.practice:
		v.add_child(UI.label("Roll call", 22, UI.TEXT, true))
	return super(name_, v)


## A crash is the only kind with a cause to say, and what was picked stays picked.
func causes() -> Array:
	var now := crew.choices()
	if now != _choices:
		_choices = now
		_cause = ""
	return _choices


func _report(v: VBoxContainer) -> void:
	var c := crew as PoliceTrade
	var b := w._scroll(v)
	if c.active.is_empty():
		b.add_child(w._words("Nothing to report. Take a job on the Jobs page first."))
		return
	var i: Dictionary = c.active.info
	b.add_child(UI.label("%s, %s" % [c.active.title, c.spot(c.active).name], 22, UI.TEXT, true))
	if c.active.kind == "crash" and c._staged:
		var d := Diagram.new()
		d.c = c
		d.custom_minimum_size = Vector2(0, 300)
		d.clip_contents = true
		b.add_child(d)
		for k in 2:
			if i.measured.has(k):
				b.add_child(w._words("Skid %d: %s from the first mark to where it stands." % [k + 1, PoliceTrade.feet(i.measured[k])], 17))
				if i.get("at_least", {}).has(k):
					var q: Array = i.at_least[k]
					b.add_child(w._words("On a %s road that takes at least %d mph%s." % [q[1], q[0], ". The limit is %d" % q[2] if q[2] > 0 else ""], 17, UI.MUTED))
		b.add_child(w._words("The signal had %s when you got there." % ("no power" if c.active.truth == "dark" else "power, and it was running normally"), 17))
	for q: Array in i.said:
		b.add_child(w._words("%s: \"%s\"" % q, 17))
	if c.active.kind == "radar" and not i.speeds.is_empty():
		var s: Array = i.speeds.duplicate()
		s.sort()
		b.add_child(w._words("%d cars. Slowest %d mph, fastest %d mph. 85 of 100 drive %d mph or less." % [s.size(), s[0], s[-1], s[int((s.size() - 1) * 0.85)]]))
	if c.post and c.post.passed > 0:
		w._facts(b, [["Cars through", str(c.post.passed)], ["Average wait", "%d seconds" % roundi(c.post.average())], ["Longest line", PoliceTrade.cars(c.post.longest)]])
	if i.log:
		b.add_child(w._words("The report is written. Say what happened and file it on the Jobs page." if c.active.kind == "crash" else "The report is written. File it on the Jobs page.", 17, UI.GREEN))
		b.add_child(w._button("Go to the Jobs page", func() -> void: go("Jobs"), true))
		return
	var done := w._button("Write the report", func() -> void:
		c.write_up()
		again(), true)
	done.disabled = not c.can_write()
	b.add_child(done)
	if done.disabled:
		b.add_child(w._words("First finish what is on the Jobs page.", 17, UI.MUTED))


## Books of the trade, on the office page.
func _books(b: VBoxContainer) -> void:
	var c := crew as PoliceTrade
	w._facts(b, [["Traffic run by hand", "%d minutes" % int(c.directed)], ["Crash scenes", str(c.scenes)]])


## The junction from above, with the cars as they stand and the skids that lead to them.
class Diagram extends Control:
	var c: PoliceTrade

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.46, 0.34))
		var s: SignalSite = c.active.get("site")
		var list: Array = c.sketch()
		if s == null:
			return
		var mid := size / 2.0
		var k := size.y / 62.0
		for a: Dictionary in s.approaches:
			var h := Vector2(a.heading[0], a.heading[1])
			var stop := (Vector2(a.stop[0], a.stop[2]) - Vector2(s.at.x, s.at.z)) * k
			draw_line(mid + h * 6.0 * k, mid - h * 60.0 * k, Color(0.27, 0.28, 0.30), 13.0 * k)
			var side := Vector2(-h.y, h.x)
			draw_line(mid + stop - side * 1.7 * k, mid + stop + side * 1.7 * k, Color.WHITE, maxf(1.5, 0.6 * k))
		var font := UI.sign_font(0)
		for q: Dictionary in list:
			var at: Vector2 = mid + q.at * k
			var from: Vector2 = mid + q.from * k
			draw_dashed_line(from, at, Color(0.05, 0.05, 0.05), 2.0, 5.0)
			draw_circle(from, 3.5, UI.AMBER)
			draw_set_transform(at, q.turn, Vector2.ONE)
			draw_rect(Rect2(Vector2(-0.95, -q.length / 2.0) * k, Vector2(1.9, q.length) * k), UI.ACCENT)
			draw_rect(Rect2(Vector2(-0.75, -q.length * 0.28) * k, Vector2(1.5, 0.8) * k), Color(0.1, 0.12, 0.15))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var ats: Array = list.map(func(q: Dictionary) -> Vector2: return mid + q.at * k)
		var froms: Array = list.map(func(q: Dictionary) -> Vector2: return mid + q.from * k)
		var wide: Array = list.map(func(q: Dictionary) -> float: return font.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x)
		var boxes := names(ats, froms, wide, size)
		for j in list.size():
			var r: Rect2 = boxes[j]
			var to := Vector2(clampf(ats[j].x, r.position.x, r.end.x), clampf(ats[j].y, r.position.y, r.end.y))
			draw_line(ats[j], to, Color.BLACK, 3.5)
			draw_line(ats[j], to, Color.WHITE, 1.5)
			draw_rect(r, Color(0.07, 0.08, 0.10, 0.92))
			draw_string(font, r.position + Vector2(6, 16), list[j].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
		draw_string(font, Vector2(10, 20), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
		draw_line(Vector2(16, 26), Vector2(16, 46), Color.WHITE, 2.0)

	## Where the names go: each off to the side of its own car, clear of both cars, of the skids and of the other name.
	static func names(ats: Array, froms: Array, wide: Array, room: Vector2) -> Array[Rect2]:
		var out: Array[Rect2] = []
		for j in ats.size():
			var best := Rect2()
			var least := INF
			for far: float in [34.0, 56.0, 80.0, 110.0]:
				for i in 16:
					var way := Vector2.from_angle(TAU * i / 16.0)
					var box := Vector2(wide[j] + 12.0, 22.0)
					var mid: Vector2 = ats[j] + way * far + Vector2(signf(way.x) * box.x / 2.0 if absf(way.x) > 0.1 else 0.0, 0)
					var r := Rect2(mid - box / 2.0, box)
					var bad := far
					if not Rect2(Vector2.ZERO, room).grow(-4.0).encloses(r):
						bad += 10000.0
					for q in out:
						if q.grow(6.0).intersects(r):
							bad += 5000.0
					for n in ats.size():
						for step in 9:
							if r.grow(14.0 if step == 0 else 5.0).has_point((ats[n] as Vector2).lerp(froms[n], step / 8.0)):
								bad += 1000.0
						# Its line does not run over the other car, which would make it that one's name.
						if n != j and Geometry2D.get_closest_point_to_segment(ats[n], ats[j], mid).distance_to(ats[n]) < 9.0:
							bad += 300.0
					if bad < least:
						least = bad
						best = r
			out.append(best)
		return out
