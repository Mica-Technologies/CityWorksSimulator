class_name TowWinch
extends Node3D
## The winch of a tow truck: a drum with a clutch, thirty metres of wire rope and a hook on its end. The rope is a stiff
## spring that can only pull. It runs from the drum, over the roller at the tail of the bed when that is in the way.

signal stalled
signal snapped_tight                 # the slack ran out with a jerk

const MAX := 30.0
const STIFF := 160000.0              # newtons for each metre it is stretched
const STALL := 38000.0
const SPEED := 0.32                  # metres a second at the drum, with nothing on it

var drum := Callable()               # -> Vector3
var roller := Callable()             # -> [the bed's Transform3D, z of the roller, y of it], or []
var state := "home"                  # "home", "hand" or "on"
var on: Casualty
var eye := "front"
var out := 0.6
var tension := 0.0
var way := 0.0                       # -1 in, +1 out
var free := false                    # the clutch is out: the drum turns by itself
var hand := Vector3.INF              # where the hook is, in somebody's hand
var straight := 0.0                  # how far off the line of the bed it pulls, in degrees
var _was := 0.0
var _stall := 0.0
var _rope: Array[MeshInstance3D] = []
var _hook := MeshInstance3D.new()


func _ready() -> void:
	process_physics_priority = 12
	top_level = true
	for i in 9:
		var mi := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.0065
		c.bottom_radius = 0.0065
		c.height = 1.0
		c.radial_segments = 6
		c.rings = 1
		mi.mesh = c
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.43, 0.44)
		m.metallic = 0.7
		m.roughness = 0.45
		c.material = m
		mi.visible = false
		add_child(mi)
		_rope.append(mi)
	_hook.mesh = TowModels.hook()
	add_child(_hook)


func hook_at() -> Vector3:
	match state:
		"hand": return hand
		"on": return on.car.to_global(on.eye(eye)) if is_instance_valid(on) else Vector3.INF
	return drum.call()


func attach(c: Casualty, which: String) -> void:
	on = c
	eye = which
	state = "on"
	var p := path()
	out = maxf(0.6, length(p) + 0.10)
	_was = length(p)
	c.wake()


func release() -> void:
	if is_instance_valid(on):
		on.pull = Vector3.ZERO
		on.lead = Vector3.INF
		on.held = false
	on = null
	tension = 0.0
	state = "hand"


func home() -> void:
	release()
	state = "home"
	out = 0.6
	free = false


## The points it runs through, from the drum to the hook.
func path() -> Array[Vector3]:
	var a: Vector3 = drum.call()
	var c := hook_at()
	var r: Array = roller.call()
	if not r.is_empty():
		var t: Transform3D = r[0]
		var h := t.affine_inverse() * c
		var d := t.affine_inverse() * a
		if h.z > float(r[1]) + 0.05:
			var y := lerpf(d.y, h.y, (float(r[1]) - d.z) / (h.z - d.z))
			if y < float(r[2]):
				var x := clampf(lerpf(d.x, h.x, (float(r[1]) - d.z) / (h.z - d.z)), -0.7, 0.7)
				return [a, t * Vector3(x, r[2], r[1]), c]
	return [a, c]


static func length(p: Array[Vector3]) -> float:
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l


func _physics_process(delta: float) -> void:
	if not drum.is_valid():
		return
	tension = 0.0
	if state == "on" and not is_instance_valid(on):
		release()
		state = "home"
	if state == "hand":
		out = clampf(length(path()) + 0.2, 0.6, MAX)
	elif state == "on":
		var p := path()
		var l := length(p)
		var rate := (l - _was) / delta
		_was = l
		if free:
			out = clampf(maxf(out, l + 0.05), 0.6, MAX)
		elif way != 0.0:
			var load_ := maxf(0.0, l - out) * STIFF
			var v := SPEED * (1.0 - 0.45 * clampf(load_ / STALL, 0.0, 1.0))
			if way < 0.0 and load_ >= STALL:
				v = 0.0
				_stall += delta
				if _stall > 0.8:
					_stall = -4.0
					stalled.emit()
			out = clampf(out + way * v * delta, 0.6, MAX)
		else:
			_stall = 0.0
		var stretch := l - out
		if stretch > 5.0:
			return    # the truck has been put somewhere else, and the car follows in a moment
		on.held = stretch <= 0.0 and (way == 0.0 or on.car.linear_velocity.length() > 0.4)
		if stretch > 0.0:
			var damp := 2.0 * 0.25 * sqrt(STIFF * on.car.mass)
			tension = clampf(STIFF * stretch + damp * clampf(rate, -1.0, 1.0), 0.0, STALL * 1.4)
			if stretch > 0.6:
				# Something else has taken it away: the drum slips.
				out = l - 0.6
			on.wake()
		var to := (p[p.size() - 2] - p[p.size() - 1]).normalized()
		on.pull = to * tension
		on.pull_at = on.eye(eye)
		on.lead = Vector3.INF
		var bed: Array = roller.call()
		if not bed.is_empty() and eye == "front":
			var h: Vector3 = (bed[0] as Transform3D).affine_inverse() * p[p.size() - 1]
			on.lead = (bed[0] as Transform3D) * Vector3(0.0, h.y, maxf(h.z - 3.0, 0.3))
		if tension > 1500.0:
			var line := -on.car.global_basis.z * (1.0 if eye == "front" else -1.0)
			straight = rad_to_deg(acos(clampf(Vector3(line.x, 0, line.z).normalized().dot(Vector3(to.x, 0, to.z).normalized()), -1.0, 1.0)))
	else:
		out = 0.6


func _process(_delta: float) -> void:
	if not drum.is_valid():
		return
	var p := path()
	var at := p[p.size() - 1]
	var from := p[p.size() - 2]
	_hook.global_position = at if state != "home" else at + Vector3(0, -0.12, 0)
	_hook.visible = state != "hand"
	if state != "home" and at.distance_to(from) > 0.05:
		_hook.global_basis = Basis.looking_at((at - from).normalized(), Vector3.UP if absf((at - from).normalized().y) < 0.95 else Vector3.RIGHT)
	# A slack rope hangs, and lies on the ground.
	var sag := clampf((out - length(p)) * 0.9, 0.0, 1.2) if tension <= 0.0 else 0.0
	var pts: Array[Vector3] = []
	for i in p.size() - 1:
		var n := 1 if sag < 0.01 else (4 if p.size() == 3 else 8)
		var low := (minf(p[i].y, p[i + 1].y) - 0.05)
		for k in n + (1 if i == p.size() - 2 else 0):
			var t := float(k) / n
			var q := p[i].lerp(p[i + 1], t)
			q.y = maxf(minf(q.y, low), q.y - sag * 4.0 * t * (1.0 - t))
			pts.append(q)
	for i in _rope.size():
		var show_ := state != "home" and i < pts.size() - 1
		_rope[i].visible = show_
		if show_:
			var d := pts[i + 1] - pts[i]
			var l := maxf(d.length(), 0.001)
			var y := d / l
			var side := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
			_rope[i].global_transform = Transform3D(Basis(side, y * l, side.cross(y)), (pts[i] + pts[i + 1]) / 2.0)
