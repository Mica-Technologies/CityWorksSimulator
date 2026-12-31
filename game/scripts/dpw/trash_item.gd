class_name TrashItem
extends RigidBody3D
## One thing at the kerb: a bag, a box, a sofa, or something that must not go in the truck. It can be picked up,
## dragged, thrown and crushed. KINDS says how heavy, how strong and how each one gives way.

## size in metres; kg lightest and heaviest; kn what it takes to crush it; snap how far in before it breaks; need how many
## cycles; left what is left of its volume; how it breaks: "bag", "card", "wood", "glass", "soft", "metal", "paint",
## "gas", "acid", "tin", "wet"; no: why it is not taken; bulky: needs a paid sticker; stream: recycling goes in blue carts.
const KINDS := {
	"bag": {"name": "Black bag", "size": Vector3(0.52, 0.56, 0.50), "kg": [5.0, 14.0], "kn": 1.0, "snap": 0.30, "left": 0.24, "how": "bag"},
	"bag_white": {"name": "Kitchen bag", "size": Vector3(0.42, 0.46, 0.40), "kg": [3.0, 8.0], "kn": 0.8, "snap": 0.26, "left": 0.22, "how": "bag"},
	"bag_leaf": {"name": "Leaf bag", "size": Vector3(0.40, 0.82, 0.34), "kg": [8.0, 18.0], "kn": 1.0, "snap": 0.30, "left": 0.40, "how": "card", "green": true},
	"branches": {"name": "Bundle of branches", "size": Vector3(1.05, 0.30, 0.34), "kg": [5.0, 12.0], "m3": 0.06, "kn": 5.0, "snap": 0.30, "left": 0.30, "how": "wood", "green": true},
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
	"table": {"name": "Kitchen table", "size": Vector3(1.30, 0.74, 0.75), "kg": [14.0, 24.0], "m3": 0.36, "kn": 9.0, "snap": 0.26, "left": 0.14, "how": "wood", "bulky": true},
	"bookcase": {"name": "Bookcase", "size": Vector3(0.80, 1.70, 0.30), "kg": [22.0, 34.0], "kn": 11.0, "snap": 0.24, "left": 0.18, "how": "wood", "bulky": true},
	"pallet": {"name": "Pallet", "size": Vector3(1.20, 0.14, 1.00), "kg": [14.0, 22.0], "kn": 12.0, "snap": 0.30, "left": 0.40, "how": "wood"},
	"bicycle": {"name": "Old bicycle", "size": Vector3(1.64, 1.00, 0.54), "kg": [11.0, 16.0], "m3": 0.24, "kn": 7.0, "snap": 0.28, "left": 0.16, "how": "metal"},
	"bin": {"name": "Dented trash can", "size": Vector3(0.58, 0.74, 0.58), "kg": [4.0, 8.0], "kn": 5.0, "snap": 0.25, "left": 0.15, "how": "tin"},
	"pumpkin": {"name": "Old pumpkin", "size": Vector3(0.38, 0.32, 0.38), "kg": [5.0, 10.0], "kn": 1.5, "snap": 0.22, "left": 0.40, "how": "wet", "green": true},
	"cans": {"name": "Bag of cans", "size": Vector3(0.44, 0.50, 0.42), "kg": [2.0, 5.0], "kn": 1.5, "snap": 0.28, "left": 0.14, "how": "tin", "stream": "recycling"},
	"tyre": {"name": "Tire", "size": Vector3(0.64, 0.22, 0.64), "kg": [8.0, 11.0], "kn": 4.0, "snap": 0.60, "need": 2, "left": 0.55, "how": "soft"},
	"tv": {"name": "Television", "size": Vector3(1.10, 0.68, 0.16), "kg": [11.0, 17.0], "kn": 4.0, "snap": 0.16, "left": 0.35, "how": "glass", "no": "Screens go to the city's electronics day."},
	"battery": {"name": "Car battery", "size": Vector3(0.26, 0.20, 0.18), "kg": [15.0, 19.0], "kn": 8.0, "snap": 0.30, "left": 0.7, "how": "acid", "fire": 0.45, "no": "A car battery is lead and acid."},
	"paint": {"name": "Paint cans", "size": Vector3(0.36, 0.22, 0.20), "kg": [6.0, 10.0], "kn": 2.5, "snap": 0.22, "left": 0.5, "how": "paint", "no": "Wet paint runs out of the truck and down the street."},
	"propane": {"name": "Propane tank", "size": Vector3(0.31, 0.46, 0.31), "kg": [8.0, 15.0], "kn": 30.0, "snap": 0.34, "left": 0.7, "how": "gas", "fire": 0.9, "no": "A gas cylinder can burst when it's crushed."},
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
	if kind in ["bag", "bag_white", "cans", "pumpkin"]:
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
	max_contacts_reported = 32       # all there can be: see wreck.gd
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
	_hit.pitch_scale = Dice.looks.randf_range(0.88, 1.14)
	_hit.play()


func words() -> String:
	return KINDS[kind].name


func interaction_text() -> String:
	if tagged:
		return "%s, tagged: not taken" % words()
	var w := "%s, %.0f lb" % [words(), kg * TransferStation.LB]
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


static func _bag(s: Solid, z: Vector3, col: String, n: int, tie := "#b8281e:0.4") -> void:
	var f := FastNoiseLite.new()
	f.seed = n + 3
	f.frequency = 2.3
	var fine := FastNoiseLite.new()
	fine.seed = n + 9
	fine.frequency = 7.5
	# Some are stuffed, some half empty and slack.
	var full: float = [1.0, 0.90, 0.97, 0.84][n]
	var h := Vector3(z.x, z.y * 0.80 * full, z.z) / 2.0
	var low := -z.y / 2.0
	var warp := func(p: Vector3) -> Vector3:
		var d := p.normalized()
		var q := p + d * (f.get_noise_3dv(p) * 0.085 + absf(fine.get_noise_3dv(p)) * (0.040 + 0.16 * (1.0 - full)))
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
	var top := low + h.y * 2.0
	s.tube([Vector3(0, top - 0.05, 0), Vector3(0, top + 0.005, 0), Vector3(0.004, top + 0.03, 0), Vector3(0.012, top + 0.085, 0.008)], [0.060, 0.026, 0.022, 0.050], col, 9)
	for e: float in [-1.0, 1.0]:
		s.box(Transform3D(Basis(Vector3.BACK, e * 0.8), Vector3(e * 0.045, top + 0.075, 0)), Vector3(0.018, 0.055, 0.005), tie if n % 2 else col, 0.004, 2)
	if n % 2:
		s.turned(Vector3(0, top + 0.012, 0), Vector3.UP, [Vector2(0.030, -0.008), Vector2(0.033, 0.0), Vector2(0.030, 0.008)], tie, 10)
	if n == 3:
		# This one has torn: paper and a wrapper hang out of its side.
		for i in 6:
			var a := 0.9 + i * 0.17
			var b := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.9 + 0.35 * (i % 3))
			s.box(Transform3D(b, Vector3(cos(a) * h.x * 0.98, low + h.y * (0.75 + 0.13 * (i % 3)), sin(a) * h.z * 0.98)), Vector3(0.055, 0.002, 0.038), ["#e6e3da:0.9", "#b3372a:0.4", "#cbb089:0.9", "#dfe4e6:0.8", "#3c6ea0:0.4", "#d9b43a:0.5"][i], 0.0, 3, func(p: Vector3) -> Vector3: return p + Vector3(0, 0.014 * sin(p.x * 60.0 + i), 0))


static func _draw(s: Solid, k: String, n: int) -> void:
	if k in TrashBreak.MADE:
		TrashBreak.whole(s, k, n)
		return
	var z: Vector3 = KINDS[k].size
	var h := z / 2.0
	var r := RandomNumberGenerator.new()
	r.seed = n * 31 + 5
	match k:
		"bag": _bag(s, z, ["#101012:0.24:0:0.3", "#2a2d33:0.30:0:0.3", "#0d0e10:0.22:0:0.3", "#17301f:0.28:0:0.3"][n], n, "#d9b01e:0.4")
		"bag_white": _bag(s, z, ["#dcdcd6:0.34:0:0.6", "#ece9df:0.36:0:0.6", "#b9c9d2:0.30:0:0.6", "#d9d2bd:0.38:0:0.6"][n], n)
		"cans": _bag(s, z, ["#5f86a8:0.22:0:0.3", "#6c93b4:0.24:0:0.3", "#587d9e:0.22:0:0.3", "#7aa0bd:0.24:0:0.3"][n], n)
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
		"tyre":
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.195, -h.y + 0.03), Vector2(0.24, -h.y), Vector2(0.285, -h.y + 0.005), Vector2(0.314, -h.y + 0.04), Vector2(0.32, -0.04), Vector2(0.32, 0.04), Vector2(0.314, h.y - 0.04), Vector2(0.285, h.y - 0.005), Vector2(0.24, h.y), Vector2(0.195, h.y - 0.03)], "#161617:0.93:0:0.9", 36)
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.196, h.y - 0.03), Vector2(0.27, h.y - 0.05), Vector2(0.285, 0.0), Vector2(0.27, -h.y + 0.05), Vector2(0.196, -h.y + 0.03)], "#0c0c0d:0.95:0:0.5", 36)
			for g: float in [-0.05, 0.0, 0.05]:
				s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.3215, g - 0.005), Vector2(0.3215, g + 0.005)], "#050505:0.95", 36)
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
