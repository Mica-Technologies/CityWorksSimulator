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
var uses := {}                         # what can be pointed at: "head:<n>", "door", and in the open box "flasher", "line" and "out<n>"
var open := false                      # the box
var _door := Node3D.new()
var _in: Node3D                        # what is in the box, while it is open
var _flasher: Node3D
var _leds: Array[StandardMaterial3D] = []
var _speaker := AudioStreamPlayer3D.new()
var _beat := 0.0
var ready_ := false                    # whether it is all there
var _mat: ShaderMaterial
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
	_mat = Hardware.lenses_of(_sways())
	_kinds()
	_mat.set_shader_parameter("lit", _glow)
	for h: Dictionary in b.d.hangers:
		var n := Node3D.new()
		n.position = _v(h.on)
		add_child(n)
		hangers.append(n)
		drop.append(h.drop)
	head_at.resize(b.lamps.size())
	_aim()
	_task = WorkerThreadPool.add_task(First.of("beacon", _draw.bind(_made)))


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


func _heads(h: int) -> int:
	return b.d.hangers[h].faces.size()


## Whether the wind moves its heads. Those on a wire hang loose; under an arm they are held fast.
func _sways() -> bool:
	return Wind.on and b.d.has("wire")


## Tells the lenses what is behind them.
func _kinds() -> void:
	for i in b.lamps.size():
		var k := b.kind(i)
		var how := LampKind.pattern("%d gone %d" % [b.id, i], b.lamp(i)) if LampKind.dotted(k) else [0, 0]
		if how[0] == LampKind.LOOSE and GameState.reduce_flashing:
			how[0] = LampKind.STRINGS
		_kind[i] = LampKind.pack(k, how[0], hash("%d tired %d" % [b.id, i]) % 13 if k == LampKind.BULB else how[1], (hash("%d dice %d" % [b.id, i]) % 256) / 256.0)
	_mat.set_shader_parameter("kind", _kind)


## Turns each hanger the way it hangs now, with the heads under it.
func _aim() -> void:
	for h in hangers.size():
		hangers[h].rotation.y = b.turned(h)
	for i in b.lamps.size():
		var l := b.lamps[i]
		head_at[i] = hangers[l.hanger].transform * _face(i)
		if uses.has("mod:%d" % i):
			# In front of a head that is turned there is only the head: first it is to be straight again.
			uses["mod:%d" % i].collision_layer = Usable.LAYER if b.turned(l.hanger) == 0.0 else 0
	if ready_ and _sways():
		for h in hangers.size():
			for m: MeshInstance3D in hangers[h].find_children("*", "MeshInstance3D", true, false):
				m.set_meta(Wind.GROUP, _heads_of(h))


## Where in the world somebody works on the heads of a hanger.
func _heads_of(h: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in b.lamps.size():
		if b.lamps[i].hanger == h:
			out.append(head_at[i])
	return out


## The middle of a head's face, from its clamp.
func _face(i: int) -> Vector3:
	var l := b.lamps[i]
	return Vector3(0, -drop[l.hanger], 0) - l.way * (OUT if _heads(l.hanger) > 1 else 0.075)


## Shows what is lit so far through a flash. While nothing changes it costs next to nothing.
func show_at(beat: float, delta: float, near := false) -> void:
	if not ready_:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		complete()
	_beat = beat
	var changed := false
	for i in b.lamps.size():
		var on := b.lit(i, beat)
		var v := 1.0 if on else 0.0
		if GameState.reduce_flashing:
			# It swells and fades instead.
			v = _soft(b.lamps[i].circuit, beat) if b.lamp(i) not in ["dead", "out"] else 0.0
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
	for c in _leds.size():
		_leds[c].emission_enabled = b.on(c, beat)


## How bright a lamp is where the player wants no flashing: as much as it would be lit, slowly.
func _soft(circuit: int, beat: float) -> float:
	var bad: Dictionary = b.flasher().bad
	if not b.powered or not b.flasher().in or bad.has(str(circuit + 1)):
		return 0.0
	return 1.0 if bad.has("stuck%d" % (circuit + 1)) else 0.62 - 0.38 * cos(TAU * (beat + 0.5 * circuit))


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
	_door.transform = _box_at() * Transform3D(Basis.IDENTITY, Vector3(-0.158, 1.55, -_wide(_box_pole()) * 0.94 - 0.241))
	add_child(_door)
	_show(_door, _made.door)
	_made.clear()
	if _sways():
		for h in hangers.size():
			Wind.swing(hangers[h], drop[h], b.id * 8 + h, _heads_of(h))
	for i in b.lamps.size():
		_head_use(i)
		_lamp_use(i)
	_speaker.position = _door.position
	_speaker.unit_size = 2.0
	_speaker.max_distance = 20.0
	add_child(_speaker)
	var u := Usable.make(self, _box_at() * Vector3(0, 1.55, -_wide(_box_pole()) * 0.94 - 0.245), Vector3(0.33, 0.49, 0.03), "Flasher box", _try_door, func() -> String:
		if open:
			return "Close the door"
		return "Unlock with %s" % Kit.KEYS[KEY] if GameState.help >= 1 else "Unlock")
	u.basis = _box_at().basis
	uses.door = u
	follow()


func _show(under: Node3D, surfaces: Array) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.mesh_of(surfaces)
	under.add_child(mi)


# ---------------------------------------------------------------- what the technician can do

## Which of Kit.KEYS opens the box.
const KEY := 2


func _box_pole() -> Dictionary:
	return b.d.poles[int(b.d.cabinet.pole)]


## The foot of the pole with the box: -Z is away from it, toward whoever opens it.
func _box_at() -> Transform3D:
	return Transform3D(Basis.looking_at(Vector3(b.d.cabinet.f[0], 0, b.d.cabinet.f[1]), Vector3.UP), _v(_box_pole().p))


## Somewhere at it, for the walk-through: a name from `uses`, or "near" for the nearest head.
func point(id: String) -> Variant:
	if id == "near":
		var from := GameState.player.global_position
		var best := head_at[0]
		for h in head_at:
			if h.distance_to(from) < best.distance_to(from):
				best = h
		return best
	return uses[id].global_position if uses.has(id) else null


func _tell(what: String, info: Variant = null) -> void:
	(get_parent() as Beacons).done.emit(b, what, info)


func _change(what: String, v: Variant) -> void:
	(get_parent() as Beacons).change(b, what, v)


## Shows it as `b.state` has it, whoever changed that.
func follow() -> void:
	if not ready_:
		return
	_aim()
	_kinds()
	var wide: bool = b.state.get("door", false)
	if wide != open:
		open = wide
		_play("door")
		var tw := create_tween()
		tw.tween_property(_door, "rotation:y", deg_to_rad(118.0) if open else 0.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if open:
			_build_inside()
			(uses.door as Usable).transform = _box_at() * Transform3D(Basis(Vector3.UP, deg_to_rad(118.0)), Vector3(-0.158, 1.55, -_wide(_box_pole()) * 0.94 - 0.241)).translated_local(Vector3(0.158, 0, 0))
		else:
			(uses.door as Usable).transform = _box_at() * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, -_wide(_box_pole()) * 0.94 - 0.245))
			tw.tween_callback(_clear_inside)
	if _flasher:
		_flasher.visible = b.flasher().in


func _play(what: String) -> void:
	_speaker.stream = Sounds.small(what)
	_speaker.play()


func _try_door() -> void:
	if not open:
		var who: Crew = GameState.player.life if GameState.player else null
		if who:
			GameState.toast.emit("This box is the signal crew's. You don't have the key.", "warn")
			_play("rattle")
			return
		if GameState.help >= 2:
			Kit.key = KEY
		if Kit.key != KEY:
			GameState.toast.emit("The %s doesn't fit this lock. Press %s for the next key." % [Kit.KEYS[Kit.key], Keys.title("next_key")], "warn")
			_play("rattle")
			return
	_change("door", true if not open else null)
	_tell("door_open" if open else "door_closed")


func _clear_inside() -> void:
	if _in == null or open:
		return
	for k: String in ["flasher", "line", "out1", "out2"]:
		if uses.has(k):
			uses[k].retire()
			uses.erase(k)
	_in.queue_free()
	_in = null
	_flasher = null
	_leds.clear()


## The flasher on its socket, the breaker above it and the terminals under it.
func _build_inside() -> void:
	if _in:
		return
	_in = Node3D.new()
	# From here -Z is still toward the player, and +X is on their left.
	_in.transform = _box_at() * Transform3D(Basis.IDENTITY, Vector3(0, 1.55, -_wide(_box_pole()) * 0.94 - 0.031))
	add_child(_in)
	var kit := {}
	var box := func(key: String, c: Vector3, half: Vector3) -> void: Hardware.box(kit, key, Transform3D(Basis.IDENTITY, c), half)
	box.call("white", Vector3(0, 0, -0.004), Vector3(0.150, 0.230, 0.003))
	box.call("dark", Vector3(0.09, 0.15, -0.035), Vector3(0.020, 0.045, 0.028))
	box.call("ivory", Vector3(0.09, 0.158, -0.067), Vector3(0.006, 0.012, 0.006))
	box.call("dark", Vector3(0, 0.02, -0.018), Vector3(0.062, 0.030, 0.011))
	box.call("dark", Vector3(0, -0.15, -0.015), Vector3(0.105, 0.022, 0.009))
	for i in 5:
		box.call("bare", Vector3(0.08 - i * 0.04, -0.15, -0.026), Vector3(0.008, 0.010, 0.003))
	for q: Array in [[Vector3(0.09, 0.105, -0.03), Vector3(0.08, -0.13, -0.022)], [Vector3(0.03, -0.01, -0.022), Vector3(0.0, -0.13, -0.022)], [Vector3(-0.03, -0.01, -0.022), Vector3(-0.04, -0.13, -0.022)]]:
		Hardware.tube(kit, "cable", [q[0], q[0].lerp(q[1], 0.3) + Vector3(0.02, 0, -0.012), q[0].lerp(q[1], 0.75) + Vector3(0.012, 0, -0.012), q[1]], [0.004, 0.004, 0.004, 0.004], 5, Vector3.BACK)
	_show(_in, Hardware.surfaces(kit))
	_flasher = Node3D.new()
	_in.add_child(_flasher)
	kit = {}
	box = func(key: String, c: Vector3, half: Vector3) -> void: Hardware.box(kit, key, Transform3D(Basis.IDENTITY, c), half)
	box.call("alu", Vector3(0, 0.03, -0.085), Vector3(0.052, 0.062, 0.055))
	box.call("dark", Vector3(0, 0.03, -0.1415), Vector3(0.046, 0.055, 0.002))
	_show(_flasher, Hardware.surfaces(kit))
	for c in 2:
		var mi := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.006
		s.height = 0.012
		s.radial_segments = 10
		s.rings = 5
		mi.mesh = s
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.25, 0.02, 0.02)
		m.emission = Color(1.0, 0.12, 0.08)
		mi.material_override = m
		mi.position = Vector3(0.02 - c * 0.04, 0.06, -0.145)
		_flasher.add_child(mi)
		_leds.append(m)
	var u := Usable.make(_in, Vector3(0, 0.03, -0.085), Vector3(0.12, 0.14, 0.12), func() -> String: return "Flasher" if b.flasher().in else "Flasher socket, empty")
	u.part = "flasher"
	u.hold = 0.8
	u.second_hint = func() -> String:
		if b.flasher().in:
			return "Pull it out"
		return "Fit the flasher" if Kit.has("flasher") else "Needs a flasher from the truck"
	u.second = _swap
	uses.flasher = u
	u = Usable.make(_in, Vector3(0.09, 0.15, -0.045), Vector3(0.05, 0.10, 0.06), "Breaker")
	u.info.point = "fl:line"
	u.info.reading = func() -> String: return "%.1f volts AC" % (119.6 if b.powered else 0.0)
	uses.line = u
	for c in 2:
		u = Usable.make(_in, Vector3(0.0 - c * 0.04, -0.15, -0.03), Vector3(0.036, 0.05, 0.03), "Wire to the lights, circuit %d" % (c + 1))
		u.info.point = "fl:out%d" % (c + 1)
		u.info.reading = func() -> String: return "%.1f volts AC" % (118.9 if b.on(c, _beat) else 0.0)
		uses["out%d" % (c + 1)] = u
	for q: String in ["flasher", "line", "out1", "out2"]:
		(uses[q] as Usable).reach = 2.0


func _swap() -> void:
	var item := b.flasher()
	if item.in:
		if not Kit.take_out("flasher", item.bad.duplicate()):
			GameState.toast.emit("Your hands are full. Put something back in the truck first.", "warn")
			return
		_change("flasher", {"in": false, "bad": {}})
		_tell("pulled", ["flasher", "Flasher", item.bad.duplicate()])
	else:
		var got := Kit.draw("flasher")
		if got.is_empty():
			GameState.toast.emit("You need a flasher. Get one from the truck.", "warn")
			return
		_change("flasher", {"in": true, "bad": got.bad.duplicate()})
		_tell("fitted", ["flasher", "Flasher", got])
	_play("click")


func _head_use(i: int) -> void:
	var l := b.lamps[i]
	var h: int = l.hanger
	var name_ := "%s flashing light, %s" % ["Red" if l.red else "Yellow", b.d.approaches[l.leg].bound]
	var u := Usable.make(hangers[h], _face(i) + (l.way as Vector3) * 0.09, Vector3(0.36, 0.36, 0.17), func() -> String: return name_ + (", turned out of line" if b.turned(h) != 0.0 else ""))
	u.basis = Basis.looking_at(-(l.way as Vector3), Vector3.UP)
	u.reach = 22.0
	u.hint = func() -> String: return GameState.truck.up_hint(head_at[i]) if GameState.player.perch.is_empty() else ""
	u.act = func() -> void:
		if not GameState.player.perch.is_empty():
			return
		if GameState.truck.can_reach(head_at[i]):
			GameState.truck.raise(head_at[i], hangers[h].basis * -(l.way as Vector3), null)
		else:
			GameState.truck.fall_short(head_at[i])
	u.hold = 1.5
	u.second_hint = func() -> String: return "Aim it again" if b.turned(h) != 0.0 and not GameState.player.perch.is_empty() else ""
	u.second = func() -> void:
		if b.turned(h) == 0.0 or GameState.player.perch.is_empty():
			return
		var left: Dictionary = b.state.turned.duplicate()
		left.erase(h)
		_change("turned", left)
		_tell("aimed", h)
		GameState.toast.emit("Aimed down the road again and tightened.", "good")
	uses["head:%d" % i] = u


## The lens with what is behind it, from up close.
func _lamp_use(i: int) -> void:
	var l := b.lamps[i]
	var type := "led_red_ball" if l.red else "led_yellow_ball"
	var name_: String = Kit.PARTS[type][0]
	var old := func() -> bool: return b.kind(i) == LampKind.BULB
	var u := Usable.make(hangers[l.hanger], _face(i) - (l.way as Vector3) * 0.03, Vector3(0.31, 0.31, 0.09), "")
	u.basis = Basis.looking_at(-(l.way as Vector3), Vector3.UP)
	u.reach = 2.2
	u.fallback = uses["head:%d" % i]
	u.part = type
	u.hold = 1.2
	u.label = func() -> String: return (name_.replace("LED module", "bulb and lens") if old.call() else name_) + {"out": ", removed", "dead": ", dark", "part": ", partly dark"}.get(b.lamp(i), "")
	u.second_hint = func() -> String:
		if b.lamp(i) == "out":
			return "Fit the %s" % Kit.low(type) if Kit.has(type) else "Needs %s from the truck" % Kit.a(type)
		return "Take out the bulb, mirror and lens" if old.call() else "Take the module out"
	u.second = func() -> void:
		var all: Dictionary = b.state.get("lamps", {}).duplicate()
		if b.lamp(i) == "out":
			var got := Kit.draw(type)
			if got.is_empty():
				GameState.toast.emit("You need %s from the truck." % Kit.a(type), "warn")
				return
			all.erase(i)
			if str(got.bad.get("lamp", "")) != "":
				all[i] = "part" if got.bad.lamp in ["part", "few"] else "dead"
			if got.new or old.call():
				_change("leds", (b.state.get("leds", {}) as Dictionary).merged({i: true}))
			_change("lamps", all)
			_tell("fitted", [type, name_, got])
		else:
			var bad := {} if b.lamp(i) == "" else {"lamp": b.lamp(i)}
			# A bulb comes out with its mirror and its lens, and goes in the scrap.
			if old.call():
				bad.bulb = true
			elif not Kit.take_out(type, bad):
				GameState.toast.emit("Your hands are full. Put something back in the truck first.", "warn")
				return
			all[i] = "out"
			_change("lamps", all)
			_tell("pulled", [type, name_, bad])
		_play("click")
	uses["mod:%d" % i] = u


# ---------------------------------------------------------------- the shapes, on another thread

func _draw(out: Dictionary) -> void:
	for i in b.d.poles.size():
		out["pole%d" % i] = Hardware.surfaces(_pole(i))
	var kit := {}
	if b.d.has("wire"):
		_wire(kit)
	_box(kit)
	out.still = Hardware.surfaces(kit)
	# The door, round its hinge on the right.
	kit = {}
	Hardware.box(kit, "alu", Transform3D(Basis.IDENTITY, Vector3(0.158, 0, 0)), Vector3(0.158, 0.238, 0.006))
	Hardware.box(kit, "dark+", Transform3D(Basis.IDENTITY, Vector3(0.283, 0, -0.011)), Vector3(0.012, 0.035, 0.008))
	out.door = Hardware.surfaces(kit)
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
	var p := _box_pole()
	var foot := _v(p.p)
	var r := _wide(p) * 0.94
	var at := _box_at()
	# In this frame -Z is away from the pole, toward whoever opens it.
	var box := func(key: String, c: Vector3, half: Vector3) -> void: Hardware.box(kit, key, at * Transform3D(Basis.IDENTITY, c), half)
	# Four sides and a back: the door is drawn by itself.
	box.call("alu", Vector3(0, 1.55, -r - 0.028), Vector3(0.17, 0.25, 0.003))
	for x: float in [-0.168, 0.168]:
		box.call("alu", Vector3(x, 1.55, -r - 0.13), Vector3(0.002, 0.25, 0.105))
	for y: float in [1.302, 1.798]:
		box.call("alu", Vector3(0, y, -r - 0.13), Vector3(0.17, 0.002, 0.105))
	box.call("alu", Vector3(0, 1.812, -r - 0.135), Vector3(0.185, 0.010, 0.125))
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
	# A head by itself hangs right on the pipe, and the cable goes in beside it.
	var into := top if faces.size() > 1 else HALF - down
	Hardware.tube(kit, pipe, [Vector3(0, -0.10, 0), Vector3(0, into if faces.size() > 1 else into - Hardware.INTO, 0)], [0.020, 0.020], 9)
	Hardware.tube(kit, "cable", [Vector3(0.02, -0.02, 0.02), Vector3(0.05, -0.06, 0.04), Vector3(0.075, -0.13, 0.05), Vector3(0.075, -0.22, 0.05), Vector3(0.055, into + 0.13, 0.04), Vector3(0.012, into + 0.02, 0.010)], [0.0115, 0.0115, 0.0115, 0.0115, 0.0115, 0.0115], 6, Vector3.BACK)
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
			Hardware.tube(kit, pipe, [Vector3(0, top + 0.008, 0), plug * 0.86 + Vector3(0, top + 0.004, 0), plug + Vector3(0, HALF - down - Hardware.INTO, 0)], [0.026, 0.020, 0.030], 8, way.cross(Vector3.UP))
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
