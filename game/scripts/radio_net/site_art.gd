class_name SiteArt
extends Node3D
## A radio site to walk into: tower, shelter with its racks, generator, fence and gate, in code and at real
## sizes, with something to point at for every part that can be metered, opened or changed.
##
##     var art := SiteArt.build(net, "southwest")     # already standing at its place, gate to the street
##     world.add_child(art)
##
## Everything done to a part goes through `work`, which changes the site's record; what is seen follows it.
## The tower's foot is at (-2.4, 0, 1.6), the shelter's middle at (3.9, 0, 0.2), and the gate is at -Z.

## Something was done to a part, and what came of it.
signal worked(part: String, action: String, text: String)
## The player has taken hold of the ladder: the game does the climbing. `stops` has the heights to work at.
signal climb(site: SiteArt)

const FOOT := Vector3(-2.4, 0, 1.6)
const MID := Vector3(3.9, 0, 0.2)
const FLOOR := 0.15
const HALF := Vector2(1.8, 3.05)
const U := 0.04445
const LOT := 7.5
const RED := Color(1.0, 0.07, 0.03)
const GREEN := Color(0.10, 1.0, 0.25)
const AMBER := Color(1.0, 0.45, 0.03)
const BLUE := Color(0.2, 0.5, 1.0)

var net: RadioNet
var site: RadioSite
var plain := ""                     # the plain repeater that lives here
var uses := {}                      # part -> its Usable
var stops := {}                     # part -> where on the tower it is worked on
## Asked before anything is done: allow(part, action) -> "" to go on, or why not. For tools, spares and safety.
var allow := Callable()
var lights_on := true
var meter_channel := 1
var slug_back := false
var bypassed := ""

var _lamps := {}
var _faces := {}
var _nodes := {}
var _inside: Node3D
var _tower: Node3D
var _t := 0.0
var _blink := 0.0
var _steel := 42.0
var tenant := true                  # somebody else's antennas hang below ours


static func build(net_: RadioNet, id: String) -> SiteArt:
	var a := SiteArt.new()
	a.net = net_
	a.site = net_.site(id)
	a.name = "RadioSite" + id.capitalize()
	for k: String in net_.repeaters:
		if net_.repeaters[k].at == id:
			a.plain = k
	a.position = a.site.pos
	a.rotation.y = a.site.turn
	a._yard()
	a._shelter()
	a._racks()
	a._walls_inside()
	a._bridge()
	a._mast()
	a._parts()
	a.refresh()
	a._rest(true)
	return a


# ---------------------------------------------------------------- small helpers

static func _at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _flat(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(x, y, z))


func _solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	parent.add_child(b)
	return b


func _node(parent: Node3D, key: String, at := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = key.to_pascal_case()
	n.position = at
	parent.add_child(n)
	_nodes[key] = n
	return n


## Lettering that faces -Z of its parent.
func _text(parent: Node3D, t: String, h: float, c: Color, at: Vector3, max_w := 0.0, far := 9.0) -> Label3D:
	var l := SignArt.text(parent, t, h, c, at, max_w, true)
	l.visibility_range_end = far
	return l


func _lamp(parent: Node3D, key: String, at: Vector3, r := 0.0026) -> void:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 8
	m.rings = 4
	mi.mesh = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 25.0
	parent.add_child(mi)
	_lamps[key] = mi


func _lit(key: String, c: Color, on := true) -> void:
	if _lamps.has(key):
		_lamps[key].material_override = RadioArt.glow(c, 0.9) if on else RadioArt.glow(c.darkened(0.88), 0.0)


func _use(parent: Node3D, key: String, at: Vector3, size: Vector3, name_: Variant, hint: Variant = "", action := "", hint2: Variant = "", action2 := "", probe := "") -> Usable:
	var u := Usable.make(parent, at, size, name_, work.bind(key, action) if action != "" else Callable(), hint)
	if action2 != "":
		u.second = work.bind(key, action2)
		u.second_hint = hint2
	u.probe = probe
	u.part = key
	u.hold = 1.0
	u.info = {"radio": true, "of": self}
	uses[key] = u
	return u


# ---------------------------------------------------------------- the yard

## No fence and no gravel: on a roof, or on somebody else's land.
func _bare() -> bool:
	return site.kind == "roof"


## What the notice on the fence calls the site, and whose it is.
func _notice() -> Array:
	return ["RADIO SITE %d" % site.number, Maps.agency("radio", "City Radio Shop")]


func _yard() -> void:
	var roof := _bare()
	var kit := {}
	if not roof:
		# Gravel on a bed deep enough for the slope it stands on.
		Hardware.box(kit, "gravel", _at(0, -1.2, 0), Vector3(LOT + 0.5, 1.2, LOT + 0.5))
		_solid(self, Vector3(0, -1.2, 0), Vector3(LOT * 2 + 1.0, 2.4, LOT * 2 + 1.0))
		_fence()
	else:
		for x: float in [2.5, 5.3]:
			Hardware.box(kit, "galv", _at(x, 0.075, MID.z), Vector3(0.10, 0.075, 3.0))
	# The generator on its slab, with the tank it drinks from.
	var g := Vector3(3.9, 0, 6.0)
	Hardware.box(kit, "concrete", _at(g.x, 0.08, g.z), Vector3(1.35, 0.10, 0.72))
	Hardware.box(kit, "rack", _at(g.x, 0.23, g.z), Vector3(1.10, 0.05, 0.47))
	RadioArt.slab(kit, "beige", _at(g.x, 0.90, g.z), Vector3(1.10, 0.62, 0.50), 0.05, 0.02)
	RadioArt.slab(kit, "beige", _flat(g.x, 1.53, g.z), Vector3(1.12, 0.52, 0.025), 0.05, 0.01)
	for s: float in [-1.0, 1.0]:
		for i in 9:
			Hardware.box(kit, "rack", _at(g.x + 0.62, 0.55 + i * 0.075, g.z + s * 0.502), Vector3(0.30, 0.022, 0.006))
		Hardware.box(kit, "rack", _at(g.x - 0.02, 0.90, g.z + s * 0.501), Vector3(0.006, 0.52, 0.003))
	Hardware.tube(kit, "galv", [Vector3(g.x + 0.85, 1.54, g.z), Vector3(g.x + 0.85, 1.78, g.z), Vector3(g.x + 0.90, 1.86, g.z), Vector3(g.x + 1.02, 1.88, g.z)], [0.035, 0.035, 0.035, 0.035], 12)
	RadioArt.slab(kit, "unit", _at(g.x - 0.70, 1.02, g.z - 0.502), Vector3(0.22, 0.17, 0.012), 0.01, 0.004)
	RadioArt.slab(kit, "rack", _at(g.x - 0.70, 0.52, g.z - 0.502), Vector3(0.22, 0.14, 0.008), 0.01, 0.003)
	_solid(self, g + Vector3(0, 0.85, 0), Vector3(2.4, 1.7, 0.98))
	_text(self, "LUNDVARRE", 0.075, Color(0.05, 0.05, 0.06), g + Vector3(0.0, 1.38, -0.508), 0.0, 40.0)
	_text(self, "LG-25", 0.05, Color(0.05, 0.05, 0.06), g + Vector3(-0.62, 1.30, -0.508), 0.0, 25.0)
	_lamp(self, "gen_run", g + Vector3(-0.60, 1.10, -0.516), 0.006)
	_lamp(self, "gen_fail", g + Vector3(-0.66, 1.10, -0.516), 0.006)
	_use(self, "generator", g + Vector3(-0.70, 1.02, -0.52), Vector3(0.46, 0.36, 0.08), func() -> String: return "Generator: " + ("running" if site.rec.generator.running else "won't start" if site.rec.generator.failed else "standing by"),
		func() -> String: return "Stop it" if site.rec.generator.running else "Start it", "start", "", "", "generator")
	_use(self, "gen_battery", g + Vector3(-0.70, 0.52, -0.52), Vector3(0.46, 0.30, 0.08), "Starting battery", "Put in a new battery", "replace", "", "", "gen_battery")
	if not roof:
		var t := Vector3(-5.9, 0, -2.6)
		for z: float in [-0.85, 0.85]:
			Hardware.box(kit, "concrete", _at(t.x, 0.16, t.z + z), Vector3(0.42, 0.18, 0.11))
		var pts: Array = []
		var rs: Array = []
		for i in 9:
			var f := i / 8.0
			var end := minf(f, 1.0 - f)
			pts.append(t + Vector3(0, 0.82, lerpf(-1.5, 1.5, f)))
			rs.append(0.5 * sqrt(clampf(end * 7.0, 0.02, 1.0)))
		Hardware.tube(kit, "white", pts, rs, 26)
		Hardware.tube(kit, "white", [t + Vector3(0, 1.28, 0), t + Vector3(0, 1.44, 0), t + Vector3(0, 1.48, 0)], [0.15, 0.15, 0.10], 18)
		Hardware.tube(kit, "copper", [t + Vector3(0, 1.36, 0.14), t + Vector3(0.1, 1.36, 0.5), t + Vector3(0.52, 0.9, 0.7), t + Vector3(0.56, 0.05, 0.75)], [0.010, 0.010, 0.010, 0.010], 8)
		_solid(self, t + Vector3(0, 0.62, 0), Vector3(1.0, 1.24, 3.0))
		_text(self, "PROPANE", 0.14, Color(0.55, 0.03, 0.02), Vector3.ZERO, 0.0, 60.0).transform = Transform3D(Basis(Vector3.UP, PI / 2.0), t + Vector3(0.503, 0.86, 0))
		_valve(t + Vector3(0.17, 1.36, 0))
	else:
		_valve(g + Vector3(1.24, 0.45, -0.3))
	# Yard lamp on a pole by the gate.
	if not roof:
		Hardware.tube(kit, "galv", [Vector3(6.6, 0, -6.6), Vector3(6.6, 4.2, -6.6)], [0.045, 0.038], 10)
		RadioArt.slab(kit, "rack", Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.3), Vector3(6.6, 4.22, -6.45)), Vector3(0.14, 0.20, 0.03), 0.02, 0.01)
		# The fibre comes in at a small lid just inside the gate.
		Hardware.box(kit, "concrete", _at(-3.4, 0.03, -7.0), Vector3(0.32, 0.03, 0.22))
		Hardware.box(kit, "galv", _at(-3.4, 0.061, -7.0), Vector3(0.28, 0.004, 0.18))
	_use(self, "fibre", Vector3(-3.4, 0.10, -7.0) if not roof else Vector3(1.9, 0.5, -2.2), Vector3(0.6, 0.18, 0.45), "Fiber splice case", "Splice the fiber", "splice", "", "", "fibre").reach = 3.0
	RadioArt.put(self, kit)


func _valve(at: Vector3) -> void:
	var n := _node(self, "valve", at)
	var kit := {}
	Hardware.tube(kit, "brass", [Vector3(-0.03, 0, 0), Vector3(0.03, 0, 0)], [0.016, 0.016], 10)
	Hardware.tube(kit, "red", [Vector3(0.0, 0.018, -0.05), Vector3(0.0, 0.018, 0.05)], [0.008, 0.008], 8)
	Hardware.tube(kit, "brass", [Vector3.ZERO, Vector3(0, 0.022, 0)], [0.008, 0.008], 8)
	RadioArt.put(n, kit, 30.0)
	_use(self, "valve", at, Vector3(0.18, 0.16, 0.2), func() -> String: return "Fuel valve: " + ("open" if site.rec.generator.valve else "shut"), func() -> String: return "Shut it" if site.rec.generator.valve else "Open it", "turn")


func _fence() -> void:
	var kit := {}
	var barb := {}
	var h := 2.4
	var gate := 3.6
	for side in 4:
		var f := Transform3D(Basis(Vector3.UP, side * PI / 2.0), Vector3.ZERO)
		for i in 7:
			var x := lerpf(-LOT, LOT, i / 6.0)
			if side == 0 and absf(x) < gate / 2.0 - 0.1:
				continue
			Hardware.tube(kit, "galv", [f * Vector3(x, -0.1, -LOT), f * Vector3(x, h, -LOT), f * Vector3(x, h + 0.05, -LOT)], [0.032, 0.032, 0.012], 8)
			# The arm that holds the barbed wire leans out.
			Hardware.tube(kit, "galv", [f * Vector3(x, h, -LOT), f * Vector3(x, h + 0.30, -LOT - 0.26)], [0.014, 0.011], 6)
		var spans := [[-LOT, LOT]] if side else [[-LOT, -gate / 2.0], [gate / 2.0, LOT]]
		for s: Array in spans:
			Hardware.tube(kit, "galv", [f * Vector3(s[0], h, -LOT), f * Vector3(s[1], h, -LOT)], [0.021, 0.021], 8)
			Hardware.tube(kit, "galv", [f * Vector3(s[0], 0.06, -LOT), f * Vector3(s[1], 0.06, -LOT)], [0.005, 0.005], 5)
			for w in 3:
				var e := (w + 1) / 3.0
				Hardware.tube(barb, "galv", [f * Vector3(s[0], h + 0.29 * e, -LOT - 0.25 * e), f * Vector3(s[1], h + 0.29 * e, -LOT - 0.25 * e)], [0.0035, 0.0035], 4)
				var x: float = s[0]
				while x < s[1]:
					Hardware.tube(barb, "galv", [f * Vector3(x, h + 0.29 * e - 0.018, -LOT - 0.25 * e - 0.012), f * Vector3(x + 0.02, h + 0.29 * e + 0.018, -LOT - 0.25 * e + 0.012)], [0.0025, 0.0025], 3)
					x += 0.22
			_links(self, f * Transform3D(Basis.IDENTITY, Vector3((s[0] + s[1]) / 2.0, h / 2.0, -LOT)), Vector2(s[1] - s[0], h))
			var mid: Vector3 = f * Vector3((s[0] + s[1]) / 2.0, 1.35, -LOT)
			var size := f.basis * Vector3(s[1] - s[0], 2.7, 0.08)
			_solid(self, mid, size.abs())
	RadioArt.put(self, kit, 220.0)
	RadioArt.put(self, barb, 38.0)
	# Two leaves that swing in.
	for s: float in [-1.0, 1.0]:
		var g := _node(self, "gate_l" if s < 0.0 else "gate_r", Vector3(s * gate / 2.0, 0, -LOT))
		var gk := {}
		var w := gate / 2.0 - 0.03
		var pts := [Vector3(0, 0.12, 0), Vector3(-s * w, 0.12, 0), Vector3(-s * w, h - 0.02, 0), Vector3(0, h - 0.02, 0), Vector3(0, 0.12, 0)]
		for i in 4:
			Hardware.tube(gk, "galv", [pts[i], pts[i + 1]], [0.021, 0.021], 8)
		Hardware.tube(gk, "galv", [pts[0], pts[2]], [0.008, 0.008], 5)
		RadioArt.put(g, gk, 220.0)
		_links(g, _at(-s * w / 2.0, h / 2.0 + 0.05, 0), Vector2(w, h - 0.14))
		_solid(g, Vector3(-s * w / 2.0, h / 2.0, 0), Vector3(w, h, 0.06))
	_use(self, "gate", Vector3(0, 1.1, -LOT), Vector3(0.5, 0.6, 0.25), func() -> String: return "Gate" if site.rec.yard.gate else "Gate: its lock is cut", func() -> String: return "Shut it" if _nodes.gate_l.rotation.y != 0.0 else "Open it", "swing", func() -> String: return "" if site.rec.yard.gate else "Put on a new lock", "lock")
	# The notices that have to be there.
	var sign_ := Node3D.new()
	sign_.position = Vector3(-3.0, 1.55, -LOT - 0.03)
	sign_.rotation.y = PI
	add_child(sign_)
	SignArt.plate(sign_, 0.46, 0.60, Color(0.93, 0.93, 0.91), Color(0.03, 0.10, 0.35))
	SignArt.text(sign_, "NOTICE", 0.075, Color(0.03, 0.10, 0.35), Vector3(0, 0.215, 0.006))
	SignArt.text(sign_, _notice()[0], 0.048, Color(0.05, 0.05, 0.05), Vector3(0, 0.115, 0.006))
	SignArt.text(sign_, site.title.to_upper(), 0.040, Color(0.05, 0.05, 0.05), Vector3(0, 0.050, 0.006), 0.40)
	for i in 3:
		SignArt.text(sign_, ["Radio energy past this point", "may be over the public limit.", _notice()[1]][i], 0.024, Color(0.05, 0.05, 0.05), Vector3(0, -0.04 - i * 0.055, 0.006), 0.41)


func _links(parent: Node3D, at: Transform3D, size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.transform = at
	var m: StandardMaterial3D = RadioArt.mat("mesh").duplicate()
	m.uv1_scale = Vector3(size.x / 0.076, size.y / 0.076, 1)
	mi.material_override = m
	mi.visibility_range_end = 160.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


# ---------------------------------------------------------------- the shelter

func _shelter() -> void:
	var kit := {}
	var x0 := MID.x - HALF.x
	var x1 := MID.x + HALF.x
	var z0 := MID.z - HALF.y
	var z1 := MID.z + HALF.y
	var top := FLOOR + 2.85
	var dx := 3.0                   # the middle of the door
	var t := 0.06
	var ym := (FLOOR + top) / 2.0
	var hy := (top - FLOOR) / 2.0
	Hardware.box(kit, "concrete", _at(MID.x, FLOOR / 2.0 - 0.04, MID.z), Vector3(HALF.x + 0.10, FLOOR / 2.0 + 0.03, HALF.y + 0.10))
	# Walls of cast stone, white panels inside. The front has the doorway in it.
	var walls := [[x0 + t, MID.z, t, HALF.y], [x1 - t, MID.z, t, HALF.y], [MID.x, z1 - t, HALF.x - 2 * t, t]]
	var dl := dx - 0.47
	var dr := dx + 0.47
	walls.append_array([[(x0 + 2 * t + dl) / 2.0, z0 + t, (dl - x0 - 2 * t) / 2.0, t], [(dr + x1 - 2 * t) / 2.0, z0 + t, (x1 - 2 * t - dr) / 2.0, t]])
	for w: Array in walls:
		Hardware.box(kit, "stone", _at(w[0], ym, w[1]), Vector3(w[2], hy, w[3]))
		_solid(self, Vector3(w[0], ym, w[1]), Vector3(w[2] * 2, hy * 2, w[3] * 2))
	var over := (top - FLOOR - 2.13) / 2.0
	Hardware.box(kit, "stone", _at(dx, top - over, z0 + t), Vector3(0.47, over, t))
	_solid(self, Vector3(dx, top - over, z0 + t), Vector3(0.94, over * 2, t * 2))
	# Grooves in the casting, a roof that stands out a little and falls to one side.
	for y: float in [0.85, 1.6, 2.35]:
		for s: float in [-1.0, 1.0]:
			Hardware.box(kit, "concrete", _at(MID.x + s * (HALF.x + 0.001), FLOOR + y, MID.z), Vector3(0.002, 0.009, HALF.y))
	for s: float in [-1.0, 1.0]:
		for z in 3:
			Hardware.box(kit, "stone", _at(MID.x + s * (HALF.x + 0.012), ym, z0 + 0.10 + z * (HALF.y - 0.10)), Vector3(0.014, hy, 0.10))
	RadioArt.slab(kit, "concrete", Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, 0.012), Vector3(MID.x, top + 0.075, MID.z)), Vector3(HALF.x + 0.09, HALF.y + 0.09, 0.075), 0.03, 0.02)
	_solid(self, Vector3(MID.x, top + 0.075, MID.z), Vector3(HALF.x * 2 + 0.18, 0.15, HALF.y * 2 + 0.18))
	_solid(self, Vector3(MID.x, FLOOR / 2.0, MID.z), Vector3(HALF.x * 2 + 0.2, FLOOR, HALF.y * 2 + 0.2))
	Hardware.box(kit, "concrete", _at(dx, 0.04, z0 - 0.45), Vector3(0.65, 0.05, 0.38))
	# The door frame, a lamp over it and a number.
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "rack", _at(dx + s * 0.465, FLOOR + 1.06, z0 + t - 0.005), Vector3(0.022, 1.08, t + 0.015))
	Hardware.box(kit, "rack", _at(dx, FLOOR + 2.13, z0 + t - 0.005), Vector3(0.487, 0.022, t + 0.015))
	RadioArt.slab(kit, "rack", _at(dx, FLOOR + 2.42, z0 - 0.06), Vector3(0.12, 0.06, 0.06), 0.015, 0.01)
	Hardware.box(kit, "white", _at(dx, FLOOR + 2.355, z0 - 0.07), Vector3(0.10, 0.006, 0.04))
	RadioArt.put(self, kit, 900.0)
	_text(self, "SITE %d" % site.number, 0.11, Color(0.06, 0.06, 0.07), Vector3(dx + 1.35, FLOOR + 1.95, z0 - 0.004), 0.0, 60.0)
	_text(self, site.title.to_upper(), 0.065, Color(0.06, 0.06, 0.07), Vector3(dx + 1.35, FLOOR + 1.80, z0 - 0.004), 0.0, 45.0)
	_door(dx, z0 + 0.03)
	# Lining.
	_inside = Node3D.new()
	_inside.name = "Inside"
	add_child(_inside)
	var ik := {}
	var e := 2 * t + 0.012
	Hardware.box(ik, "tile", _at(MID.x, FLOOR + 0.004, MID.z), Vector3(HALF.x - 0.12, 0.004, HALF.y - 0.12))
	Hardware.box(ik, "panel", _at(MID.x, top - 0.006, MID.z), Vector3(HALF.x - 0.12, 0.006, HALF.y - 0.12))
	for s: float in [-1.0, 1.0]:
		Hardware.box(ik, "panel", _at(MID.x + s * (HALF.x - e + 0.006), ym, MID.z), Vector3(0.006, hy, HALF.y - 0.12))
		for z in 5:
			Hardware.box(ik, "inner", _at(MID.x + s * (HALF.x - e - 0.001), ym, z0 + 0.12 + (z + 0.5) * 1.164), Vector3(0.002, hy, 0.018))
	Hardware.box(ik, "panel", _at(MID.x, ym, z1 - e + 0.006), Vector3(HALF.x - 0.12, hy, 0.006))
	Hardware.box(ik, "panel", _at((x0 + e + dl) / 2.0, ym, z0 + e - 0.006), Vector3((dl - x0 - e) / 2.0, hy, 0.006))
	Hardware.box(ik, "panel", _at((dr + x1 - e) / 2.0, ym, z0 + e - 0.006), Vector3((x1 - e - dr) / 2.0, hy, 0.006))
	Hardware.box(ik, "panel", _at(dx, top - over, z0 + e - 0.006), Vector3(0.47, over, 0.006))
	RadioArt.put(_inside, ik, 60.0)
	# Two tubes in the ceiling.
	for z: float in [-1.55, 1.0]:
		var tube_ := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.14, 0.03, 1.2)
		tube_.mesh = b
		tube_.position = Vector3(3.2, top - 0.03, MID.z + z)
		tube_.visibility_range_end = 60.0
		tube_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_inside.add_child(tube_)
		_nodes["tube%d" % (1 if z < 0 else 2)] = tube_
		var o := OmniLight3D.new()
		o.position = Vector3(3.2, top - 0.55, MID.z + z)
		o.omni_range = 5.2
		o.omni_attenuation = 1.1
		o.light_color = Color(1.0, 0.98, 0.94)
		o.light_energy = 1.1
		o.shadow_enabled = true
		o.distance_fade_enabled = true
		o.distance_fade_begin = 22.0
		o.distance_fade_length = 8.0
		_inside.add_child(o)
		_nodes["light%d" % (1 if z < 0 else 2)] = o
	# Outside on the far wall: two air conditioners. Their grilles are inside.
	var ak := {}
	for i in 2:
		var x := MID.x + (i - 0.5) * 1.42
		var y := FLOOR + 1.28
		RadioArt.slab(ak, "beige", _at(x, y, z1 + 0.25), Vector3(0.55, 1.05, 0.25), 0.03, 0.012)
		for k in 11:
			Hardware.box(ak, "rack", _at(x, y - 0.88 + k * 0.055, z1 + 0.502), Vector3(0.44, 0.016, 0.004))
		for k in 5:
			Hardware.box(ak, "rack", _at(x, y + 0.42 + k * 0.055, z1 + 0.502), Vector3(0.44, 0.016, 0.004))
		RadioArt.slab(ak, "putty", _at(x, y + 0.08, z1 + 0.503), Vector3(0.46, 0.20, 0.006), 0.01, 0.003)
		Hardware.box(ak, "galv", _at(x, y + 1.075, z1 + 0.28), Vector3(0.58, 0.012, 0.30))
		_solid(self, Vector3(x, y, z1 + 0.25), Vector3(1.1, 2.1, 0.5))
		_text(self, "PELLANDRE WP-36", 0.034, Color(0.05, 0.05, 0.06), Vector3.ZERO, 0.0, 14.0).transform = _at(x, y + 0.20, z1 + 0.511)
		_use(self, "air%d" % (i + 1), Vector3(x, y + 0.08, z1 + 0.53), Vector3(0.94, 0.42, 0.10), func() -> String: return "Air conditioner %d: %s" % [i + 1, "cooling" if site.cooling(i + 1) and int(site.rec.air.lead) == i + 1 else "standing by" if site.cooling(i + 1) else "fan only, no cooling"], "Change its capacitor", "replace", "", "", "capacitor%d" % (i + 1))
	RadioArt.put(self, ak, 160.0)
	# The clock's antenna on the roof.
	var n := _node(self, "gps", Vector3(x1 - 0.25, top + 0.14, z0 + 0.4))
	var pk := {}
	Hardware.tube(pk, "galv", [Vector3.ZERO, Vector3(0, 0.95, 0)], [0.017, 0.017], 10)
	Hardware.tube(pk, "white", [Vector3(0, 0.95, 0), Vector3(0, 0.99, 0), Vector3(0, 1.03, 0), Vector3(0, 1.055, 0)], [0.05, 0.06, 0.045, 0.01], 18)
	RadioArt.put(n, pk, 120.0)
	_use(self, "gps", n.position + Vector3(0, 0.95, 0), Vector3(0.22, 0.3, 0.22), "Clock antenna", "Put in a new one", "replace", "", "", "clock_ma").reach = 4.2


func _door(x: float, z: float) -> void:
	var n := _node(self, "door", Vector3(x + 0.445, FLOOR, z))
	var kit := {}
	Hardware.box(kit, "putty", _at(-0.445, 1.055, 0), Vector3(0.440, 1.045, 0.022))
	Hardware.box(kit, "putty", _at(-0.445, 1.70, -0.0235), Vector3(0.30, 0.22, 0.002))
	for y: float in [0.3, 1.05, 1.8]:
		Hardware.tube(kit, "galv", [Vector3(0.004, y - 0.05, -0.024), Vector3(0.004, y + 0.05, -0.024)], [0.009, 0.009], 8)
	Hardware.box(kit, "galv", _at(-0.445, 0.14, -0.024), Vector3(0.42, 0.11, 0.0015))
	for s: float in [-1.0, 1.0]:
		Hardware.tube(kit, "galv", [Vector3(-0.815, 1.02, 0), Vector3(-0.815, 1.02, s * 0.06), Vector3(-0.70, 1.02, s * 0.062)], [0.011, 0.011, 0.009], 10)
	RadioArt.slab(kit, "silver", _at(-0.815, 1.13, -0.028), Vector3(0.026, 0.035, 0.008), 0.024, 0.003)
	RadioArt.put(n, kit, 200.0)
	_text(n, "AUTHORIZED PERSONS ONLY", 0.042, Color(0.55, 0.03, 0.02), Vector3(-0.445, 1.78, -0.027), 0.54, 30.0)
	_text(n, "ALARMED", 0.042, Color(0.05, 0.05, 0.06), Vector3(-0.445, 1.68, -0.027), 0.54, 30.0)
	_solid(n, Vector3(-0.445, 1.05, 0), Vector3(0.88, 2.1, 0.05))
	_use(n, "door", Vector3(-0.445, 1.05, 0), Vector3(0.86, 2.0, 0.12), func() -> String: return "Shelter door" if site.rec.door.lock else "Shelter door: the lock is broken", func() -> String: return "Shut it" if _nodes.door.rotation.y != 0.0 else "Open it", "swing", func() -> String: return "" if site.rec.door.lock else "Put on a new lock", "lock")


# ---------------------------------------------------------------- the racks

## A rack stands with its face to -X; in its own space that is -Z, and +X is to the left as you look at it.
func _rack(i: int, title: String) -> Array:
	var r := Node3D.new()
	r.name = "Rack%d" % (i + 1)
	r.position = Vector3(4.25, FLOOR + 0.008, -1.15 + i * 0.60)
	r.rotation.y = PI / 2.0
	_inside.add_child(r)
	var kit := {}
	for x: float in [-0.255, 0.255]:
		Hardware.box(kit, "rack", _at(x, 1.05, 0.0), Vector3(0.016, 1.05, 0.035))
		Hardware.box(kit, "rack", _at(x, 0.06, 0.08), Vector3(0.016, 0.06, 0.22))
	Hardware.box(kit, "rack", _at(0, 2.09, 0), Vector3(0.271, 0.022, 0.05))
	Hardware.box(kit, "rack", _at(0, 0.02, 0.0), Vector3(0.271, 0.02, 0.19))
	RadioArt.slab(kit, "unit", _at(0, 2.085, -0.053), Vector3(0.245, 0.018, 0.003), 0.004, 0.001)
	_text(r, title, 0.020, Color(0.85, 0.87, 0.9), Vector3(0, 2.085, -0.058), 0.44, 7.0)
	# Wiring down the back of each post, strapped every hand or so.
	for s: float in [-1.0, 1.0]:
		for w in 4:
			var x := s * (0.262 + 0.011 * (w % 2))
			Hardware.tube(kit, ["cable", "w_grey", "blue", "cable"][w], [Vector3(x, 2.35, 0.03 + w * 0.009), Vector3(x, 1.7, 0.052 + w * 0.009), Vector3(x + s * 0.004, 1.1, 0.050 + w * 0.009), Vector3(x, 0.25 + w * 0.1, 0.054 + w * 0.009)], [0.0052, 0.0052, 0.0052, 0.0052], 6)
		for y in 9:
			Hardware.box(kit, "rubber", _at(s * 0.267, 0.45 + y * 0.18, 0.064), Vector3(0.014, 0.005, 0.024))
	# The second one is open over its lowest shelf, where a duplexer stands: its rods are turned from both sides.
	for y: Array in ([[0.0, 0.68], [0.86, 2.1]] if i == 1 else [[0.0, 2.1]]):
		_solid(r, Vector3(0, (y[0] + y[1]) / 2.0, 0.165), Vector3(0.56, y[1] - y[0], 0.37))
	return [r, kit]


## One piece of gear `u` units tall with its top at unit `at` from the top of the rack: gives its middle.
func _gear(rk: Array, at: float, u: float, maker: String, name_: String, color := "unit", deep := 0.36) -> Vector3:
	var y := 2.03 - (at + u / 2.0) * U
	var kit: Dictionary = rk[1]
	var h := u * U / 2.0 - 0.0008
	RadioArt.slab(kit, color, _at(0, y, -0.040), Vector3(0.2413, h, 0.0035), 0.003, 0.001, 3)
	Hardware.box(kit, "rack", _at(0, y, deep / 2.0 - 0.035), Vector3(0.217, h - 0.001, deep / 2.0))
	for x: float in [-0.2325, 0.2325]:
		for s: float in ([-1.0, 1.0] if u > 1.4 else [0.0]):
			Hardware.tube(kit, "silver", [Vector3(x, y + s * (h - 0.010), -0.0435), Vector3(x, y + s * (h - 0.010), -0.0465)], [0.0042, 0.0036], 8)
	var ink := Color(0.82, 0.85, 0.88) if color in ["unit", "rack"] else Color(0.05, 0.05, 0.06)
	if maker != "":
		var l := _text(rk[0], maker, 0.0095, ink, Vector3(0.218, y + h - 0.012, -0.0445), 0.0, 5.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	if name_ != "":
		var l := _text(rk[0], name_, 0.0095, ink, Vector3(-0.218, y + h - 0.012, -0.0445), 0.0, 5.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Vector3(0, y, -0.045)


func _face(rk: Array, key: String, kind: String, mm: Vector2, at: Vector3, dots := 5.0) -> void:
	var f := RadioFace.on(rk[0], kind, mm, dots)
	_faces[key] = f
	Hardware.box(rk[1], "glass", _at(at.x, at.y, at.z + 0.0005), Vector3(mm.x * 0.0005 + 0.004, mm.y * 0.0005 + 0.004, 0.002))
	f.piece(rk[0], Rect2(Vector2.ZERO, mm), at + Vector3(0, 0, -0.0022), true, 0.9).visibility_range_end = 14.0


func _racks() -> void:
	# ------------------------------------------------ 1: the way out, and the power
	var r := _rack(0, "LINK AND POWER")
	var p := _gear(r, 0, 1, "KESTRANE", "FIBER SWITCH")
	for i in 12:
		Hardware.box(r[1], "hole", _at(0.10 - i * 0.020, p.y - 0.002, -0.0442), Vector3(0.0075, 0.006, 0.0008))
		_lamp(r[0], "port%d" % i, Vector3(0.10 - i * 0.020, p.y + 0.009, -0.0445), 0.0014)
	p = _gear(r, 1.2, 2, "KESTRANE", "K11 LINK", "putty")
	_lamp(r[0], "link", p + Vector3(0.10, -0.004, 0))
	_lamp(r[0], "traffic", p + Vector3(0.07, -0.004, 0))
	_text(r[0], "LINK      DATA", 0.0075, Color(0.05, 0.05, 0.06), p + Vector3(0.084, -0.018, -0.0006), 0.0, 4.0)
	_use(r[0], "link", p, Vector3(0.46, 0.08, 0.05), func() -> String: return "Link: %.0f dBm" % site.link_level() if site.powered() else "Link: no power", "", "", "", "", "link")
	p = _gear(r, 3.4, 1, "", "ROUTER")
	for i in 5:
		_lamp(r[0], "route%d" % i, p + Vector3(0.18 - i * 0.012, 0, 0), 0.0015)
	p = _gear(r, 5, 3, "OSTERVEIL", "SENTRY 32")
	_face(r, "alarm", "alarm", Vector2(150, 26), p + Vector3(0.10, 0.012, -0.0015))
	for i in 32:
		_lamp(r[0], "point%d" % i, p + Vector3(-0.015 - (i % 16) * 0.0125, 0.010 - (i / 16) * 0.016, 0), 0.0019)
	_text(r[0], "POINTS 1 - 32", 0.0075, Color(0.8, 0.83, 0.86), p + Vector3(-0.105, 0.028, -0.0006), 0.0, 4.0)
	_use(r[0], "alarm", p, Vector3(0.46, 0.13, 0.05), func() -> String:
		var a := site.alarms()
		return "Alarm unit: all clear" if a.is_empty() else "Alarm unit: " + ", ".join(a.map(func(k: String) -> String: return RadioSite.POINTS[k][0].capitalize())))
	# A patch panel, and blanks where nothing is fitted yet.
	p = _gear(r, 9, 2, "", "PATCH", "rack")
	for i in 24:
		var q := Vector3(0.19 - (i % 12) * 0.034, p.y + 0.006 - (i / 12) * 0.026, -0.044)
		Hardware.box(r[1], "hole", _at(q.x, q.y, -0.0442), Vector3(0.0068, 0.0055, 0.0006))
		if i % 5 < 3:
			Hardware.tube(r[1], ["blue", "yellow", "w_grey"][i % 3], RadioArt.bend([q, q + Vector3(0, -0.004, -0.030), q + Vector3(0.006, -0.040, -0.036), q + Vector3(0.05, -0.085, -0.020), q + Vector3(0.06, -0.12, 0.02)]), RadioArt.even(0.0028, 25), 6)
	for i in 2:
		_gear(r, 13.4 + i * 4, 3.9, "", "", "rack", 0.02)
	# The rectifier shelf low down, with its three modules, and the breakers over it.
	p = _gear(r, 22, 2, "STAVRENN", "48 V BREAKERS", "putty")
	for i in 10:
		RadioArt.slab(r[1], "rack", _at(0.15 - i * 0.033, p.y - 0.008, -0.050), Vector3(0.010, 0.020, 0.008), 0.002, 0.001, 2)
		Hardware.box(r[1], "white", _at(0.15 - i * 0.033, p.y - 0.001, -0.060), Vector3(0.004, 0.006, 0.004))
	_use(r[0], "breaker", p, Vector3(0.46, 0.09, 0.05), func() -> String: return "Site breaker: " + ("on" if site.rec.power.breaker else "off"), func() -> String: return "Turn the site off" if site.rec.power.breaker else "Turn it on", "turn", "", "", "dc").hold = 1.2
	p = _gear(r, 24.2, 3, "", "", "rack")
	for i in 3:
		var n := _node(r[0], "rect%d" % (i + 1), Vector3(0.150 - i * 0.150, p.y, -0.045))
		var k := {}
		RadioArt.slab(k, "putty", _at(0, 0, -0.006), Vector3(0.072, 0.060, 0.008), 0.004, 0.002)
		for q in 5:
			Hardware.box(k, "hole", _at(0, 0.030 - q * 0.011, -0.0145), Vector3(0.055, 0.0028, 0.0008))
		Hardware.tube(k, "silver", [Vector3(-0.050, -0.042, -0.012), Vector3(-0.050, -0.042, -0.030), Vector3(0.050, -0.042, -0.030), Vector3(0.050, -0.042, -0.012)], [0.004, 0.004, 0.004, 0.004], 8)
		RadioArt.put(n, k, 20.0)
		_lamp(n, "rect%d" % (i + 1), Vector3(0.056, 0.048, -0.0155), 0.0035)
		_text(n, "DC48", 0.009, Color(0.05, 0.05, 0.06), Vector3(-0.04, 0.046, -0.0155), 0.0, 4.0)
		_use(n, "rect%d" % (i + 1), Vector3(0, 0, -0.012), Vector3(0.144, 0.125, 0.06), func() -> String: return "Rectifier %d%s" % [i + 1, "" if site.rec.power.rectifiers[str(i + 1)].ok else ": dark"], "Pull it and push in a new one", "replace", "", "", "dc")
	RadioArt.put(r[0], r[1], 35.0)
	# ------------------------------------------------ 2: clock, controller, and the plain repeater
	r = _rack(1, "CLOCK AND CONTROL")
	p = _gear(r, 0, 2, "OSTERVEIL", "LODEHAND G8")
	_face(r, "clock", "clock", Vector2(150, 24), p + Vector3(0.02, -0.006, -0.0015))
	_lamp(r[0], "lock", p + Vector3(-0.12, 0.0, 0), 0.003)
	_lamp(r[0], "pps", p + Vector3(-0.15, 0.0, 0), 0.003)
	_text(r[0], "LOCK  1PPS", 0.0075, Color(0.8, 0.83, 0.86), p + Vector3(-0.135, -0.014, -0.0006), 0.0, 4.0)
	_use(r[0], "clock", p, Vector3(0.46, 0.085, 0.05), func() -> String: return "Clock: %s, %d satellites" % ["LOCK" if int(site.rec.clock.sats) > 3 else "HOLDOVER", int(site.rec.clock.sats)], "Set the launch delay to zero", "set", "", "", "delay")
	p = _gear(r, 2.6, 4, "TARNBROOK", "MOOTHALL P2")
	_face(r, "control", "control", Vector2(130, 26), p + Vector3(0.09, 0.010, -0.0015))
	for i in 4:
		RadioArt.slab(r[1], "rack", _at(-0.045 - i * 0.045, p.y - 0.004, -0.046), Vector3(0.019, 0.062, 0.003), 0.002, 0.001, 2)
		_lamp(r[0], "card%d" % i, p + Vector3(-0.045 - i * 0.045, 0.045, -0.005), 0.0022)
	_use(r[0], "controller", p, Vector3(0.46, 0.17, 0.05), func() -> String: return "Site controller: " + ({"wide": "wide area", "site": "site trunking", "failsoft": "not running", "off": "no power"}[net.mode_of(site)] as String), "Reset it", "reset")
	_gear(r, 7, 4, "", "", "rack", 0.02)
	if plain != "":
		p = _gear(r, 12, 4, "QUILLMERE", "QR-38", "beige")
		_text(r[0], String(net.repeaters[plain].name).to_upper(), 0.013, Color(0.05, 0.05, 0.06), p + Vector3(0.12, 0.012, -0.0006), 0.0, 5.0)
		_text(r[0], "%.4f MHz   %s" % [net.repeaters[plain].out, net.repeaters[plain].code], 0.010, Color(0.05, 0.05, 0.06), p + Vector3(0.12, -0.010, -0.0006), 0.0, 5.0)
		_lamp(r[0], "plain_on", p + Vector3(-0.06, 0.0, 0), 0.003)
		_lamp(r[0], "plain_rx", p + Vector3(-0.09, 0.0, 0), 0.003)
		_lamp(r[0], "plain_tx", p + Vector3(-0.12, 0.0, 0), 0.003)
		Hardware.tube(r[1], "rubber", [Vector3(-0.18, p.y - 0.01, -0.043), Vector3(-0.18, p.y - 0.01, -0.062)], [0.014, 0.012], 16)
		_use(r[0], "repeater", p, Vector3(0.46, 0.17, 0.05), func() -> String: return "%s repeater" % net.repeaters[plain].name, func() -> String: return "Turn it off" if net.repeaters[plain].on else "Turn it on", "turn", "Change its amplifier", "replace", "repeater")
		# Its duplexer: six silver cans that let one antenna send and hear at once.
		p = Vector3(0, 0.72, 0.0)
		Hardware.box(r[1], "rack", _at(0, 0.425, 0.06), Vector3(0.24, 0.012, 0.15))
		for i in 6:
			var x := 0.158 - (i % 3) * 0.158
			var z := -0.012 + (i / 3) * 0.150
			RadioArt.slab(r[1], "silver", _flat(x, 0.70 - 0.13, z), Vector3(0.063, 0.063, 0.135), 0.008, 0.003, 3)
			var n := _node(r[0], "notch%d" % (i + 1), Vector3(x, 0.705, z))
			var k := {}
			Hardware.tube(k, "brass", [Vector3.ZERO, Vector3(0, 0.085, 0)], [0.0035, 0.0035], 8)
			Hardware.tube(k, "brass", [Vector3(0, 0.004, 0), Vector3(0, 0.013, 0)], [0.011, 0.011], 6)
			RadioArt.put(n, k, 12.0)
			_use(n, "notch%d" % (i + 1), Vector3(0, 0.045, 0), Vector3(0.09, 0.09, 0.07), func() -> String: return "Duplexer rod %d%s" % [i + 1, "" if net.repeaters[plain].nuts[i] else ": the nut is loose"], "Turn the rod", "turn", func() -> String: return "Loosen the nut" if net.repeaters[plain].nuts[i] else "Tighten the nut", "nut", "duplexer")
		for i in 2:
			Hardware.tube(r[1], "cable", RadioArt.bend([Vector3(0.158, 0.66 - i * 0.06, -0.078), Vector3(0.12, 0.65 - i * 0.06, -0.105), Vector3(0.04, 0.65 - i * 0.06, -0.105), Vector3(0.0, 0.66 - i * 0.06, -0.078), Vector3(-0.04, 0.65 - i * 0.06, -0.105), Vector3(-0.12, 0.65 - i * 0.06, -0.105), Vector3(-0.158, 0.66 - i * 0.06, -0.078)]), RadioArt.even(0.0055, 37), 7)
		_text(r[0], "QUILLMERE QD-6", 0.012, Color(0.05, 0.05, 0.06), Vector3(0, 0.50, -0.0765), 0.0, 5.0)
	RadioArt.put(r[0], r[1], 35.0)
	# ------------------------------------------------ 3 and 4: six base stations
	for k in 2:
		r = _rack(2 + k, "BASE STATIONS %d - %d" % [k * 3 + 1, k * 3 + 3])
		for i in 3:
			_station(r, k * 3 + i + 1, 0.6 + i * 9.4)
		RadioArt.put(r[0], r[1], 35.0)
	_antenna_rack()


func _station(r: Array, c: int, at: float) -> void:
	var p := _gear(r, at, 4, "TARNBROOK", "BR-60")
	# A fan behind a grille on each side of the lamps, handles, and the big cooler above.
	for x: float in [0.155, -0.155]:
		for i in 9:
			var w := sqrt(maxf(0.0, 0.052 * 0.052 - pow((i - 4) * 0.012, 2.0)))
			RadioArt.slab(r[1], "hole", _at(p.x + x, p.y - 0.008 + (i - 4) * 0.012, -0.0438), Vector3(w, 0.0034, 0.0006), 0.002, 0.0002, 2)
		Hardware.tube(r[1], "silver", [Vector3(x * 1.40, p.y + 0.045, -0.044), Vector3(x * 1.40, p.y + 0.040, -0.072), Vector3(x * 1.40, p.y - 0.040, -0.072), Vector3(x * 1.40, p.y - 0.045, -0.044)], [0.004, 0.004, 0.004, 0.004], 8)
	for i in 5:
		_lamp(r[0], "st%d_%d" % [c, i], p + Vector3(0.056 - i * 0.028, 0.020, 0), 0.0030)
		_text(r[0], ["PWR", "ONLINE", "CTRL", "RX", "TX"][i], 0.0068, Color(0.82, 0.85, 0.88), p + Vector3(0.056 - i * 0.028, 0.008, -0.0006), 0.026, 3.5)
	_text(r[0], "CH %d" % c, 0.017, Color(0.95, 0.96, 0.97), p + Vector3(0.0, -0.016, -0.0006), 0.0, 6.0)
	_text(r[0], "%.4f" % RadioNet.FREQ[c - 1], 0.010, Color(0.82, 0.85, 0.88), p + Vector3(0.0, -0.040, -0.0006), 0.0, 5.0)
	var y := 2.03 - (at + 4.1) * U
	RadioArt.slab(r[1], "unit", _at(0, y - 0.075, -0.034), Vector3(0.2413, 0.070, 0.003), 0.003, 0.001, 3)
	for i in 22:
		Hardware.box(r[1], "rack", _at(0.21 - i * 0.02, y - 0.075, -0.046), Vector3(0.0022, 0.062, 0.012))
	_use(r[0], "station%d" % c, p + Vector3(0, -0.03, 0), Vector3(0.46, 0.24, 0.06), func() -> String:
		var s: Dictionary = site.rec.stations[str(c)]
		return "Base station %d: %s" % [c, "locked out" if site.locked.has(c) else "no settings" if not s.settings else "%.0f W" % site.station_watts(c)],
		func() -> String: return "Load its settings" if not site.rec.stations[str(c)].settings else "Bring the channel back" if site.locked.has(c) else "Take the channel out", "lock", "Change the drawer", "replace", "station%d" % c)


## The last rack: splitter, combiner with its cans, and the wattmeter.
func _antenna_rack() -> void:
	var r := _rack(4, "ANTENNA GEAR")
	var p := _gear(r, 0, 1, "QUILLMERE", "RECEIVE SPLITTER")
	for i in 8:
		Hardware.tube(r[1], "brass", [Vector3(0.10 - i * 0.026, p.y - 0.003, -0.043), Vector3(0.10 - i * 0.026, p.y - 0.003, -0.054)], [0.0055, 0.0045], 8)
	_use(r[0], "splitter", p, Vector3(0.46, 0.05, 0.05), "Receive splitter", "", "", "", "", "sensitivity")
	p = _gear(r, 1.4, 6, "HALVENPORT", "TRUEWATT 71", "putty")
	_face(r, "needle", "needle", Vector2(150, 96), p + Vector3(0.095, -0.008, -0.0015), 4.0)
	RadioArt.slab(r[1], "rack", _at(-0.085, p.y - 0.006, -0.050), Vector3(0.050, 0.050, 0.006), 0.049, 0.002)
	var n := _node(r[0], "slug", Vector3(-0.085, p.y - 0.006, -0.056))
	var k := {}
	Hardware.tube(k, "silver", [Vector3(0, 0, 0), Vector3(0, 0, -0.020)], [0.026, 0.024], 22)
	Hardware.box(k, "red", _at(0, 0.008, -0.0205), Vector3(0.0025, 0.012, 0.001))
	RadioArt.put(n, k, 12.0)
	n = _node(r[0], "dial", Vector3(-0.180, p.y - 0.006, -0.045))
	k = {}
	Hardware.tube(k, "rubber", [Vector3(0, 0, 0), Vector3(0, 0, -0.018)], [0.018, 0.015], 18)
	Hardware.box(k, "white", _at(0, 0.008, -0.0183), Vector3(0.001, 0.007, 0.0005))
	RadioArt.put(n, k, 12.0)
	for i in 6:
		var a := deg_to_rad(-75.0 + i * 30.0)
		_text(r[0], str(i + 1), 0.0085, Color(0.05, 0.05, 0.06), Vector3(-0.180 + sin(-a) * 0.027, p.y - 0.006 + cos(a) * 0.027, -0.0447), 0.0, 4.0)
	_use(r[0], "meter", p, Vector3(0.46, 0.26, 0.06), func() -> String:
		var m := site.meter(meter_channel)
		return "Channel %d: %.1f W %s" % [meter_channel, m.y if slug_back else m.x, "coming back" if slug_back else "going up"], "Next channel", "dial", "Turn the slug around", "slug", "watts")
	# Six tall cans, two deep. Each passes one channel and stops the rest.
	Hardware.box(r[1], "rack", _at(0, 0.60, 0.09), Vector3(0.265, 0.014, 0.25))
	for i in 6:
		var x := 0.172 - (i % 3) * 0.172
		var z := -0.010 + (i / 3) * 0.185
		var base := 0.615 + (i / 3) * 0.0
		Hardware.tube(r[1], "silver", [Vector3(x, base, z), Vector3(x, base + 0.60, z), Vector3(x, base + 0.606, z)], [0.082, 0.082, 0.076], 28)
		for y: float in [0.02, 0.585]:
			Hardware.tube(r[1], "galv", [Vector3(x, base + y - 0.010, z), Vector3(x, base + y + 0.010, z)], [0.0845, 0.0845], 28)
		n = _node(r[0], "can%d" % (i + 1), Vector3(x, base + 0.606, z))
		k = {}
		Hardware.tube(k, "brass", [Vector3.ZERO, Vector3(0, 0.14, 0)], [0.005, 0.005], 8)
		Hardware.tube(k, "brass", [Vector3(0, 0.14, 0), Vector3(0, 0.152, 0)], [0.013, 0.013], 14)
		var nut := _node(n, "nut%d" % (i + 1))
		var nk := {}
		Hardware.tube(nk, "brass", [Vector3(0, 0.003, 0), Vector3(0, 0.014, 0)], [0.016, 0.016], 6)
		RadioArt.put(nut, nk, 12.0)
		RadioArt.put(n, k, 12.0)
		if i < 3:
			_text(r[0], "CH %d" % (i + 1), 0.016, Color(0.05, 0.05, 0.06), Vector3(x, base + 0.40, z - 0.0835), 0.0, 5.0)
		_use(n, "can%d" % (i + 1), Vector3(0, 0.08, 0), Vector3(0.14, 0.17, 0.13), func() -> String: return "Combiner can %d%s" % [i + 1, "" if site.rec.cans[str(i + 1)].nut else ": the nut is loose"], "Turn the rod", "turn", func() -> String: return "Loosen the nut" if site.rec.cans[str(i + 1)].nut else "Tighten the nut", "nut", "watts%d" % (i + 1))
	_text(r[0], "QUILLMERE QC-6", 0.014, Color(0.82, 0.85, 0.88), Vector3(0, 0.570, -0.165), 0.0, 5.0)
	RadioArt.slab(r[1], "unit", _at(0, 0.570, -0.160), Vector3(0.20, 0.018, 0.003), 0.003, 0.001)
	# Jumpers from the stations come in low at the front.
	for i in 6:
		var x := 0.172 - (i % 3) * 0.172
		Hardware.tube(r[1], "cable", [Vector3(x + (0.02 if i > 2 else -0.02), 0.64, -0.09 if i < 3 else 0.09), Vector3(x, 0.50, -0.12 + i * 0.01), Vector3(0.10 - i * 0.04, 0.34, -0.05), Vector3(0.22, 0.20 + i * 0.012, 0.05), Vector3(0.30, 0.18 + i * 0.012, 0.10)], [0.0065, 0.0065, 0.0065, 0.0065, 0.0065], 7)
	RadioArt.put(r[0], r[1], 35.0)


# ---------------------------------------------------------------- on the walls

func _walls_inside() -> void:
	var kit := {}
	var wx := MID.x - HALF.x + 0.132         # the wall with the entry plate, facing +X
	var side := Basis(Vector3.UP, -PI / 2.0)  # so that -Z of a thing looks to +X
	var ex := Vector3(wx, FLOOR + 2.30, 1.95)
	# The entry plate: ports with rubber boots, and the ground bar and arrestors under it.
	Hardware.box(kit, "galv", Transform3D(side, ex), Vector3(0.30, 0.20, 0.004))
	Hardware.box(kit, "galv", Transform3D(side, ex + Vector3(-0.128, 0, 0)), Vector3(0.32, 0.22, 0.006))
	for i in 6:
		var q := ex + Vector3(0, 0.09 - (i / 3) * 0.18, -0.18 + (i % 3) * 0.18)
		Hardware.tube(kit, "rubber", [q + Vector3(-0.150, 0, 0), q + Vector3(-0.135, 0, 0), q + Vector3(0.004, 0, 0), q + Vector3(0.022, 0, 0)], [0.036, 0.056, 0.056, 0.036], 20)
	var bar := _node(_inside, "bar", Vector3(wx + 0.035, FLOOR + 1.88, 1.95))
	var bk := {}
	Hardware.box(bk, "copper", Transform3D(side, Vector3.ZERO), Vector3(0.30, 0.050, 0.0032))
	for i in 12:
		Hardware.tube(bk, "silver", [Vector3(0.003, 0.028 - (i / 6) * 0.056, -0.25 + (i % 6) * 0.10), Vector3(0.010, 0.028 - (i / 6) * 0.056, -0.25 + (i % 6) * 0.10)], [0.007, 0.006], 6)
	RadioArt.put(bar, bk, 25.0)
	for z: float in [-0.27, 0.27]:
		Hardware.tube(kit, "ivory", [Vector3(wx, FLOOR + 1.88, 1.95 + z), Vector3(wx + 0.03, FLOOR + 1.88, 1.95 + z)], [0.016, 0.014], 12)
	Hardware.tube(kit, "w_green", [Vector3(wx + 0.045, FLOOR + 1.86, 1.72), Vector3(wx + 0.05, FLOOR + 1.5, 1.70), Vector3(wx + 0.02, FLOOR + 0.9, 1.69), Vector3(wx + 0.02, FLOOR + 0.02, 1.69)], [0.0075, 0.0075, 0.0075, 0.0075], 8)
	_use(_inside, "ground", bar.position + Vector3(0.02, 0, 0), Vector3(0.06, 0.13, 0.64), func() -> String: return "Ground bar" if site.rec.ground.bar else "The ground bar is gone", func() -> String: return "" if site.rec.ground.bar else "Bolt up a new bar", "replace", "", "", "ohms")
	for i in 3:
		var key: String = ["tx", "rx", "link"][i]
		var n := _node(_inside, "arrestor_" + key, Vector3(wx + 0.045, FLOOR + 2.06, 1.77 + i * 0.18))
		var k := {}
		RadioArt.slab(k, "silver", Transform3D(side, Vector3(0.012, 0, 0)), Vector3(0.030, 0.030, 0.020), 0.005, 0.002)
		for s: float in [-1.0, 1.0]:
			Hardware.tube(k, "brass", [Vector3(0.012, s * 0.028, 0), Vector3(0.012, s * 0.052, 0)], [0.012, 0.010], 12)
		RadioArt.put(n, k, 20.0)
		var burnt := _node(n, "burnt_" + key)
		var bb := {}
		RadioArt.slab(bb, "hole", Transform3D(side, Vector3(0.0328, 0.004, 0.004)), Vector3(0.018, 0.022, 0.0008), 0.016, 0.0003)
		RadioArt.put(burnt, bb, 12.0)
		burnt.visible = false
		if key == "link":
			continue
		var tag := _text(_inside, {"tx": "TRANSMIT", "rx": "RECEIVE"}[key], 0.014, Color(0.05, 0.05, 0.06), Vector3.ZERO, 0.0, 6.0)
		tag.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(wx + 0.003, FLOOR + 1.98, 1.86 + i * 0.18))
		_use(n, "arrestor_" + key, Vector3(0.015, 0, 0), Vector3(0.08, 0.12, 0.085), func() -> String: return "%s arrestor%s" % ["Transmit" if key == "tx" else "Receive", ": scorched" if site.rec[key].arrestor.state == "scorched" else ""], "Put in a new one", "replace", func() -> String: return "Take the bypass off" if bypassed == key else "Bypass it for a test", "bypass", "line_" + key)
	# From the plate along the ladder over the racks.
	for i in 3:
		var z := 1.77 + i * 0.18
		var off := i * 0.03
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(wx, ex.y + 0.09, z), Vector3(wx + 0.09, ex.y + 0.07, z), Vector3(wx + 0.072, FLOOR + 2.20, z), Vector3(wx + 0.058, FLOOR + 2.11, z)]), RadioArt.even(0.012, 19), 10)
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(wx + 0.058, FLOOR + 2.01, z), Vector3(wx + 0.10, FLOOR + 1.96, z), Vector3(wx + 0.20, FLOOR + 2.10, z + 0.02), Vector3(wx + 0.26 + off, FLOOR + 2.40, 1.80 + off), Vector3(3.2, FLOOR + 2.45, 1.70 + off), Vector3(4.1, FLOOR + 2.45, 1.60 + off), Vector3(4.28, FLOOR + 2.36, 1.42 + off), Vector3(4.33, FLOOR + 1.9, 1.40 + off)]), RadioArt.even(0.008, 43), 8)
	for s: float in [-0.15, 0.15]:
		Hardware.box(kit, "galv", _at(4.28 + s, FLOOR + 2.40, MID.z), Vector3(0.006, 0.020, HALF.y - 0.14))
		Hardware.box(kit, "galv", _at(3.2, FLOOR + 2.40, 1.70 + s), Vector3(1.0, 0.020, 0.006))
	for i in 19:
		Hardware.box(kit, "galv", _at(4.28, FLOOR + 2.40, -2.65 + i * 0.32), Vector3(0.15, 0.010, 0.010))
	for i in 6:
		Hardware.box(kit, "galv", _at(2.4 + i * 0.32, FLOOR + 2.40, 1.70), Vector3(0.010, 0.010, 0.15))
	for i in 9:
		Hardware.tube(kit, ["cable", "w_grey", "blue"][i % 3], [Vector3(4.18 + i * 0.024, FLOOR + 2.422, -1.4), Vector3(4.18 + i * 0.024, FLOOR + 2.424, 0.2), Vector3(4.18 + i * 0.024, FLOOR + 2.422, 1.5)], [0.007, 0.007, 0.007], 6)
	# Beside the door: panel, transfer switch, lead switch, light switch, keypad, extinguisher, log book.
	var on := func(y: float, z: float, out := 0.0) -> Vector3: return Vector3(wx + out, FLOOR + y, z)
	RadioArt.slab(kit, "putty", Transform3D(side, on.call(1.5, -1.55, 0.055)), Vector3(0.20, 0.35, 0.055), 0.008, 0.003)
	Hardware.box(kit, "rack", Transform3D(side, on.call(1.5, -1.40, 0.114)), Vector3(0.012, 0.03, 0.005))
	RadioArt.slab(kit, "putty", Transform3D(side, on.call(1.5, -0.95, 0.080)), Vector3(0.25, 0.35, 0.080), 0.008, 0.003)
	Hardware.box(kit, "rack", Transform3D(side, on.call(1.62, -0.95, 0.162)), Vector3(0.13, 0.05, 0.003))
	RadioArt.slab(kit, "putty", Transform3D(side, on.call(1.52, -0.42, 0.035)), Vector3(0.09, 0.12, 0.035), 0.006, 0.003)
	RadioArt.slab(kit, "ivory", Transform3D(side, on.call(1.22, -2.28, 0.006)), Vector3(0.036, 0.058, 0.006), 0.005, 0.002)
	RadioArt.slab(kit, "ivory", Transform3D(side, on.call(1.45, -2.05, 0.014)), Vector3(0.060, 0.080, 0.014), 0.008, 0.004)
	for i in 12:
		Hardware.box(kit, "putty", Transform3D(side, on.call(1.455 - (i / 3) * 0.020, -2.075 + (i % 3) * 0.025, 0.029)), Vector3(0.0085, 0.0070, 0.002))
	Hardware.tube(kit, "red", [on.call(0.52, -2.38, 0.09), on.call(0.90, -2.38, 0.09), on.call(0.96, -2.38, 0.09), on.call(0.99, -2.38, 0.09)], [0.062, 0.062, 0.045, 0.020], 18)
	Hardware.tube(kit, "rubber", [on.call(0.99, -2.38, 0.09), on.call(1.02, -2.33, 0.10), on.call(0.88, -2.29, 0.13), on.call(0.62, -2.30, 0.12)], [0.009, 0.009, 0.009, 0.022], 10)
	Hardware.box(kit, "blue", Transform3D(side, on.call(1.42, -0.12, 0.020)), Vector3(0.11, 0.15, 0.012))
	Hardware.box(kit, "white", Transform3D(side, on.call(1.40, -0.12, 0.034)), Vector3(0.095, 0.12, 0.002))
	for c: Array in [[-1.55, 1.85], [-0.95, 1.85], [-0.42, 1.64]]:
		Hardware.tube(kit, "conduit", [on.call(c[1], c[0], 0.03), on.call(2.84, c[0], 0.03)], [0.013, 0.013], 10)
	RadioArt.put(_inside, kit, 35.0)
	var tags := [["PANEL A", 1.80, -1.55, 0.112], ["LUNDVARRE LT-200", 1.79, -0.95, 0.162], ["LEAD UNIT", 1.60, -0.42, 0.072], ["SITE LOG", 1.47, -0.12, 0.0365]]
	for t: Array in tags:
		var l := _text(_inside, t[0], 0.022 if t[0] != "LEAD UNIT" else 0.016, Color(0.05, 0.05, 0.06), Vector3.ZERO, 0.0, 6.0)
		l.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), on.call(t[1], t[2], t[3]))
	_lamp(_inside, "utility", on.call(1.64, -1.02, 0.167), 0.006)
	_lamp(_inside, "standby", on.call(1.64, -0.88, 0.167), 0.006)
	_lamp(_inside, "armed", on.call(1.50, -2.05, 0.029), 0.004)
	var sw := _node(_inside, "lead", on.call(1.50, -0.42, 0.072))
	var sk := {}
	Hardware.tube(sk, "rubber", [Vector3.ZERO, Vector3(0.014, 0, 0)], [0.022, 0.019], 18)
	Hardware.box(sk, "white", Transform3D(side, Vector3(0.0145, 0.010, 0)), Vector3(0.0016, 0.009, 0.0006))
	RadioArt.put(sw, sk, 12.0)
	_use(_inside, "panel", on.call(1.5, -1.55, 0.09), Vector3(0.14, 0.72, 0.42), "Street power panel", "", "", "", "", "ac")
	_use(_inside, "transfer", on.call(1.5, -0.95, 0.11), Vector3(0.18, 0.72, 0.52), func() -> String: return "Transfer switch: on %s" % {"utility": "street power", "generator": "the generator", "none": "nothing"}[site.rec.power.source])
	_use(_inside, "lead", on.call(1.52, -0.42, 0.06), Vector3(0.10, 0.26, 0.20), func() -> String: return "Air conditioner %d leads. %.0f °F in here" % [int(site.rec.air.lead), float(site.rec.air.temp) * 1.8 + 32.0], "Switch the lead to the other one", "turn", "", "", "temp")
	_use(_inside, "lights", on.call(1.22, -2.28, 0.02), Vector3(0.05, 0.14, 0.10), "Lights", func() -> String: return "Turn them off" if lights_on else "Turn them on", "turn")
	_use(_inside, "keypad", on.call(1.45, -2.05, 0.03), Vector3(0.06, 0.18, 0.14), func() -> String: return "Door alarm: " + ("armed" if site.rec.door.armed else "off"), func() -> String: return "Turn it off" if site.rec.door.armed else "Arm it", "turn", func() -> String: return "" if site.rec.door.wire else "Run a new wire", "wire", "door")
	_use(_inside, "log", on.call(1.42, -0.12, 0.03), Vector3(0.06, 0.32, 0.24), "Site log")
	_use(_inside, "extinguisher", on.call(0.76, -2.36, 0.09), Vector3(0.2, 0.55, 0.22), "Fire extinguisher, carbon dioxide")
	_battery_stand()


func _battery_stand() -> void:
	var z := MID.z + HALF.y - 0.135 - 0.32
	var o := Vector3(3.15, FLOOR + 0.008, z)
	var kit := {}
	for x: float in [-0.60, 0.60]:
		for dz: float in [-0.27, 0.27]:
			Hardware.box(kit, "putty", _at(o.x + x, o.y + 0.50, o.z + dz), Vector3(0.018, 0.50, 0.018))
	for y: float in [0.10, 0.56]:
		Hardware.box(kit, "putty", _at(o.x, o.y + y, o.z), Vector3(0.62, 0.016, 0.29))
	for s in 2:
		var y := 0.116 + s * 0.46
		var n := _node(_inside, "string%d" % (s + 1), o + Vector3(0, y, 0))
		for b in 4:
			var m := _node(n, "block%d%d" % [s + 1, b + 1], Vector3(0.435 - b * 0.29, 0, 0))
			var k := {}
			RadioArt.slab(k, "charcoal", _at(0, 0.13, 0), Vector3(0.130, 0.128, 0.245), 0.010, 0.006)
			RadioArt.slab(k, "putty", _at(0, 0.13, -0.246), Vector3(0.095, 0.055, 0.002), 0.004, 0.001)
			for q: Array in [["w_red", 0.075], ["w_black", -0.075]]:
				Hardware.tube(k, "copper", [Vector3(q[1], 0.256, -0.17), Vector3(q[1], 0.275, -0.17)], [0.010, 0.010], 10)
				Hardware.tube(k, q[0], [Vector3(q[1], 0.256, -0.17), Vector3(q[1], 0.268, -0.17)], [0.018, 0.016], 12)
			RadioArt.put(m, k, 20.0)
			_text(m, "STAVRENN", 0.019, Color(0.05, 0.05, 0.06), Vector3(0, 0.150, -0.2485), 0.0, 5.0)
			_text(m, "LONGCELL 200   12 V", 0.012, Color(0.05, 0.05, 0.06), Vector3(0, 0.118, -0.2485), 0.0, 5.0)
			_use(m, "block%d%d" % [s + 1, b + 1], Vector3(0, 0.14, -0.05), Vector3(0.27, 0.27, 0.44), func() -> String: return "Battery string %d, block %d" % [s + 1, b + 1], "Change the whole string", "replace", "", "", "block%d%d" % [s + 1, b + 1])
		var k := {}
		for b in 3:
			Hardware.tube(k, "cable", [Vector3(0.36 - b * 0.29, 0.275, -0.17), Vector3(0.29 - b * 0.29, 0.292, -0.17), Vector3(0.22 - b * 0.29, 0.275, -0.17)], [0.008, 0.008, 0.008], 8)
		Hardware.tube(k, "w_red", [Vector3(0.51, 0.275, -0.17), Vector3(0.60, 0.31, -0.15), Vector3(0.64, 0.42, 0.05), Vector3(0.66, 1.0 - s * 0.4, 0.28)], [0.009, 0.009, 0.009, 0.009], 8)
		Hardware.tube(k, "cable", [Vector3(-0.51, 0.275, -0.17), Vector3(-0.60, 0.31, -0.15), Vector3(-0.64, 0.42, 0.05), Vector3(-0.66, 1.0 - s * 0.4, 0.28)], [0.009, 0.009, 0.009, 0.009], 8)
		RadioArt.put(n, k, 20.0)
	_solid(_inside, o + Vector3(0, 0.5, 0.055), Vector3(1.26, 1.0, 0.51))
	# The two grilles of the air conditioners above.
	for i in 2:
		var x := MID.x + (i - 0.5) * 1.42
		for g: Array in [[1.98, 0.13], [1.35, 0.20]]:
			var gz := MID.z + HALF.y - 0.136
			RadioArt.slab(kit, "ivory", _at(x, FLOOR + g[0], gz), Vector3(0.36, g[1], 0.008), 0.008, 0.003)
			var y: float = -g[1] + 0.03
			while y < g[1] - 0.02:
				Hardware.box(kit, "rack", _at(x, FLOOR + g[0] + y, gz - 0.0085), Vector3(0.33, 0.008, 0.001))
				y += 0.026
	RadioArt.put(_inside, kit, 30.0)


# ---------------------------------------------------------------- bridge and tower

func _bridge() -> void:
	var kit := {}
	var y := 2.62
	var x0 := FOOT.x + 1.0 if site.kind == "lattice" else FOOT.x + 0.7
	var x1 := MID.x - HALF.x
	var z := 1.95
	Hardware.box(kit, "galv", _at((x0 + x1) / 2.0, y + 0.10, z), Vector3((x1 - x0) / 2.0, 0.012, 0.30))
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "galv", _at((x0 + x1) / 2.0, y + 0.085, z + s * 0.29), Vector3((x1 - x0) / 2.0, 0.03, 0.012))
	var n := int((x1 - x0) / 1.6)
	for i in n + 1:
		var x := lerpf(x0 + 0.15, x1 - 0.25, float(i) / maxi(n, 1))
		Hardware.tube(kit, "galv", [Vector3(x, 0, z + 0.24), Vector3(x, y + 0.08, z + 0.24)], [0.044, 0.044], 12)
		Hardware.box(kit, "galv", _at(x, y - 0.06, z), Vector3(0.022, 0.018, 0.27))
		_solid(self, Vector3(x, y / 2.0, z + 0.24), Vector3(0.10, y, 0.10))
	# Three cables, hung under it, with a drip loop before the wall.
	for i in 3:
		var cz := 1.77 + i * 0.18
		Hardware.tube(kit, "cable", RadioArt.bend([Vector3(x0 - 0.1, y - 0.035, cz), Vector3(x1 - 0.62, y - 0.035, cz), Vector3(x1 - 0.42, y - 0.12, cz), Vector3(x1 - 0.27, y - 0.17, cz), Vector3(x1 - 0.13, y - 0.13, cz), Vector3(x1 - 0.02, FLOOR + 2.39, cz)]), RadioArt.even(0.014, 31), 10)
		# A ground strap on each before it goes in.
		Hardware.tube(kit, "copper", [Vector3(x1 - 0.80, y - 0.035, cz), Vector3(x1 - 0.72, y - 0.035, cz)], [0.0175, 0.0175], 12)
	RadioArt.put(self, kit, 120.0)
	_use(self, "coax", Vector3(x1 - 0.8, y - 0.05, 1.77), Vector3(0.7, 0.16, 0.16), "Transmit cable", "Run a new cable", "replace", "", "", "line_tx").reach = 3.2


func _mast() -> void:
	_steel = maxf(site.tower - 3.0, 5.0)
	_tower = _node(self, "tower", FOOT)
	match site.kind:
		"lattice": _lattice(_steel)
		"monopole": _pole(_steel)
		_: _sled(_steel)


func _lattice(h: float) -> void:
	var kit := {}
	var leg := func(i: int, y: float) -> Vector3:
		var r := lerpf(3.6, 0.9, y / h) / sqrt(3.0)
		var a := TAU * i / 3.0 + PI / 2.0
		return Vector3(cos(a) * r, y, sin(a) * r)
	for i in 3:
		var p: Vector3 = leg.call(i, 0.0)
		Hardware.tube(kit, "concrete", [p + Vector3(0, -0.4, 0), p + Vector3(0, 0.22, 0)], [0.42, 0.42], 20)
		Hardware.box(kit, "galv", _at(p.x, 0.24, p.z), Vector3(0.20, 0.018, 0.20))
		for k in 4:
			var b := p + Vector3(0.14 * (1 if k & 1 else -1), 0.22, 0.14 * (1 if k & 2 else -1))
			Hardware.tube(kit, "galv", [b, b + Vector3(0, 0.12, 0)], [0.016, 0.016], 6)
		var pts: Array = []
		var rs: Array = []
		for k in 8:
			var y := lerpf(0.24, h, k / 7.0)
			pts.append(leg.call(i, y))
			rs.append(lerpf(0.076, 0.036, k / 7.0))
		Hardware.tube(kit, "galv", pts, rs, 10)
		_solid(_tower, p + Vector3(0, 1.5, 0), Vector3(0.4, 3.0, 0.4))
		# A strap from each leg into the ground.
		Hardware.tube(kit, "copper", [p + Vector3(0.10, 0.5, 0), p + Vector3(0.24, 0.24, 0), p + Vector3(0.46, 0.0, 0)], [0.007, 0.007, 0.007], 6)
	var n := int(h / 3.0)
	for k in n:
		var y0 := h * k / n
		var y1 := h * (k + 1) / n
		var r := lerpf(0.030, 0.016, float(k) / n)
		for i in 3:
			var a0: Vector3 = leg.call(i, maxf(y0, 0.35))
			var b0: Vector3 = leg.call((i + 1) % 3, maxf(y0, 0.35))
			var a1: Vector3 = leg.call(i, y1)
			var b1: Vector3 = leg.call((i + 1) % 3, y1)
			Hardware.tube(kit, "galv", [a0, b1], [r, r], 6)
			Hardware.tube(kit, "galv", [b0, a1], [r, r], 6)
			Hardware.tube(kit, "galv", [a1, b1], [r, r], 6)
			# Joint plates where the legs are bolted together.
			if k % 2 == 1:
				Hardware.tube(kit, "galv", [a1 - Vector3(0, 0.02, 0), a1 + Vector3(0, 0.02, 0)], [0.105 - 0.003 * k, 0.105 - 0.003 * k], 10)
	RadioArt.put(_tower, kit, 5000.0)
	# The ladder on one leg, and the cables on another.
	var lk := {}
	var up := func(i: int, y: float, out: float, across: float) -> Vector3:
		var p: Vector3 = leg.call(i, y)
		var d := Vector3(p.x, 0, p.z).normalized()
		return p + d * out + d.cross(Vector3.UP) * across
	for s: float in [-0.19, 0.19]:
		Hardware.tube(lk, "galv", [up.call(0, 0.5, 0.17, s), up.call(0, h, 0.15, s)], [0.014, 0.014], 6)
	Hardware.tube(lk, "silver", [up.call(0, 0.5, 0.20, 0.0), up.call(0, h, 0.18, 0.0)], [0.005, 0.005], 6)
	for k in int((h - 0.8) / 0.3):
		var y := 0.7 + k * 0.3
		Hardware.tube(lk, "galv", [up.call(0, y, 0.17, -0.19), up.call(0, y, 0.17, 0.19)], [0.010, 0.010], 5)
		if k % 10 == 0:
			for s: float in [-0.19, 0.19]:
				Hardware.tube(lk, "galv", [up.call(0, y, 0.17, s), up.call(0, y, 0.0, s * 0.2)], [0.008, 0.008], 5)
	RadioArt.put(_tower, lk, 160.0)
	_climbing(up.call(0, 1.5, 0.26, 0.0))
	_riser(func(y: float, i: int) -> Vector3: return up.call(2, y, -0.12, (i - 1) * 0.05), h, 0.9)
	_antennas(func(y: float, a: float) -> Vector3:
		var r := lerpf(3.6, 0.9, clampf(y / h, 0.0, 1.0)) / sqrt(3.0) * 0.9
		return Vector3(cos(a) * r, y, sin(a) * r), h)


func _pole(h: float) -> void:
	var kit := {}
	Hardware.tube(kit, "concrete", [Vector3(0, -0.6, 0), Vector3(0, 0.12, 0)], [1.05, 1.05], 28)
	Hardware.tube(kit, "galv", [Vector3(0, 0.13, 0), Vector3(0, 0.18, 0)], [0.80, 0.80], 24)
	for i in 16:
		var a := TAU * i / 16
		Hardware.tube(kit, "galv", [Vector3(cos(a) * 0.71, 0.10, sin(a) * 0.71), Vector3(cos(a) * 0.71, 0.27, sin(a) * 0.71)], [0.022, 0.022], 6)
	for k in 3:
		var y0 := h * k / 3.0
		var y1 := h * (k + 1) / 3.0
		var r0 := lerpf(0.60, 0.32, y0 / h)
		var r1 := lerpf(0.60, 0.32, y1 / h)
		# Each length slips over the one below it.
		_facets(kit, y0 + (0.18 if k == 0 else -0.9), y1, r0 + (0.012 if k else 0.0), r1 + (0.012 if k else 0.0))
	RadioArt.put(_tower, kit, 5000.0)
	_solid(_tower, Vector3(0, 1.5, 0), Vector3(1.1, 3.0, 1.1))
	var pk := {}
	for k in int((h - 3.0) / 0.38):
		var y := 3.0 + k * 0.38
		var r := lerpf(0.60, 0.32, y / h)
		var a := PI + (0.22 if k % 2 else -0.22)
		var d := Vector3(sin(a), 0, cos(a))
		Hardware.tube(pk, "galv", [d * r + Vector3(0, y, 0), d * (r + 0.16) + Vector3(0, y, 0), d * (r + 0.165) + Vector3(0, y + 0.02, 0)], [0.009, 0.009, 0.009], 5)
	Hardware.box(pk, "galv", _at(0.0, 1.1, -0.60), Vector3(0.12, 0.30, 0.02))
	# The phone carrier's sectors, on a three-sided frame below ours.
	var py := h - 7.0
	for f in 3 if tenant else 0:
		var turn := Transform3D(Basis(Vector3.UP, TAU * f / 3.0 + 0.4), Vector3(0, py, 0))
		for y: float in [-0.55, 0.55]:
			Hardware.tube(pk, "galv", [turn * Vector3(-1.45, y, -1.05), turn * Vector3(1.45, y, -1.05)], [0.030, 0.030], 8)
			Hardware.tube(pk, "galv", [turn * Vector3(0, y, -0.3), turn * Vector3(0, y, -1.05)], [0.045, 0.045], 8)
		for x: float in [-1.25, 0.0, 1.25]:
			Hardware.tube(pk, "galv", [turn * Vector3(x, -1.1, -1.12), turn * Vector3(x, 1.1, -1.12)], [0.030, 0.030], 8)
			RadioArt.slab(pk, "white", turn * _at(x, 0.05, -1.28), Vector3(0.16, 0.95, 0.055), 0.02, 0.012)
			RadioArt.slab(pk, "putty", turn * _at(x, -0.15, -0.95), Vector3(0.15, 0.24, 0.08), 0.01, 0.006)
	RadioArt.put(_tower, pk, 1500.0)
	_climbing(Vector3(0, 2.0, -0.78))
	_riser(func(y: float, i: int) -> Vector3: return Vector3(lerpf(0.60, 0.32, y / h) + 0.03, y, (i - 1) * 0.06 + 0.15), h, 0.4)
	_antennas(func(y: float, a: float) -> Vector3: return Vector3(cos(a), 0, sin(a)) * lerpf(0.60, 0.32, clampf(y / h, 0.0, 1.0)) + Vector3(0, y, 0), h)


## Sixteen flat sides, with their edges sharp.
static func _facets(kit: Dictionary, y0: float, y1: float, r0: float, r1: float) -> void:
	for i in 16:
		var a := TAU * i / 16
		var b := TAU * (i + 1) / 16
		Vehicles.quad(kit, "galv", Vector3(cos(a) * r0, y0, sin(a) * r0), Vector3(cos(b) * r0, y0, sin(b) * r0), Vector3(cos(b) * r1, y1, sin(b) * r1), Vector3(cos(a) * r1, y1, sin(a) * r1))
		Vehicles.quad(kit, "galv", Vector3(0, y1, 0), Vector3(cos(a) * r1, y1, sin(a) * r1), Vector3(cos(b) * r1, y1, sin(b) * r1), Vector3(0, y1, 0.001))


## On a roof: a mast on a frame held down by blocks, with stays.
func _sled(h: float) -> void:
	var kit := {}
	for s: float in [-1.0, 1.0]:
		Hardware.box(kit, "galv", _at(s * 0.75, 0.10, 0), Vector3(0.05, 0.05, 1.5))
		Hardware.box(kit, "galv", _at(0, 0.18, s * 0.75), Vector3(1.5, 0.04, 0.05))
		for z in 5:
			Hardware.box(kit, "concrete", _at(s * 1.12, 0.10, -1.1 + z * 0.55), Vector3(0.20, 0.10, 0.10 + 0.09))
			Hardware.box(kit, "concrete", _at(s * 1.12, 0.31, -1.1 + z * 0.55), Vector3(0.20, 0.10, 0.10 + 0.085))
	for z: float in [0.0]:
		Hardware.box(kit, "galv", _at(0, 0.18, z), Vector3(0.8, 0.04, 0.05))
	Hardware.tube(kit, "galv", [Vector3(0, 0.1, 0), Vector3(0, h * 0.6, 0), Vector3(0, h, 0)], [0.075, 0.070, 0.057], 16)
	for i in 4:
		var a := TAU * i / 4.0 + PI / 4.0
		Hardware.tube(kit, "galv", [Vector3(cos(a) * 1.05, 0.2, sin(a) * 1.05), Vector3(0, h * 0.42, 0)], [0.022, 0.022], 8)
	RadioArt.put(_tower, kit, 2500.0)
	_solid(_tower, Vector3(0, 0.2, 0), Vector3(3.0, 0.4, 3.0))
	_solid(_tower, Vector3(0, 1.5, 0), Vector3(0.2, 3.0, 0.2))
	var lk := {}
	for k in int((h - 0.6) / 0.35):
		var y := 0.7 + k * 0.35
		Hardware.tube(lk, "galv", [Vector3(-0.16, y, -0.02), Vector3(0.16, y, -0.02)], [0.010, 0.010], 6)
	RadioArt.put(_tower, lk, 120.0)
	_climbing(Vector3(0, 1.5, -0.12))
	_riser(func(y: float, i: int) -> Vector3: return Vector3(0.09, y, (i - 1) * 0.04), h, 0.3)
	_antennas(func(y: float, a: float) -> Vector3: return Vector3(cos(a) * 0.06, y, sin(a) * 0.06), h)


func _climbing(at: Vector3) -> void:
	var u := _use(_tower, "ladder", at, Vector3(0.6, 1.8, 0.4), "Tower ladder", "Clip on and climb", "climb")
	u.hold = 0.8


## The cables from the bridge up the tower, clamped every metre.
func _riser(where: Callable, h: float, from: float) -> void:
	var kit := {}
	var tops := [h - 0.2, h - 5.2, h - 9.0]
	var x0 := (FOOT.x + 1.0 if site.kind == "lattice" else FOOT.x + 0.7) - FOOT.x - 0.1
	for i in 3:
		if i == 2 and site.kind != "roof" and site.rec.link.kind != "microwave":
			continue
		var top: float = maxf(tops[i], 2.9)
		var pts: Array = [Vector3(x0, 2.585, 1.77 + i * 0.18 - FOOT.z), Vector3(x0 - from * 0.5, 2.56, (1.77 + i * 0.18 - FOOT.z) * 0.6)]
		var rs: Array = [0.014, 0.014]
		var y := 2.9
		while y < top:
			pts.append(where.call(y, i))
			rs.append(0.014)
			y += 6.0
		pts.append(where.call(top, i))
		rs.append(0.014)
		Hardware.tube(kit, "cable", pts, rs, 8)
	var y := 3.2
	while y < h - 0.5:
		var a: Vector3 = where.call(y, 0)
		var b: Vector3 = where.call(y, 2)
		Hardware.box(kit, "galv", Transform3D(Basis.looking_at((b - a).normalized(), Vector3.UP), (a + b) / 2.0), Vector3(0.020, 0.014, (b - a).length() / 2.0 + 0.03))
		y += 1.0
	RadioArt.put(_tower, kit, 700.0)
	# Where a clamp has bitten into the transmit cable: the dent only shows when it is there.
	var d := _node(_tower, "dent", where.call(minf(21.0, h * 0.5), 0))
	var dk := {}
	Hardware.tube(dk, "bare", [Vector3(0, -0.05, 0), Vector3(0, -0.01, 0), Vector3(0, 0.02, 0), Vector3(0, 0.06, 0)], [0.016, 0.022, 0.021, 0.016], 8)
	RadioArt.put(d, dk, 60.0)
	d.visible = false
	stops["coax"] = d.position + FOOT


## A white stick `long` metres tall with its foot at `at`; down when it hangs.
static func _stick(kit: Dictionary, at: Vector3, long: float, up := 1.0) -> void:
	var y := Vector3(0, up, 0)
	Hardware.tube(kit, "silver", [at - y * 0.32, at + y * 0.10], [0.034, 0.034], 14)
	Hardware.tube(kit, "white", [at + y * 0.10, at + y * (long * 0.5), at + y * (long - 0.04), at + y * long], [0.0375, 0.0375, 0.0375, 0.018], 16)


func _antennas(side: Callable, h: float) -> void:
	var kit := {}
	# Transmit on the very top.
	Hardware.tube(kit, "galv", [Vector3(0, h - 0.4, 0), Vector3(0, h + 0.35, 0)], [0.045, 0.045], 12)
	Hardware.box(kit, "galv", _at(0, h, 0), Vector3(0.22, 0.02, 0.22))
	_stick(kit, Vector3(0, h + 0.5, 0), 3.6)
	Hardware.tube(kit, "copper", [Vector3(0.05, h + 0.3, 0), Vector3(0.06, h + 1.0, 0), Vector3(0.05, h + 4.6, 0)], [0.004, 0.004, 0.003], 5)
	# Receive on an arm six metres lower, with the amplifier under it.
	var ry := maxf(h - 5.0, 1.6)
	var a := 0.4
	var out := Vector3(cos(a), 0, sin(a))
	var root: Vector3 = side.call(ry, a)
	var tip := out * 1.5 + Vector3(0, ry, 0) if site.kind != "lattice" else root + out * 1.1
	for y: float in [0.0, 0.7]:
		Hardware.tube(kit, "galv", [root + Vector3(0, y, 0), tip + Vector3(0, y, 0)], [0.026, 0.026], 8)
	Hardware.tube(kit, "galv", [tip + Vector3(0, -0.45, 0), tip + Vector3(0, 0.95, 0)], [0.036, 0.036], 10)
	_stick(kit, tip + Vector3(0, 1.0, 0) + out * 0.08, 3.6 if site.kind != "roof" else 2.4)
	RadioArt.slab(kit, "putty", Transform3D(Basis.looking_at(out, Vector3.UP), tip + Vector3(0, -0.22, 0) + out * 0.09), Vector3(0.10, 0.075, 0.05), 0.01, 0.006)
	for s: float in [-0.05, 0.05]:
		var q := out.cross(Vector3.UP) * s
		Hardware.tube(kit, "brass", [tip + out * 0.09 + q + Vector3(0, -0.295, 0), tip + out * 0.09 + q + Vector3(0, -0.325, 0)], [0.012, 0.011], 10)
	RadioArt.put(_tower, kit, 1800.0)
	var jk := {}
	var jn := _node(_tower, "jumper", Vector3.ZERO)
	Hardware.tube(jk, "cable", [Vector3(0.05, h + 0.18, 0.0), Vector3(0.14, h + 0.02, 0.05), Vector3(0.20, h - 0.2, 0.10), Vector3(0.16, h - 0.45, 0.14), side.call(h - 0.6, 1.0) * Vector3(0.6, 1, 0.6)], [0.008, 0.008, 0.008, 0.008, 0.008], 8)
	Hardware.tube(jk, "rubber", [Vector3(0.055, h + 0.17, 0.004), Vector3(0.115, h + 0.06, 0.036)], [0.017, 0.015], 10)
	RadioArt.put(jn, jk, 60.0)
	var wet := _node(jn, "wet")
	var wk := {}
	# The wrap has split: a loose tail of tape and green copper.
	Hardware.box(wk, "rubber", Transform3D(Basis(Vector3.FORWARD, 0.5), Vector3(0.10, h + 0.02, 0.05)), Vector3(0.004, 0.09, 0.012))
	Hardware.tube(wk, "pcb", [Vector3(0.075, h + 0.13, 0.016), Vector3(0.092, h + 0.10, 0.024)], [0.0175, 0.0168], 10)
	RadioArt.put(wet, wk, 30.0)
	wet.visible = false
	stops["jumper"] = FOOT + Vector3(0.1, h, 0)
	stops["tower_amp"] = FOOT + tip
	stops["joint"] = FOOT + (side.call(ry - 1.5, 2.6) as Vector3)
	# Dishes toward the sites this one talks to.
	var far: Array[RadioSite] = []
	if site.rec.link.kind == "microwave":
		far.append(net.prime())
	elif site == net.prime():
		for s in net.sites:
			if s.rec.link.kind == "microwave":
				far.append(s)
	for i in far.size():
		var to := (far[i].pos + Vector3(0, far[i].tower, 0)) - (site.pos + Vector3(0, h - 8.0, 0))
		to = to.rotated(Vector3.UP, -site.turn).normalized()
		var dy := h - 8.0 - i * 1.15 if site.kind != "roof" else 1.35 + i * 1.15
		_dish("dish" if i == 0 else "dish%d" % (i + 1), side.call(dy, atan2(to.z, to.x)), to)
	# The red lamp.
	if site.rec.light.fitted:
		var b := _node(_tower, "beacon", Vector3(0.24, h + 0.02, 0))
		var bk := {}
		Hardware.tube(bk, "rack", [Vector3.ZERO, Vector3(0, 0.10, 0)], [0.07, 0.07], 16)
		RadioArt.put(b, bk, 600.0)
		var lens := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.055
		cm.bottom_radius = 0.075
		cm.height = 0.20
		lens.mesh = cm
		lens.position.y = 0.20
		b.add_child(lens)
		_lamps["beacon"] = lens
		_use(b, "beacon", Vector3(0, 0.16, 0), Vector3(0.24, 0.36, 0.24), "Tower light", "Put in a new lamp", "replace", "", "", "beacon")
		stops["beacon"] = FOOT + b.position


func _dish(key: String, at: Vector3, to: Vector3) -> void:
	var flat := Vector3(to.x, 0, to.z).normalized()
	var kit := {}
	var pipe := at + flat * 0.22
	Hardware.tube(kit, "galv", [pipe - Vector3(0, 0.55, 0), pipe + Vector3(0, 0.55, 0)], [0.044, 0.044], 12)
	for y: float in [-0.35, 0.35]:
		Hardware.tube(kit, "galv", [at + Vector3(0, y, 0), pipe + Vector3(0, y, 0)], [0.030, 0.030], 8)
	RadioArt.put(_tower, kit, 900.0)
	var n := _node(_tower, key, pipe)
	n.basis = Basis.looking_at(to, Vector3.UP)
	n.set_meta("true", n.basis)
	var k := {}
	Hardware.tube(k, "putty", [Vector3(0, 0, 0.02), Vector3(0, 0, -0.16), Vector3(0, 0, -0.20)], [0.09, 0.10, 0.20], 20)
	Hardware.tube(k, "white", [Vector3(0, 0, -0.19), Vector3(0, 0, -0.24), Vector3(0, 0, -0.32), Vector3(0, 0, -0.62), Vector3(0, 0, -0.65)], [0.20, 0.36, 0.45, 0.45, 0.44], 36)
	Hardware.tube(k, "ivory", [Vector3(0, 0, -0.648), Vector3(0, 0, -0.665)], [0.435, 0.40], 36)
	RadioArt.slab(k, "white", _at(0, -0.02, 0.10), Vector3(0.11, 0.13, 0.05), 0.02, 0.01)
	for s: float in [-0.09, 0.09]:
		Hardware.tube(k, "bare", [Vector3(s, 0.09, 0.02), Vector3(s, 0.09, -0.10)], [0.010, 0.010], 6)
	RadioArt.put(n, k, 1500.0)
	if key == "dish" and site.kind != "roof":
		_use(n, "dish", Vector3(0, 0, -0.25), Vector3(0.9, 0.9, 0.8), func() -> String: return "Dish: %.0f dBm%s" % [site.link_level(), "" if site.rec.link.bolts else ", bolts loose"], "Swing it a little", "aim", func() -> String: return "Loosen the bolts" if site.rec.link.bolts else "Tighten the bolts", "bolts", "link")
		stops["dish"] = FOOT + at


## The things on the tower that are worked on by hand.
func _parts() -> void:
	_use(self, "jumper", stops.jumper + Vector3(0, 0.05, 0), Vector3(0.4, 0.6, 0.4), func() -> String: return "Antenna jumper" + (": its wrap has split" if site.rec.tx.jumper_top.state == "wet" else ""), "Put on a new jumper and wrap it", "replace", "", "", "line_tx")
	_use(self, "antenna", stops.jumper + Vector3(0, 1.4, 0), Vector3(0.3, 1.6, 0.3), "Transmit antenna", "Put up a new antenna", "replace", func() -> String: return "", "", "load")
	_use(self, "tower_amp", stops.tower_amp + Vector3(0.09, -0.24, 0.03), Vector3(0.36, 0.40, 0.36), "Tower-top amplifier", "Put in a new one", "replace", "", "", "amp_ma")
	_use(self, "joint", stops.joint, Vector3(0.4, 0.4, 0.4), func() -> String: return "Clamp" + (": rusty" if site.rec.noise.from == "joint" else ""), "Clean it and put on a new clamp", "replace", "", "", "spectrum")


# ---------------------------------------------------------------- doing things

## Does something to a part, as the player's hands or a test would. Gives a line to show: what came of it.
func work(part: String, action: String) -> String:
	var no: String = str(allow.call(part, action)) if allow.is_valid() else ""
	if no != "":
		worked.emit(part, action, no)
		return no
	var t := _do(part, action)
	net.refresh()
	refresh()
	worked.emit(part, action, t)
	return t


func _do(part: String, action: String) -> String:
	var r := site.rec
	var n := int(part.right(1)) if part.right(1).is_valid_int() else 0
	match part.rstrip("0123456789"):
		"gate":
			if action == "lock":
				r.yard.gate = true
				return "New lock on the gate."
			var open: bool = _nodes.gate_l.rotation.y == 0.0
			_nodes.gate_l.rotation.y = -1.75 if open else 0.0
			_nodes.gate_r.rotation.y = 1.75 if open else 0.0
			return ""
		"door":
			if action == "lock":
				r.door.lock = true
				return "New lock on the door."
			r.door.open = _nodes.door.rotation.y == 0.0
			if is_inside_tree():
				create_tween().tween_property(_nodes.door, "rotation:y", 1.65 if r.door.open else 0.0, 0.55).set_trans(Tween.TRANS_SINE)
				if r.door.open:
					_nodes.door.rotation.y = 0.001
			else:
				_nodes.door.rotation.y = 1.65 if r.door.open else 0.0
			return ""
		"keypad":
			if action == "wire":
				r.door.wire = true
				return "New wire, with mesh over the hole."
			r.door.armed = not r.door.armed
			return "Door alarm armed." if r.door.armed else "Door alarm off."
		"lights":
			lights_on = not lights_on
			return ""
		"breaker":
			r.power.breaker = not r.power.breaker
			return "The site is on." if r.power.breaker else "The site is off the air."
		"rect":
			site.renew("power.rectifiers.%d" % n)
			return "New rectifier in slot %d." % n
		"block":
			site.renew("power.strings.%d" % (n / 10 if n > 9 else int(part.substr(5, 1))))
			r.power.charge = maxf(r.power.charge, 0.9)
			return "New battery string."
		"clock":
			r.clock.delay = 0.0
			return "Launch delay set to zero."
		"gps":
			site.renew("clock")
			return "New clock antenna. It's finding satellites."
		"controller":
			site.renew("control")
			return "The controller restarts."
		"repeater":
			if action == "replace":
				net.repeaters[plain].amp = 1.0
				return "New amplifier: 50 W."
			net.repeaters[plain].on = not net.repeaters[plain].on
			return "On." if net.repeaters[plain].on else "Off."
		"notch":
			var q: Dictionary = net.repeaters[plain]
			if action == "nut":
				q.nuts[n - 1] = not q.nuts[n - 1]
				return "Tight." if q.nuts[n - 1] else "Loose."
			if q.nuts[n - 1]:
				return "The nut is holding it. Loosen that first."
			q.rods[n - 1] = _toward(float(q.rods[n - 1]), 0.15)
			return "It hears %.0f dBm while it sends." % RadioTools.repeater_sensitivity(net, plain, true)
		"station": return _drawer(n, action)
		"can":
			var c: Dictionary = r.cans[str(n)]
			if action == "nut":
				c.nut = not c.nut
				return "Tight." if c.nut else "Loose."
			if c.nut:
				return "The nut is holding it. Loosen that first."
			c.off = _toward(float(c.off), 0.5)
			meter_channel = n
			return "Channel %d: %.0f W." % [n, site.meter(n).x]
		"meter":
			if action == "slug":
				slug_back = not slug_back
			else:
				meter_channel = meter_channel % 6 + 1
			return ""
		"arrestor_tx", "arrestor_rx":
			var line := part.right(2)
			if action == "bypass":
				if bypassed == line:
					bypassed = ""
					var a: Dictionary = r[line].arrestor
					a.loss = a.get("was", a.loss)
					a.erase("was")
					return "The arrestor is back in the line."
				bypassed = line
				r[line].arrestor.was = r[line].arrestor.loss
				r[line].arrestor.loss = 0.1
				return "Bypassed. The line has no protection now, so be quick."
			if bypassed == line:
				bypassed = ""
			site.renew(line + ".arrestor")
			return "New arrestor."
		"ground":
			site.renew("ground")
			return "New ground bar, with every wire connected."
		"lead":
			r.air.lead = 3 - int(r.air.lead)
			return "Air conditioner %d leads." % int(r.air.lead)
		"air":
			site.renew("air.%d" % n)
			return "New capacitor. The compressor starts."
		"generator":
			var g: Dictionary = r.generator
			if g.running:
				g.running = false
				g.auto = true
				return "It stops."
			if site.can_start():
				g.running = true
				g.failed = false
				g.auto = false
				return "It starts, and runs smoothly."
			g.failed = true
			return "It only clicks." if float(g.battery) < 11.0 else "It cranks but doesn't fire."
		"gen_battery":
			site.renew("generator.battery")
			return "New starting battery."
		"valve":
			r.generator.valve = not r.generator.valve
			return "The valve is open." if r.generator.valve else "The valve is shut."
		"fibre":
			if float(r.link.break_m) <= 0.0:
				return "There's no break here."
			r.link.break_m = 0.0
			r.link.splice = 0.07
			return "Spliced: 0.07 dB. Light is through."
		"coax":
			site.renew("tx.coax")
			return "New cable up to the top."
		"jumper":
			site.renew("tx.jumper_top")
			return "New jumper, wrapped in three layers."
		"antenna":
			site.renew("tx.antenna")
			return "New antenna."
		"tower_amp":
			site.renew("amp")
			return "New amplifier: 150 mA."
		"joint":
			if r.noise.from == "joint":
				site.renew("noise")
			return "Clean, with a new clamp."
		"dish":
			if action == "bolts":
				r.link.bolts = not r.link.bolts
				return "Tight, at %.0f dBm." % site.link_level() if r.link.bolts else "Loose."
			if r.link.bolts:
				return "The bolts are holding it. Loosen them first."
			r.link.aim = float(r.link.aim) - 0.45 if float(r.link.aim) > -4.0 else 4.0
			return "%.0f dBm." % site.link_level()
		"beacon":
			site.renew("light.lamp")
			return "New lamp. Report it as working."
		"ladder":
			climb.emit(self)
	return ""


## Everything here as it was built, whatever has been done to it.
func restore() -> void:
	site.rec = site.good.duplicate(true)
	site.locked.clear()
	bypassed = ""
	_nodes.door.rotation.y = 0.0
	for k: String in ["gate_l", "gate_r"]:
		if _nodes.has(k):
			_nodes[k].rotation.y = 0.0
	if plain != "":
		net.repeaters[plain].on = true
	net.refresh()
	refresh()


## The record has been changed by somebody else: the door as well stands as it says.
func stand_as() -> void:
	if site.rec.has("door") and _nodes.has("door"):
		_nodes.door.rotation.y = 1.65 if site.rec.door.open else 0.0
	if is_inside_tree():
		refresh()


## One step nearer to nothing, and past it when it is that close.
static func _toward(v: float, step: float) -> float:
	return absf(v - step) if v < step else v - step


func _drawer(n: int, action: String) -> String:
	var s: Dictionary = site.rec.stations[str(n)]
	if action == "replace":
		if not site.locked.has(n):
			return "Take the channel out first."
		site.renew("stations.%d" % n)
		s = site.rec.stations[str(n)]
		s.settings = false
		return "New drawer. It has no settings yet."
	if not s.settings:
		s.settings = true
		return "Settings loaded: 100 W."
	if site.locked.has(n):
		net.lock_out(site.id, n, false)
		return "Channel %d is back." % n
	if not net.lock_out(site.id, n):
		return "That's the control channel. Move it to another one first."
	return "Channel %d is out of service here." % n


## What an instrument reads where a part's `probe` is: words for the meter's screen.
func read(probe: String) -> String:
	var m := RadioTools.meters(site)
	if probe.begins_with("block"):
		return "%.1f V" % float(m.blocks[probe[5]][int(probe[6]) - 1])
	if probe.begins_with("station"):
		var s := RadioTools.station(site, int(probe.right(1)))
		return "%.0f W, %.0f Hz off, modulation error %.1f %%" % [s.watts, s.error_hz, s.mod]
	if probe.begins_with("watts"):
		var w := site.meter(int(probe.right(1)) if probe.length() > 5 else meter_channel)
		return "%.1f W up, %.1f W back" % [w.x, w.y]
	if probe.begins_with("line_") or probe == "load":
		var line := "tx" if probe == "load" else probe.right(2)
		var d := RadioTools.distance(site, line, 0.88, probe == "load")
		return "Return loss %.1f dB. Largest: %.0f dB at %.1f m" % [site.return_loss(line, probe == "load"), d.peak_db, d.peak_m]
	if probe.begins_with("capacitor"):
		return "%.0f microfarads" % float(site.rec.air[probe.right(1)].cap)
	match probe:
		"dc": return "%.1f V" % float(m.dc)
		"ac": return "120.4 V" if site.rec.power.utility else "0.0 V"
		"gen_battery": return "%.1f V" % float(m.generator)
		"generator": return "240 V" if site.rec.generator.running else "0 V"
		"ohms": return "%.1f ohms" % float(m.ohms)
		"amp_ma": return "%.0f mA" % float(m.amp_ma)
		"clock_ma": return "%.0f mA" % float(m.clock_ma)
		"delay": return "%+.0f microseconds" % float(m.delay)
		"link", "fibre": return "%.0f dBm%s" % [float(m.light), "" if float(m.break_m) <= 0.0 else ". The glass ends at %.0f m" % float(m.break_m)]
		"temp": return "%.0f °F" % (float(m.temp) * 1.8 + 32.0)
		"sensitivity": return "%.0f dBm" % RadioTools.sensitivity(site, "antenna", net.hour)
		"spectrum": return "Noise floor %.0f dBm" % site.noise_floor(net.hour)
		"repeater": return "%.0f W out. Hears %.0f dBm" % [50.0 * float(net.repeaters[plain].amp) if net.repeaters[plain].on and site.powered() else 0.0, RadioTools.repeater_sensitivity(net, plain, false)]
		"duplexer": return "%.0f dBm quiet, %.0f dBm sending" % [RadioTools.repeater_sensitivity(net, plain, false), RadioTools.repeater_sensitivity(net, plain, true)]
		"door": return "Closed" if site.rec.door.wire else "Open circuit"
		"beacon": return "120 V"
	return ""


# ---------------------------------------------------------------- what is seen

func _process(delta: float) -> void:
	_t += delta
	_blink += delta
	if _t < 0.25:
		return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := cam.global_position.distance_to(to_global(MID)) < 40.0
	_inside.visible = near
	_rest(not near)
	if near:
		refresh()
	elif _lamps.has("beacon"):
		_flash()


func _rest(on: bool) -> void:
	for f: RadioFace in _faces.values():
		f.rest(on)


func _flash() -> void:
	_lit("beacon", RED, site.rec.light.lamp and site.rec.light.relay and site.powered() and fmod(_blink, 2.0) < 1.0)


## Brings lamps, screens and marks into line with the site's record.
func refresh() -> void:
	var r := site.rec
	var on := site.powered()
	var tick := fmod(_blink, 1.0) < 0.5
	var link := site.linked()
	for i in 12:
		_lit("port%d" % i, GREEN, on and i < 7 and (link or i > 1) and (i * 3 + int(_blink * 4.0)) % 5 != 0)
	for i in 5:
		_lit("route%d" % i, GREEN if i < 4 else AMBER, on and (i + int(_blink * 3.0)) % 3 != 0)
	_lit("link", GREEN if link else RED, on)
	_lit("traffic", AMBER, link and tick)
	var alarms := site.alarms()
	var keys := RadioSite.POINTS.keys()
	for i in 32:
		_lit("point%d" % i, RED, on and i < keys.size() and keys[i] in alarms)
	for i in 3:
		_lit("rect%d" % (i + 1), GREEN, r.power.rectifiers[str(i + 1)].ok and r.power.source != "none")
	var lock: bool = int(r.clock.sats) > 3
	_lit("lock", GREEN if lock else AMBER, on)
	_lit("pps", GREEN, on and tick)
	for i in 4:
		_lit("card%d" % i, GREEN, on and r.control.on and (i or tick))
	for c in range(1, 7):
		var w := site.station_watts(c)
		var busy := net.calls.any(func(o: Dictionary) -> bool: return o.channel == c and o.talking and site.id in o.sites)
		_lit("st%d_0" % c, GREEN, on)
		_lit("st%d_1" % c, GREEN if w > 60.0 else AMBER, on and not site.locked.has(c))
		_lit("st%d_2" % c, BLUE, w > 0.0 and c == net.control)
		_lit("st%d_3" % c, GREEN, w > 0.0 and busy)
		_lit("st%d_4" % c, RED, w > 0.0 and (busy or c == net.control))
	if plain != "":
		_lit("plain_on", GREEN, on and net.repeaters[plain].on)
		_lit("plain_rx", GREEN, false)
		_lit("plain_tx", RED, false)
		for i in 6:
			_nodes["notch%d" % (i + 1)].position.y = 0.705 + float(net.repeaters[plain].rods[i]) * 0.012
	_lit("utility", GREEN, r.power.utility)
	_lit("standby", AMBER, r.generator.running)
	_lit("armed", RED if r.door.armed else GREEN)
	_lit("gen_run", GREEN, r.generator.running)
	_lit("gen_fail", RED, r.generator.failed)
	if _lamps.has("beacon"):
		_flash()
	for i in 2:
		var lit: bool = lights_on and r.power.source != "none"
		_nodes["light%d" % (i + 1)].visible = lit
		_nodes["tube%d" % (i + 1)].material_override = RadioArt.glow(Color(1.0, 0.98, 0.94), 1.6) if lit else RadioArt.mat("panel")
	# What is broken shows.
	_nodes.bar.visible = r.ground.bar
	_nodes.burnt_tx.visible = r.tx.arrestor.state == "scorched"
	_nodes.burnt_rx.visible = r.rx.arrestor.state == "scorched"
	_nodes.wet.visible = r.tx.jumper_top.state == "wet"
	_nodes.dent.visible = r.tx.coax.state == "crushed"
	_nodes.slug.rotation.z = PI if slug_back else 0.0
	_nodes.dial.rotation.z = deg_to_rad(-75.0 + (meter_channel - 1) * 30.0)
	_nodes.lead.rotation.x = -0.6 if int(r.air.lead) == 1 else 0.6
	_nodes.valve.rotation.y = 0.0 if not r.generator.valve else PI / 2.0
	for i in range(1, 7):
		_nodes["nut%d" % i].position.y = 0.0 if r.cans[str(i)].nut else 0.012
		_nodes["can%d" % i].position.y = 1.221 + float(r.cans[str(i)].off) * 0.004
	for s in 2:
		for b in 4:
			var low: bool = float(r.power.strings[str(s + 1)].volts[b]) < 11.0
			_nodes["block%d%d" % [s + 1, b + 1]].scale = Vector3(1.10, 1.06, 1.0) if low else Vector3.ONE
	if _nodes.has("dish") and site.kind != "roof":
		_nodes.dish.basis = Basis(Vector3.UP, deg_to_rad(float(r.link.aim))) * (_nodes.dish.get_meta("true") as Basis)
	for k: String in ["clock", "alarm", "control"]:
		_faces[k].modulate = Color.WHITE if on else Color(0.02, 0.02, 0.02)
	_faces.clock.show_data({"sats": r.clock.sats, "delay": r.clock.delay, "time": "%02d:%02d:%02d" % [int(net.hour), int(fmod(net.hour, 1.0) * 60.0), int(fmod(net.hour * 3600.0, 60.0))]})
	_faces.alarm.show_data({"list": alarms.map(func(k: String) -> String: return RadioSite.POINTS[k][0])})
	_faces.control.show_data({"on": on and r.control.on, "number": site.number, "name": site.title.to_upper(), "control": net.control, "calls": net.calls.size(), "mode": {"wide": "WIDE AREA", "site": "SITE TRUNKING"}.get(net.mode_of(site), "FAILSOFT")})
	var w := site.meter(meter_channel)
	_faces.needle.show_data({"value": w.y if slug_back else w.x, "way": "BACK" if slug_back else "UP"})
