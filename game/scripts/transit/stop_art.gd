class_name StopArt
extends RefCounted
## The signs of the bus company: the flag at a stop with its routes, and the one that says a lane is for buses.

const WHITE := Color(0.95, 0.96, 0.95)
const UP := 2.48                     # metres from the sidewalk to the middle of the flag, as tools/world/signs.mjs has it
const ASIDE := 0.262                 # and from the middle of its post, which stands at the edge by the street
const BLACK := Color(0.05, 0.05, 0.05)


## A flag seen from both ways along the street, so it hangs beside its post: a bus, the stop's name and the routes that call.
static func stop(at: Node3D, l: Dictionary) -> void:
	var own: Array = Maps.livery("bus", [])
	var teal := Color.html(own[1]) if own else Color(0.05, 0.33, 0.38)
	var gold := Color.html(own[2]) if own else Color(0.85, 0.60, 0.17)
	var list: Array = l.get("r", [])
	_aside(at).add_child(SignBoard.node("flag %s %s %s %s %s" % [l.t, l.get("n", 0), list, teal, gold], func(b: SignBoard) -> void:
		b.panel(0.46, 0.66, teal, WHITE, 0.011, 0.038, true)
		for back: bool in [false, true]:
			b.bus(Vector2(0, 0.213), 0.155, WHITE, teal, back)
			b.words("BUS STOP", 0.052, Vector2(0, 0.085), WHITE, teal, 0.40, "D", back)
			b.words(str(l.t), 0.034, Vector2(0, 0.013), WHITE, teal, 0.40, "D", back)
			for i in list.size():
				var p := Vector2((i - (list.size() - 1) / 2.0) * 0.125, -0.10)
				b.patch(p, Vector2(0.108, 0.084), gold, 2, back, 0.012)
				b.words(str(list[i]), 0.052, p, BLACK, gold, 0.088, "D", back, 3)
			b.words("Stop %d" % int(l.get("n", 0)), 0.028, Vector2(0, -0.225), WHITE, teal, 0.40, "D", back)))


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
