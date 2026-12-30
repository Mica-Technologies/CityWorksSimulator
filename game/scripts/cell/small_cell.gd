class_name SmallCell
extends Node3D
## A small cell on a street light: a radio up the pole and a steel box at chest height, with a breaker and a
## modem in it. Its record is one of CellNet.small.

signal worked(part: String, action: String, text: String)

var rec := {}
var uses := {}
var allow := Callable()
var open := false
var _door: Node3D
var _lamp: MeshInstance3D
var _handle: Node3D
static var _meshes := {}


static func on(r: Dictionary) -> SmallCell:
	var s := SmallCell.new()
	s.rec = r
	# The box looks away from the traffic, toward the sidewalk.
	s.transform = Transform3D(Basis.looking_at(-(r.front as Vector3), Vector3.UP), r.at)
	s._build()
	return s


func _mesh(parent: Node3D, key: String, far: float, make: Callable) -> void:
	if not _meshes.has(key):
		var kit := {}
		make.call(kit)
		_meshes[key] = RadioArt.commit(kit)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[key]
	mi.visibility_range_end = far
	parent.add_child(mi)


func _build() -> void:
	var tall: bool = rec.pole != "light_acorn"
	var up := 6.4 if tall else 2.95
	RadioArt.show(self, RadioCloseup.small_radio(up), 260.0)
	RadioArt.show(self, RadioCloseup.small_box(), 160.0)
	_door = Node3D.new()
	_door.position = Vector3(0.19, 1.35, -0.308)
	add_child(_door)
	RadioArt.show(_door, RadioCloseup.small_door(), 160.0)
	var l := SignArt.text(_door, CellWorld.carrier().to_upper(), 0.026, Color(0.03, 0.12, 0.30), Vector3(-0.19, 0.22, -0.0135), 0.3, true)
	l.visibility_range_end = 20.0
	l = SignArt.text(_door, "SMALL CELL %s" % str(rec.id).trim_prefix("s"), 0.022, Color(0.05, 0.05, 0.06), Vector3(-0.19, 0.15, -0.0135), 0.3, true)
	l.visibility_range_end = 14.0
	_lamp = MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.006
	m.height = 0.012
	_lamp.mesh = m
	_lamp.position = Vector3(0.09, 1.55, -0.192)
	_lamp.visibility_range_end = 15.0
	add_child(_lamp)
	_handle = Node3D.new()
	_handle.position = Vector3(-0.07, 1.20, -0.186)
	add_child(_handle)
	_mesh(_handle, "handle", 15.0, func(kit: Dictionary) -> void: RadioArt.slab(kit, "w_white", RadioArt.at(0, 0.018, -0.008), Vector3(0.010, 0.024, 0.009), 0.004, 0.002))
	_use(_door, "sc_door", Vector3(-0.19, 0, 0), Vector3(0.40, 0.70, 0.05), "Small cell on %s" % rec.street, func() -> String: return "Shut it" if open else "Unlock it", "swing", "")
	_use(self, "sc_modem", Vector3(0, 1.50, -0.18), Vector3(0.26, 0.20, 0.10), func() -> String: return "Radio and modem: " + ("no lamps" if not rec.breaker else "steady green" if rec.modem else "red, keeps restarting"), "Put in a new modem", "replace", "sc_out")
	_use(self, "sc_breaker", Vector3(-0.07, 1.20, -0.18), Vector3(0.14, 0.20, 0.10), func() -> String: return "Breaker: " + ("on" if rec.breaker else "tripped"), func() -> String: return "Turn it off" if rec.breaker else "Reset it", "turn", "sc_volts")
	refresh()


func _use(parent: Node3D, key: String, at: Vector3, size: Vector3, name_: Variant, hint: Variant, action: String, probe: String) -> void:
	var u := Usable.make(parent, at, size, name_, work.bind(key, action), hint)
	u.probe = probe
	u.part = key
	u.info = {"radio": true, "of": self}
	uses[key] = u


func work(part: String, action: String) -> String:
	var no: String = str(allow.call(part, action)) if allow.is_valid() else ""
	if no == "":
		match part:
			"sc_door": open = not open
			"sc_breaker":
				rec.breaker = not rec.breaker
				no = "It stays in. The lamps come up." if rec.breaker and rec.modem else ("On." if rec.breaker else "Off.")
			"sc_modem":
				rec.modem = true
				no = "New modem. It's finding the network."
		refresh()
	worked.emit(part, action, no)
	return no


func read(probe: String) -> String:
	match probe:
		"sc_volts": return "120 V in, %d V out" % (120 if rec.breaker else 0)
		"sc_out": return "No power" if not rec.breaker else ("48 V, on the network" if rec.modem else "48 V, no network")
	return ""


func refresh() -> void:
	_door.rotation.y = -1.9 if open else 0.0
	_handle.rotation.x = 0.0 if rec.breaker else PI
	_lamp.material_override = RadioArt.glow(Color(0.1, 1.0, 0.25) if rec.modem else Color(1.0, 0.07, 0.03), 0.9) if rec.breaker else RadioArt.glow(Color(0.02, 0.03, 0.02), 0.0)


func restore() -> void:
	rec.breaker = true
	rec.modem = true
	open = false
	refresh()
