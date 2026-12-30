class_name StopArt
extends RefCounted
## The signs of the bus company: the flag at a stop with its routes, and the one that says a lane is for buses.

const WHITE := Color(0.95, 0.96, 0.95)
const UP := 2.48                     # metres from the sidewalk to the middle of the flag, as tools/world/signs.mjs has it
const ASIDE := 0.262                 # and from the middle of its post, which stands at the edge by the street
const BLACK := Color(0.05, 0.05, 0.05)


const NEAR := 40.0                   # the times are read from up close


## A flag seen from both ways along the street, so it hangs beside its post: a bus, the stop's name in letters that can be read
## from the sidewalk, and the routes that call, each in its own color. The times hang on the post, in the way of nobody.
static func stop(at: Node3D, l: Dictionary) -> void:
	var own: Array = Maps.livery("bus", [])
	var teal := Color.html(own[1]) if own else Color(0.05, 0.33, 0.38)
	var gold := Color.html(own[2]) if own else Color(0.85, 0.60, 0.17)
	var list: Array = l.get("r", [])
	var net := StopShape.lines(Maps.here())
	var known := {}
	for r: Dictionary in net.get("routes", []):
		known[str(r.number)] = r
	var post := MeshInstance3D.new()
	post.mesh = StopShape.pole()
	post.position.y = -UP
	post.visibility_range_end = 150.0
	post.set_meta("post", true)
	at.add_child(post)
	_aside(at).add_child(SignBoard.node("flag %s %s %s %s %s" % [l.t, l.get("n", 0), list, teal, gold], func(b: SignBoard) -> void:
		b.panel(0.46, 0.66, teal, WHITE, 0.011, 0.038, true)
		var street := str(l.t).get_slice(" at ", 0)
		var cross := str(l.t).trim_prefix(street).strip_edges()
		for back: bool in [false, true]:
			b.bus(Vector2(-0.145, 0.240), 0.105, WHITE, teal, back)
			b.words("BUS STOP", 0.052, Vector2(0.055, 0.240), WHITE, teal, 0.27, "D", back)
			b.patch(Vector2(0, 0.168), Vector2(0.40, 0.005), WHITE, 2, back)
			b.words(street, 0.054, Vector2(0, 0.115), WHITE, teal, 0.41, "D", back)
			b.words(cross, 0.050, Vector2(0, 0.040), WHITE, teal, 0.41, "D", back)
			var wide := minf(0.18, 0.40 / maxi(1, list.size()) - 0.014)
			for i in list.size():
				var p := Vector2((i - (list.size() - 1) / 2.0) * (wide + 0.014), -0.095)
				var c := Color.html(str(known[str(list[i])].color)) if known.has(str(list[i])) else gold
				b.patch(p, Vector2(wide + 0.010, 0.138), WHITE, 2, back, 0.016)
				b.patch(p, Vector2(wide, 0.128), c, 3, back, 0.012)
				b.words(str(list[i]), 0.088, p, WHITE if c.get_luminance() < 0.50 else BLACK, c, wide - 0.03, "D", back, 4)
			b.words("Stop %d" % int(l.get("n", 0)), 0.030, Vector2(0, -0.215), WHITE, teal, 0.40, "D", back)
			b.words(str(net.get("agency", "")), 0.026, Vector2(0, -0.270), WHITE, teal, 0.40, "D", back)))
	var calls := _calls(l, net)
	if calls.is_empty():
		return
	var times := SignBoard.node("times %s %s %s" % [l.t, l.get("n", 0), list], func(b: SignBoard) -> void:
		var tall := 0.13 + 0.104 * calls.size()
		b.panel(0.29, tall, WHITE, teal, 0.008, 0.012)
		var y := tall / 2.0 - 0.032
		b.patch(Vector2(0, y), Vector2(0.274, 0.048), teal)
		b.words("BUSES FROM HERE", 0.018, Vector2(0, y), WHITE, teal, 0.25, "D", false, 3)
		y -= 0.046
		for q: Dictionary in calls:
			b.patch(Vector2(-0.112, y - 0.016), Vector2(0.036, 0.036), q.color, 2, false, 0.004)
			b.words(q.number, 0.021, Vector2(-0.112, y - 0.016), WHITE if q.color.get_luminance() < 0.50 else BLACK, q.color, 0.030, "D", false, 3)
			b.run("to " + q.to, 0.0165, Vector2(-0.085, y - 0.016), BLACK, WHITE, SignBoard.fitting("to " + q.to, 0.0165, 0.215))
			b.run("Minutes past the hour", 0.0090, Vector2(-0.085, y - 0.035), BLACK, WHITE)
			for i in 4:
				b.words("%02d" % (q.past + i * 15), 0.022, Vector2(-0.066 + i * 0.052, y - 0.062), BLACK, WHITE)
			y -= 0.104
		b.words("Every day, 5 AM to midnight", 0.0100, Vector2(0, -tall / 2.0 + 0.022), BLACK, WHITE, 0.26))
	times.position = Vector3(0, 1.36 - UP, 0.052)
	times.visibility_range_end = NEAR
	at.add_child(times)


## Which buses stop here, where they go, and how many minutes past the hour they come: every quarter of one, by the
## running time from the first stop.
static func _calls(l: Dictionary, net: Dictionary) -> Array:
	var out := []
	var at := -1
	for i in net.get("stops", []).size():
		# Two that face each other may have one name: where the map says it stands tells them apart.
		var s: Array = net.stops[i].sign
		if net.stops[i].name == l.t and (not l.has("p") or Vector2(s[0] - l.p[0], s[2] - l.p[2]).length() < 1.0):
			at = i
			break
	for r: Dictionary in net.get("routes", []) if at >= 0 else []:
		for d: Dictionary in r.dirs:
			for x: Dictionary in d.stops:
				if int(x.stop) == at and out.size() < 3:
					out.append({"number": str(r.number), "color": Color.html(str(r.color)), "to": str(d.to), "past": posmod(int(float(x.t) / 60.0) + int(str(r.number)) * 4, 15)})
	return out


static func _aside(at: Node3D) -> Node3D:
	var root := Node3D.new()
	root.position.x = ASIDE
	at.add_child(root)
	return root


## RIGHT LANE, BUSES AND RIGHT TURNS ONLY (R3-11g).
static func lane(root: Node3D) -> void:
	root.add_child(SignBoard.sign_("R3-11g"))


## BUS LANE ENDS (R3-12g): from here the lane is everybody's.
static func lane_ends(root: Node3D) -> void:
	root.add_child(SignBoard.sign_("R3-12g"))


## The cover over the flag of a stop that is left out today: read from both ways, as the flag is.
static func covered(at: Node3D) -> void:
	_aside(at).add_child(SignBoard.node("covered", func(b: SignBoard) -> void:
		for back: bool in [false, true]:
			b.at = Transform3D(Basis(Vector3.UP, PI if back else 0.0), Vector3(0, 0, -0.012 if back else 0.012))
			b.panel(0.50, 0.70, SignBoard.ORANGE, SignBoard.INK, 0.0125, 0.03)
			for q: Array in [["STOP", 0.23, 0.085], ["CLOSED", 0.11, 0.085], ["PLEASE USE", -0.06, 0.050], ["THE NEXT STOP", -0.14, 0.050]]:
				b.words(q[0], q[2], Vector2(0, q[1]), SignBoard.INK, SignBoard.ORANGE, 0.42)))


## DETOUR with an arrow (M4-9, 30 x 24 in) on its post, or END DETOUR (M4-8a, 24 x 18 in); its lower edge 7 ft up.
static func detour(root: Node3D, way: String) -> void:
	var code := "M4-9:" + way if way != "" else "M4-8a"
	var tall := SignBoard.size_of(code).y
	root.add_child(SignBoard.node("detour " + way, func(b: SignBoard) -> void:
		b.bar(Vector3(0, (2.13 + tall) / 2.0, -0.022), Vector3(0.05, 2.13 + tall, 0.03))
		b.at = Transform3D(Basis.IDENTITY, Vector3(0, 2.13 + tall / 2.0, 0))
		b.face(code)))
