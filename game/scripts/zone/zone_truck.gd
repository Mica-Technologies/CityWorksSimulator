class_name ZoneTruck
extends RoadTruck
## The traffic control truck: the road crew's cab and frame with a flat bed for signs, cones, drums and barricades, an
## arrow board over it and an attenuator behind that folds down to stop whoever does not see the board.

## What is carried where, and how many: [place, turn, size to point at, name].
const BEDS := {
	"ahead": [Vector3(0.82, 1.55, -0.70), 0.0, Vector3(0.40, 0.95, 0.34), "ROAD WORK AHEAD signs"],
	"onelane": [Vector3(0.82, 1.55, -0.31), 0.0, Vector3(0.40, 0.95, 0.34), "ONE LANE ROAD AHEAD signs"],
	"flagger": [Vector3(0.82, 1.55, 0.08), 0.0, Vector3(0.40, 0.95, 0.34), "Flagger signs"],
	"right": [Vector3(0.82, 1.55, 0.47), 0.0, Vector3(0.40, 0.95, 0.34), "RIGHT LANE CLOSED signs"],
	"merge": [Vector3(0.82, 1.55, 0.86), 0.0, Vector3(0.40, 0.95, 0.34), "Lane ends signs"],
	"shiftl": [Vector3(0.82, 1.55, 1.25), 0.0, Vector3(0.40, 0.95, 0.34), "Left curve signs"],
	"shiftr": [Vector3(0.82, 1.55, 1.64), 0.0, Vector3(0.40, 0.95, 0.34), "Right curve signs"],
	"shoulder": [Vector3(0.82, 1.55, 2.03), 0.0, Vector3(0.40, 0.95, 0.34), "SHOULDER WORK signs"],
	"cross": [Vector3(0.82, 1.55, 2.42), 0.0, Vector3(0.40, 0.95, 0.34), "Sidewalk detour signs"],
	"end": [Vector3(0.82, 1.55, 2.81), 0.0, Vector3(0.40, 0.95, 0.34), "END ROAD WORK signs"],
	"cone": [Vector3(-0.80, 1.09, 0.0), 0.0, Vector3(0.54, 1.10, 1.10), "Cones"],
	"drum": [Vector3(-0.80, 1.09, 1.35), 0.0, Vector3(0.60, 1.30, 1.20), "Drums"],
	"walk": [Vector3(-0.72, 1.09, 2.45), PI / 2.0, Vector3(0.70, 1.20, 0.60), "Sidewalk barricades"],
	"paddle": [Vector3(0.80, 1.98, -0.90), 0.0, Vector3(0.50, 0.55, 0.16), "STOP/SLOW paddle"],
}
const CARRIES := {"ahead": 2, "onelane": 2, "flagger": 2, "right": 1, "merge": 1, "shiftl": 1, "shiftr": 1, "shoulder": 1, "cross": 2, "end": 2, "cone": 30, "drum": 12, "walk": 4}
const DOWN := 1.4                    # seconds the attenuator takes, by the quarter turn

var tma := false                     # it is down
var _pad := Node3D.new()
var _tail := Node3D.new()              # its far half, folded under
var _lean := 0.0


static func make() -> RoadTruck:
	return ZoneTruck.new()


func rack() -> Dictionary:
	return BEDS


func holds() -> Dictionary:
	return CARRIES


func _bed() -> Mesh:
	return ZoneModels.mesh("bed")


func _ready() -> void:
	kind = "zone"
	burns = "zone"
	number = 431
	super()
	_pad.position = Vector3(0, 0.62, 3.22)
	add_child(_pad)
	_mesh(_pad, ZoneModels.mesh("tma"), 0.4)
	_tail.position = Vector3(0, -0.18, 1.36)
	_pad.add_child(_tail)
	_mesh(_tail, ZoneModels.mesh("tma"), 0.4).position.y = 0.18
	_fold(1.0)


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 0.78, 1.05), Vector3(2.24, 0.56, 4.1)], [Vector3(0, 1.40, 1.05), Vector3(0.9, 0.8, 3.9)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


static func hold_at(k: String) -> Vector3:
	return (BEDS[k][0] as Vector3) + (Vector3(-0.1, 0.55, 0) if k in ["cone", "drum", "walk"] else Vector3(0.12, 0, 0))


func _racks() -> void:
	for k: String in BEDS:
		var n := Node3D.new()
		n.position = BEDS[k][0]
		n.rotation.y = BEDS[k][1]
		add_child(n)
		_show[k] = n
		_fill(k)
		Usable.make(self, hold_at(k), BEDS[k][2], _name.bind(k), func() -> void: wanted.emit(k), _hint.bind(k))
	var pl := TrashModels.places(P)
	for e: float in [-1.0, 1.0]:
		Usable.make(self, Vector3(e * 1.10, 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "Driver's door" if e < 0.0 else "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	Usable.make(self, Vector3(-1.06, 1.62, -0.99), Vector3(0.30, 0.70, 0.20), func() -> String: return "Arrow board: %s" % mode, turn_board, "Turn the switch")
	Usable.make(self, Vector3(-1.10, 0.80, 2.95), Vector3(0.24, 0.40, 0.36), func() -> String: return "Attenuator: %s" % ("down" if tma else "folded up"), fold, func() -> String: return "Fold it up" if tma else "Let it down")


func _fill(k: String) -> void:
	var n: Node3D = _show[k]
	for c in n.get_children():
		c.free()
	var left: int = stock.get(k, 1)
	match k:
		"cone":
			var at: Array[Transform3D] = []
			for i in mini(12, ceili(left / 2.5)):
				at.append(Transform3D(Basis.IDENTITY, Vector3(0, (i / 2) * 0.055, -0.28 if i % 2 else 0.28)))
			_many(n, WorkZone.cone_mesh(), at, 0.4)
		"drum":
			var at: Array[Transform3D] = []
			for i in mini(4, ceili(left / 3.0)):
				at.append(Transform3D(Basis.IDENTITY, Vector3(0, (i / 2) * 0.22, -0.33 if i % 2 else 0.33)))
			_many(n, ZoneModels.mesh("drum"), at, 0.4)
		"walk":
			for i in left:
				# The words are on the outer one; those behind it show their rails.
				var c: Node3D = ZoneModels.thing("walk") if i == 0 else ZoneModels._node("gate", 0.35)
				c.position = Vector3(0, 0, -0.14 + i * 0.115)
				c.scale = Vector3(0.62, 0.9, 0.35)
				n.add_child(c)
		"paddle":
			var c := ZoneModels.paddle()
			c.rotation.y = PI
			c.scale = Vector3(1, 1, 1)
			n.add_child(c)
		_:
			_rolls(n, "roll_white" if k == "cross" else "roll", left)
	_near(n)


func out(k: String, gone: bool, n := 1) -> void:
	super(k, gone, n)
	if k == "paddle":
		_show[k].visible = not gone


func reset() -> void:
	super()
	mode = "off"
	tma = false


## The cushion comes down when the truck stands, and goes up before it drives off.
func fold() -> void:
	if absf(speed) > 0.3:
		GameState.toast.emit("Stop first.", "warn")
		return
	tma = not tma
	_air.play()


func _fold(k: float) -> void:
	_lean = k
	_pad.rotation.x = -PI / 2.0 * k
	_tail.rotation.x = PI * k


func stays() -> String:
	return "The attenuator is down. Fold it up first." if tma else ""


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	super(delta, gas, turn, brake)
	if tma and absf(speed) > 6.0:
		tma = false
		GameState.toast.emit("You drove off with the attenuator down.", "warn")
		GameState.deed.emit("tma_down", null, speed)


func _process(delta: float) -> void:
	super(delta)
	var to := 0.0 if tma else 1.0
	if _lean != to:
		_fold(move_toward(_lean, to, delta / DOWN))
	if driver:
		_dash.text = "BOARD %s\nTMA %s" % [mode.to_upper(), "DOWN" if tma else "UP"]


func _words() -> void:
	var pl := TrashModels.places(P)
	var ink := Color(0.10, 0.12, 0.14)
	Fleet.wear(self, 1.027, 1.0, float(pl.front) + 0.56, 0.92, -0.20)
	for e: float in [-1.0, 1.0]:
		_word(str(number), Vector3(e * 1.028, 1.32, float(pl.front) + 0.82), PI / 2.0 * e, 0.12, ink, 1)
		_word("TRAFFIC CONTROL", Vector3(e * 1.028, 1.20, float(pl.front) + 0.82), PI / 2.0 * e, 0.036, ink, 1)
