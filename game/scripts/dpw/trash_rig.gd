class_name TrashRig
extends Node3D
## A garbage truck to look at: its parts hung where they belong and moved as a Packer says. Also shows what is in the
## hopper being crushed, and what is already in the body.

const LAMP := {"head": [Color(1.0, 0.96, 0.88), Color(0.85, 0.87, 0.86)], "tail": [Color(1.0, 0.03, 0.02), Color(0.30, 0.012, 0.010)], "brake": [Color(1.0, 0.03, 0.02), Color(0.30, 0.012, 0.010)], "amber": [Color(1.0, 0.42, 0.03), Color(0.55, 0.20, 0.02)], "left": [Color(1.0, 0.42, 0.03), Color(0.50, 0.18, 0.02)], "right": [Color(1.0, 0.42, 0.03), Color(0.50, 0.18, 0.02)], "back": [Color(1, 1, 0.95), Color(0.6, 0.6, 0.6)], "work": [Color(1, 1, 0.94), Color(0.6, 0.6, 0.6)]}

static var _cache := {}
var kind := "rearhog"
var p: Dictionary
var packer: Packer
var q: Dictionary                    # where a rear loader's plates run
var gate := Node3D.new()
var slide := Node3D.new()
var sweep := Node3D.new()
var blade := Node3D.new()
var tipper := Node3D.new()
var ram := Node3D.new()
var mast := Node3D.new()
var lift := Node3D.new()
var grab_a := Node3D.new()
var grab_b := Node3D.new()
var arms := Node3D.new()
var forks := Node3D.new()
var rim := Node3D.new()
var things := Node3D.new()          # what is in the hopper
var inside: MeshInstance3D
var wheels: Array[Node3D] = []
var lamps := {}
var _mass := MeshInstance3D.new()
var _rams: Array = []                # cylinders: [barrel, rod, a node, its point, b node, its point, length]
var _dirt := 0.35
var _rng := RandomNumberGenerator.new()


static func make(kind_: String, packer_: Packer = null, dirt := 0.35) -> TrashRig:
	var r := TrashRig.new()
	r.kind = kind_
	r.packer = packer_ if packer_ else Packer.new(kind_)
	r._dirt = dirt
	r._build()
	return r


static func parts(kind_: String) -> Dictionary:
	if _cache.has(kind_):
		return _cache[kind_]
	var s: Dictionary = TrashModels.SPEC[kind_]
	var c := TrashModels.cab(s)
	var m := {"cab": c[0], "glass": c[1], "inside": c[2], "hull": TrashModels.hull(s), "front": TrashModels.wheel(false), "twin": TrashModels.wheel(true), "rim": TrashModels.steering()}
	match s.type:
		"rear":
			m.gate = TrashModels.tailgate(s)
			m.slide = TrashModels.slide(s)
			m.sweep = TrashModels.sweep(s)
			m.blade = TrashModels.blade(s)
			m.tipper = TrashModels.tipper(s)
		"side":
			m.gate = TrashModels.back_door(s)
			m.ram = TrashModels.ram(s)
			m.mast = TrashModels.mast(s)
			m.lift = TrashModels.carriage()
			m.a = TrashModels.grabber(-1.0)
			m.b = TrashModels.grabber(1.0)
		"front":
			m.gate = TrashModels.back_door(s)
			m.ram = TrashModels.ram(s)
			m.arms = TrashModels.arms(s)
			m.forks = TrashModels.forks()
	_cache[kind_] = m
	return m


func _show(parent: Node3D, mesh: Mesh, dirt := -1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	parent.add_child(mi)
	if mesh.surface_get_material(0) == Solid.material():
		mi.set_instance_shader_parameter("dirt", dirt if dirt >= 0.0 else _dirt)
	return mi


func _build() -> void:
	p = TrashModels.SPEC[kind]
	var m := parts(kind)
	_show(self, m.hull)
	_show(self, m.cab)
	var g := _show(self, m.glass)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside = _show(self, m.inside, 0.12)
	inside.set_instance_shader_parameter("indoors", 1.0)
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pl := TrashModels.places(p)
	rim.position = pl.rim
	rim.basis = Basis(Vector3.RIGHT, -0.75)
	add_child(rim)
	_show(rim, m.rim, 0.1)
	for i in p.axles.size():
		for e: float in [-1.0, 1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * (float(p.w) - (0.16 if i == 0 else 0.15)), TrashModels.TYRE, p.axles[i])
			w.set_meta("front", i == 0)
			w.set_meta("side", e)
			add_child(w)
			var mi := _show(w, m.front if i == 0 else m.twin, minf(0.8, _dirt + 0.2))
			if e < 0.0:
				mi.rotation.y = PI
			wheels.append(w)
	add_child(gate)
	_show(gate, m.gate)
	add_child(things)
	_mass.material_override = TrashFx.waste()
	add_child(_mass)
	match p.type:
		"rear":
			q = TrashModels.rear(p)
			gate.position = Vector3(0, q.hinge.y, q.hinge.x)
			gate.add_child(slide)
			gate.add_child(sweep)
			_show(slide, m.slide)
			_show(sweep, m.sweep)
			_show(blade, m.blade)
			add_child(blade)
			gate.add_child(tipper)
			tipper.position = Vector3(0, float(q.sill.y) - 0.02 - float(q.hinge.y), float(q.sill.x) + 0.07 - float(q.hinge.x))
			_show(tipper, m.tipper)
			for e: float in [-1.0, 1.0]:
				var x: float = e * (float(p.w) - 0.10)
				var d: Vector2 = ((q.up as Vector2) - (q.down as Vector2)).normalized()
				_ram(gate, Vector3(x, float(q.down.y) + 0.10 - float(q.hinge.y), float(q.down.x) + 0.42 - float(q.hinge.x)), slide, Vector3(e * float(q.x) * 1.04, d.y * 0.58, d.x * 0.58), 0.052, 0.75)
				_ram(slide, Vector3(e * (float(q.x) - 0.30), d.y * 0.58, d.x * 0.58 + 0.10), sweep, Vector3(e * (float(q.x) - 0.30), -float(q.len) * 0.36, 0.17), 0.045, 0.55)
				_ram(self, Vector3(e * (float(p.w) + 0.0), float(p.floor) + 0.85, float(p.body[1]) - 0.55), gate, Vector3(e * (float(p.w) + 0.0), -0.75, 0.42), 0.042, 1.0)
		"side":
			gate.position = Vector3(0, float(p.top) - 0.08, p.body[1])
			_show(ram, m.ram)
			add_child(ram)
			add_child(mast)
			_show(mast, m.mast)
			mast.add_child(lift)
			_show(lift, m.lift)
			lift.add_child(grab_a)
			lift.add_child(grab_b)
			_show(grab_a, m.a)
			_show(grab_b, m.b)
			grab_a.position = Vector3(0.08, 0, -0.16)
			grab_b.position = Vector3(0.08, 0, 0.16)
			for e: float in [-1.0, 1.0]:
				_ram(self, Vector3(e * 1.27, float(p.floor) + 0.9, float(p.body[1]) - 0.8), gate, Vector3(e * 1.27, -0.55, 0.20), 0.042, 1.0)
		"front":
			gate.position = Vector3(0, float(p.top) - 0.08, p.body[1])
			_show(ram, m.ram)
			add_child(ram)
			var c := TrashModels.fork_pivot(p)
			var f := TrashModels.fork_shaft(p)
			arms.position = Vector3(0, c.y, c.x)
			add_child(arms)
			_show(arms, m.arms)
			forks.position = Vector3(0, f.y - c.y, f.x - c.x)
			arms.add_child(forks)
			_show(forks, m.forks)
			for e: float in [-1.0, 1.0]:
				_ram(self, Vector3(e * 1.25, 1.15, c.x + 1.35), arms, Vector3(e * 1.25, 0.34, -0.42), 0.062, 1.15)
				_ram(arms, Vector3(e * 1.13, 0.55, f.x - c.x + 0.62), forks, Vector3(e * 1.08, 0.16, 0.10), 0.036, 0.75)
				_ram(self, Vector3(e * 1.27, float(p.floor) + 0.9, float(p.body[1]) - 0.8), gate, Vector3(e * 1.27, -0.55, 0.20), 0.042, 1.0)
	_lamps()
	_words()
	pose()


func _ram(a: Node3D, pa: Vector3, b: Node3D, pb: Vector3, r: float, long: float) -> void:
	var s := Solid.new()
	s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(r * 0.6, -0.04), Vector2(r, 0.0), Vector2(r, long - 0.03), Vector2(r * 1.12, long - 0.03), Vector2(r * 1.12, long), Vector2(r * 0.55, long)], "frame" if p.colour != "cream" else "worn", 16)
	s.rod(Vector3(-r * 1.5, 0, 0), Vector3(r * 1.5, 0, 0), r * 0.8, "steel", 12)
	var barrel := s.node(self, _dirt)
	s = Solid.new()
	s.rod(Vector3(0, 0, 0.0), Vector3(0, 0, 1.0), r * 0.52, "rod", 14)
	var rod := s.node(self, 0.05)
	s = Solid.new()
	s.rod(Vector3(-r * 1.4, 0, 0), Vector3(r * 1.4, 0, 0), r * 0.75, "steel", 12)
	var eye := s.node(self, _dirt)
	_rams.append([barrel, rod, a, pa, b, pb, long, eye])


func _in(n: Node3D, at: Vector3) -> Vector3:
	var t := Transform3D.IDENTITY
	while n != self:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t * at


func _cylinders() -> void:
	for r: Array in _rams:
		var a := _in(r[2], r[3])
		var b := _in(r[4], r[5])
		var d := b - a
		var l := d.length()
		if l < 0.02:
			continue
		var up := Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.BACK
		var basis_ := Basis.looking_at(d / l, up)
		var show_: float = minf(float(r[6]), l - 0.03)
		(r[0] as Node3D).transform = Transform3D(basis_.scaled_local(Vector3(1, 1, show_ / float(r[6]))), a)
		(r[1] as Node3D).transform = Transform3D(basis_.scaled_local(Vector3(1, 1, maxf(0.02, l - show_ + 0.05))), b)
		(r[7] as Node3D).transform = Transform3D(basis_, b)


## Every part where the packer says it is.
func pose() -> void:
	var k := packer
	match p.type:
		"rear":
			gate.rotation.x = -k.gate * deg_to_rad(88.0)
			var h: Vector2 = (q.up as Vector2).lerp(q.down, k.slide)
			slide.position = Vector3(0, h.y - float(q.hinge.y), h.x - float(q.hinge.x))
			sweep.position = slide.position
			sweep.rotation.x = -k.blade_angle()
			var t := smoothstep(0.0, 1.0, k.tip)
			tipper.rotation.x = -t * deg_to_rad(148.0)
		"side":
			gate.rotation.x = -k.gate * deg_to_rad(105.0)
			ram.position = Vector3(0, float(p.floor) + 0.02, k.ram_face())
			mast.position = Vector3(1.20 + k.out * 2.4, 0, -1.65)
			var line := TrashModels.rail(float(p.top) + 0.12)
			var f := clampf(k.up, 0.0, 1.0) * (line.size() - 1)
			var i := mini(int(f), line.size() - 2)
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var at := a.lerp(b, f - i)
			var here := (b - a).angle()
			var next := ((line[mini(i + 2, line.size() - 1)] as Vector2) - b).angle() if i + 2 < line.size() else here
			var ang := lerp_angle(here, next, f - i) - PI / 2.0
			lift.position = Vector3(at.x, at.y + 0.14, 0)
			lift.rotation.z = ang
			var g := lerpf(0.95, 0.10, k.grip)
			grab_a.rotation.y = g
			grab_b.rotation.y = -g
		"front":
			gate.rotation.x = -k.gate * deg_to_rad(105.0)
			ram.position = Vector3(0, float(p.floor) + 0.02, k.ram_face())
			var turn := smoothstep(0.0, 1.0, k.arms) * deg_to_rad(112.0)
			arms.rotation.x = turn
			forks.rotation.x = -turn * (1.0 - 0.0) + k.forks * deg_to_rad(150.0) * smoothstep(0.55, 1.0, k.arms) + minf(k.forks, 0.25) * 0.5 * (1.0 - smoothstep(0.55, 1.0, k.arms))
	_waste()
	_items()
	_cylinders()


## The pressed load in the body, and the blade that holds it.
func _waste() -> void:
	var k := packer
	var z0: float = p.body[0]
	var z1: float = p.body[1]
	var area := (float(p.w) - 0.09) * 2.0 * (float(p.top) - float(p.floor) - 0.12)
	var full_len := clampf(k.m3 / area, 0.0, z1 - z0 - 0.4)
	if p.type == "rear":
		var stay := z1 - maxf(full_len, 0.55)
		var at := lerpf(stay, z1 - 0.05, k.eject) if k.kg > 1.0 or k.eject > 0.0 else stay
		blade.position = Vector3(0, float(p.floor) + 0.04, maxf(z0 + 0.70, at))
	_mass.visible = full_len > 0.12
	if not _mass.visible:
		return
	if not _mass.has_meta("len") or absf(float(_mass.get_meta("len")) - full_len) > 0.05:
		_mass.set_meta("len", full_len)
		_mass.mesh = _lump(float(p.w) - 0.095, float(p.top) - float(p.floor) - 0.13, full_len)
	_mass.position = Vector3(0, float(p.floor) + 0.045, z1 - full_len + (0.12 if k.gate > 0.05 else 0.0))
	_mass.set_instance_shader_parameter("burn", clampf((k.heat - 0.35) * 1.5, 0.0, 1.0))


## A block of pressed rubbish with torn ends.
func _lump(w: float, h: float, l: float) -> ArrayMesh:
	var s := Solid.new()
	var f := FastNoiseLite.new()
	f.seed = 5
	f.frequency = 1.3
	f.fractal_octaves = 3
	var rough := func(v: Vector3) -> Vector3:
		var e := smoothstep(l / 2.0 - 0.35, l / 2.0, absf(v.z))
		return v + Vector3(0, -absf(f.get_noise_3dv(v * 1.4)) * 0.22 * (1.0 if v.y > 0.0 else 0.0), f.get_noise_3dv(v * 2.0 + Vector3(3, 0, 0)) * 0.34 * e * signf(v.z))
	s.box(Vector3(0, h / 2.0, l / 2.0), Vector3(w, h / 2.0, l / 2.0), "white", 0.03, 14, rough)
	return s.mesh(TrashFx.waste())


func _items() -> void:
	things.visible = packer.gate < 0.5 or p.type != "rear"
	for i in packer.hopper:
		var n: Node3D = i.node
		if not is_instance_valid(n):
			n = _thing(i)
		var c: float = i.c
		var at := packer.at(i)
		if not i.get("placed", false):
			# It keeps the pose it fell in, and slides from there to where the machine has it.
			i.placed = true
			if n.get_parent() == things and n.position == Vector3.ZERO:
				n.position = at
				n.basis = Basis.from_euler(Vector3(float(i.spin.x) * 0.2, i.spin.y, float(i.spin.z) * 0.2))
		var k := 0.18 if float(i.squeezed) <= 0.0 else 0.5
		n.position = n.position.lerp(at, k)
		if i.has("bits"):
			var d: Vector3 = (i.dir as Vector3).normalized()
			for b: Array in i.bits:
				var o: Vector3 = b[1]
				o = (o - d * o.dot(d)) * (1.0 + 0.3 * c) + d * o.dot(d) * (1.0 - 0.75 * c)
				(b[0] as Node3D).position = (b[0] as Node3D).position.lerp(n.basis.inverse() * o, 0.3)
		elif n is MeshInstance3D:
			var dir := n.basis.orthonormalized().inverse() * (i.dir as Vector3).normalized()
			n.set_instance_shader_parameter("crush", c)
			n.set_instance_shader_parameter("crush_dir", dir)
			n.set_instance_shader_parameter("crush_seed", fmod(float(i.spin.x) * 3.7, 5.0))


func _thing(i: Dictionary) -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = TrashItem.shape(i.kind, int(float(i.spin.x) * 100.0))
	things.add_child(n)
	n.set_instance_shader_parameter("dirt", 0.4)
	i.node = n
	return n


## Swaps a thing for its pieces.
func shatter(i: Dictionary) -> void:
	var list := TrashItem.bits(i.kind, int(float(i.spin.x) * 100.0))
	if list.is_empty() or not is_instance_valid(i.node):
		return
	var root := Node3D.new()
	things.add_child(root)
	root.transform = (i.node as Node3D).transform.orthonormalized()
	var bits := []
	for b: Array in list:
		var mi := MeshInstance3D.new()
		mi.mesh = b[0]
		mi.rotation = b[2]
		mi.position = (b[1] as Vector3) * 0.4
		root.add_child(mi)
		mi.set_instance_shader_parameter("dirt", 0.3)
		bits.append([mi, b[1]])
	(i.node as Node3D).queue_free()
	i.node = root
	i.bits = bits


# ---------------------------------------------------------------- lamps and lettering

func _lamp(parent: Node3D, group: String, at: Vector3, half: Vector3, round_ := 0.0) -> void:
	if not lamps.has(group):
		var m := StandardMaterial3D.new()
		m.albedo_color = LAMP[group][1]
		m.roughness = 0.12
		m.clearcoat_enabled = true
		m.emission_enabled = true
		m.emission = LAMP[group][0]
		m.emission_energy_multiplier = 0.0
		lamps[group] = m
	var s := Solid.new()
	if round_ > 0.0:
		var z := signf(half.z)
		s.turned(Vector3.ZERO, Vector3(0, 0, z), [Vector2(round_, 0.0), Vector2(round_ * 0.96, 0.012), Vector2(round_ * 0.6, 0.022), Vector2(0.0, 0.026)], "white", 20)
	else:
		s.box(Vector3.ZERO, half.abs(), "white", minf(0.012, half.abs()[half.abs().min_axis_index()] * 0.8), 1)
	var mi := MeshInstance3D.new()
	mi.mesh = s.mesh(lamps[group])
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _lamps() -> void:
	var l: float = p.l
	var w: float = p.w
	var low: bool = p.cab == "low"
	for e: float in [-1.0, 1.0]:
		var s := "left" if e < 0.0 else "right"
		if low:
			_lamp(self, "head", Vector3(e * 0.80, 0.70, -l - 0.162), Vector3(0.085, 0.062, 0.008))
			_lamp(self, "head", Vector3(e * 0.99, 0.70, -l - 0.162), Vector3(0.085, 0.062, 0.008))
			_lamp(self, s, Vector3(e * 1.135, 0.70, -l - 0.158), Vector3(0.040, 0.060, 0.010))
		else:
			_lamp(self, "head", Vector3(e * 0.80, 1.02, -l + 0.018), Vector3(0, 0, -1), 0.108)
			_lamp(self, s, Vector3(e * 0.90, 1.24, -l + 0.40), Vector3(0.05, 0.03, 0.06))
		if p.type == "rear":
			var r := TrashModels.rear(p)
			var y: float = float(r.sill.y) - 0.20 - float(r.hinge.y)
			var z: float = float(r.sill.x) - 0.035 - float(r.hinge.x)
			_lamp(gate, "brake", Vector3(e * (w - 0.20), y, z), Vector3(0, 0, 1), 0.058)
			_lamp(gate, s, Vector3(e * (w - 0.34), y, z), Vector3(0, 0, 1), 0.058)
			_lamp(gate, "back", Vector3(e * (w - 0.48), y, z), Vector3(0, 0, 1), 0.058)
			_lamp(gate, "tail", Vector3(e * (w - 0.18), float(p.top) - 0.68 - float(r.hinge.y), float(p.body[1]) + 1.72 * float(r.k) - float(r.hinge.x)), Vector3(0.10, 0.035, 0.015))
			_lamp(gate, "work", Vector3(e * 0.70, float(p.floor) + 1.27 * float(r.k) - float(r.hinge.y), float(p.body[1]) + 1.75 * float(r.k) - float(r.hinge.x)), Vector3(0.09, 0.035, 0.03))
		else:
			var y := -float(p.top) + 0.08 + float(p.floor) - 0.10
			_lamp(gate, "brake", Vector3(e * 0.80, y, 0.235), Vector3(0, 0, 1), 0.058)
			_lamp(gate, s, Vector3(e * 0.64, y, 0.235), Vector3(0, 0, 1), 0.058)
			_lamp(gate, "back", Vector3(e * 0.48, y, 0.235), Vector3(0, 0, 1), 0.058)
			_lamp(gate, "tail", Vector3(e * 0.75, -0.13, 0.36), Vector3(0.10, 0.035, 0.02))
		for i in 4:
			var z := lerpf(float(p.body[0]) + 0.3, float(p.body[1]) - 0.3, i / 3.0)
			_lamp(self, "amber" if i < 3 else "tail", Vector3(e * (w - 0.025), float(p.floor) - 0.04, z), Vector3(0.010, 0.022, 0.05))
	# The beacon, on a stalk behind the cab roof.
	var b := Vector3(0.62 if p.type != "front" else 0.0, (2.86 if low else 2.66) + 0.08, float(TrashModels.places(p).front) + (1.55 if low else 1.1))
	var s := Solid.new()
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.09, -0.06), Vector2(0.09, 0.0), Vector2(0.075, 0.01), Vector2(0.0, 0.01)], "trim", 18)
	s.node(self, 0.2).position = b
	s = Solid.new()
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.075, 0.01), Vector2(0.075, 0.075), Vector2(0.055, 0.115), Vector2(0.0, 0.125)], "white", 18)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.28, 0.02)
	m.roughness = 0.1
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.03)
	m.emission_energy_multiplier = 0.0
	lamps.beacon = m
	var mi := MeshInstance3D.new()
	mi.mesh = s.mesh(m)
	mi.position = b
	add_child(mi)
	set_meta("beacon", b + Vector3(0, 0.1, 0))


func light(group: String, k: float) -> void:
	if lamps.has(group):
		(lamps[group] as StandardMaterial3D).emission_energy_multiplier = k


func _word(parent: Node3D, text: String, at: Vector3, turn: float, high: float, col: Color, font := 0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.sign_font(font)
	l.font_size = 96
	l.pixel_size = high / 68.0
	l.modulate = col
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.position = at
	l.rotation.y = turn
	l.visibility_range_end = 90.0
	parent.add_child(l)
	return l


func _words() -> void:
	var w: float = float(p.w) + 0.034
	var mid := (float(p.body[0]) + float(p.body[1])) / 2.0
	var y := (float(p.floor) + float(p.top)) / 2.0
	var ink := Color(0.90, 0.90, 0.87) if p.colour != "cream" else Color(0.12, 0.20, 0.16)
	var pl := TrashModels.places(p)
	var number: String = {"rearhog": "314", "sidekick": "327", "overlord": "341", "packmule": "209"}[kind]
	var by: Array = (p.name as String).split(" ")
	for e: float in [-1.0, 1.0]:
		var turn := PI / 2.0 * e
		_word(self, "CITY OF MERRIMACK", Vector3(e * w, y + 0.42, mid), turn, 0.20, ink)
		_word(self, "SOLID WASTE", Vector3(e * w, y + 0.12, mid), turn, 0.15, ink)
		_word(self, (by[0] as String).to_upper(), Vector3(e * w, float(p.floor) + 0.38, float(p.body[1]) - 0.75), turn, 0.11, ink, 2)
		_word(self, " ".join(by.slice(1)), Vector3(e * w, float(p.floor) + 0.22, float(p.body[1]) - 0.75), turn, 0.075, ink, 2)
		_word(self, number, Vector3(e * (float(pl.w) + 0.006), float(pl.belt) - 0.22, float(pl.front) + 0.45), turn, 0.13, Color(0.08, 0.10, 0.12))
	var f: float = pl.front
	if p.cab == "low":
		_word(self, "HOLLENROOK", Vector3(0, 1.555, f - 0.020), PI, 0.075, Color(0.10, 0.10, 0.11), 2)
	_word(self, number, Vector3(-0.85 if p.cab == "low" else -0.55, 1.50 if p.cab == "low" else 0.66, (f - 0.020) if p.cab == "low" else -float(p.l) - 0.115), PI, 0.10, Color(0.08, 0.10, 0.12))
	if p.type == "rear":
		var r := TrashModels.rear(p)
		for e: float in [-0.51, 0.51]:
			_word(gate, "KEEP CLEAR", Vector3(e, float(r.sill.y) - 0.24 - float(r.hinge.y), float(r.sill.x) - 0.055 - float(r.hinge.x)), 0.0, 0.034, Color(0.95, 0.95, 0.9))
		_word(gate, number, Vector3(0, float(p.top) - 0.27 - float(r.hinge.y), float(p.body[1]) + 1.50 * float(r.k) - float(r.hinge.x)), 0.0, 0.15, ink).rotation.x = -0.72
	else:
		_word(gate, "THIS TRUCK MAKES WIDE TURNS", Vector3(0, -float(p.top) + 0.08 + y - 0.55, 0.50), 0.0, 0.055, ink)
		_word(gate, number, Vector3(0, -float(p.top) + 0.08 + y + 0.30, 0.50), 0.0, 0.20, ink)
