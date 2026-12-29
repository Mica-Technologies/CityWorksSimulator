class_name TransferStation
extends Node3D
## The city's transfer station: a scale with its gatehouse at the drive, an open yard, and a tall building whose floor
## the trucks tip on. `build` puts one up on a lot found by tools/dpw/lots.mjs. In its own space the street is at +Z and
## the lot runs 64 metres back along -Z, 46 wide. It watches the truck it is given: weighs it in, sees where the load
## comes out, and weighs it out again.

signal weighed(which: String, kg: float)       # "in" or "out"
signal tipped(kg: float)                       # some of the load has come out on the floor
signal spilled(kg: float)                      # or somewhere else on the lot
signal ticket(t: Dictionary)                   # {gross, empty, net, ton}

const PER_TON := 74.0
const WIDE := 46.0
const DEEP := 64.0
const SCALE := Vector3(-15.5, 0.0, -14.5)       # the middle of the scale: 21 x 3.4 metres
const DOORS := [-1.5, 7.0, 15.5]
const LB := 2.2046                             # pounds in a kilogram
const FRONT := -38.0                           # where the building starts
const X0 := -7.0
const X1 := 21.5
const TALL := 9.4
const DOOR := Vector2(5.4, 7.3)

var street := ""
var truck: TrashTruck
var gross := 0.0                               # at the way in; 0 when it has not been weighed
var on_floor := 0.0                            # tipped since the way in
var stock := 9.0                               # cubic metres of the great pile
var display: Label3D
var _shown := ""
var _still := 0.0
var _done := false                             # what stands on the scale has been weighed
var _red: MeshInstance3D
var _green: MeshInstance3D
var _bank: MeshInstance3D
var _spotter: Human
var _loader: Node3D
var _blade: Node3D
var _heaps: Array[Node3D] = []                 # what has been tipped here and not been pushed back yet
var _push := {}                                # the pile being pushed: {node, from, t}
var _lamps: Array[Light3D] = []
var _hum := AudioStreamPlayer3D.new()
var _beep := AudioStreamPlayer3D.new()


## As the scale shows it, in steps of twenty.
static func pounds(kg: float) -> int:
	return roundi(kg * LB / 20.0) * 20


static func title() -> String:
	return Maps.city() + " Transfer Station"


## Where this map's station stands, or nothing.
static func lot(map_id: String) -> Dictionary:
	var f := "res://data/dpw/%s.json" % map_id
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
	return d.transfer if d is Dictionary else {}


static func build(parent: Node3D, d: Dictionary) -> TransferStation:
	var s := TransferStation.new()
	s.street = d.street
	var out := Vector3(d.out[0], 0, d.out[1]).normalized()
	s.transform = Transform3D(Basis.looking_at(out, Vector3.UP), Vector3(d.at[0], d.level, d.at[2]) + out * 8.5)
	s.set_meta("road", float(d.at[1]) - float(d.level))
	s.set_meta("low", float(d.low) - float(d.level))
	parent.add_child(s)
	return s


## The ground it covers, for the grass to keep off.
func rect() -> Rect2:
	var r := Rect2(global_position.x, global_position.z, 0, 0)
	for c: Vector3 in [Vector3(-WIDE / 2, 0, 0), Vector3(WIDE / 2, 0, 0), Vector3(-WIDE / 2, 0, -DEEP), Vector3(WIDE / 2, 0, -DEEP)]:
		var q := global_transform * c
		r = r.expand(Vector2(q.x, q.z))
	return r


## Where a truck stops to be weighed in, where it stands to tip, and where to walk about; with the way it faces.
func place(what: String) -> Transform3D:
	match what:
		"scale": return global_transform * Transform3D(Basis.IDENTITY, SCALE)
		"leave": return global_transform * Transform3D(Basis(Vector3.UP, PI), SCALE)
		"bay": return global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(DOORS[1], 0, FRONT - 1.5))
		"gate": return global_transform * Transform3D(Basis.IDENTITY, Vector3(SCALE.x, 0, 1.0))
	return global_transform


func _ready() -> void:
	add_to_group("dpw_station")
	var road: float = get_meta("road", -0.2)
	var low: float = get_meta("low", -0.6) - 0.5
	var body := StaticBody3D.new()
	add_child(body)
	_ground(body, road, low)
	_scale_and_gatehouse(body)
	_building(body)
	_bank = MeshInstance3D.new()
	add_child(_bank)
	_heap_up(0.0)
	_loader = _make_loader()
	_loader.position = Vector3(X0 + 3.4, 0, FRONT - 13.0)
	add_child(_loader)
	var baler := TrashBaler.new()
	baler.position = Vector3(X1 - 1.35, 0.012, FRONT - 7.6)
	add_child(baler)
	_solid(body, baler.position + Vector3(-0.8, 0, -4.6), baler.position + Vector3(0.8, 1.8, 4.0))
	_spotter = Human.make(41, "worker")
	_spotter.position = Vector3(DOORS[1] - 4.25, 0.0, FRONT + 1.6)
	_spotter.rotation.y = PI
	add_child(_spotter)
	_hum.stream = Motor.turning("m_truck_idle")
	_hum.unit_size = 4.0
	_hum.max_distance = 60.0
	_loader.add_child(_hum)
	_beep.stream = Sounds.small("beep")
	_beep.unit_size = 6.0
	_beep.position = Vector3(SCALE.x + 3.0, 2.5, SCALE.z)
	add_child(_beep)


func _solid(body: StaticBody3D, lo: Vector3, hi: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = hi - lo
	cs.shape = b
	cs.position = (lo + hi) / 2.0
	body.add_child(cs)
	return cs


func _slab(lo: Vector3, hi: Vector3, mat: String) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = hi - lo
	b.material = Mats.of(mat)
	mi.mesh = b
	mi.position = (lo + hi) / 2.0
	add_child(mi)


func _line(a: Vector3, b: Vector3, w: float, mat := "paint_yellow") -> void:
	var mi := MeshInstance3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(w, 0.006, a.distance_to(b))
	q.material = Mats.of(mat)
	mi.mesh = q
	mi.position = (a + b) / 2.0 + Vector3(0, 0.004, 0)
	mi.rotation.y = atan2(b.x - a.x, b.z - a.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _ground(body: StaticBody3D, road: float, low: float) -> void:
	var w := WIDE / 2.0
	_slab(Vector3(-w, low, -DEEP), Vector3(w, 0, 0), "asphalt")
	_solid(body, Vector3(-w, low, -DEEP), Vector3(w, 0, 0))
	# The drive over the sidewalk, down to the street.
	var x0 := SCALE.x - 5.6
	var x1 := SCALE.x + 5.6
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := [Vector2(0.02, 0.0), Vector2(2.6, 0.0), Vector2(3.9, road + 0.012), Vector2(3.9, low)]
	var shape := PackedVector3Array()
	for i in 3:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var n := Vector3(0, b.x - a.x, a.y - b.y).normalized()
		for p: Vector3 in [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, a.y, a.x), Vector3(x1, b.y, b.x), Vector3(x0, b.y, b.x)]:
			s.set_normal(n)
			s.set_uv(Vector2(p.x, p.z))
			s.add_vertex(p)
			shape.append(p)
	for e: float in [x0, x1]:
		var out := Vector3(signf(e - SCALE.x), 0, 0)
		var pts := [Vector3(e, 0, 0), Vector3(e, 0, 2.6), Vector3(e, road, 3.9), Vector3(e, low, 3.9), Vector3(e, low, 0)]
		for i in range(1, 4):
			var t := [pts[0], pts[i], pts[i + 1]]
			if out.x > 0.0:
				t.reverse()
			for p: Vector3 in t:
				s.set_normal(out)
				s.set_uv(Vector2(p.z, p.y))
				s.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = s.commit()
	mi.material_override = Mats.of("concrete")
	add_child(mi)
	var tri := ConcavePolygonShape3D.new()
	tri.backface_collision = true
	tri.set_faces(shape)
	var cs := CollisionShape3D.new()
	cs.shape = tri
	body.add_child(cs)
	# Fence round the lot, with the drive left open.
	var f := Solid.new()
	var run := func(a: Vector3, b: Vector3) -> void:
		var n := int(ceilf(a.distance_to(b) / 3.0))
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			f.rod(p + Vector3(0, -0.05, 0), p + Vector3(0, 2.15, 0), 0.030, "steel", 8)
			f.turned(p + Vector3(0, 2.15, 0), Vector3.UP, [Vector2(0.036, 0.0), Vector2(0.026, 0.03), Vector2(0.0, 0.04)], "steel", 8)
		f.rod(a + Vector3(0, 2.08, 0), b + Vector3(0, 2.08, 0), 0.020, "steel", 6)
		f.rod(a + Vector3(0, 0.08, 0), b + Vector3(0, 0.08, 0), 0.008, "steel", 5)
		_mesh_fence(a, b)
		var mid := (a + b) / 2.0
		var c := _solid(body, Vector3(-0.04, 0, -a.distance_to(b) / 2.0), Vector3(0.04, 2.1, a.distance_to(b) / 2.0))
		c.position = mid + Vector3(0, 1.05, 0)
		c.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var e := w - 0.25
	run.call(Vector3(-e, 0, -0.3), Vector3(-e, 0, -DEEP + 0.3))
	run.call(Vector3(-e, 0, -DEEP + 0.3), Vector3(e, 0, -DEEP + 0.3))
	run.call(Vector3(e, 0, -DEEP + 0.3), Vector3(e, 0, -0.3))
	run.call(Vector3(e, 0, -0.3), Vector3(x1, 0, -0.3))
	f.node(self, 0.3)
	for g: float in [-1.3, 1.3]:
		_line(Vector3(SCALE.x + g * 1.45, 0, -2.5), Vector3(SCALE.x + g * 1.45, 0, -3.8), 0.12)
	_line(Vector3(SCALE.x - 1.9, 0, -2.6), Vector3(SCALE.x + 1.9, 0, -2.6), 0.4, "paint_white")
	for d: float in DOORS:
		for g: float in [-1.0, 1.0]:
			_line(Vector3(d + g * 2.5, 0, FRONT + 12.0), Vector3(d + g * 2.5, 0, FRONT + 0.4), 0.13)


## Chain link: a tile of crossed wires, cut out.
static var _link: StandardMaterial3D

func _mesh_fence(a: Vector3, b: Vector3) -> void:
	if _link == null:
		var im := Image.create(64, 64, true, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := minf(absf(fposmod(float(x + y), 64.0) - 32.0), absf(fposmod(float(x - y), 64.0) - 32.0))
				im.set_pixel(x, y, Color(0.62, 0.64, 0.65, 1.0 if d < 3.2 else 0.0))
		im.generate_mipmaps()
		_link = StandardMaterial3D.new()
		_link.albedo_texture = ImageTexture.create_from_image(im)
		_link.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_link.cull_mode = BaseMaterial3D.CULL_DISABLED
		_link.metallic = 0.5
		_link.roughness = 0.5
		_link.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var l := a.distance_to(b)
	var q := QuadMesh.new()
	q.size = Vector2(l, 2.0)
	var m := _link.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(l / 0.08, 2.0 / 0.08, 1)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = (a + b) / 2.0 + Vector3(0, 1.08, 0)
	mi.rotation.y = atan2(b.x - a.x, b.z - a.z) + PI / 2.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	add_child(mi)


func _lettering(parent: Node3D, text: String, at: Vector3, height: float, col := Color(0.92, 0.93, 0.92), yaw := 0.0, reach := 180.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.display_font()
	l.font_size = 96
	l.pixel_size = height / 70.0
	l.outline_size = 0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.position = at
	l.rotation.y = yaw
	l.visibility_range_end = reach
	parent.add_child(l)
	return l


func _scale_and_gatehouse(body: StaticBody3D) -> void:
	var s := Solid.new()
	var c := SCALE
	# The deck: steel plates between concrete sides, level with the yard, and rails to keep a truck on it.
	for i in 6:
		var z := c.z - 10.5 + 3.5 * i
		s.span(Vector3(c.x - 1.7, 0.0, z + 0.015), Vector3(c.x + 1.7, 0.016, z + 3.485), "worn", 0.004)
		for x: float in [-1.2, -0.4, 0.4, 1.2]:
			s.span(Vector3(c.x + x - 0.02, 0.014, z + 0.2), Vector3(c.x + x + 0.02, 0.022, z + 3.3), "steel", 0.0)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(c.x + e * 1.86 - 0.12, -0.05, c.z - 10.6), Vector3(c.x + e * 1.86 + 0.12, 0.03, c.z + 10.6), "concrete", 0.01)
		s.rod(Vector3(c.x + e * 1.95, 0.42, c.z - 9.6), Vector3(c.x + e * 1.95, 0.42, c.z + 9.6), 0.055, "yellow", 12)
		for i in 5:
			var z := c.z - 9.6 + 4.8 * i
			s.rod(Vector3(c.x + e * 1.95, 0, z), Vector3(c.x + e * 1.95, 0.42, z), 0.055, "yellow", 12)
	# The gatehouse on its island.
	var g := Vector3(c.x + 4.3, 0.0, c.z)
	s.span(g + Vector3(-1.55, -0.02, -3.0), g + Vector3(1.55, 0.15, 3.0), "concrete", 0.03)
	_solid(body, g + Vector3(-1.3, 0, -2.0), g + Vector3(1.3, 2.9, 2.0))
	for q: Array in [[-1.25, -1.95, 1.25, -1.87], [-1.25, 1.87, 1.25, 1.95], [-1.25, -1.95, -1.17, 1.95], [1.17, -1.95, 1.25, 1.95]]:
		s.span(g + Vector3(q[0], 0.15, q[1]), g + Vector3(q[2], 1.05, q[3]), "siding", 0.01)
		s.span(g + Vector3(q[0], 2.25, q[1]), g + Vector3(q[2], 2.75, q[3]), "siding", 0.01)
	for x: float in [-1.21, 1.21]:
		for z: float in [-1.91, -0.6, 0.7, 1.91]:
			s.span(g + Vector3(x - 0.045, 1.05, z - 0.045), g + Vector3(x + 0.045, 2.25, z + 0.045), "trim", 0.006)
	s.span(g + Vector3(-1.60, 2.75, -2.35), g + Vector3(1.60, 2.90, 2.35), "roof", 0.03)
	s.span(g + Vector3(-1.05, 1.00, -1.8), g + Vector3(-0.45, 1.05, 1.8), "dash", 0.01)
	s.span(g + Vector3(-0.85, 1.05, -0.35), g + Vector3(-0.80, 1.42, 0.25), "trim", 0.01)
	s.node(self, 0.5)
	var w := Solid.new()
	for x: float in [-1.21, 1.21]:
		w.span(g + Vector3(x - 0.004, 1.05, -1.86), g + Vector3(x + 0.004, 2.25, 1.86), "white", 0.0)
	for z: float in [-1.91, 1.91]:
		w.span(g + Vector3(-1.16, 1.05, z - 0.004), g + Vector3(1.16, 2.25, z + 0.004), "white", 0.0)
	w.node(self, 0.1, Solid.glass())
	var clerk := Human.make(77, "office")
	clerk.position = g + Vector3(-0.05, 0.15, 0.55)
	clerk.rotation.y = PI / 2.0
	add_child(clerk)
	# The figures a driver reads from the cab, and the lights at both ends.
	var p := Solid.new()
	p.span(g + Vector3(-1.72, 2.15, -3.62), g + Vector3(-0.42, 2.80, -3.42), "black", 0.02)
	p.rod(g + Vector3(-1.07, 0, -3.52), g + Vector3(-1.07, 2.2, -3.52), 0.05, "steel", 12)
	for z: float in [c.z - 11.4, c.z + 11.4]:
		p.rod(Vector3(c.x + 2.45, 0, z), Vector3(c.x + 2.45, 2.5, z), 0.045, "steel", 12)
		p.span(Vector3(c.x + 2.30, 2.15, z - 0.12), Vector3(c.x + 2.60, 2.85, z + 0.12), "black", 0.03)
	p.node(self, 0.3)
	display = Label3D.new()
	display.font = UI.meter_font()
	display.font_size = 64
	display.pixel_size = 0.0036
	display.outline_size = 0
	display.modulate = Color(1.0, 0.36, 0.10)
	display.position = g + Vector3(-1.07, 2.475, -3.41)
	display.visibility_range_end = 70.0
	add_child(display)
	var back := display.duplicate() as Label3D
	back.position.z -= 0.22
	back.rotation.y = PI
	display.add_to_group("scale_figures")
	back.add_to_group("scale_figures")
	add_child(back)
	_red = _lamp(Color(1.0, 0.06, 0.03))
	_green = _lamp(Color(0.05, 1.0, 0.35))
	for i in 2:
		var z := c.z + 11.4 if i == 0 else c.z - 11.4
		var e := 1.0 if i == 0 else -1.0
		for q: Array in [[_red, 2.66], [_green, 2.34]]:
			var n := MeshInstance3D.new()
			n.mesh = (q[0] as MeshInstance3D).mesh
			n.position = Vector3(c.x + 2.45, q[1], z + e * 0.125)
			n.rotation.x = e * PI / 2.0
			(q[0] as MeshInstance3D).add_child(n)
	add_child(_red)
	add_child(_green)
	# Its name at the drive, on two posts.
	var b := Solid.new()
	var at := Vector3(c.x + 9.5, 0, 0.9)
	for x: float in [-2.1, 2.1]:
		b.span(at + Vector3(x - 0.06, 0, -0.06), at + Vector3(x + 0.06, 2.5, 0.06), "frame", 0.01)
	b.span(at + Vector3(-2.5, 1.0, -0.05), at + Vector3(2.5, 2.4, 0.05), "#1d4a38:0.5:0:0.5", 0.02)
	b.node(self, 0.25)
	_lettering(self, "TRANSFER STATION", at + Vector3(0, 1.98, 0.056), 0.40)
	_lettering(self, "CITY OF %s   SOLID WASTE\nALL TRUCKS STOP ON THE SCALE" % Maps.city().to_upper(), at + Vector3(0, 1.42, 0.056), 0.17)


func _lamp(col: Color) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = 0.10
	c.bottom_radius = 0.10
	c.height = 0.03
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 0.3
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.0
	c.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.layers = 0
	return mi


func _building(body: StaticBody3D) -> void:
	var s := Solid.new()
	var z0 := FRONT
	var z1 := -DEEP + 1.2
	var hw := DOOR.x / 2.0
	const BASE := 2.6                        # the push walls of concrete
	# Side and back walls, ribbed steel over concrete.
	_solid(body, Vector3(X0 - 0.3, 0, z1 - 0.3), Vector3(X0 + 0.15, TALL, z0))
	_solid(body, Vector3(X1 - 0.15, 0, z1 - 0.3), Vector3(X1 + 0.3, TALL, z0))
	_solid(body, Vector3(X0, 0, z1 - 0.3), Vector3(X1, TALL, z1 + 0.15))
	_solid(body, Vector3(X0, TALL, z1), Vector3(X1, TALL + 0.3, z0))
	var ribs := func(a: Vector3, b: Vector3, out: Vector3) -> void:
		s.span(Vector3(minf(a.x, b.x), 0, minf(a.z, b.z)) - out.abs() * 0.15, Vector3(maxf(a.x, b.x), BASE, maxf(a.z, b.z)) + out.abs() * 0.15, "concrete", 0.02)
		s.span(Vector3(minf(a.x, b.x), BASE, minf(a.z, b.z)) - out.abs() * 0.04, Vector3(maxf(a.x, b.x), TALL, maxf(a.z, b.z)) + out.abs() * 0.04, "siding", 0.0)
		var l := a.distance_to(b)
		for i in int(l / 0.45):
			var p := a.lerp(b, (i + 0.5) * 0.45 / l) + out * 0.055
			s.span(p + Vector3(-0.05, BASE + 0.02, -0.05) * (Vector3.ONE - out.abs() * 0.4), p + Vector3(0.05, 0, 0.05) * (Vector3.ONE - out.abs() * 0.4) + Vector3(0, TALL - 0.05, 0), "siding", 0.0)
	ribs.call(Vector3(X0, 0, z1), Vector3(X0, 0, z0), Vector3.LEFT)
	ribs.call(Vector3(X1, 0, z1), Vector3(X1, 0, z0), Vector3.RIGHT)
	ribs.call(Vector3(X0, 0, z1), Vector3(X1, 0, z1), Vector3.FORWARD)
	# The front: piers between the doors, and the wall over them.
	var edges := [X0]
	for d: float in DOORS:
		edges.append(d - hw)
		edges.append(d + hw)
	edges.append(X1)
	for i in range(0, edges.size(), 2):
		var a: float = edges[i]
		var b: float = edges[i + 1]
		_solid(body, Vector3(a, 0, z0 - 0.2), Vector3(b, TALL, z0 + 0.2))
		s.span(Vector3(a, 0, z0 - 0.18), Vector3(b, BASE, z0 + 0.18), "concrete", 0.02)
		s.span(Vector3(a, BASE, z0 - 0.06), Vector3(b, DOOR.y, z0 + 0.06), "siding", 0.0)
		for e: float in [a, b]:
			s.span(Vector3(e - 0.09, 0, z0 - 0.24), Vector3(e + 0.09, DOOR.y, z0 + 0.24), "yellow", 0.02)
	s.span(Vector3(X0, DOOR.y, z0 - 0.06), Vector3(X1, TALL + 0.5, z0 + 0.06), "siding", 0.0)
	for i in int((X1 - X0) / 0.45):
		var x := X0 + 0.22 + i * 0.45
		s.span(Vector3(x - 0.05, DOOR.y + 0.02, z0 + 0.05), Vector3(x + 0.05, TALL + 0.45, z0 + 0.085), "siding", 0.0)
	_solid(body, Vector3(X0, DOOR.y, z0 - 0.2), Vector3(X1, TALL, z0 + 0.2))
	s.span(Vector3(X0 - 0.1, TALL + 0.42, z0 - 0.12), Vector3(X1 + 0.1, TALL + 0.55, z0 + 0.14), "#1d4a38:0.5:0:0.5", 0.01)
	# Posts at the door sides to keep trucks off them, the rolled doors above.
	for d: float in DOORS:
		for e: float in [-1.0, 1.0]:
			s.rod(Vector3(d + e * (hw + 0.42), 0, z0 + 0.75), Vector3(d + e * (hw + 0.42), 1.25, z0 + 0.75), 0.10, "yellow", 14)
			_solid(body, Vector3(d + e * (hw + 0.42) - 0.1, 0, z0 + 0.65), Vector3(d + e * (hw + 0.42) + 0.1, 1.25, z0 + 0.85))
		s.rod(Vector3(d - hw - 0.1, DOOR.y + 0.35, z0 - 0.45), Vector3(d + hw + 0.1, DOOR.y + 0.35, z0 - 0.45), 0.30, "steel", 18)
	# The frame inside, and the roof with strips that let the day in.
	for i in 5:
		var z := lerpf(z0 - 0.5, z1 + 0.5, i / 4.0)
		for x: float in [X0 + 0.32, X1 - 0.32]:
			s.span(Vector3(x - 0.13, BASE, z - 0.12), Vector3(x + 0.13, TALL, z + 0.12), "frame", 0.01)
		s.span(Vector3(X0, TALL - 0.62, z - 0.10), Vector3(X1, TALL - 0.10, z + 0.10), "frame", 0.01)
	var strip := 0
	var x := X0
	while x < X1 - 0.1:
		var light := strip % 4 == 2
		if not light:
			s.span(Vector3(x, TALL, z1), Vector3(minf(X1, x + 1.9), TALL + 0.10, z0), "roof", 0.0)
		x += 1.9
		strip += 1
	s.node(self, 0.6)
	var g := Solid.new()
	x = X0 + 3.8
	while x < X1 - 0.1:
		g.span(Vector3(x, TALL + 0.02, z1), Vector3(minf(X1, x + 1.9), TALL + 0.06, z0), "white", 0.0)
		x += 7.6
	g.node(self, 0.5, Solid.glass()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The tipping floor.
	_slab(Vector3(X0, -0.2, z1), Vector3(X1, 0.012, z0 + 0.3), "concrete")
	for d in DOORS.size():
		_lettering(self, str(d + 1), Vector3(DOORS[d], DOOR.y + 1.2, z0 + 0.10), 1.0)
	_lettering(self, "SPOTTER DIRECTS ALL BACKING     TAILGATE DOWN BEFORE YOU LEAVE", Vector3((X0 + X1) / 2.0, DOOR.y + 0.34, z0 + 0.10), 0.36, Color(0.96, 0.82, 0.25))
	for i in 2:
		for k in 2:
			var o := OmniLight3D.new()
			o.position = Vector3(lerpf(X0, X1, 0.27 + 0.46 * k), TALL - 1.0, lerpf(z0, z1, 0.28 + 0.46 * i))
			o.omni_range = 17.0
			o.light_energy = 3.4
			o.light_color = Color(1.0, 0.95, 0.86)
			o.light_specular = 0.3
			o.distance_fade_enabled = true
			o.distance_fade_begin = 120.0
			o.distance_fade_length = 40.0
			add_child(o)
			_lamps.append(o)
			var q := Solid.new()
			q.turned(o.position + Vector3(0, 0.25, 0), Vector3.DOWN, [Vector2(0.0, -0.1), Vector2(0.10, -0.1), Vector2(0.28, 0.12), Vector2(0.26, 0.12), Vector2(0.0, 0.0)], "white", 18)
			q.node(self, 0.2).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The great pile against the back wall grows with what is tipped.
func _heap_up(m3: float) -> void:
	stock = minf(160.0, stock + m3)
	var v := 40.0 + stock
	_bank.mesh = TrashFx.heap(v, 12, 0.72)
	TrashFx.dress(_bank, v, 12)
	var box := _bank.mesh.get_aabb()
	_bank.position = Vector3(DOORS[1] + 1.0, 0.0, -DEEP + 1.4 + box.size.z * 0.40)
	_bank.scale = Vector3(minf(1.7, (X1 - X0 - 2.0) / box.size.x), 1.0, 1.0)


# ---------------------------------------------------------------- the wheel loader that pushes it back

func _make_loader() -> Node3D:
	var root := Node3D.new()
	var s := Solid.new()
	const Y := "#d99a12:0.42:0:0.9"
	for z: float in [-1.45, 1.45]:
		for e: float in [-1.0, 1.0]:
			s.turned(Vector3(e * 1.02, 0.78, z), Vector3.RIGHT * e, [Vector2(0.30, -0.28), Vector2(0.70, -0.28), Vector2(0.77, -0.20), Vector2(0.78, 0.0), Vector2(0.77, 0.20), Vector2(0.70, 0.28), Vector2(0.42, 0.28), Vector2(0.38, 0.16), Vector2(0.0, 0.16)], "rubber", 28)
			s.turned(Vector3(e * 1.02, 0.78, z), Vector3.RIGHT * e, [Vector2(0.40, 0.20), Vector2(0.30, 0.17), Vector2(0.14, 0.24), Vector2(0.0, 0.25)], Y, 20)
			for i in 20:
				var a := TAU * i / 20.0
				s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(e * 1.02, 0.78 + cos(a) * 0.785, z + sin(a) * 0.785)), Vector3(0.24, 0.022, 0.05), "rubber", 0.01)
	s.box(Vector3(0, 0.95, 0.1), Vector3(0.62, 0.28, 1.9), "frame", 0.05)
	s.box(Vector3(0, 1.62, 1.55), Vector3(0.80, 0.52, 1.05), Y, 0.14)
	for i in 6:
		s.box(Vector3(0, 1.35 + i * 0.11, 2.615), Vector3(0.55, 0.018, 0.012), "black", 0.004)
	s.rod(Vector3(0.45, 2.1, 1.7), Vector3(0.45, 2.9, 1.75), 0.055, "black", 12)
	for x: float in [-0.68, 0.68]:
		for z: float in [-0.55, 0.42]:
			s.box(Vector3(x, 2.55, z), Vector3(0.045, 0.62, 0.045), "black", 0.02)
	s.box(Vector3(0, 1.72, -0.06), Vector3(0.74, 0.26, 0.56), Y, 0.05)
	s.box(Vector3(0, 3.20, -0.06), Vector3(0.80, 0.06, 0.66), Y, 0.05)
	s.box(Vector3(0, 2.15, 0.28), Vector3(0.26, 0.32, 0.08), "seat", 0.05)
	s.turned(Vector3(0.3, 3.26, 0.2), Vector3.UP, [Vector2(0.07, 0.0), Vector2(0.07, 0.10), Vector2(0.03, 0.13), Vector2(0.0, 0.13)], "orange", 14)
	s.node(root, 0.75)
	var g := Solid.new()
	g.box(Vector3(0, 2.56, -0.57), Vector3(0.64, 0.56, 0.006), "white", 0.0)
	for x: float in [-0.70, 0.70]:
		g.box(Vector3(x, 2.56, -0.06), Vector3(0.006, 0.56, 0.44), "white", 0.0)
	g.node(root, 0.3, Solid.glass())
	_blade = Node3D.new()
	_blade.position = Vector3(0, 1.45, -1.1)
	root.add_child(_blade)
	var b := Solid.new()
	for x: float in [-0.48, 0.48]:
		b.tube([Vector3(x, 0.25, 0.4), Vector3(x, 0.15, -0.9), Vector3(x, -0.85, -1.75)], 0.10, Y, 10)
		b.rod(Vector3(x * 0.6, -0.30, 0.2), Vector3(x * 0.6, -0.25, -0.9), 0.06, "rod", 12)
	var line := [Vector2(-1.75, -0.02), Vector2(-1.72, -0.70), Vector2(-1.95, -1.12), Vector2(-2.35, -1.36), Vector2(-3.0, -1.42)]
	b.sheet(line, -1.42, 1.42, 0.05, Y)
	for x: float in [-1.42, 1.38]:
		b.plate(PackedVector2Array([Vector2(-1.75, -0.02), Vector2(-3.0, -1.42), Vector2(-2.35, -1.36), Vector2(-1.95, -1.12), Vector2(-1.72, -0.70)]), x, x + 0.04, Y)
	for i in 9:
		b.box(Vector3(-1.32 + i * 0.33, -1.41, -3.05), Vector3(0.05, 0.02, 0.12), "steel", 0.01)
	b.node(_blade, 0.8)
	return root


# ---------------------------------------------------------------- the day there

func attach(t: TrashTruck) -> void:
	if truck == t:
		return
	if truck and is_instance_valid(truck):
		truck.dumped.disconnect(_dumped)
	truck = t
	truck.dumped.connect(_dumped)
	gross = 0.0
	on_floor = 0.0


func on_scale() -> bool:
	if truck == null or not is_instance_valid(truck):
		return false
	var at := to_local(truck.global_position) - SCALE
	return absf(at.x) < 0.95 and absf(at.z) < 10.5 - float(truck.p.l) + 0.9 and absf((global_basis.inverse() * -truck.global_basis.z).x) < 0.12


## Inside the building, or so near its doors that what comes out lands on the floor.
func over_floor(at: Vector3) -> bool:
	var q := to_local(at)
	return q.x > X0 and q.x < X1 and q.z < FRONT + 0.6 and q.z > -DEEP


func _dumped(kg: float, at: Vector3) -> void:
	var q := to_local(at)
	if absf(q.x) > WIDE or q.z > 20.0 or q.z < -DEEP - 10.0:
		return
	if over_floor(at):
		on_floor += kg
		# Kept here: an empty truck thinks no more of the heap behind it.
		var heap := truck.pile()
		if heap and heap not in _heaps:
			_heaps.append(heap)
		tipped.emit(kg)
	else:
		spilled.emit(kg)


func _process(delta: float) -> void:
	var on := on_scale()
	if on and absf(truck.speed) < 0.15:
		_still += delta
	else:
		_still = 0.0
	if not on:
		_done = false
	var kg := truck.packer.gross() + (85.0 if truck.driver else 0.0) if on else 0.0
	kg = roundf(kg / 20.0) * 20.0
	if on and _still > 1.6 and not _done:
		_done = true
		_beep.play()
		if gross == 0.0 or on_floor < 1.0:
			gross = kg
			on_floor = 0.0
			weighed.emit("in", kg)
		else:
			var t := {"gross": gross, "empty": kg, "net": maxf(0.0, gross - kg)}
			t.ton = t.net / 907.0
			gross = 0.0
			on_floor = 0.0
			weighed.emit("out", kg)
			ticket.emit(t)
	var text := "%5d lb" % pounds(kg * (0.0 if _still == 0.0 and not _done else (1.0 if _done or _still > 0.9 else _still / 0.9)))
	if text != _shown:
		_shown = text
		get_tree().set_group("scale_figures", "text", text)
	var go := _done or not on
	for q: Array in [[_red, not go], [_green, go]]:
		for n: MeshInstance3D in (q[0] as Node).get_children():
			n.transparency = 0.0 if q[1] else 0.93
	_spot(delta)
	_shove(delta)


## The spotter faces the truck, and has a hand out while it backs.
func _spot(delta: float) -> void:
	if truck == null or not is_instance_valid(truck):
		_spotter.stand(delta)
		return
	var at := to_local(truck.global_position)
	var to := at - _spotter.position
	if to.length() < 34.0:
		_spotter.rotation.y = lerp_angle(_spotter.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 2.0))
	if truck.backing and to.length() < 22.0:
		_spotter.aim(delta)
	else:
		_spotter.stand(delta)


## Once the truck has gone from the door, the loader pushes what it left up to the great pile.
func _shove(delta: float) -> void:
	if _push.is_empty():
		_hum.stop()
		if _heaps.is_empty():
			return
		var here := is_instance_valid(truck)
		if here and to_local(truck.global_position).z <= FRONT + 9.0 and absf(to_local(truck.global_position).x) < WIDE:
			return
		var next: Variant = _heaps.pop_front()
		if is_instance_valid(next):
			var n: MeshInstance3D = next
			if here and truck.pile() == n:
				truck.leave_pile()
			_push = {"node": n, "t": 0.0, "home": _loader.transform, "from": to_local(n.global_position), "m3": float(n.get_meta("m3", 1.0))}
			_hum.play()
		return
	var there: bool = is_instance_valid(_push.node)
	if not there and _push.t < 11.0:
		_loader.transform = _push.home
		_push = {}
		return
	var n: Node3D = _push.node if there else null
	_push.t += delta
	var t: float = _push.t
	var from: Vector3 = _push.from
	var home: Transform3D = _push.home
	var reach := pow(float(_push.m3) / 1.7, 1.0 / 3.0) * 2.4
	var start := Vector3(from.x, 0, minf(FRONT - 2.0, from.z + reach + 3.2))
	var end := Vector3(from.x, 0, _bank.position.z + 7.5)
	var at: Vector3
	var yaw := 0.0
	if t < 5.0:
		at = home.origin.lerp(start, smoothstep(0.0, 5.0, t))
		yaw = lerp_angle(home.basis.get_euler().y, 0.0, smoothstep(3.0, 5.0, t))
	elif t < 11.0:
		at = start.lerp(end, smoothstep(5.0, 11.0, t))
		var pushed := minf(0.0, at.z - 3.2 - reach * 0.75 - from.z)
		n.position = n.get_parent_node_3d().global_transform.affine_inverse() * (global_transform * (Vector3(from.x, 0.012, from.z + pushed)))
		n.scale = Vector3.ONE * lerpf(1.0, 0.55, smoothstep(9.0, 11.0, t))
	elif t < 17.0:
		if n and not n.is_queued_for_deletion():
			_heap_up(float(_push.m3) * 0.6)
			n.queue_free()
		at = end.lerp(home.origin, smoothstep(11.0, 17.0, t))
		yaw = 0.0
	else:
		_loader.transform = home
		_push = {}
		return
	_blade.rotation.x = -0.35 * (1.0 - smoothstep(3.5, 5.0, t)) if t < 11.0 else -0.35 * smoothstep(11.0, 12.5, t)
	_loader.transform = Transform3D(Basis(Vector3.UP, yaw), at)
