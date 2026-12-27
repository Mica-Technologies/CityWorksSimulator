class_name CellArt
extends SiteArt
## One of the phone carrier's sites to walk into. Tower, fence, generator and tank are built as at a radio site;
## in place of a shelter stand two steel cabinets, one with the radios' brain and one with power and batteries.
## Up the tower hang three sectors: an antenna, the radio head behind it, and the jumper between the two.

const CAB := {"cab_r": Vector3(3.15, 0, 0.75), "cab_p": Vector3(4.62, 0, 0.75)}
const DECK := 0.14
const TALL := 1.95                  # of a cabinet
const WIDE := 0.46                  # half its width
const DEEP := 0.42                  # and half its depth
const LETTERS := ["a", "b", "c"]

var cell: CellSite:
	get: return site as CellSite
var foot := FOOT                    # the middle of the tower
var eyes := {}                      # sector -> where the head of somebody working on it is
var asked := Callable()             # what the ladder's longer work is now: words, or ""


static func stand(net_: CellNet, id: String) -> CellArt:
	var a := CellArt.new()
	a.net = net_
	a.site = net_.site(id)
	a.tenant = false
	a.name = "CellSite" + id.capitalize()
	a.position = a.site.pos
	a.rotation.y = a.site.turn
	if a.site.kind == "water":
		a.foot = Vector3(-4.2, a.site.ground - a.site.pos.y, 2.4)
	a._yard()
	a._deck()
	a._radio_cabinet()
	a._power_cabinet()
	a._bridge()
	a._mast()
	a._rf_sign()
	a.refresh()
	a._rest(true)
	return a


func _bare() -> bool:
	return site.kind in ["roof", "water"]


func _notice() -> Array:
	return ["CELL SITE G%03d" % (110 + site.number * 7), CellWorld.carrier()]


# ---------------------------------------------------------------- on the ground

func _deck() -> void:
	var kit := {}
	var c := Vector3(3.9, 0, 0.3)
	if site.kind == "roof":
		Hardware.box(kit, "galv", _at(c.x, DECK - 0.02, c.z), Vector3(1.75, 0.02, 1.5))
		_solid(self, c + Vector3(0, DECK / 2.0, 0), Vector3(3.5, DECK, 3.0))
	else:
		Hardware.box(kit, "concrete", _at(c.x, DECK - 0.7, c.z), Vector3(1.75, 0.7, 1.5))
		_solid(self, c + Vector3(0, DECK - 0.7, 0), Vector3(3.5, 1.4, 3.0))
	# The clock antenna, a white mushroom on a pipe beside the cabinets.
	var g := Vector3(2.38, 0, 0.95)
	Hardware.tube(kit, "galv", [g, g + Vector3(0, 1.86, 0)], [0.021, 0.021], 10)
	Hardware.tube(kit, "white", [g + Vector3(0, 1.86, 0), g + Vector3(0, 1.90, 0), g + Vector3(0, 1.95, 0), g + Vector3(0, 1.985, 0)], [0.030, 0.045, 0.040, 0.012], 18)
	Hardware.tube(kit, "cable", [g + Vector3(0.02, 1.84, 0.02), g + Vector3(0.03, 1.4, 0.03), g + Vector3(0.1, 1.2, 0.05), g + Vector3(0.33, 1.15, 0.05)], [0.005, 0.005, 0.005, 0.005], 6)
	_use(self, "gps", g + Vector3(0, 1.88, 0), Vector3(0.22, 0.26, 0.22), "Clock antenna", "Put in a new one", "replace", "", "", "gps")
	if _bare():
		# The fibre comes in at a grey box on a short post.
		Hardware.tube(kit, "galv", [Vector3(1.9, 0.0, -2.2), Vector3(1.9, 0.75, -2.2)], [0.03, 0.03], 8)
		RadioArt.slab(kit, "putty", _at(1.9, 0.55, -2.26), Vector3(0.17, 0.22, 0.06), 0.015, 0.005)
	RadioArt.put(self, kit, 220.0)


## The steel box with its door: gives the node its insides hang on.
func _cabinet(key: String, name_: String, hinge: float) -> Node3D:
	var n := _node(self, key + "_body", CAB[key] + Vector3(0, DECK, 0))
	var kit := {}
	Hardware.box(kit, "rack", _at(0, 0.05, 0), Vector3(WIDE - 0.02, 0.05, DEEP - 0.03))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "ivory", _at(s * (WIDE - 0.012), 0.10 + TALL / 2.0, 0), Vector3(0.012, TALL / 2.0, DEEP))
		for i in 7:
			Hardware.box(kit, "rack", _at(s * (WIDE + 0.001), 0.35 + i * 0.035, 0.05), Vector3(0.001, 0.006, 0.20))
	Hardware.box(kit, "ivory", _at(0, 0.10 + TALL / 2.0, DEEP - 0.012), Vector3(WIDE - 0.02, TALL / 2.0, 0.012))
	Hardware.box(kit, "ivory", _at(0, 0.112, 0), Vector3(WIDE - 0.02, 0.012, DEEP))
	RadioArt.slab(kit, "ivory", _flat(0, 0.10 + TALL + 0.02, 0.0), Vector3(WIDE + 0.03, DEEP + 0.04, 0.025), 0.03, 0.01)
	Hardware.box(kit, "inner", _at(0, 0.10 + TALL / 2.0, 0.02), Vector3(WIDE - 0.03, TALL / 2.0 - 0.02, 0.004))
	RadioArt.put(n, kit, 260.0)
	_solid(n, Vector3(0, 1.0, 0.13), Vector3(WIDE * 2, 2.1, 0.56))
	for s: float in [-1.0, 1.0]:
		_solid(n, Vector3(s * (WIDE - 0.02), 1.0, -0.2), Vector3(0.04, 2.1, 0.42))
	var d := _node(n, key, Vector3(hinge * WIDE, 0, -DEEP - 0.012))
	var dk := {}
	var mid := -hinge * WIDE
	RadioArt.slab(dk, "ivory", _at(mid, 0.10 + TALL / 2.0, 0), Vector3(WIDE - 0.004, TALL / 2.0, 0.014), 0.012, 0.005)
	Hardware.box(dk, "inner", _at(mid, 0.10 + TALL / 2.0, 0.018), Vector3(WIDE - 0.05, TALL / 2.0 - 0.05, 0.004))
	Hardware.box(dk, "silver", _at(-hinge * (WIDE * 2 - 0.07), 1.10, -0.030), Vector3(0.014, 0.085, 0.012))
	Hardware.tube(dk, "silver", [Vector3(-hinge * (WIDE * 2 - 0.07), 1.0, -0.014), Vector3(-hinge * (WIDE * 2 - 0.07), 1.0, -0.034)], [0.013, 0.013], 12)
	for i in 6:
		Hardware.box(dk, "rack", _at(mid, 0.26 + i * 0.03, -0.0148), Vector3(0.26, 0.005, 0.001))
	RadioArt.put(d, dk, 260.0)
	_text(d, CellWorld.carrier().to_upper(), 0.052, Color(0.03, 0.12, 0.30), Vector3(mid, 1.80, -0.016), 0.7, 40.0)
	_text(d, name_, 0.036, Color(0.05, 0.05, 0.06), Vector3(mid, 1.70, -0.016), 0.7, 25.0)
	_solid(d, Vector3(mid, 1.05, 0), Vector3(WIDE * 2 - 0.02, TALL, 0.03))
	_use(d, key, Vector3(mid, 1.05, 0), Vector3(WIDE * 2 - 0.02, TALL - 0.04, 0.07), name_.capitalize(), func() -> String: return "Shut it" if _nodes[key].rotation.y != 0.0 else "Open it", "swing")
	d.set_meta("open", -1.95 * hinge)
	return n


## Where gear goes in a cabinet: `_gear` counts in units down from the top.
func _frame(n: Node3D) -> Array:
	var r := Node3D.new()
	r.position = Vector3(0, -0.10, -0.12)
	n.add_child(r)
	var kit := {}
	for x: float in [-0.255, 0.255]:
		Hardware.box(kit, "rack", _at(x, 1.17, 0.02), Vector3(0.016, 0.93, 0.03))
	return [r, kit]


func _radio_cabinet() -> void:
	var n := _cabinet("cab_r", "RADIO", -1.0)
	var r := _frame(n)
	# Fans at the top, the filter they pull through at the foot.
	var p := _gear(r, 0, 3, "", "", "rack", 0.2)
	_nodes.blades = []
	for i in 4:
		var c := p + Vector3(0.168 - i * 0.112, 0, -0.002)
		Hardware.tube(r[1], "hole", [c + Vector3(0, 0, -0.002), c + Vector3(0, 0, -0.004)], [0.050, 0.050], 24)
		var b := _node(r[0], "blade%d" % i, c + Vector3(0, 0, -0.006))
		var k := {}
		Hardware.tube(k, "shell", [Vector3.ZERO, Vector3(0, 0, -0.006)], [0.016, 0.015], 14)
		for q in 7:
			Hardware.box(k, "charcoal", Transform3D(Basis(Vector3.FORWARD, q * TAU / 7.0) * Basis(Vector3.UP, 0.5), Vector3.ZERO) * _at(0, 0.030, 0), Vector3(0.009, 0.016, 0.001))
		RadioArt.put(b, k, 12.0)
		_nodes.blades.append(b)
	_use(r[0], "fan", p, Vector3(0.46, 0.125, 0.07), func() -> String: return "Fans: turning" if site.rec.air.fan else "Fans: stopped", "Push in a new fan tray", "replace", "", "", "fan")
	# The fibre's end.
	p = _gear(r, 3.4, 1.4, "LUMENROW", "FIBER IN", "unit")
	for i in 4:
		Hardware.box(r[1], "w_green" if i else "blue", _at(0.03 - i * 0.045, p.y - 0.006, -0.050), Vector3(0.012, 0.010, 0.006))
	_nodes.lead = _node(r[0], "lead", Vector3.ZERO)
	var k := {}
	Hardware.tube(k, "yellow", RadioArt.bend([p + Vector3(0.03, -0.006, -0.006), p + Vector3(0.03, -0.008, -0.045), p + Vector3(0.10, -0.045, -0.050), p + Vector3(0.21, -0.12, -0.030), p + Vector3(0.235, -0.24, 0.0)]), RadioArt.even(0.0024, 25), 6)
	RadioArt.put(_nodes.lead, k, 12.0)
	_lamp(r[0], "light_in", p + Vector3(-0.17, -0.006, -0.002), 0.003)
	_use(r[0], "panel", p, Vector3(0.46, 0.075, 0.08), "Fiber connector", "Clean it and plug it back in", "clean", "", "", "light")
	# Clock and alarm unit.
	p = _gear(r, 5.2, 2, "OSTERVEIL", "LODEHAND G8")
	_face(r, "clock", "clock", Vector2(150, 24), p + Vector3(0.02, -0.006, -0.0015))
	p = _gear(r, 7.4, 2, "", "")
	_face(r, "alarm", "alarm", Vector2(150, 26), p + Vector3(0.10, 0.0, -0.0015))
	for i in 3:
		_lamp(r[0], "sector_" + LETTERS[i], p + Vector3(-0.06 - i * 0.05, 0.008, -0.002), 0.004)
		_text(r[0], LETTERS[i].to_upper(), 0.012, Color(0.8, 0.83, 0.86), p + Vector3(-0.06 - i * 0.05, -0.014, -0.0006), 0.0, 5.0)
	# The baseband: six cards, a fibre to each radio head, and the port for a laptop.
	p = _gear(r, 9.8, 5.4, "TARNBROOK", "BASEBAND 5G")
	for i in 6:
		var x := 0.185 - i * 0.062
		RadioArt.slab(r[1], "rack", _at(x, p.y - 0.008, -0.046), Vector3(0.028, 0.092, 0.003), 0.002, 0.001, 2)
		_lamp(r[0], "bb%d" % i, Vector3(x, p.y + 0.070, -0.050), 0.0022)
		if i < 3:
			for q in 2:
				Hardware.box(r[1], "blue", _at(x - 0.008 + q * 0.016, p.y - 0.045, -0.052), Vector3(0.005, 0.007, 0.006))
			Hardware.tube(r[1], "w_black", RadioArt.bend([Vector3(x, p.y - 0.045, -0.055), Vector3(x, p.y - 0.06, -0.10), Vector3(x + 0.03, p.y - 0.16, -0.10), Vector3(x + 0.05, p.y - 0.30, -0.05), Vector3(x + 0.05, p.y - 0.42, 0.0)]), RadioArt.even(0.0032, 25), 6)
	Hardware.box(r[1], "silver", _at(-0.19, p.y - 0.03, -0.047), Vector3(0.012, 0.009, 0.004))
	_text(r[0], "LAPTOP", 0.010, Color(0.95, 0.75, 0.2), Vector3(-0.19, p.y - 0.055, -0.047), 0.0, 5.0)
	_use(r[0], "baseband", p, Vector3(0.46, 0.22, 0.05), "Baseband unit")
	_gear(r, 21.0, 1.6, "", "", "rack", 0.02)
	# A shelf with the site log on it, a ring binder standing up.
	Hardware.box(r[1], "galv", _at(0, 0.745, -0.03), Vector3(0.235, 0.004, 0.12))
	RadioArt.slab(r[1], "w_red", _at(0.12, 0.885, -0.08), Vector3(0.030, 0.135, 0.09), 0.006, 0.003)
	Hardware.box(r[1], "white", _at(0.12, 0.91, -0.1705), Vector3(0.022, 0.055, 0.001))
	_text(r[0], "LOG", 0.018, Color(0.05, 0.05, 0.06), Vector3(0.12, 0.92, -0.173), 0.04, 6.0)
	_use(r[0], "log", Vector3(0.12, 0.885, -0.10), Vector3(0.14, 0.28, 0.20), "Site log", "Write down what you did", "write")
	var f := _node(r[0], "filter", Vector3(0, 0.56, -0.06))
	k = {}
	Hardware.box(k, "bare", _at(0, 0, 0), Vector3(0.23, 0.10, 0.010))
	Hardware.box(k, "filter", _at(0, 0, -0.011), Vector3(0.21, 0.085, 0.004))
	RadioArt.put(f, k, 14.0)
	var dirt := _node(f, "dirt")
	k = {}
	Hardware.box(k, "dull", _at(0, 0, -0.0155), Vector3(0.205, 0.080, 0.0012))
	RadioArt.put(dirt, k, 14.0)
	_use(f, "filter", Vector3.ZERO, Vector3(0.46, 0.20, 0.05), func() -> String: return "Air filter" + (": black with dust" if float(site.rec.air.filter) > 0.85 else ""), "Slide in a new one", "replace", "", "", "fan")
	RadioArt.put(r[0], r[1], 26.0)


func _power_cabinet() -> void:
	var n := _cabinet("cab_p", "POWER", 1.0)
	var r := _frame(n)
	var p := _gear(r, 0, 3, "STAVRENN", "48 V DC", "putty")
	for i in 3:
		var b := _node(r[0], "breaker_" + LETTERS[i], Vector3(0.14 - i * 0.075, p.y - 0.012, -0.050))
		var k := {}
		RadioArt.slab(k, "rack", _at(0, 0, 0), Vector3(0.020, 0.036, 0.008), 0.002, 0.001, 2)
		RadioArt.put(b, k, 14.0)
		var t := _node(b, "toggle_" + LETTERS[i], Vector3(0, 0, -0.008))
		k = {}
		Hardware.box(k, "white", _at(0, 0.010, -0.005), Vector3(0.007, 0.010, 0.006))
		RadioArt.put(t, k, 14.0)
		_text(r[0], "SECTOR " + LETTERS[i].to_upper(), 0.009, Color(0.05, 0.05, 0.06), Vector3(0.14 - i * 0.075, p.y + 0.034, -0.0455), 0.07, 5.0)
		_use(b, "breaker_" + LETTERS[i], Vector3.ZERO, Vector3(0.068, 0.11, 0.04), func() -> String: return "Sector %s breaker: %s" % [LETTERS[i].to_upper(), "on" if cell.rec.sectors[LETTERS[i]].breaker else "tripped"],
			func() -> String: return "Turn it off" if cell.rec.sectors[LETTERS[i]].breaker else "Push it back in", "turn", "", "", "breaker_" + LETTERS[i])
	for x: float in [-0.13, -0.17]:
		Hardware.tube(r[1], "w_red" if x > -0.15 else "w_black", [Vector3(x, p.y - 0.01, -0.044), Vector3(x, p.y - 0.01, -0.060)], [0.009, 0.008], 12)
	_text(r[0], "TEST", 0.010, Color(0.05, 0.05, 0.06), Vector3(-0.15, p.y + 0.018, -0.0455), 0.0, 5.0)
	_use(r[0], "dc", Vector3(-0.15, p.y - 0.01, -0.052), Vector3(0.11, 0.09, 0.05), "Test points, 48 V", "", "", "", "", "dc")
	p = _gear(r, 3.4, 3, "", "", "rack")
	for i in 3:
		var m := _node(r[0], "rect%d" % (i + 1), Vector3(0.150 - i * 0.150, p.y, -0.045))
		var k := {}
		RadioArt.slab(k, "putty", _at(0, 0, -0.006), Vector3(0.072, 0.060, 0.008), 0.004, 0.002)
		for q in 5:
			Hardware.box(k, "hole", _at(0, 0.030 - q * 0.011, -0.0145), Vector3(0.055, 0.0028, 0.0008))
		Hardware.tube(k, "silver", [Vector3(-0.050, -0.042, -0.012), Vector3(-0.050, -0.042, -0.030), Vector3(0.050, -0.042, -0.030), Vector3(0.050, -0.042, -0.012)], [0.004, 0.004, 0.004, 0.004], 8)
		RadioArt.put(m, k, 20.0)
		_lamp(m, "rect%d" % (i + 1), Vector3(0.056, 0.048, -0.0155), 0.0035)
		_use(m, "rect%d" % (i + 1), Vector3(0, 0, -0.012), Vector3(0.144, 0.125, 0.06), func() -> String: return "Rectifier %d%s" % [i + 1, "" if site.rec.power.rectifiers[str(i + 1)].ok else ": dark"], "Pull it and push in a new one", "replace", "", "", "dc")
	_gear(r, 7.0, 3.6, "", "", "rack", 0.02)
	# Two strings of four, on shelves, with their posts to the front.
	for s in 2:
		var y := 0.98 - s * 0.55
		Hardware.box(r[1], "galv", _at(0, y - 0.006, 0.0), Vector3(0.40, 0.006, 0.20))
		for b in 4:
			var m := _node(r[0], "block%d%d" % [s + 1, b + 1], Vector3(0.273 - b * 0.182, y, 0.02))
			var k := {}
			RadioArt.slab(k, "charcoal", _at(0, 0.155, 0), Vector3(0.084, 0.152, 0.17), 0.008, 0.004)
			RadioArt.slab(k, "putty", _at(0, 0.12, -0.1715), Vector3(0.060, 0.060, 0.002), 0.004, 0.001)
			for q: Array in [["w_red", 0.045], ["w_black", -0.045]]:
				Hardware.tube(k, q[0], [Vector3(q[1], 0.27, -0.168), Vector3(q[1], 0.27, -0.186)], [0.016, 0.014], 12)
				Hardware.tube(k, "copper", [Vector3(q[1], 0.27, -0.186), Vector3(q[1], 0.27, -0.192)], [0.007, 0.007], 8)
			RadioArt.put(m, k, 20.0)
			_text(m, "STAVRENN", 0.013, Color(0.05, 0.05, 0.06), Vector3(0, 0.135, -0.1745), 0.11, 5.0)
			_text(m, "12 V  190 AH", 0.010, Color(0.05, 0.05, 0.06), Vector3(0, 0.108, -0.1745), 0.11, 5.0)
			_use(m, "block%d%d" % [s + 1, b + 1], Vector3(0, 0.155, -0.08), Vector3(0.172, 0.30, 0.24), func() -> String: return "Battery string %d, block %d" % [s + 1, b + 1], "Change the whole string", "replace", "", "", "block%d%d" % [s + 1, b + 1])
			if b < 3:
				Hardware.tube(r[1], "cable", [Vector3(0.273 - b * 0.182 - 0.045, y + 0.27, -0.168), Vector3(0.273 - b * 0.182 - 0.091, y + 0.285, -0.180), Vector3(0.273 - b * 0.182 - 0.137, y + 0.27, -0.168)], [0.006, 0.006, 0.006], 8)
		Hardware.tube(r[1], "w_red", [Vector3(0.318, y + 0.27, -0.168), Vector3(0.37, y + 0.30, -0.14), Vector3(0.375, 1.5, -0.02)], [0.007, 0.007, 0.007], 8)
		Hardware.tube(r[1], "cable", [Vector3(-0.318, y + 0.27, -0.168), Vector3(-0.37, y + 0.30, -0.14), Vector3(-0.375, 1.5, -0.02)], [0.007, 0.007, 0.007], 8)
	RadioArt.put(r[0], r[1], 26.0)


## The ice shield over the cables, from behind the cabinets to the tower.
func _bridge() -> void:
	var kit := {}
	var y := 2.62
	var x0 := foot.x + (1.0 if site.kind == "lattice" else 1.6 if site.kind == "water" else 0.7)
	var x1 := 4.8
	var z := 1.95
	Hardware.box(kit, "galv", _at((x0 + x1) / 2.0, y + 0.10, z), Vector3((x1 - x0) / 2.0, 0.012, 0.30))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "galv", _at((x0 + x1) / 2.0, y + 0.085, z + s * 0.29), Vector3((x1 - x0) / 2.0, 0.03, 0.012))
	for i in 4:
		var x := lerpf(x0 + 0.15, x1 - 0.1, i / 3.0)
		Hardware.tube(kit, "galv", [Vector3(x, 0, z + 0.24), Vector3(x, y + 0.08, z + 0.24)], [0.044, 0.044], 12)
		Hardware.box(kit, "galv", _at(x, y - 0.06, z), Vector3(0.022, 0.018, 0.27))
		_solid(self, Vector3(x, y / 2.0, z + 0.24), Vector3(0.10, y, 0.10))
	for i in 3:
		var cz := 1.77 + i * 0.18
		var x: float = [2.95, 3.35, 4.55][i]
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(x0 - 0.1, y - 0.035, cz), Vector3(x - 0.3, y - 0.035, cz), Vector3(x, y - 0.10, cz - 0.05), Vector3(x + 0.02, 1.9, 1.42), Vector3(x, 1.5, 1.32), Vector3(x, 1.42, 1.17)]), RadioArt.even(0.014, 31), 10)
	RadioArt.put(self, kit, 160.0)


# ---------------------------------------------------------------- up the tower

func _mast() -> void:
	if site.kind != "water":
		super()
		return
	_steel = 35.0
	_tower = _node(self, "tower", foot)
	_climbing(Vector3(0, 1.75, -2.72))
	(uses.ladder as Usable).label = "Door to the ladder inside the tower"
	(uses.ladder as Usable).reach = 3.4
	# Up the trunk, then under the tank to its rim.
	var kit := {}
	for i in 3:
		var a := 0.30 + i * 0.05
		var d := Vector3(cos(a), 0, sin(a))
		Hardware.tube(kit, "cable", [d * 1.9 + Vector3(0, 2.58, 0), d * 1.95 + Vector3(0, 3.2, 0), d * 1.79 + Vector3(0, 4.5, 0), d * 1.50 + Vector3(0, 8, 0), d * 1.40 + Vector3(0, 25, 0), d * 4.05 + Vector3(0, 27, 0), d * 5.75 + Vector3(0, 29, 0), d * 6.6 + Vector3(0, 31, 0), d * 6.62 + Vector3(0, 33, 0), d * 6.0 + Vector3(0, 34.7, 0), d * 5.66 + Vector3(0, 35.4, 0)], RadioArt.even(0.016, 11), 8)
	# Round the rail to each sector.
	for y: float in [35.30, 35.34]:
		var pts: Array = []
		for i in 49:
			pts.append(Vector3(cos(i * TAU / 48.0) * 5.66, y, sin(i * TAU / 48.0) * 5.66))
		Hardware.tube(kit, "cable", pts, RadioArt.even(0.014, 49), 6)
	RadioArt.put(_tower, kit, 900.0)
	_sectors(36.25, 5.78)


func _antennas(_side: Callable, h: float) -> void:
	_sectors(h - 1.2, 1.5)


## The three sectors, round a point `y` up, their antennas `r` from the middle.
func _sectors(y: float, r: float) -> void:
	for i in 3:
		var k: String = LETTERS[i]
		var a := deg_to_rad(float(site.rec.sectors[k].plan))
		var dir := Vector3(sin(a), 0, -cos(a)).rotated(Vector3.UP, -site.turn)
		var n := _node(_tower, "sec_" + k, dir * r + Vector3(0, y, 0))
		n.basis = Basis.looking_at(dir, Vector3.UP)
		var kit := {}
		if r < 3.0:
			for q: float in [-1.22, 0.55]:
				Hardware.tube(kit, "galv", [Vector3(-1.15, q, 0.16), Vector3(1.45, q, 0.16)], [0.030, 0.030], 10)
				Hardware.tube(kit, "galv", [Vector3(0, q, 0.16), Vector3(0, q, r - 0.05)], [0.042, 0.042], 10)
				Hardware.tube(kit, "galv", [Vector3(0.75, q, 0.16), Vector3(0.05, q, 0.95)], [0.022, 0.022], 8)
			# Something to stand on.
			Hardware.box(kit, "galv", _at(-0.1, -1.42, 0.62), Vector3(1.05, 0.012, 0.34))
			for x: float in [-1.0, 0.8]:
				Hardware.tube(kit, "galv", [Vector3(x, -1.42, 0.3), Vector3(x, -1.22, 0.16)], [0.014, 0.014], 6)
			Hardware.tube(kit, "galv", [Vector3(0, -1.42, 0.3), Vector3(0, -1.42, r)], [0.030, 0.030], 8)
		for x: float in [0.25, 1.2]:
			Hardware.tube(kit, "galv", [Vector3(x, -1.30, 0.09), Vector3(x, 1.18, 0.09)], [0.030, 0.030], 12)
			for q: float in [-1.22 if r < 3.0 else -0.60, 0.55]:
				Hardware.box(kit, "galv", _at(x, q, 0.13), Vector3(0.055, 0.045, 0.030))
		# The older antenna beside the one that is worked on, for the low bands.
		RadioArt.slab(kit, "white", _at(1.2, 0.05, -0.16), Vector3(0.14, 1.05, 0.055), 0.03, 0.012)
		for q: float in [-0.7, 0.8]:
			Hardware.box(kit, "galv", _at(1.2, q, -0.04), Vector3(0.03, 0.025, 0.10))
		# The head's supply and fibre, up from the middle.
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(0.02, -1.2, minf(r - 0.35, 1.0)), Vector3(0.05, -1.1, 0.7), Vector3(0.12, -0.85, 0.42), Vector3(0.18, -0.74, 0.32), Vector3(0.18, -0.62, 0.30)]), RadioArt.even(0.012, 25), 8)
		RadioArt.put(n, kit, 2200.0)
		_antenna(n, k)
		stops["sector_" + k] = foot + n.position
		eyes[k] = foot + n.transform * Vector3(-0.78, 0.18, 0.62)


func _antenna(n: Node3D, k: String) -> void:
	var up := k.to_upper()
	var rec: Dictionary = site.rec.sectors[k]
	# The antenna swings and tips about its pipe.
	var a := _node(n, "ant_" + k, Vector3(0.25, 0.1, 0.09))
	var kit := {}
	RadioArt.slab(kit, "white", _at(0, 0, -0.27), Vector3(0.205, 0.95, 0.065), 0.045, 0.016)
	for q: float in [-0.68, 0.68]:
		Hardware.box(kit, "galv", _at(0, q, -0.12), Vector3(0.035, 0.030, 0.10))
		Hardware.box(kit, "galv", _at(0, q, 0.0), Vector3(0.060, 0.045, 0.035))
	for x: float in [-0.12, -0.04, 0.04, 0.12]:
		Hardware.tube(kit, "brass", [Vector3(x, -0.95, -0.26), Vector3(x, -0.985, -0.26)], [0.013, 0.012], 12)
	RadioArt.put(a, kit, 2200.0)
	var l := _text(a, "ARDENCOTE  5G-64", 0.022, Color(0.35, 0.36, 0.38), Vector3(0, -0.4, -0.19), 0.0, 8.0)
	l.rotation.y = 0.0
	# The radio head hangs behind it: fins, a sun shield, a lamp.
	var h := _node(n, "head_" + k, Vector3(0.25, -0.36, 0.29))
	kit = {}
	RadioArt.slab(kit, "putty", _at(0, 0, 0), Vector3(0.165, 0.25, 0.065), 0.02, 0.008)
	for i in 11:
		Hardware.box(kit, "bare", _at(-0.14 + i * 0.028, 0, 0.082), Vector3(0.0025, 0.22, 0.022))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "galv", _at(0, s * 0.17, -0.10), Vector3(0.05, 0.03, 0.06))
	for x: float in [-0.10, -0.03, 0.04, 0.11]:
		Hardware.tube(kit, "brass", [Vector3(x, -0.25, 0), Vector3(x, -0.285, 0)], [0.013, 0.012], 12)
	Hardware.box(kit, "rack", _at(-0.166, 0.12, 0), Vector3(0.002, 0.05, 0.04))
	RadioArt.put(h, kit, 500.0)
	_lamp(h, "head_" + k, Vector3(-0.170, 0.14, 0), 0.008)
	_use(h, "radio_" + k, Vector3.ZERO, Vector3(0.36, 0.52, 0.24), func() -> String: return "Radio head, sector %s%s" % [up, "" if rec_of(k).radio else ": red lamp"], "Hang a new one", "replace", "", "", "radio_" + k)
	# Jumpers from head to antenna; the first is the one that goes wrong.
	kit = {}
	for i in 4:
		var x0 := 0.15 + i * 0.07
		var x1 := 0.13 + i * 0.08
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(x0, -0.64, 0.29), Vector3(x0, -0.80, 0.29), Vector3((x0 + x1) / 2.0, -1.02, 0.10), Vector3(x1, -1.02, -0.12), Vector3(x1, -0.88, -0.17)]), RadioArt.even(0.0085, 25), 8)
	RadioArt.put(n, kit, 60.0)
	var wet := _node(n, "wet_" + k)
	kit = {}
	Hardware.tube(kit, "pcb", [Vector3(0.15, -0.66, 0.29), Vector3(0.15, -0.71, 0.29)], [0.0145, 0.014], 10)
	Hardware.box(kit, "rubber", Transform3D(Basis(Vector3.BACK, 0.4), Vector3(0.135, -0.76, 0.29)), Vector3(0.004, 0.07, 0.012))
	RadioArt.put(wet, kit, 30.0)
	_use(n, "jumper_" + k, Vector3(0.18, -0.79, 0.26), Vector3(0.24, 0.24, 0.16), func() -> String: return "Jumper, sector %s%s" % [up, ": its wrap has split" if rec_of(k).state == "wet" else ""], "Put on a new jumper and wrap it", "replace", "", "", "vswr_" + k)
	# The connector under the antenna that makes the noise.
	var nut := _node(n, "nut_" + k, Vector3(0.13, -0.905, -0.17))
	kit = {}
	for i in 1:
		Hardware.tube(kit, "silver", [Vector3(0, -0.018, 0), Vector3(0, 0.018, 0)], [0.019, 0.019], 6)
	RadioArt.put(nut, kit, 40.0)
	var rust := _node(n, "rust_" + k, Vector3(0.13, -0.905, -0.17))
	kit = {}
	Hardware.tube(kit, "rust", [Vector3(0, -0.034, 0), Vector3(0, -0.018, 0), Vector3(0, 0.016, 0), Vector3(0, 0.03, 0)], [0.013, 0.0205, 0.0200, 0.015], 12)
	RadioArt.put(rust, kit, 40.0)
	_use(n, "conn_" + k, Vector3(0.14, -0.92, -0.17), Vector3(0.20, 0.16, 0.16), func() -> String: return "Connector, sector %s%s" % [up, ": green and rusty" if not rec_of(k).clean else "" if rec_of(k).tight else ": loose"], "Clean both faces", "clean",
		func() -> String: return "Back off the nut" if rec_of(k).tight else "Torque it to 8 newton meters", "torque", "pim_" + k)
	_use(n, "mount_" + k, Vector3(0.25, 0.62, 0.06), Vector3(0.24, 0.34, 0.30), func() -> String: return "Antenna mount, sector %s%s" % [up, "" if rec_of(k).bolts else ": bolts loose"], "Swing and tip it a little", "aim",
		func() -> String: return "Loosen the bolts" if rec_of(k).bolts else "Tighten the bolts", "bolts", "aim_" + k)


func rec_of(k: String) -> Dictionary:
	return site.rec.sectors[k]


## The warning that has to hang where the climb begins.
func _rf_sign() -> void:
	var u: Usable = uses.ladder
	var at: Vector3 = foot + (u.position + {"lattice": Vector3(0.75, 0, 0.45), "monopole": Vector3(0.75, 0, -0.35), "water": Vector3(1.15, 0, -1.0)}.get(site.kind, Vector3(1.0, 0, -1.65))) * Vector3(1, 0, 1)
	at.y = 0.0
	var kit := {}
	Hardware.tube(kit, "galv", [at + Vector3(0, -0.3, 0.02), at + Vector3(0, 1.75, 0.02)], [0.020, 0.020], 8)
	RadioArt.put(self, kit, 120.0)
	var n := _node(self, "rf_sign", at + Vector3(0, 1.50, -0.005))
	n.rotation.y = PI
	SignArt.plate(n, 0.34, 0.44, Color(0.93, 0.93, 0.91), Color(0.75, 0.33, 0.02))
	SignArt.text(n, "WARNING", 0.058, Color(0.75, 0.33, 0.02), Vector3(0, 0.155, 0.006))
	for i in 5:
		SignArt.text(n, ["Beyond this point", "you are in front of", "live antennas.", "Lock the sector down.", "Wear your RF monitor."][i], 0.026, Color(0.05, 0.05, 0.05), Vector3(0, 0.075 - i * 0.05, 0.006), 0.30)
	_use(self, "rf_sign", at + Vector3(0, 1.50, 0), Vector3(0.40, 0.50, 0.12), func() -> String: return "RF warning sign" if site.rec.yard.sign else "Bare post: the RF warning is gone", func() -> String: return "" if site.rec.yard.sign else "Put up a new sign", "sign")


func _climbing(at: Vector3) -> void:
	var u := _use(_tower, "ladder", at, Vector3(0.6, 1.8, 0.4), "Tower ladder", "Clip on and climb", "climb", func() -> String: return str(asked.call()) if asked.is_valid() else "", "gear")
	u.hold = 0.8


## The riser's third cable is not here.
func _parts() -> void:
	pass


# ---------------------------------------------------------------- doing things

func _do(part: String, action: String) -> String:
	var r := site.rec
	var k := part.right(1)
	match part.rstrip("0123456789"):
		"cab_r", "cab_p":
			var d: Node3D = _nodes[part]
			var to: float = float(d.get_meta("open")) if d.rotation.y == 0.0 else 0.0
			if is_inside_tree():
				create_tween().tween_property(d, "rotation:y", to, 0.45).set_trans(Tween.TRANS_SINE)
				if to != 0.0:
					d.rotation.y = signf(to) * 0.001
				else:
					d.rotation.y = 0.0
			else:
				d.rotation.y = to
			return ""
		"fan":
			r.air.fan = true
			return "Four new fans, and they all turn."
		"filter":
			r.air.filter = 0.0
			return "A clean filter. You can feel the air moving."
		"panel":
			if float(r.link.dirt) <= 0.5:
				return "It's already clean."
			r.link.dirt = 0.0
			return "Wiped, inspected, plugged in: %.1f dBm." % cell.link_level()
		"gps":
			site.renew("clock")
			return "New clock antenna. It's finding satellites."
		"breaker_a", "breaker_b", "breaker_c":
			r.sectors[k].breaker = not r.sectors[k].breaker
			return "It stays in." if r.sectors[k].breaker else "Sector %s has no power." % k.to_upper()
		"radio_a", "radio_b", "radio_c":
			r.sectors[k].radio = true
			return "New radio head. It's loading its program from below."
		"jumper_a", "jumper_b", "jumper_c":
			r.sectors[k].rl = site.good.sectors[k].rl
			r.sectors[k].state = ""
			return "New jumper, wrapped in three layers."
		"conn_a", "conn_b", "conn_c":
			if action == "torque":
				r.sectors[k].tight = not r.sectors[k].tight
				return "Click. 8 newton meters." if r.sectors[k].tight else "Loose."
			if r.sectors[k].tight:
				return "The nut is holding it together. Back that off first."
			r.sectors[k].clean = true
			return "Bright metal on both faces."
		"mount_a", "mount_b", "mount_c":
			var s: Dictionary = r.sectors[k]
			if action == "bolts":
				s.bolts = not s.bolts
				return "Tight." if s.bolts else "Loose. It moves by hand."
			if s.bolts:
				return "The bolts are holding it. Loosen them first."
			s.swing = _toward(float(s.swing), 4.0)
			s.tilt = _toward(float(s.tilt), 0.7)
			return read("aim_" + k)
		"rf_sign":
			r.yard.sign = true
			return "New sign, right where nobody can miss it."
		"ladder":
			if action == "gear":
				return ""
	return super(part, action)


func restore() -> void:
	site.rec = site.good.duplicate(true)
	for k: String in ["cab_r", "cab_p", "gate_l", "gate_r"]:
		if _nodes.has(k):
			_nodes[k].rotation.y = 0.0
	refresh()


func shut() -> bool:
	return ["cab_r", "cab_p", "gate_l"].all(func(k: String) -> bool: return not _nodes.has(k) or _nodes[k].rotation.y == 0.0)


func open(k: String) -> bool:
	return not _nodes.has(k) or _nodes[k].rotation.y != 0.0


func read(probe: String) -> String:
	var r := site.rec
	var k := probe.right(1)
	if probe.begins_with("block"):
		return "%.1f V" % float(r.power.strings[probe[5]].volts[int(probe[6]) - 1])
	if probe.begins_with("breaker"):
		return "%.1f V in, %.1f V out" % [r.power.dc, float(r.power.dc) if r.sectors[k].breaker else 0.0]
	if probe.begins_with("vswr"):
		var v := cell.vswr(k)
		return "VSWR %.1f%s" % [v, "" if v < 1.6 else ". Problem 0.2 m from the radio"]
	if probe.begins_with("pim"):
		return "PIM %.0f dBm. Limit %.0f" % [cell.pim(k), CellSite.PIM_LIMIT]
	if probe.begins_with("aim"):
		var s: Dictionary = r.sectors[k]
		return "%.0f° and %.1f° down. Plan: %d° and %d°" % [wrapf(float(s.plan) + float(s.swing), 0.0, 360.0), float(s.plan_tilt) + float(s.tilt), s.plan, s.plan_tilt]
	if probe.begins_with("radio"):
		var s: Dictionary = r.sectors[k]
		return "No supply" if not s.breaker else "%.1f V, does not answer" % r.power.dc if not s.radio else "%.1f V, %s" % [r.power.dc, "locked, 0 W" if s.locked else "80 W out"]
	match probe:
		"dc": return "%.1f V" % r.power.dc
		"gen_battery": return "%.1f V" % r.generator.battery
		"generator": return "240 V" if r.generator.running else "0 V"
		"gps": return "%.0f mA, %d satellites" % [r.clock.ma, r.clock.sats]
		"fan": return "%.0f °F inside, %s" % [r.air.temp * 1.8 + 32.0, "no air moves" if not r.air.fan else "hardly any air" if float(r.air.filter) > 0.85 else "air moves well"]
		"light":
			return "%.1f dBm%s" % [cell.link_level(), ". No light at all" if float(r.link.break_m) > 0.0 else ". Dirt on the glass" if float(r.link.dirt) > 0.5 else ". Glass clean"]
		"fibre": return "%.1f dBm%s" % [cell.link_level(), "" if float(r.link.break_m) <= 0.0 else ". The glass ends at %.0f m" % r.link.break_m]
	return ""


# ---------------------------------------------------------------- what is seen

func _process(delta: float) -> void:
	_t += delta
	_blink += delta
	if _spin and cell.rec.air.fan and site.powered():
		for b: Node3D in _nodes.blades:
			b.rotation.z += delta * 40.0
	if _t < 0.25:
		return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var d := cam.global_position.distance_to(to_global(Vector3(3.9, 1.0, 0.75)))
	_spin = d < 8.0 and _nodes.cab_r.rotation.y != 0.0
	var near := d < 40.0 or absf(cam.global_position.y - site.pos.y) > 8.0 and d < 60.0
	_rest(not near)
	if near:
		refresh()


var _spin := false


func refresh() -> void:
	var r := site.rec
	var on := site.powered()
	var link := site.linked()
	_lit("gen_run", GREEN, r.generator.running)
	_lit("gen_fail", RED, r.generator.failed)
	_lit("light_in", GREEN if link else RED, on)
	for i in 6:
		_lit("bb%d" % i, GREEN, on and (link or i > 2) and (i * 3 + int(_blink * 4.0)) % 5 != 0)
	for i in 3:
		_lit("rect%d" % (i + 1), GREEN, r.power.rectifiers[str(i + 1)].ok and r.power.source != "none")
	for k: String in LETTERS:
		var s: Dictionary = r.sectors[k]
		var c := RED if not s.radio or not s.breaker else AMBER if s.locked or not link or cell.down(k) > 1.0 else GREEN
		_lit("sector_" + k, c, on)
		_lit("head_" + k, RED if not s.radio else AMBER if s.locked else GREEN, on and s.breaker)
		_nodes["toggle_" + k].rotation.x = 0.0 if s.breaker else PI
		_nodes["wet_" + k].visible = s.state == "wet"
		_nodes["rust_" + k].visible = not s.clean
		_nodes["nut_" + k].position.y = -0.905 if s.tight else -0.925
		_nodes["ant_" + k].basis = Basis(Vector3.UP, -deg_to_rad(float(s.swing))) * Basis(Vector3.RIGHT, -deg_to_rad(float(s.tilt) + float(s.plan_tilt)))
	_nodes.valve.rotation.y = 0.0 if not r.generator.valve else PI / 2.0
	_nodes.dirt.visible = float(r.air.filter) > 0.85
	_nodes.rf_sign.visible = r.yard.sign
	for s in 2:
		for b in 4:
			var low: bool = float(r.power.strings[str(s + 1)].volts[b]) < 11.0
			_nodes["block%d%d" % [s + 1, b + 1]].scale = Vector3(1.05, 1.04, 1.03) if low else Vector3.ONE
	for k: String in ["clock", "alarm"]:
		_faces[k].modulate = Color.WHITE if on else Color(0.02, 0.02, 0.02)
	_faces.clock.show_data({"sats": r.clock.sats, "delay": 0, "time": "%02d:%02d" % [int(net.hour), int(fmod(net.hour, 1.0) * 60.0)]})
	_faces.alarm.show_data({"list": cell.alarms().map(func(q: String) -> String: return CellSite.words(q))})
