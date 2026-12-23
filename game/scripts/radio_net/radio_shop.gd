class_name RadioShop
extends Node3D
## What the technician works on at the shop: a radio on the bench with the laptop and the service monitor
## beside it, or the radio of a vehicle that has been brought into the yard. `worked` tells the trade what the
## hands do, and `read` says what the meter shows, as a SiteArt does.

signal worked(part: String, action: String)

var world: RadioWorld
var number := 0
var uses := {}
var length := 0.0                   # of the vehicle
var _radio: Node3D
var _nodes := {}
var _t := 0.0


## A portable on the bench. The origin is the middle of the bench top's front edge, and it faces -Z.
static func bench(w: RadioWorld, n: int) -> RadioShop:
	var s := RadioShop.new()
	s.world = w
	s.number = n
	var r: Dictionary = w.net.radios[n]
	s._radio = RadioArt.handheld("TH-80" if r.use == "fire" else ("QT-5" if r.use == "works" else "TH-100"))
	s._radio.position = Vector3(0.05, 0.085, 0.30)
	s._radio.rotation.x = 0.22
	s.add_child(s._radio)
	var kit := {}
	# The cradle it stands in, and its cable to the laptop.
	RadioArt.slab(kit, "shell", RadioArt.at(0.05, 0.018, 0.31), Vector3(0.055, 0.018, 0.05), 0.01, 0.004)
	Hardware.tube(kit, "rubber", RadioArt.bend([Vector3(0.00, 0.012, 0.32), Vector3(-0.10, 0.006, 0.36), Vector3(-0.22, 0.006, 0.40), Vector3(-0.36, 0.012, 0.36)]), RadioArt.even(0.0032, 31), 8)
	# The laptop.
	RadioArt.slab(kit, "rail", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.52, 0.012, 0.24)), Vector3(0.165, 0.115, 0.009), 0.012, 0.003)
	RadioArt.slab(kit, "key", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.52, 0.0215, 0.27)), Vector3(0.145, 0.055, 0.0012), 0.004, 0.0005)
	var lid := Node3D.new()
	lid.position = Vector3(-0.52, 0.022, 0.352)
	lid.rotation.x = 0.30
	s.add_child(lid)
	var k2 := {}
	RadioArt.slab(k2, "rail", RadioArt.at(0, 0.108, 0), Vector3(0.165, 0.108, 0.005), 0.010, 0.002)
	RadioArt.put(lid, k2)
	var screen := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.306, 0.190)
	screen.mesh = q
	screen.position = Vector3(0, 0.110, -0.0056)
	screen.rotation.y = PI
	screen.material_override = RadioArt.glow(Color(0.10, 0.22, 0.34), 0.8)
	lid.add_child(screen)
	for i in 5:
		SignArt.text(lid, ["RADIO PROGRAMMER", "Read", "Correct", "Write", "%d" % n][i], 0.012 if i else 0.017, Color(0.92, 0.96, 1.0), Vector3(0, 0.175 - i * 0.030, -0.0066), 0.0, true)
	var mon := RadioArt.monitor_set()
	mon.position = Vector3(0.52, 0.002, 0.36)
	mon.rotation.y = 0.12
	s.add_child(mon)
	s._nodes.monitor = mon
	# The shelf for radios that are ready to go back, with its tags.
	Hardware.box(kit, "putty", RadioArt.at(-1.02, 0.03, 0.33), Vector3(0.18, 0.03, 0.12))
	Hardware.box(kit, "hole", RadioArt.at(-1.02, 0.0605, 0.33), Vector3(0.165, 0.001, 0.105))
	RadioArt.put(s, kit)
	SignArt.text(s, "READY TO GO BACK", 0.018, Color(0.05, 0.05, 0.06), Vector3(-1.02, 0.03, 0.2085), 0.3, true)
	s._use("radio", Vector3(0.05, 0.10, 0.30), Vector3(0.12, 0.22, 0.12), func() -> String: return "%s, %d" % [r.alias, r.id], "Try it on the air", "talk")
	s._use("laptop", Vector3(-0.52, 0.12, 0.29), Vector3(0.36, 0.26, 0.26), "Laptop, its cable in the radio", "Open the settings", "open")
	s._use("monitor", Vector3(0.52, 0.10, 0.34), Vector3(0.34, 0.20, 0.30), "Service monitor", "See what the radio sends", "open")
	s._use("tag", Vector3(-1.02, 0.08, 0.33), Vector3(0.38, 0.16, 0.26), "Tags for radios that are ready", "Write the tag", "sign")
	return s


## A vehicle in the yard, its radio on a shelf hung on the back. The origin is under its middle.
static func vehicle(w: RadioWorld, n: int) -> RadioShop:
	var s := RadioShop.new()
	s.world = w
	s.number = n
	var r: Dictionary = w.net.radios[n]
	var kind: String = {"fire": "engine", "works": "pickup"}.get(r.use, "police")
	s.length = Vehicles.LENGTH[kind]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Vehicles.mesh(kind)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color(0.55, 0.025, 0.02) if kind == "engine" else Color(0.82, 0.82, 0.80))
	mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	s.add_child(mi)
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	# The body, and the cab on it: [half the width, bottom, top, front, back].
	for q: Array in {"police": [[0.92, 0.15, 0.98, -2.4, 2.4], [0.70, 0.98, 1.45, -0.7, 1.2]], "pickup": [[0.97, 0.2, 1.15, -2.8, 2.8], [0.80, 1.15, 1.84, -1.3, 0.7]], "engine": [[1.2, 0.2, 3.0, -4.85, 4.85]]}[kind]:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(q[0] * 2.0, q[2] - q[1], q[4] - q[3])
		cs.shape = box
		cs.position = Vector3(0, (q[1] + q[2]) / 2.0, (q[3] + q[4]) / 2.0)
		b.add_child(cs)
	s.add_child(b)
	var z := s.length / 2.0
	var y := 0.86 if kind == "police" else 1.05
	var kit := {}
	# The shelf, on two arms.
	RadioArt.slab(kit, "rail", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, y, z + 0.22)), Vector3(0.46, 0.24, 0.008), 0.015, 0.003)
	for x: float in [-0.40, 0.40]:
		Hardware.tube(kit, "rack", [Vector3(x, y - 0.01, z + 0.42), Vector3(x, y - 0.26, z - 0.02)], [0.009, 0.009], 10)
	# The transceiver, its power cable with the fuse, and the antenna cable in a coil.
	RadioArt.slab(kit, "shell", RadioArt.at(0.0, y + 0.036, z + 0.12), Vector3(0.10, 0.028, 0.10), 0.006, 0.003)
	for i in 9:
		Hardware.box(kit, "rack", RadioArt.at(-0.088 + i * 0.022, y + 0.067, z + 0.12), Vector3(0.003, 0.005, 0.095))
	Hardware.tube(kit, "red", RadioArt.bend([Vector3(-0.08, y + 0.03, z + 0.12), Vector3(-0.20, y + 0.018, z + 0.16), Vector3(-0.31, y + 0.018, z + 0.20), Vector3(-0.38, y + 0.018, z + 0.02)]), RadioArt.even(0.0035, 31), 8)
	RadioArt.slab(kit, "shell", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.31, y + 0.022, z + 0.20)), Vector3(0.040, 0.018, 0.013), 0.006, 0.003)
	var turns: Array = []
	for i in 97:
		var a := i / 96.0 * TAU * 4.0
		turns.append(Vector3(0.29 + cos(a) * 0.075, y + 0.014 + i * 0.0003, z + 0.20 + sin(a) * 0.075))
	Hardware.tube(kit, "rubber", turns, RadioArt.even(0.0032, 97), 8)
	Hardware.tube(kit, "rubber", RadioArt.bend([Vector3(0.08, y + 0.03, z + 0.05), Vector3(0.17, y + 0.02, z + 0.08), Vector3(0.24, y + 0.016, z + 0.15)]), RadioArt.even(0.0032, 21), 8)
	# The work order on its clip.
	Hardware.box(kit, "rack", Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0.02, y + 0.010, z + 0.36)), Vector3(0.075, 0.002, 0.055))
	Hardware.box(kit, "white", RadioArt.at(0.02, y + 0.013, z + 0.362), Vector3(0.068, 0.0006, 0.048))
	Hardware.box(kit, "silver", RadioArt.at(0.02, y + 0.016, z + 0.312), Vector3(0.025, 0.004, 0.006))
	RadioArt.put(s, kit)
	var head := RadioArt.mobile()
	head.position = Vector3(-0.02, y + 0.048, z + 0.27)
	s.add_child(head)
	s._radio = head
	# The antenna: on the trunk's lid, or on an arm at the back of an engine.
	var whip := RadioArt.whip()
	var up: Vector3 = {"police": Vector3(0.34, 1.02, z - 0.42), "pickup": Vector3(0.87, 1.19, z - 0.45), "engine": Vector3(0.72, 1.62, z + 0.10)}[kind]
	whip.position = up
	s.add_child(whip)
	var k2 := {}
	Hardware.tube(k2, "silver", [up - Vector3(0, 0.02, 0), up + Vector3(0, 0.004, 0)], [0.030, 0.030], 22)
	if kind == "engine":
		Hardware.box(k2, "rack", RadioArt.at(up.x, up.y - 0.025, z + 0.05), Vector3(0.05, 0.005, 0.09))
	RadioArt.put(s, k2)
	var k3 := {}
	Hardware.tube(k3, "rust", [up + Vector3(0, 0.004, 0), up + Vector3(0, 0.007, 0)], [0.034, 0.024], 22)
	s._nodes.rust = RadioArt.put(s, k3)
	k3 = {}
	Hardware.tube(k3, "hole", [Vector3(-0.31, y + 0.0355, z + 0.20), Vector3(-0.31, y + 0.0365, z + 0.20)], [0.012, 0.010], 14)
	s._nodes.burnt = RadioArt.put(s, k3)
	k3 = {}
	Hardware.box(k3, "silver", RadioArt.at(0.365, y + 0.03, z + 0.20), Vector3(0.006, 0.004, 0.022))
	s._nodes.dent = RadioArt.put(s, k3)
	s._use("head", Vector3(-0.02, y + 0.05, z + 0.26), Vector3(0.22, 0.09, 0.12), func() -> String: return "%s's radio" % r.alias.capitalize(), "Call dispatch", "talk", "car_watts")
	s._use("fuse", Vector3(-0.31, y + 0.03, z + 0.20), Vector3(0.12, 0.07, 0.10), "Fuse", "Put in a new one", "replace", "car_dc")
	s._use("cable", Vector3(0.29, y + 0.03, z + 0.20), Vector3(0.18, 0.07, 0.18), "Antenna cable", "Run a new one", "replace", "car_watts")
	s._use("whip", up + Vector3(0, 0.05, 0), Vector3(0.14, 0.18, 0.14), func() -> String: return "Antenna mount" + (": rust under its rim" if float(r.car.whip) > 2.0 else ""), "Put on a new mount and antenna", "replace", "car_load").reach = 3.0
	s._use("tag", Vector3(0.02, y + 0.02, z + 0.37), Vector3(0.15, 0.05, 0.09), "Work order", "Write it up", "sign")
	return s


func _use(key: String, at: Vector3, size: Vector3, name_: Variant, hint: Variant, action: String, probe := "") -> Usable:
	var u := Usable.make(self, at, size, name_, func() -> void: worked.emit(key, action), hint)
	u.probe = probe
	u.part = key
	u.info = {"radio": true, "of": self}
	uses[key] = u
	return u


## What the meter shows.
func read(probe: String) -> String:
	var r: Dictionary = world.net.radios[number]
	match probe:
		"car_dc": return "12.7 V before it, %s V after" % ("12.6" if r.car.fuse else "0.0")
		"car_watts", "car_load":
			var m := RadioTools.mobile(r, probe == "car_load")
			return "%s%.0f W up, %.1f W back" % ["With a load on: " if probe == "car_load" else "", m.up, m.back]
	return ""


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not world.net.radios.has(number):
		return
	_t = 0.4
	var r: Dictionary = world.net.radios[number]
	var time := "%02d:%02d" % [int(world.net.hour), int(fmod(world.net.hour, 1.0) * 60.0)]
	if r.has("car"):
		_nodes.rust.visible = float(r.car.whip) > 2.0
		_nodes.burnt.visible = not r.car.fuse
		_nodes.dent.visible = float(r.car.coax) > 2.0
	RadioArt.show_radio(_radio, world.net, number, time)
	if _nodes.has("monitor"):
		(_nodes.monitor.get_meta("face") as RadioFace).show_data(RadioBench.air_data(world.net, number))
