class_name VacTruck
extends SweeperTruck
## The combination vacuum truck: a boom with a suction tube for catch basins, a reel of jetting hose for the pipes between
## them, clean water for that, and a tank that has to be tipped out in the yard. The boom follows whoever holds the tube.

const DEBRIS := 4.6                  # cubic metres, six yards
const CLEAN := 600.0                 # gallons
const JET := 30.0                    # gallons to a push up the pipe
const SWITCHES := [["sweep_fan", "fan", "Blower"], ["sweep_tip", "tip", "Tip the tank"]]
const HOOKS := {"rake": [Vector3(1.225, 1.36, 1.45), Vector3(0.20, 0.26, 1.7), "Rake"], "hose": [Vector3(1.12, 1.62, -0.62), Vector3(0.22, 0.34, 0.40), "Suction tube"], "jet": [Vector3(0, 1.02, -4.76), Vector3(1.10, 0.86, 0.86), "Jetting hose"]}

var _to := Vector3.INF               # where the end of the tube is held, or nowhere: then it rests
var _yaw := 0.0                      # how the boom stands: turned, lifted, out
var _lift := 0.0
var _long := 0.0
var _spun := 0.0                     # what the reel still has to turn
var _jet_t := 0.0


static func make() -> RoadTruck:
	return VacTruck.new()


func keys() -> Array:
	return SWITCHES


func hooks() -> Dictionary:
	return HOOKS


func called() -> String:
	return "vacuum truck"


func tool_name(k: String) -> String:
	return {"hose": "suction tube", "jet": "jetting hose"}.get(k, k)


func _bed() -> Mesh:
	return VacBody.fixed()


func _plain() -> ArrayMesh:
	return VacBody.far()


func _name_it() -> void:
	kind = "vacuum"
	burns = "vacuum"
	number = 452
	room = DEBRIS
	cask = CLEAN
	tank = CLEAN


func _fit_out() -> void:
	_parts.barrel = _mesh(_parts.hopper, VacBody.barrel(), 0.4)
	_parts.ram = _mesh(_parts.hopper, VacBody.ram(), 0.1)
	var b := Node3D.new()
	b.position = VacBody.BOOM - VacBody.HINGE
	_parts.hopper.add_child(b)
	_mesh(b, VacBody.boom(), 0.35)
	_parts.boom = b
	_parts.inner = _mesh(b, VacBody.inner(), 0.45)
	var q := Node3D.new()
	q.position = VacBody.REEL
	add_child(q)
	_mesh(q, VacBody.reel(), 0.45)
	_parts.reel = q
	_spray = SweepModels.stream(self, Vector3.ZERO, "spray", Vector3(0.10, 0.02, 0.10))
	_spray.top_level = true
	_spray.emitting = false
	_pour = SweepModels.stream(self, Vector3(0, 0.95, 3.10), "pour", Vector3(0.5, 0.15, 0.1))


func _shell() -> void:
	var h := Node3D.new()
	h.position = VacBody.HINGE
	add_child(h)
	_mesh(h, VacBody.tank(), 0.30)
	var d := Node3D.new()
	d.position = VacBody.LID - VacBody.HINGE
	h.add_child(d)
	_mesh(d, VacBody.door(), 0.40)
	_parts = {"hopper": h, "door": d}
	var front := DutyCab.lamps()
	_lens(self, front.head, "head", "chead")
	_lens(self, front.turnl, "left", "cleft")
	_lens(self, front.turnr, "right", "cright")
	_lens(self, front.marker, "amber", "cmark")
	var back := VacBody.lamps()
	for k: String in back:
		_lens(self, back[k], k, "v" + k)
	var b := SweepBody.beacon()
	_lens(h, b, "beacon", "beacon")
	h.get_child(-1).position = Vector3(-0.60, 2.935, 2.80) - VacBody.HINGE
	for e: float in [-1.0, 1.0]:
		_lens(self, b, "beacon", "beacon")
		get_child(-1).position = Vector3(e * 0.62, DutyCab.ROOF - 0.02, -1.45)
		_heads.append(Headlamps.lit(_spot(self, Vector3(e * 0.86, 0.92, -4.3), Vector3(-4, 0, 0), 60.0, 32.0, 12.0)))
	# Work lamps: one looks down at the ground before the truck, one at the end of the boom, one behind.
	_work.append(_spot(self, Vector3(0.7, 2.60, -1.5), Vector3(-24, -8, 0), 14.0, 46.0, 4.0))
	_work.append(_spot(h, Vector3(0, 2.50, 3.2) - VacBody.HINGE, Vector3(-38, 180, 0), 11.0, 52.0, 4.0))
	_hue("work", Color(1.0, 0.98, 0.92), Color(0.75, 0.78, 0.80))
	_beacon.position = Vector3(0, 3.05, 2.60)
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	var bar := MeshInstance3D.new()
	bar.mesh = SweepBody.bar()
	_bar.shader = load("res://shaders/lightbar.gdshader")
	bar.material_override = _bar
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.position = SweepBody.HINGE - VacBody.HINGE + VacBody.BAR
	h.add_child(bar)


func _solids() -> void:
	for q: Array in [[Vector3(0, 1.55, -3.05), Vector3(2.1, 2.0, 2.1)], [Vector3(0, 1.75, -1.75), Vector3(2.06, 1.9, 1.5)], [Vector3(0, 1.75, -0.64), Vector3(2.12, 1.6, 0.86)], [Vector3(0, 1.85, 1.40), Vector3(2.30, 1.75, 3.2)], [Vector3(0, 0.95, -4.70), Vector3(1.04, 0.86, 0.80)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		add_child(cs)


func _words() -> void:
	var ink := Color(0.10, 0.12, 0.14)
	var blue := DutyCab.letters()
	var says := DutyCab.words()
	for e: float in [-1.0, 1.0]:
		var turn := PI / 2.0 * e
		var x := e * (DutyCab.WIDE + 0.004)
		_word(says[0], Vector3(x, 1.500, -1.98), turn, 0.040, blue, 1)
		_word(says[1], Vector3(x, 1.145, -1.98), turn, 0.044, ink, 1)
		_word("STORM DRAINS", Vector3(x, 1.080, -1.98), turn, 0.030, ink, 1)
		_word(str(number), Vector3(e * 1.154, 1.62, 2.34), turn, 0.15, ink, 1)
		_word("OSTREL  BasinHeron", Vector3(e * 1.154, 1.75, 0.60), turn, 0.055, blue, 1)
		_word("CLEAN WATER ONLY", Vector3(e * 1.154, 1.49, 0.60), turn, 0.034, ink, 1)
	_word_on(_parts.door, "VT %d" % number, Vector3(0, 2.24, 3.235) - VacBody.LID, 0.0, 0.070, ink)


func _behind() -> Transform3D:
	return (_parts.hopper as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.60), Vector3(0, 2.52, 3.30) - VacBody.HINGE)


func _readout() -> String:
	return "TANK %d%%\nWATER %d gal\nBOOM %s" % [roundi(load_ / room * 100.0), int(tank), "in" if rested() else "OUT"]


# ---------------------------------------------------------------- the boom and the reel

## The end of the tube is held there; Vector3.INF and the boom goes back to its rest.
func aim(at: Vector3) -> void:
	_to = at


func rested() -> bool:
	return absf(_yaw) < 0.01 and _long < 0.01 and _lift < 0.01


## Where the hose hangs from the boom.
func boom_end() -> Vector3:
	return (_parts.inner as Node3D).to_global(Vector3(0, -0.28, 0.32))


## A push up the pipe, if there is water for it.
func jet(at: Vector3) -> bool:
	if tank < JET:
		return false
	tank -= JET
	_spun += TAU * 0.6
	_jet_t = 0.7
	_spray.global_position = at + Vector3(0, 0.12, 0)
	return true


func stowed() -> bool:
	return super() and rested()


func stays() -> String:
	return super() if rested() else "The boom is out. Bring it back to its rest first."


func held_still() -> bool:
	return super() or not rested()


func reset() -> void:
	super()
	_to = Vector3.INF


## With the boom out or the tank up it stays where it is.
func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	super(delta, gas if rested() else 0.0, turn, brake or not rested() and gas != 0.0)


func push(what: String) -> void:
	if what == "tip" and not tip and not rested():
		GameState.toast.emit("Wait until the boom is back in its rest.", "warn")
		return
	super(what)


func work() -> void:
	pass


func _move(delta: float) -> void:
	var yaw := 0.0
	var lift := 0.22 if tip or _lean > 0.0 else 0.0      # out of the way of the door
	var long := 0.0
	if _to != Vector3.INF:
		var d: Vector3 = (_parts.hopper as Node3D).to_local(_to) - (_parts.boom as Node3D).position
		var flat := Vector2(d.x, d.z).length()
		# It goes round over the curb and never the other way, over the traffic.
		yaw = wrapf(atan2(d.x, d.z), -0.6, TAU - 0.6)
		lift = 0.14
		long = clampf(flat - VacBody.LONG - 0.55, 0.0, VacBody.OUT)
	var turns := absf(_yaw - yaw) > 0.002
	if turns or _lift != lift or _long != long:
		# Up first, then round, then out; and home in the other order.
		if _to != Vector3.INF:
			_lift = move_toward(_lift, lift, delta * 0.35)
			if _lift > 0.10:
				_yaw = move_toward(_yaw, yaw, delta * 1.3)
				if absf(_yaw - yaw) < 0.9:
					_long = move_toward(_long, long, delta * 1.5)
		else:
			_long = move_toward(_long, 0.0, delta * 2.2)
			if _long < 0.6:
				_yaw = move_toward(_yaw, 0.0, delta * 1.5)
				if absf(_yaw) < 0.02:
					_lift = move_toward(_lift, lift, delta * 0.35)
		_set_boom()
	if _spun > 0.0:
		var by := minf(_spun, delta * 4.0)
		_spun -= by
		_parts.reel.rotation.x -= by
	_jet_t = maxf(0.0, _jet_t - delta)
	if _spray.emitting != (_jet_t > 0.0):
		_spray.emitting = _jet_t > 0.0
	if _lean != (1.0 if tip else 0.0) and (not tip or _lift > 0.18):
		_lean = move_toward(_lean, 1.0 if tip else 0.0, delta * 0.16)
		_pose()


func _set_boom() -> void:
	_parts.boom.rotation = Vector3(-_lift, _yaw, 0)
	_parts.inner.position.z = VacBody.LONG - 0.06 + _long
	_shadows()


func _pose() -> void:
	_parts.hopper.rotation.x = smoothstep(0.0, 1.0, _lean) * 0.80
	_parts.door.rotation.x = -clampf(_lean * 2.2, 0.0, 1.0) * 1.50
	_set_boom()
	var a := VacBody.RAM_A - VacBody.HINGE
	var b: Vector3 = _parts.door.transform * (VacBody.RAM_B - VacBody.LID)
	var d := Vector3(0, b.y - a.y, b.z - a.z)
	var on := Basis(Vector3.RIGHT, -atan2(d.y, d.z))
	_parts.barrel.transform = Transform3D(on, Vector3(0, a.y, a.z))
	_parts.ram.transform = Transform3D(on, Vector3(0, b.y, b.z))


## Another shape than the plain one: the tank up, or the boom out.
func _odd() -> bool:
	return super() or not rested()
