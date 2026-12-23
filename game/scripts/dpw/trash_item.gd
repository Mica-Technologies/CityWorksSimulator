class_name TrashItem
extends RigidBody3D
## One thing at the kerb: a bag, a box, a sofa, or something that must not go in the truck. It can be picked up,
## dragged, thrown and crushed. KINDS says how heavy, how strong and how each one gives way.

## size in metres; kg lightest and heaviest; kn what it takes to crush it; snap how far in before it breaks; need how many
## cycles; left what is left of its volume; how it breaks: "bag", "card", "wood", "glass", "soft", "metal", "paint",
## "gas", "acid"; no: why it is not taken; bulky: needs a paid sticker; stream: recycling goes in blue carts.
const KINDS := {
	"bag": {"name": "Black bag", "size": Vector3(0.52, 0.56, 0.50), "kg": [5.0, 14.0], "kn": 1.0, "snap": 0.30, "left": 0.24, "how": "bag"},
	"bag_white": {"name": "Kitchen bag", "size": Vector3(0.42, 0.46, 0.40), "kg": [3.0, 8.0], "kn": 0.8, "snap": 0.26, "left": 0.22, "how": "bag"},
	"bag_leaf": {"name": "Leaf bag", "size": Vector3(0.40, 0.82, 0.34), "kg": [8.0, 18.0], "kn": 1.0, "snap": 0.30, "left": 0.40, "how": "card"},
	"carton": {"name": "Carton", "size": Vector3(0.50, 0.42, 0.40), "kg": [1.0, 4.0], "kn": 0.9, "snap": 0.22, "left": 0.14, "how": "card", "stream": "recycling"},
	"flats": {"name": "Bundled cardboard", "size": Vector3(0.90, 0.16, 0.62), "kg": [4.0, 9.0], "kn": 1.5, "snap": 0.40, "left": 0.50, "how": "card", "stream": "recycling"},
	"bottles": {"name": "Box of bottles", "size": Vector3(0.40, 0.34, 0.30), "kg": [6.0, 11.0], "kn": 2.0, "snap": 0.20, "left": 0.35, "how": "glass", "stream": "recycling"},
	"chair": {"name": "Kitchen chair", "size": Vector3(0.44, 0.88, 0.46), "kg": [4.0, 7.0], "kn": 5.0, "snap": 0.24, "left": 0.10, "how": "wood"},
	"dresser": {"name": "Dresser", "size": Vector3(1.00, 0.84, 0.46), "kg": [32.0, 48.0], "kn": 12.0, "snap": 0.26, "left": 0.18, "how": "wood", "bulky": true},
	"wood": {"name": "Timber offcuts", "size": Vector3(1.30, 0.22, 0.36), "kg": [12.0, 24.0], "kn": 10.0, "snap": 0.30, "left": 0.45, "how": "wood"},
	"sofa": {"name": "Sofa", "size": Vector3(1.86, 0.82, 0.86), "kg": [38.0, 55.0], "kn": 14.0, "snap": 0.34, "need": 2, "left": 0.20, "how": "soft", "bulky": true},
	"armchair": {"name": "Armchair", "size": Vector3(0.86, 0.84, 0.82), "kg": [20.0, 30.0], "kn": 9.0, "snap": 0.32, "left": 0.20, "how": "soft", "bulky": true},
	"mattress": {"name": "Mattress", "size": Vector3(1.36, 0.24, 1.90), "kg": [22.0, 32.0], "kn": 6.0, "snap": 0.50, "need": 2, "left": 0.38, "how": "soft", "bulky": true},
	"fridge": {"name": "Refrigerator", "size": Vector3(0.72, 1.62, 0.70), "kg": [62.0, 85.0], "kn": 26.0, "snap": 0.28, "need": 2, "left": 0.34, "how": "metal", "bulky": true},
	"washer": {"name": "Washing machine", "size": Vector3(0.68, 0.94, 0.66), "kg": [58.0, 74.0], "kn": 24.0, "snap": 0.28, "need": 2, "left": 0.40, "how": "metal", "bulky": true},
	"tyre": {"name": "Tire", "size": Vector3(0.64, 0.22, 0.64), "kg": [8.0, 11.0], "kn": 4.0, "snap": 0.60, "need": 2, "left": 0.55, "how": "soft"},
	"tv": {"name": "Television", "size": Vector3(1.10, 0.68, 0.16), "kg": [11.0, 17.0], "kn": 4.0, "snap": 0.16, "left": 0.35, "how": "glass", "no": "Screens go to the city's electronics day."},
	"battery": {"name": "Car battery", "size": Vector3(0.26, 0.20, 0.18), "kg": [15.0, 19.0], "kn": 8.0, "snap": 0.30, "left": 0.7, "how": "acid", "fire": 0.45, "no": "A car battery is lead and acid."},
	"paint": {"name": "Paint cans", "size": Vector3(0.36, 0.22, 0.20), "kg": [6.0, 10.0], "kn": 2.5, "snap": 0.22, "left": 0.5, "how": "paint", "no": "Wet paint runs out of the truck and down the street."},
	"propane": {"name": "Propane tank", "size": Vector3(0.31, 0.46, 0.31), "kg": [8.0, 15.0], "kn": 30.0, "snap": 0.34, "left": 0.7, "how": "gas", "fire": 0.9, "no": "A gas cylinder can burst when it is crushed."},
}
const STREET := 1.0
static var _made := {}

var kind := "bag"
var kg := 8.0
var size := Vector3.ONE
var seed_ := 0
var tagged := false
var sticker := false
var stop: Dictionary = {}           # the house it belongs to
var body := MeshInstance3D.new()
var _hit := AudioStreamPlayer3D.new()
var _tag: Node3D
var still := 0.0


static func make(kind_: String, seed__: int, kg_ := -1.0) -> TrashItem:
	var i := TrashItem.new()
	i.kind = kind_
	i.seed_ = seed__
	var d: Dictionary = KINDS[kind_]
	i.size = d.size
	var r := RandomNumberGenerator.new()
	r.seed = seed__ * 7 + 3
	i.kg = kg_ if kg_ > 0.0 else r.randf_range(d.kg[0], d.kg[1])
	return i


func _ready() -> void:
	collision_layer = Usable.LAYER
	collision_mask = 1 | 2 | 4 | Usable.LAYER
	mass = kg
	linear_damp = 0.25
	angular_damp = 1.2
	continuous_cd = true
	var pm := PhysicsMaterial.new()
	pm.friction = 0.85
	pm.bounce = 0.05 if kind != "tyre" else 0.45
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	if kind in ["bag", "bag_white"]:
		var c := CapsuleShape3D.new()
		c.radius = size.x * 0.44
		c.height = maxf(size.y * 0.92, c.radius * 2.0)
		cs.shape = c
	elif kind in ["tyre", "propane"]:
		var c := CylinderShape3D.new()
		c.radius = size.x / 2.0
		c.height = size.y
		cs.shape = c
	else:
		var b := BoxShape3D.new()
		b.size = size
		cs.shape = b
	add_child(cs)
	body.mesh = shape(kind, seed_)
	add_child(body)
	body.set_instance_shader_parameter("dirt", 0.18 + 0.3 * absf(sin(seed_ * 3.1)))
	if tagged:
		tag()
	if sticker:
		_sticker()
	_hit.unit_size = 3.0
	_hit.max_distance = 35.0
	add_child(_hit)
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_knock)


func half() -> float:
	return maxf(0.06, pow(size.x * size.y * size.z, 1.0 / 3.0) / 2.0)


func _physics_process(delta: float) -> void:
	still = still + delta if linear_velocity.length() < 0.35 else 0.0


func _knock(_b: Node) -> void:
	var v := linear_velocity.length()
	if v < 0.9 or freeze:
		return
	_hit.stream = TrashSounds.drop(KINDS[kind].how)
	_hit.volume_db = lerpf(-16.0, 0.0, clampf(v / 6.0, 0.0, 1.0))
	_hit.pitch_scale = randf_range(0.88, 1.14)
	_hit.play()


func words() -> String:
	return KINDS[kind].name


func interaction_text() -> String:
	if tagged:
		return "%s, tagged: not taken" % words()
	var w := "%s, %.0f kg" % [words(), kg]
	if KINDS[kind].has("no"):
		w += " (%s)" % ("not ours to take")
	elif KINDS[kind].get("bulky", false):
		w += ", sticker paid" if sticker else ", no sticker"
	return "[E] %s: %s" % ["Pick up" if kg < 26.0 else "Drag", w]


func interact(p: Player) -> void:
	TrashHands.of(p).grab(self)


## Ties a "not taken" tag to it.
func tag() -> void:
	tagged = true
	if _tag:
		return
	_tag = tag_node()
	_tag.position = Vector3(size.x * 0.22, size.y * 0.5 + 0.02, 0)
	add_child(_tag)


func _sticker() -> void:
	var s := Solid.new()
	s.box(Vector3.ZERO, Vector3(0.09, 0.06, 0.002), "#f08a12:0.4:0:0.1", 0.0)
	s.box(Vector3(0, 0.02, -0.002), Vector3(0.075, 0.012, 0.002), "white", 0.0)
	var n := s.node(self, 0.1)
	n.position = Vector3(-size.x * 0.22, size.y * 0.16, -size.z * 0.5 - 0.004)


static func tag_node() -> Node3D:
	var s := Solid.new()
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.0, -0.04)), Vector3(0.055, 0.10, 0.0015), "#f2d21a:0.6:0:0", 0.0)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.055, -0.012)), Vector3(0.055, 0.02, 0.003), "red", 0.0)
	var n := s.node(Node3D.new(), 0.0)
	var root := n.get_parent() as Node3D
	var l := Label3D.new()
	l.text = "NOT\nTAKEN"
	l.font_size = 40
	l.pixel_size = 0.0009
	l.modulate = Color(0.1, 0.1, 0.1)
	l.outline_size = 0
	l.transform = Transform3D(Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, PI), Vector3(0, -0.02, -0.053))
	root.add_child(l)
	return root


# ---------------------------------------------------------------- how each one looks

static func shape(kind_: String, seed__: int) -> ArrayMesh:
	var key := "%s%d" % [kind_, posmod(seed__, 4)]
	if not _made.has(key):
		var s := Solid.new()
		_draw(s, kind_, posmod(seed__, 4))
		_made[key] = s.mesh()
	return _made[key]


static func _bag(s: Solid, z: Vector3, col: String, n: int) -> void:
	var f := FastNoiseLite.new()
	f.seed = n + 3
	f.frequency = 2.3
	var fine := FastNoiseLite.new()
	fine.seed = n + 9
	fine.frequency = 7.5
	var h := Vector3(z.x, z.y * 0.80, z.z) / 2.0
	var low := -z.y / 2.0
	var warp := func(p: Vector3) -> Vector3:
		var d := p.normalized()
		var q := p + d * (f.get_noise_3dv(p) * 0.085 + absf(fine.get_noise_3dv(p)) * 0.040)
		# Gathered at the neck, slumped on the ground.
		var t := clampf((p.y - h.y * 0.35) / (h.y * 0.65), 0.0, 1.0)
		var pinch := 1.0 - t * t * 0.80
		q.x *= pinch
		q.z *= pinch
		q.y = q.y + low + h.y
		var b := clampf(1.0 - (q.y - low) / (z.y * 0.35), 0.0, 1.0)
		q.x *= 1.0 + 0.10 * b
		q.z *= 1.0 + 0.10 * b
		q.y = maxf(q.y, low + 0.003 * absf(fine.get_noise_3dv(p * 2.0)))
		return q
	s.box(Vector3.ZERO, h, col, h.x * 0.95, 7, warp)
	var top := low + z.y * 0.80
	s.tube([Vector3(0, top - 0.05, 0), Vector3(0, top + 0.005, 0), Vector3(0.004, top + 0.03, 0), Vector3(0.012, top + 0.085, 0.008)], [0.060, 0.026, 0.022, 0.050], col, 9)
	for e: float in [-1.0, 1.0]:
		s.box(Transform3D(Basis(Vector3.BACK, e * 0.8), Vector3(e * 0.045, top + 0.075, 0)), Vector3(0.018, 0.055, 0.005), col, 0.004, 2)


static func _draw(s: Solid, k: String, n: int) -> void:
	var z: Vector3 = KINDS[k].size
	var h := z / 2.0
	var r := RandomNumberGenerator.new()
	r.seed = n * 31 + 5
	match k:
		"bag": _bag(s, z, ["#101012:0.24:0:0.3", "#131416:0.26:0:0.3", "#0d0e10:0.22:0:0.3", "#1b2a20:0.28:0:0.3"][n], n)
		"bag_white": _bag(s, z, ["#dcdcd6:0.34:0:0.6", "#e4e3dd:0.36:0:0.6", "#d0d6d8:0.32:0:0.6", "#e8e6da:0.36:0:0.6"][n], n)
		"bag_leaf":
			var soft := func(p: Vector3) -> Vector3:
				return Vector3(p.x * (1.0 + 0.10 * sin(p.y * 9.0 + n)), p.y, p.z * (1.0 + 0.16 * sin(p.y * 7.0 + n * 2.0) - (0.45 if p.y > h.y * 0.7 else 0.0) * smoothstep(h.y * 0.6, h.y, p.y)))
			s.box(Vector3(0, 0, 0), h, "#a87d4e:0.92:0:0.7", 0.03, 6, soft)
			s.box(Vector3(0, 0.02, -h.z * 1.05), Vector3(h.x * 0.7, 0.10, 0.012), "#3d5c36:0.9", 0.0, 3)
			for i in 9:
				s.box(Transform3D(Basis.from_euler(Vector3(r.randf(), r.randf() * 6.0, r.randf())), Vector3(r.randf_range(-0.12, 0.12), h.y + 0.01, r.randf_range(-0.05, 0.05))), Vector3(0.045, 0.002, 0.03), ["#7a5a22:0.9", "#8f4a1c:0.9", "#59601f:0.9"][i % 3], 0.0)
		"carton":
			var c := ["#a77f55:0.9:0:0.6", "#b48c60:0.9:0:0.6", "#9a744c:0.9:0:0.6", "#c5bfb4:0.8:0:0.6"][n] as String
			s.box(Vector3(0, -0.02, 0), h - Vector3(0, 0.02, 0), c, 0.006, 5)
			s.box(Vector3(0, h.y - 0.038, 0), Vector3(0.028, 0.002, h.z + 0.001), "#c9b48a:0.3", 0.0, 3)
			s.box(Vector3(0, h.y - 0.10, -h.z - 0.001), Vector3(0.028, 0.06, 0.001), "#c9b48a:0.3", 0.0)
			for e: float in [-1.0, 1.0]:
				s.box(Transform3D(Basis(Vector3.RIGHT, e * (0.35 + 0.2 * (n % 2))), Vector3(0, h.y + 0.012, e * h.z * 0.62)), Vector3(h.x, 0.003, h.z * 0.40), c, 0.0, 4)
			s.box(Vector3(h.x + 0.0005, -0.03, 0.05), Vector3(0.001, 0.07, 0.09), "#2d3b55:0.7", 0.0)
		"flats":
			for i in 8:
				var y := -h.y + 0.012 + i * (z.y - 0.03) / 7.5
				var c := ["#a77f55:0.9:0:0.6", "#b48c60:0.9:0:0.6", "#93704a:0.9:0:0.6", "#c9c2b6:0.85:0:0.6"][(i + n) % 4] as String
				s.box(Transform3D(Basis(Vector3.UP, r.randf_range(-0.05, 0.05)), Vector3(r.randf_range(-0.02, 0.02), y, r.randf_range(-0.02, 0.02))), Vector3(h.x * r.randf_range(0.86, 1.0), 0.008, h.z * r.randf_range(0.84, 1.0)), c, 0.0, 3)
			for x: float in [-0.25, 0.25]:
				s.box(Vector3(x, 0, 0), Vector3(0.004, h.y - 0.002, h.z + 0.004), "white", 0.0)
		"bottles":
			s.box(Vector3(0, -0.05, 0), Vector3(h.x, h.y - 0.05, h.z), "#a77f55:0.9:0:0.6", 0.006, 3)
			for i in 12:
				var p := Vector3(-0.14 + (i % 4) * 0.093, 0.0, -0.09 + (i / 4) * 0.09)
				var g := ["#123a1c:0.06:0.1:0", "#3a1c08:0.06:0.1:0", "#8fa6a4:0.05:0.1:0"][r.randi() % 3] as String
				s.turned(p, Vector3.UP, [Vector2(0.036, -0.05), Vector2(0.036, 0.05), Vector2(0.030, 0.085), Vector2(0.014, 0.12), Vector2(0.013, 0.165), Vector2(0.016, 0.17), Vector2(0.0, 0.172)], g, 12)
		"chair":
			var c := ["#7a4a24:0.45:0:0.4", "#b88a52:0.45:0:0.4", "#d8d4ca:0.5:0:0.5", "#33241a:0.4:0:0.4"][n] as String
			s.box(Vector3(0, 0.02, -0.01), Vector3(0.21, 0.018, 0.21), c, 0.015, 4)
			for x: float in [-0.18, 0.18]:
				s.tube([Vector3(x, -h.y, -0.19), Vector3(x * 0.95, 0.0, -0.17)], [0.016, 0.020], c, 8)
				s.tube([Vector3(x, -h.y, 0.21), Vector3(x * 0.95, 0.0, 0.17), Vector3(x, h.y - 0.03, 0.215)], [0.016, 0.021, 0.016], c, 8)
				s.tube([Vector3(x, -h.y + 0.17, -0.185), Vector3(x, -h.y + 0.17, 0.20)], 0.010, c, 6)
			s.box(Vector3(0, h.y - 0.06, 0.205), Vector3(0.20, 0.045, 0.012), c, 0.01, 4)
			s.box(Vector3(0, 0.08, 0.182), Vector3(0.18, 0.014, 0.010), c, 0.005, 3)
			for x: float in [-0.11, -0.04, 0.04, 0.11]:
				s.tube([Vector3(x, 0.08, 0.183), Vector3(x, h.y - 0.08, 0.205)], 0.008, c, 6)
		"dresser":
			var c := ["#573a26:0.42:0:0.4", "#d9d5cc:0.5:0:0.5", "#9a6a38:0.45:0:0.4", "#3a2a20:0.4:0:0.4"][n] as String
			s.box(Vector3(0, 0.02, 0.01), Vector3(h.x - 0.02, h.y - 0.06, h.z - 0.02), c, 0.008, 6)
			s.box(Vector3(0, h.y - 0.018, 0), Vector3(h.x, 0.018, h.z), c, 0.01, 6)
			for i in 6:
				var p := Vector3((-0.5 + (i % 2)) * (z.x * 0.47), -h.y + 0.20 + (i / 2) * 0.235, -h.z + 0.005)
				if n == 1 and i == 5:
					s.box(p + Vector3(0, 0, 0.002), Vector3(z.x * 0.22, 0.10, 0.004), "#0c0a08:0.95", 0.0)
					continue
				s.box(p, Vector3(z.x * 0.222, 0.105, 0.012), c, 0.008, 3)
				s.turned(p + Vector3(0, 0, -0.012), Vector3.FORWARD, [Vector2(0.008, 0.0), Vector2(0.008, 0.014), Vector2(0.018, 0.020), Vector2(0.014, 0.032), Vector2(0.0, 0.035)], "#b08d3c:0.25:0.8:0.2", 12)
			for x: float in [-1.0, 1.0]:
				for e: float in [-1.0, 1.0]:
					s.box(Vector3(x * (h.x - 0.05), -h.y + 0.035, e * (h.z - 0.05)), Vector3(0.025, 0.035, 0.025), c, 0.008)
		"wood":
			for i in 9:
				var l := h.x * r.randf_range(0.6, 1.0)
				var c := ["#c29a62:0.85:0:0.5", "#a8804c:0.88:0:0.5", "#d3b27c:0.85:0:0.4", "#6f7f86:0.7:0:0.5"][r.randi() % 4] as String
				s.box(Transform3D(Basis(Vector3.UP, r.randf_range(-0.12, 0.12)) * Basis(Vector3.BACK, r.randf_range(-0.03, 0.03)), Vector3(r.randf_range(-0.12, 0.12), -h.y + 0.022 + (i / 4) * 0.07, -h.z + 0.06 + (i % 4) * 0.085)), Vector3(l, [0.019, 0.030][i % 2], [0.044, 0.036][i % 2]), c, 0.003, 5)
		"sofa", "armchair":
			var c := ["#5a4634:0.95:0:0.5", "#7b2f2a:0.95:0:0.4", "#56646b:0.95:0:0.5", "#7d7a4c:0.95:0:0.5"][n] as String
			var seats := 3 if k == "sofa" else 1
			var plump := func(q: Vector3) -> Vector3: return q * (1.0 + 0.10 * (1.0 - clampf(Vector2(q.x / 0.30, q.z / 0.30).length(), 0.0, 1.0)))
			s.box(Vector3(0, -h.y + 0.21, 0.02), Vector3(h.x - 0.03, 0.14, h.z - 0.05), c, 0.03, 8)
			s.box(Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.08, h.z - 0.14)), Vector3(h.x - 0.05, h.y - 0.09, 0.10), c, 0.07, 8)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * (h.x - 0.10), -h.y + 0.32, 0.0), Vector3(0.10, 0.27, h.z - 0.02), c, 0.085, 5)
				for f: float in [-1.0, 1.0]:
					s.rod(Vector3(e * (h.x - 0.12), -h.y, f * (h.z - 0.14)), Vector3(e * (h.x - 0.12), -h.y + 0.08, f * (h.z - 0.14)), 0.025, "#24170e:0.4", 8)
			var w := (z.x - 0.42) / seats
			for i in seats:
				var x := -z.x / 2.0 + 0.21 + w * (i + 0.5)
				if not (n == 2 and i == 1):
					s.box(Transform3D(Basis(Vector3.BACK, r.randf_range(-0.05, 0.05)), Vector3(x, -h.y + 0.42, -0.08)), Vector3(w / 2.0 - 0.008, 0.075, h.z - 0.15), c, 0.06, 4, plump)
				s.box(Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(x, 0.17, h.z - 0.29)), Vector3(w / 2.0 - 0.012, 0.20, 0.075), c, 0.065, 4)
			# A tear with the filling coming out.
			s.box(Vector3(h.x * 0.55, -h.y + 0.50, -h.z * 0.35), Vector3(0.09, 0.02, 0.05), "#e6dfc8:0.98:0:0.3", 0.018, 4)
		"mattress":
			var quilt := func(q: Vector3) -> Vector3:
				var d := absf(sin(q.x * 11.0)) * absf(sin(q.z * 11.0))
				return q + Vector3(0, (0.018 * sqrt(d) - 0.012) * signf(q.y) if absf(q.y) > h.y * 0.8 else 0.0, 0) + Vector3(0, 0.05 * sin(q.z * 1.5 + n) * (1.0 if n % 2 else 0.4), 0)
			s.box(Vector3.ZERO, h, ["#cfcbbd:0.9:0:0.9", "#b9c3cc:0.9:0:0.9", "#d6cdb4:0.9:0:1.0", "#c9c9c6:0.9:0:0.9"][n], 0.05, 16, quilt)
			for y: float in [-1.0, 1.0]:
				var ring := []
				for i in 5:
					ring.append(Vector3([-1, 1, 1, -1, -1][i] * (h.x - 0.012), y * (h.y - 0.02) + 0.05 * sin([-1, -1, 1, 1, -1][i] * h.z * 1.5 + n) * (1.0 if n % 2 else 0.4), [-1, -1, 1, 1, -1][i] * (h.z - 0.012)))
				s.tube(ring, 0.012, "#8a8a84:0.8", 6, false)
		"fridge":
			var c := ["#e3e4e2:0.28:0:0.6", "#d8d2bb:0.30:0:0.7", "#a9adb0:0.30:0.6:0.5", "#7d8a52:0.32:0:0.7"][n] as String
			s.box(Vector3(0, 0.02, 0.035), h - Vector3(0, 0.03, 0.045), c, 0.018, 6)
			s.box(Vector3(0, h.y - 0.27, -h.z + 0.032), Vector3(h.x - 0.004, 0.245, 0.030), c, 0.022, 4)
			s.box(Vector3(0, -0.26, -h.z + 0.032), Vector3(h.x - 0.004, h.y - 0.30, 0.030), c, 0.022, 5)
			for q: Array in [[h.y - 0.40, 0.09], [0.12, 0.16]]:
				s.box(Vector3(h.x - 0.07, q[0], -h.z - 0.018), Vector3(0.014, q[1], 0.016), "#c9ccce:0.2:0.8:0.2", 0.01)
			s.box(Vector3(0, -h.y + 0.035, -h.z + 0.05), Vector3(h.x - 0.03, 0.035, 0.02), "trim", 0.004)
			s.box(Vector3(0, -0.2, h.z - 0.005), Vector3(h.x - 0.05, 0.45, 0.006), "#101010:0.6:0.4", 0.0)
			for i in 9:
				s.rod(Vector3(-h.x + 0.08, -0.55 + i * 0.09, h.z + 0.008), Vector3(h.x - 0.08, -0.55 + i * 0.09, h.z + 0.008), 0.005, "#101010:0.6", 6)
			s.box(Vector3(0.10, h.y - 0.13, -h.z - 0.001), Vector3(0.05, 0.035, 0.001), "#d8302a:0.5", 0.0)
		"washer":
			s.box(Vector3(0, 0, 0.01), h - Vector3(0, 0, 0.01), "#e6e7e6:0.28:0:0.6", 0.02, 6)
			s.box(Vector3(0, h.y - 0.07, -h.z + 0.004), Vector3(h.x - 0.01, 0.06, 0.008), "#b8bcc0:0.3", 0.004)
			s.turned(Vector3(0, -0.02, -h.z + 0.01), Vector3.FORWARD, [Vector2(0.235, 0.0), Vector2(0.235, 0.022), Vector2(0.215, 0.035), Vector2(0.175, 0.028), Vector2(0.165, 0.012)], "#c4c8cb:0.2:0.6:0.3", 28)
			s.turned(Vector3(0, -0.02, -h.z + 0.01), Vector3.FORWARD, [Vector2(0.168, 0.010), Vector2(0.12, 0.028), Vector2(0.0, 0.034)], "#0a0e12:0.05:0.2:0", 28)
			for x: float in [0.12, 0.20]:
				s.rod(Vector3(x, h.y - 0.07, -h.z), Vector3(x, h.y - 0.07, -h.z - 0.022), 0.022, "#d6d8da:0.3", 14)
		"tyre":
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.195, -h.y + 0.03), Vector2(0.24, -h.y), Vector2(0.285, -h.y + 0.005), Vector2(0.314, -h.y + 0.04), Vector2(0.32, -0.04), Vector2(0.32, 0.04), Vector2(0.314, h.y - 0.04), Vector2(0.285, h.y - 0.005), Vector2(0.24, h.y), Vector2(0.195, h.y - 0.03)], "#161617:0.93:0:0.9", 36)
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.196, h.y - 0.03), Vector2(0.27, h.y - 0.05), Vector2(0.285, 0.0), Vector2(0.27, -h.y + 0.05), Vector2(0.196, -h.y + 0.03)], "#0c0c0d:0.95:0:0.5", 36)
			for g: float in [-0.05, 0.0, 0.05]:
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.3215, g - 0.005), Vector2(0.3215, g + 0.005)], "#050505:0.95", 36)
		"tv":
			s.box(Vector3(0, 0.03, 0.01), Vector3(h.x, h.y - 0.05, 0.022), "#0d0d0f:0.35:0:0.3", 0.008, 5)
			s.box(Vector3(0, 0.035, -0.0135), Vector3(h.x - 0.018, h.y - 0.075, 0.002), "#030406:0.05:0.2:0.1", 0.0, 5)
			s.box(Vector3(0, -0.02, 0.045), Vector3(h.x * 0.55, h.y * 0.5, 0.02), "#0d0d0f:0.6:0:0.4", 0.01, 3)
			for x: float in [-0.35, 0.35]:
				s.box(Vector3(x, -h.y + 0.015, 0), Vector3(0.018, 0.012, h.z), "#0d0d0f:0.4", 0.006)
				s.box(Vector3(x, -h.y + 0.03, 0.01), Vector3(0.018, 0.03, 0.015), "#0d0d0f:0.4", 0.006)
		"battery":
			s.box(Vector3(0, -0.02, 0), Vector3(h.x, h.y - 0.025, h.z), "#101113:0.5:0:0.6", 0.008, 3)
			s.box(Vector3(0, h.y - 0.04, 0), Vector3(h.x + 0.003, 0.015, h.z + 0.003), ["#a5140f:0.4", "#14418a:0.4", "#101113:0.4", "#c7a10c:0.4"][n], 0.006)
			for x: float in [-0.08, 0.08]:
				s.rod(Vector3(x, h.y - 0.03, -0.045), Vector3(x, h.y - 0.002, -0.045), 0.011, "#8f9094:0.5:0.7", 10)
			s.box(Vector3(0, -0.01, -h.z - 0.001), Vector3(0.09, 0.05, 0.001), "#e0d9c4:0.5", 0.0)
		"paint":
			for i in 3:
				var p := [Vector3(-0.09, 0, 0.0), Vector3(0.095, 0, 0.01), Vector3(0.02, 0.0, -0.002)][i] as Vector3
				if i == 2:
					continue
				s.turned(p, Vector3.UP, [Vector2(0.0, -h.y), Vector2(0.083, -h.y), Vector2(0.085, -h.y + 0.006), Vector2(0.083, h.y - 0.015), Vector2(0.086, h.y - 0.006), Vector2(0.080, h.y), Vector2(0.070, h.y - 0.008), Vector2(0.0, h.y - 0.008)], "#b9bcbe:0.25:0.8:0.4", 22)
				s.turned(p, Vector3.UP, [Vector2(0.0855, -h.y + 0.03), Vector2(0.0855, h.y - 0.05)], ["#e9e6dc:0.5", "#2a5d9a:0.5"][i], 22)
				s.box(p + Vector3(0.0, h.y - 0.05, -0.084), Vector3(0.012, 0.05, 0.004), ["#b83a1e:0.2", "#2f8a54:0.2"][i], 0.003)
		"propane":
			s.turned(Vector3(0, -0.035, 0), Vector3.UP, [Vector2(0.10, -0.195), Vector2(0.10, -0.165), Vector2(0.125, -0.155), Vector2(0.150, -0.11), Vector2(0.155, -0.05), Vector2(0.155, 0.06), Vector2(0.150, 0.11), Vector2(0.115, 0.155), Vector2(0.05, 0.178), Vector2(0.0, 0.18)], "#e2e2dc:0.35:0:0.7", 28)
			for a: float in [0.0, PI]:
				var ring := []
				for i in 7:
					var t := a - 0.95 + i * 1.9 / 6.0
					ring.append(Vector3(cos(t) * 0.10, h.y - 0.015, sin(t) * 0.10))
				s.tube(ring, 0.010, "#e2e2dc:0.35:0:0.7", 8)
				s.box(Vector3(cos(a) * 0.10, h.y - 0.06, sin(a) * 0.10), Vector3(0.006, 0.05, 0.05), "#e2e2dc:0.35:0:0.7", 0.004)
			s.rod(Vector3(0, 0.13, 0), Vector3(0, h.y - 0.03, 0), 0.016, "#b08d3c:0.3:0.8:0.2", 10)
			s.rod(Vector3(0, h.y - 0.03, 0), Vector3(0, h.y - 0.01, 0), 0.028, "#1c1c1e:0.5", 10)
			s.box(Vector3(0, -0.03, -0.1555), Vector3(0.05, 0.04, 0.001), "red", 0.0)


## The pieces it breaks into: [mesh, where, how it turns], for wood and furniture.
static func bits(kind_: String, seed__: int) -> Array:
	var how: String = KINDS[kind_].how
	var out := []
	if how != "wood":
		return out
	var r := RandomNumberGenerator.new()
	r.seed = seed__
	var z: Vector3 = KINDS[kind_].size
	var tone: Dictionary = {"chair": ["#7a4a24:0.6:0:0.4", "#b88a52:0.6:0:0.4", "#d8d4ca:0.6:0:0.5", "#33241a:0.6:0:0.4"], "dresser": ["#573a26:0.6:0:0.4", "#d9d5cc:0.6:0:0.5", "#9a6a38:0.6:0:0.4", "#3a2a20:0.6:0:0.4"]}
	var c: String = tone.get(kind_, ["#c29a62:0.85:0:0.5", "#a8804c:0.88:0:0.5", "#d3b27c:0.85:0:0.4", "#a8804c:0.7:0:0.5"])[posmod(seed__, 4)]
	for i in (5 if kind_ == "chair" else 9):
		var s := Solid.new()
		var l := r.randf_range(0.18, 0.42) * maxf(z.x, z.y) * 0.8
		var board := kind_ == "dresser" and i < 6
		var w := r.randf_range(0.09, 0.20) if board else r.randf_range(0.018, 0.045)
		var t := 0.009 if board else w * 0.7
		s.box(Vector3.ZERO, Vector3(l / 2.0, t, w), c, 0.002, 2)
		# Splintered ends, pale inside.
		for e: float in [-1.0, 1.0]:
			for q in 4:
				var y := r.randf_range(-t, t) * 0.7
				var x := r.randf_range(0.03, 0.11)
				s.tube([Vector3(e * (l / 2.0 - 0.01), y, lerpf(-w, w, (q + 0.5) / 4.0)), Vector3(e * (l / 2.0 + x), y * 1.4, lerpf(-w, w, (q + r.randf_range(0.2, 0.8)) / 4.0))], [minf(t, w / 4.0), 0.001], "#d9bb86:0.9:0:0.1", 5)
		out.append([s.mesh(), Vector3(r.randf_range(-0.3, 0.3) * z.x, r.randf_range(-0.3, 0.3) * z.y, r.randf_range(-0.3, 0.3) * z.z), Vector3(r.randf() * TAU, r.randf() * TAU, r.randf() * TAU)])
	return out
