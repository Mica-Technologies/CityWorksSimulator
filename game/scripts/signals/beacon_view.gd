class_name BeaconView
extends Node3D
## One flasher over a junction, drawn: its poles, the wire or the mast arm, the heads on their hangers and the box that makes them
## flash. The heads are those of the signals, with one lens each, and so are their lenses. All the shapes are worked out on another
## thread, once.

## From the middle of a hanger to the lens of a head, m: its back just clears those beside it.
const OUT := 0.36
const HALF := Hardware.SECTION / 2.0

var b: Beacon
var hangers: Array[Node3D] = []        # each hangs from its clamp, which is its origin, and may be swung about it
var drop := PackedFloat32Array()       # from there down to the middle of its heads
var head_at: Array[Vector3] = []       # the middle of each head's face
var ready_ := false                    # whether it is all there
var _mat := Hardware.lenses_of()
var _glow := PackedFloat32Array()
var _hot := PackedFloat32Array()
var _kind := PackedFloat32Array()
var _made := {}
var _task := -1


func _init(of: Beacon) -> void:
	b = of
	_glow.resize(SiteView.MAX)
	_hot.resize(SiteView.MAX)
	_hot.fill(Filament.COLD)
	_kind.resize(SiteView.MAX)
	var most := LampKind.most(b.number(), b.fashion())
	for i in b.lamps.size():
		_kind[i] = LampKind.pack(most, 0, hash("%d tired %d" % [b.number(), i]) % 13 if most == LampKind.BULB else 0, (hash("%d dice %d" % [b.number(), i]) % 256) / 256.0)
	_mat.set_shader_parameter("lit", _glow)
	_mat.set_shader_parameter("kind", _kind)
	for h: Dictionary in b.d.hangers:
		var n := Node3D.new()
		n.position = _v(h.on)
		add_child(n)
		hangers.append(n)
		drop.append(h.drop)
	for l in b.lamps:
		head_at.append(hangers[l.hanger].position - Vector3(0, drop[l.hanger], 0) - l.way * (OUT if _heads(l.hanger) > 1 else 0.075))
	_task = WorkerThreadPool.add_task(First.of("beacon", _draw.bind(_made)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


func _heads(h: int) -> int:
	return b.d.hangers[h].faces.size()


## Shows what is lit so far through a flash. While nothing changes it costs next to nothing.
func show_at(beat: float, delta: float, near := false) -> void:
	if not ready_:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		complete()
	var changed := false
	for i in b.lamps.size():
		var on := b.on(b.lamps[i].circuit, beat)
		var v := 1.0 if on else 0.0
		if GameState.reduce_flashing:
			# It swells and fades instead.
			v = 0.0 if not b.powered else 0.62 - 0.38 * cos(TAU * (beat + 0.5 * int(b.lamps[i].circuit)))
		elif int(_kind[i]) % 8 == LampKind.BULB:
			_hot[i] = Filament.after(_hot[i], on, delta if near else 0.3)
			v = Filament.light(_hot[i], Filament.RED if b.lamps[i].red else Filament.YELLOW)
			if v == (1.0 if on else 0.0):
				_hot[i] = 1.0 if on else Filament.COLD
		if _glow[i] != v:
			_glow[i] = v
			changed = true
	if changed:
		_mat.set_shader_parameter("lit", _glow)


## Waits until it is drawn, and puts it all in place.
func complete() -> void:
	if ready_:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	ready_ = true
	_show(self, _made.still)
	for i in b.d.poles.size():
		var n := Node3D.new()
		n.position = _v(b.d.poles[i].p)
		add_child(n)
		_show(n, _made["pole%d" % i])
	for h in hangers.size():
		_show(hangers[h], _made[h])
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made["lens%d" % h], [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var li := MeshInstance3D.new()
		li.mesh = m
		li.material_override = _mat
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hangers[h].add_child(li)
	_made.clear()


func _show(under: Node3D, surfaces: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.mesh_of(surfaces)
	under.add_child(mi)


# ---------------------------------------------------------------- the shapes, on another thread

func _draw(out: Dictionary) -> void:
	for i in b.d.poles.size():
		out["pole%d" % i] = Hardware.surfaces(_pole(i))
	var kit := {}
	if b.d.has("wire"):
		_wire(kit)
	_box(kit)
	out.still = Hardware.surfaces(kit)
	var n := 0
	for h in b.d.hangers.size():
		kit = {}
		var lens := SurfaceTool.new()
		lens.begin(Mesh.PRIMITIVE_TRIANGLES)
		lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		n = _hanger(kit, lens, h, n)
		out[h] = Hardware.surfaces(kit)
		out["lens%d" % h] = lens.commit_to_arrays()


static func _wide(p: Dictionary) -> float:
	return 0.16 if p.kind == "mast" else (0.15 if p.wood else 0.13)


## A pole, round its own foot.
func _pole(i: int) -> Dictionary:
	var p: Dictionary = b.d.poles[i]
	var own := {}
	var r := _wide(p)
	if p.kind == "mast":
		var a: Dictionary = p.arms[0]
		var dir := Vector3(a.dir[0], 0, a.dir[1])
		Hardware.pole(own, "galv", p.h, r, r * 0.72)
		Hardware.arm(own, "galv", dir, a.len, a.y, r * 0.85, false)
	elif p.wood:
		Hardware.tube(own, "wood", [Vector3(0, -0.5, 0), Vector3(0, p.h, 0)], [r, 0.115], 12)
	else:
		Hardware.pole(own, "galv", p.h, r, 0.09)
	return own


## A place on the wire, so much of the way along it.
func on_wire(f: float) -> Vector3:
	var w: Dictionary = b.d.wire
	return _v(w.a).lerp(_v(w.b), f) - Vector3(0, 4.0 * float(w.sag) * f * (1.0 - f), 0)


func _wire(kit: Dictionary) -> void:
	var w: Dictionary = b.d.wire
	var a := _v(w.a)
	var c := _v(w.b)
	var long := a.distance_to(c)
	var pts := []
	var rs := []
	for i in 17:
		pts.append(on_wire(i / 16.0))
		rs.append(0.0085)
	Hardware.tube(kit, "galv", pts, rs, 5)
	# Made fast with a band round each pole, an eye and a grip on the wire.
	for i in 2:
		var p: Dictionary = b.d.poles[i]
		var top: Vector3 = [a, c][i]
		var way := (c - a).normalized() * (1.0 if i == 0 else -1.0)
		var r := _wide(p) * 0.82
		Hardware.tube(kit, "galv", [top - Vector3(0, 0.03, 0), top + Vector3(0, 0.03, 0)], [r + 0.012, r + 0.012], 12)
		Hardware.tube(kit, "galv+", [top + way * (r + 0.01), top + way * (r + 0.09)], [0.016, 0.016], 6)
		Hardware.tube(kit, "galv+", [top + way * (r + 0.09), top + way * (r + 0.75)], [0.016, 0.011], 6)
	# The cable to the heads is lashed along the wire, from the pole with the box to the last of them.
	var from := 0.0 if int(b.d.cabinet.pole) == 0 else 1.0
	var to := from
	for h: Dictionary in b.d.hangers:
		var f := Vector2(h.on[0] - a.x, h.on[2] - a.z).length() / long
		if absf(f - from) > absf(to - from):
			to = f
	var n := maxi(4, int(absf(to - from) * long / 0.55))
	pts = []
	rs = []
	for i in n + 1:
		var q := i * 1.9
		pts.append(on_wire(lerpf(from, to, float(i) / n)) + Vector3(0, -0.021 + 0.009 * sin(q), 0) + (c - a).cross(Vector3.UP).normalized() * 0.014 * cos(q))
		rs.append(0.0115)
	Hardware.tube(kit, "cable", pts, rs, 5)


## The box with the flasher in it, the meter, and the pipe up the pole. The power comes down from a line close by, or out of the ground.
func _box(kit: Dictionary) -> void:
	var p: Dictionary = b.d.poles[int(b.d.cabinet.pole)]
	var foot := _v(p.p)
	var f := Vector3(b.d.cabinet.f[0], 0, b.d.cabinet.f[1])
	var r := _wide(p) * 0.94
	var at := Transform3D(Basis.looking_at(f, Vector3.UP), foot)
	# In this frame -Z is away from the pole, toward whoever opens it.
	var box := func(key: String, c: Vector3, half: Vector3) -> void: Hardware.box(kit, key, at * Transform3D(Basis.IDENTITY, c), half)
	box.call("alu", Vector3(0, 1.55, -r - 0.13), Vector3(0.17, 0.25, 0.105))
	box.call("alu", Vector3(0, 1.55, -r - 0.241), Vector3(0.158, 0.238, 0.006))
	box.call("alu", Vector3(0, 1.812, -r - 0.135), Vector3(0.185, 0.010, 0.125))
	box.call("dark+", Vector3(-0.125, 1.55, -r - 0.252), Vector3(0.012, 0.035, 0.008))
	for y: float in [1.36, 1.74]:
		box.call("galv", Vector3(0, y, -r - 0.012), Vector3(0.13, 0.02, 0.014))
	# Up to the wire, or into the arm.
	var y_top: float = (_v(b.d.wire.a).y - foot.y - 0.08) if b.d.has("wire") else float(p.arms[0].y) - 0.25
	Hardware.tube(kit, "conduit", [at * Vector3(0.10, 1.80, -r - 0.03), at * Vector3(0.10, y_top, -r * 0.8 - 0.02)], [0.021, 0.021], 8)
	Hardware.tube(kit, "conduit", [at * Vector3(-0.09, 1.30, -r - 0.05), at * Vector3(-0.09, -0.2, -r - 0.05)], [0.017, 0.017], 8)
	# The meter, round the side of the pole.
	var side := Transform3D(at.basis * Basis(Vector3.UP, PI / 2.0), foot)
	var m := func(key: String, c: Vector3, half: Vector3) -> void: Hardware.box(kit, key, side * Transform3D(Basis.IDENTITY, c), half)
	m.call("conduit", Vector3(0, 1.62, -r - 0.06), Vector3(0.095, 0.15, 0.055))
	Hardware.tube(kit, "alu", [side * Vector3(0, 1.66, -r - 0.115), side * Vector3(0, 1.66, -r - 0.145)], [0.078, 0.078], 14, Vector3.UP)
	Hardware.tube(kit, "dark", [side * Vector3(0, 1.66, -r - 0.145), side * Vector3(0, 1.66, -r - 0.195)], [0.066, 0.060], 14, Vector3.UP)
	if not b.d.has("service"):
		Hardware.tube(kit, "conduit", [side * Vector3(0, 1.48, -r - 0.05), side * Vector3(0, -0.2, -r - 0.05)], [0.024, 0.024], 8)
		return
	var to := _v(b.d.service.to)
	var line := _v(b.d.service.from)
	var head := side * Vector3(0, to.y - foot.y, -r * 0.85 - 0.05)
	Hardware.tube(kit, "conduit", [side * Vector3(0, 1.76, -r - 0.05), head], [0.024, 0.024], 8)
	Hardware.tube(kit, "conduit", [head, head + side.basis * Vector3(0, 0.05, -0.02), head + side.basis * Vector3(0, 0.04, -0.12)], [0.032, 0.040, 0.030], 8)
	var pts := [head + side.basis * Vector3(0, 0.02, -0.11), head + side.basis * Vector3(0, -0.16, -0.16)]
	var rs := [0.009, 0.009]
	for i in 11:
		var t := i / 10.0
		pts.append(head.lerp(line, t) - Vector3(0, 4.0 * 0.025 * head.distance_to(line) * t * (1.0 - t), 0))
		rs.append(0.012)
	Hardware.tube(kit, "cable", pts, rs, 5)


## One hanger with its heads, drawn round its clamp. `n`: the number of its first lamp. Gives the next.
func _hanger(kit: Dictionary, lens: SurfaceTool, h: int, n: int) -> int:
	var d := b.fashion()
	var id := b.number()
	var faces: Array = b.d.hangers[h].faces
	var down: float = b.d.hangers[h].drop
	var along := Vector3.RIGHT
	if b.d.has("wire"):
		along = _v(b.d.wire.b) - _v(b.d.wire.a)
	else:
		along = Vector3(b.d.poles[0].arms[0].dir[0], 0, b.d.poles[0].arms[0].dir[1])
	along.y = 0.0
	var clamp_ := Transform3D(Basis.looking_at(along.normalized(), Vector3.UP), Vector3.ZERO)
	# On the wire a clamp of two halves, under an arm a saddle with its strap round it.
	if b.d.has("wire"):
		Hardware.box(kit, "galv", clamp_ * Transform3D(Basis.IDENTITY, Vector3(0, -0.005, 0)), Vector3(0.022, 0.030, 0.085))
		Hardware.box(kit, "galv", clamp_ * Transform3D(Basis.IDENTITY, Vector3(0, -0.075, 0)), Vector3(0.010, 0.050, 0.028))
		for z: float in [-0.05, 0.05]:
			Hardware.tube(kit, "galv+", [clamp_ * Vector3(-0.036, 0.0, z), clamp_ * Vector3(0.036, 0.0, z)], [0.008, 0.008], 6)
	else:
		Hardware.tube(kit, "galv", [clamp_ * Vector3(0, 0.06, -0.035), clamp_ * Vector3(0, 0.06, 0.035)], [0.072, 0.072], 14, Vector3.UP)
		Hardware.box(kit, "galv", clamp_ * Transform3D(Basis.IDENTITY, Vector3(0, -0.055, 0)), Vector3(0.035, 0.055, 0.035))
	var paint := _paint()
	var visor := "tunnel" if hash("%d visors" % id) % 100 < 38 else "cut"
	var top := -down + HALF + 0.055                       # the cross that the heads hang from
	var pipe := "galv" if hash("%d pipes" % id) % 100 < 55 else paint
	Hardware.tube(kit, pipe, [Vector3(0, -0.10, 0), Vector3(0, top, 0)], [0.020, 0.020], 9)
	Hardware.tube(kit, "cable", [Vector3(0.02, -0.02, 0.02), Vector3(0.05, -0.06, 0.04), Vector3(0.075, -0.13, 0.05), Vector3(0.075, -0.22, 0.05), Vector3(0.055, top + 0.10, 0.04), Vector3(0.03, top + 0.03, 0.03)], [0.0115, 0.0115, 0.0115, 0.0115, 0.0115, 0.0115], 6, Vector3.BACK)
	if faces.size() > 1:
		Hardware.tube(kit, pipe, [Vector3(0, top + 0.055, 0), Vector3(0, top - 0.035, 0)], [0.040, 0.046], 10)
		Hardware.tube(kit, "galv", [Vector3(0, -down - HALF - 0.016, 0), Vector3(0, -down - HALF - 0.040, 0)], [0.020, 0.020], 8)
	for f: Dictionary in faces:
		var way: Vector3 = b.lamps[n].way
		var one := faces.size() == 1
		var frame := Transform3D(Basis.looking_at(-way, Vector3.UP), Vector3(0, -down, 0) - way * (0.075 if one else OUT))
		var look := Housings.look(id, d, "head:%d" % n)
		if not Housings.state(id, d, "head:%d" % n).replaced:
			look.body = paint
			if paint == "black":
				look.erase("door")
				look.erase("shade")
		look.merge({"plate": "none", "visor": visor, "steel": "galv"}, true)
		# Hung by hand, and none of them quite square.
		frame.basis = frame.basis.rotated(Vector3.UP, ((hash("%d turn %d" % [id, n]) % 100) / 100.0 - 0.5) * 0.07)
		Hardware.head(kit, lens, frame, "oneR" if f.c == "R" else "oneY", look, n, 0.0)
		if not one:
			var plug := -way * (OUT - 0.075)
			Hardware.tube(kit, pipe, [Vector3(0, top + 0.008, 0), plug * 0.86 + Vector3(0, top + 0.004, 0), plug + Vector3(0, top - 0.040, 0)], [0.026, 0.020, 0.030], 8, way.cross(Vector3.UP))
			# A flat strap from each to the middle, underneath.
			Hardware.box(kit, "galv", Transform3D(Basis.looking_at(way, Vector3.UP), plug * 0.5 + Vector3(0, -down - HALF - 0.024, 0)), Vector3(0.017, 0.003, plug.length() * 0.5 + 0.03))
		n += 1
	return n


## Yellow or black, and here and there gray, as they came: by the age of a place more of the one or the other.
func _paint() -> String:
	var h := hash("%d flasher paint" % b.number()) % 100
	if b.d.get("west", false):
		return "black" if h < 62 else "yellow"
	return "yellow" if h < 58 else ("black" if h < 92 else "gray")
