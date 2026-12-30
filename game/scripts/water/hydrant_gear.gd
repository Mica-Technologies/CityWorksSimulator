class_name HydrantGear
extends Node3D
## What crews put on a hydrant and turn it with: the diffuser, a gauge on an outlet, the wrench on the nut, the coupling of a
## supply line. Its caps come off meanwhile and hang on their chains (Hydrants.wear). There is one for the city, and each trade
## tells it what it has on which hydrant (`put`); what a trade does not say again is taken off.

const TURNS := 14.0
const FACE := 200.0                  # what the gauge goes up to, in psi

static var _c := {}

var world: World
var _said := {}                      # trade -> what it has on which hydrant
var _on := {}                        # hydrant -> {what: its node}
var _at := {}                        # hydrant -> how far open its wrench stands
var _to := {}                        # and where it goes: it is told a few times a second, and turns smoothly
var _key: MeshInstance3D             # the key on a valve in the street, while somebody turns it
var _key_t := 0.0


func _init(w: World) -> void:
	world = w
	name = "HydrantGear"


func _ready() -> void:
	set_process(false)


## `mine`: hydrant -> {"diffuser": true, "gauge": psi, "wrench": how far open, "hose": true, "off": true (its cap alone),
## "out": true, "class": what its top shows, 4 for none}. Nothing new costs nothing.
func put(who: String, mine: Dictionary) -> void:
	if _said.get(who, {}) == mine:
		return
	_said[who] = mine
	var all := {}
	for said: Dictionary in _said.values():
		for h: int in said:
			all[h] = (all.get(h, {}) as Dictionary).merged(said[h], true)
	for h: int in _on.keys():
		if not all.has(h):
			_clear(h)
	for h: int in all:
		var want: Dictionary = all[h]
		var have: Dictionary = _on.get_or_add(h, {})
		for k: String in have.keys():
			if not want.has(k):
				have[k].queue_free()
				have.erase(k)
				if k == "wrench":
					_at.erase(h)
		for k: String in ["diffuser", "gauge", "wrench", "hose"]:
			if want.has(k) and not have.has(k):
				have[k] = _stand(h, k)
		if want.has("wrench"):
			_to[h] = float(want.wrench)
			_at[h] = _at.get(h, _to[h])
			_wrench(h)
			set_process(true)
		if want.has("gauge"):
			(have.gauge.get_child(0).get_child(0) as Node3D).rotation.y = deg_to_rad(135.0 - 270.0 * clampf(float(want.gauge) / FACE, 0.0, 1.0))
		var bits := 0
		if ["diffuser", "hose", "off"].any(func(k: String) -> bool: return want.has(k)):
			bits |= Hydrants.FRONT_OFF
		if want.has("gauge"):
			bits |= Hydrants.LEFT_OFF
		if want.has("out"):
			bits |= Hydrants.OUT
		world.hydrants.wear(h, bits, int(want.get("class", -1)))


func _clear(h: int) -> void:
	for n: Node in _on[h].values():
		n.queue_free()
	_on.erase(h)
	_at.erase(h)
	world.hydrants.wear(h, 0)


## The key on the nut of a valve in the street, turned by so much since the last time. It is gone a moment after.
func turn_key(at: Vector3, turns: float) -> void:
	if _key == null:
		_key = MeshInstance3D.new()
		_key.mesh = key()
		add_child(_key)
	_key.visible = true
	_key.global_position = at
	_key.rotate_y(-turns * TAU)
	_key_t = 0.6
	set_process(true)


func _wrench(h: int) -> void:
	(_on[h].wrench as Node3D).transform = _nut(h) * Transform3D(Basis(Vector3.UP, _at[h] * TURNS * TAU), Vector3.ZERO)


func _process(delta: float) -> void:
	var busy := false
	for h: int in _at:
		if _at[h] != _to[h]:
			_at[h] = move_toward(_at[h], _to[h], maxf(0.02, absf(_to[h] - _at[h]) * 9.0) * delta)
			_wrench(h)
			busy = true
	if _key_t > 0.0:
		_key_t -= delta
		busy = true
		if _key_t <= 0.0:
			_key.visible = false
	if not busy:
		set_process(false)


## The nut that works it: on top, or at the back of the large outlet.
func _nut(h: int) -> Transform3D:
	var t := world.hydrants.place(h)
	if world.hydrants.wet:
		return t * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, HydrantShape.PUMPER, HydrantShape.STEM + 0.012))
	return t * Transform3D(Basis.IDENTITY, Vector3(0, HydrantShape.NUT[world.hydrants.make(h)] + 0.02, 0))


## Where the large outlet of a hydrant ends, for a line that is screwed on.
static func outlet(w: World, h: int, out := 0.0) -> Vector3:
	return w.hydrants.place(h) * Vector3(0, HydrantShape.PUMPER, -HydrantShape.OUTLET - out)


static func faces(w: World, h: int) -> Vector3:
	return -w.hydrants.place(h).basis.z


func _stand(h: int, what: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = {"diffuser": diffuser, "gauge": gauge, "wrench": wrench, "hose": coupling}[what].call()
	add_child(n)
	var t := world.hydrants.place(h)
	match what:
		"diffuser", "hose": n.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, HydrantShape.PUMPER, -HydrantShape.OUTLET))
		"gauge": n.transform = t * (Transform3D(Basis.IDENTITY, Vector3(0, HydrantShape.UPPER, -HydrantShape.OUTLET)) if world.hydrants.wet else Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-HydrantShape.OUTLET, HydrantShape.HOSE, 0)))
	if what == "gauge":
		var needle := MeshInstance3D.new()
		needle.mesh = _of("needle", func(s: Solid) -> void:
			s.box(Vector3(0, 0, -0.012), Vector3(0.0014, 0.0008, 0.020), "red", 0.0005)
			s.turned(Vector3(0, -0.001, 0), Vector3.UP, [Vector2(0.004, 0.0), Vector2(0.004, 0.003), Vector2(0.0, 0.003)], "black", 10))
		# It lies in the dial, which looks up at whoever bends over it.
		var dial := Node3D.new()
		dial.transform = _dial() * Transform3D(Basis.IDENTITY, Vector3(0, 0.0205, 0))
		n.add_child(dial)
		dial.add_child(needle)
	return n


static func _dial() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(0, 0.105, -0.055))


static func _of(what: String, build: Callable) -> ArrayMesh:
	if not _c.has(what):
		var s := Solid.new()
		build.call(s)
		_c[what] = s.mesh()
	return _c[what]


# ---------------------------------------------------------------- shapes. On an outlet they start at its threads, out toward -Z

## A swivel with ears to turn it by.
static func _swivel(s: Solid, r: float, what: String) -> void:
	s.turned(Vector3(0, 0, 0.028), Vector3.FORWARD, [Vector2(r * 0.90, 0.0), Vector2(r, 0.002), Vector2(r, 0.040), Vector2(r * 0.94, 0.044), Vector2(r * 0.78, 0.050)], what, 26)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		s.rod(Vector3(cos(a) * r * 0.95, sin(a) * r * 0.95, 0.006), Vector3(cos(a) * (r + 0.022), sin(a) * (r + 0.022), 0.006), 0.008, what, 8)


## Breaks the jet up, so that it neither digs a hole in a lawn nor knocks anybody down: an elbow, and a cone behind a grille.
static func diffuser() -> ArrayMesh:
	return _of("diffuser", func(s: Solid) -> void:
		_swivel(s, 0.088, "#a8792e:0.38:0.75")
		s.turned(Vector3(0, 0, -0.018), Vector3.FORWARD, [Vector2(0.066, 0.0), Vector2(0.066, 0.06), Vector2(0.074, 0.075), Vector2(0.118, 0.27), Vector2(0.126, 0.275), Vector2(0.126, 0.300), Vector2(0.112, 0.300), Vector2(0.104, 0.262)], "yellow", 28)
		s.turned(Vector3(0, 0, -0.262), Vector3.FORWARD, [Vector2(0.110, 0.0), Vector2(0.0, 0.0)], "black", 28)
		for k in 9:
			var x := (k - 4) * 0.025
			var l := sqrt(maxf(0.0, 0.113 * 0.113 - x * x))
			s.rod(Vector3(x, -l, -0.308), Vector3(x, l, -0.308), 0.0035, "steel", 6)
			s.rod(Vector3(-l, x, -0.302), Vector3(l, x, -0.302), 0.0035, "steel", 6)
		# The handle on top, and a safety chain back to the hydrant.
		s.tube([Vector3(0, 0.082, -0.11), Vector3(0, 0.125, -0.12), Vector3(0, 0.140, -0.18), Vector3(0, 0.137, -0.25)], 0.008, "black", 8))


## A cap with a gauge on it and a little cock to let the air out.
static func gauge() -> ArrayMesh:
	return _of("gauge", func(s: Solid) -> void:
		s.turned(Vector3(0, 0, 0.026), Vector3.FORWARD, [Vector2(0.056, 0.0), Vector2(0.061, 0.002), Vector2(0.061, 0.040), Vector2(0.050, 0.050), Vector2(0.020, 0.056), Vector2(0.016, 0.075), Vector2(0.0, 0.075)], "#a8792e:0.36:0.8", 24)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 0.066, 0, 0.004), Vector3(0.010, 0.009, 0.012), "#a8792e:0.36:0.8", 0.003)
		s.tube([Vector3(0, 0, -0.042), Vector3(0, 0.03, -0.052), Vector3(0, 0.095, -0.053)], 0.008, "#a8792e:0.36:0.8", 10)
		s.rod(Vector3(-0.038, 0.030, -0.052), Vector3(0.0, 0.030, -0.052), 0.005, "steel", 8)
		s.box(Vector3(-0.040, 0.036, -0.052), Vector3(0.004, 0.012, 0.004), "steel", 0.002)
		s.at = _dial()
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, -0.012), Vector2(0.036, -0.012), Vector2(0.044, -0.006), Vector2(0.044, 0.022), Vector2(0.041, 0.025), Vector2(0.038, 0.022), Vector2(0.038, 0.017)], "black", 30)
		s.turned(Vector3(0, 0.017, 0), Vector3.UP, [Vector2(0.038, 0.0), Vector2(0.0, 0.0001)], "#efefe8:0.5:0.0:0.1", 30)
		# From 0 at the lower left round to 200 at the lower right, a long mark every 50.
		for k in 21:
			var a := deg_to_rad(135.0 - 270.0 * k / 20.0)
			var way := Vector3(-sin(a), 0, -cos(a))
			var long := 0.0045 if k % 5 == 0 else 0.0022
			s.at = _dial() * Transform3D(Basis(way.cross(Vector3.UP), Vector3.UP, -way), Vector3(0, 0.0178, 0) + way * (0.0345 - long))
			s.box(Vector3.ZERO, Vector3(0.0009 if k % 5 == 0 else 0.0005, 0.0004, long), "black", 0.0002))


## The hydrant wrench: a head that takes nuts with five sides, and a long bar. The nut is at the origin.
static func wrench() -> ArrayMesh:
	return _of("wrench", func(s: Solid) -> void:
		s.turned(Vector3(0, -0.014, 0), Vector3.UP, [Vector2(0.027, 0.0), Vector2(0.044, 0.0), Vector2(0.047, 0.004), Vector2(0.047, 0.026), Vector2(0.044, 0.030), Vector2(0.027, 0.030), Vector2(0.027, 0.0)], "worn", 26)
		s.box(Vector3(0, 0.001, -0.066), Vector3(0.017, 0.012, 0.026), "worn", 0.006)
		s.rod(Vector3(0, 0.001, -0.075), Vector3(0, 0.001, -0.42), 0.0105, "worn", 12)
		s.rod(Vector3(0, 0.001, -0.30), Vector3(0, 0.001, -0.425), 0.0135, "red", 12))


## The end of a supply line, from the threads to where the hose begins.
static func coupling() -> ArrayMesh:
	return _of("coupling", func(s: Solid) -> void:
		_swivel(s, 0.090, "steel")
		s.turned(Vector3(0, 0, -0.018), Vector3.FORWARD, [Vector2(0.074, 0.0), Vector2(0.080, 0.006), Vector2(0.080, 0.032), Vector2(0.072, 0.036), Vector2(0.066, 0.036), Vector2(0.066, 0.060), Vector2(0.070, 0.064), Vector2(0.066, 0.068), Vector2(0.066, 0.080), Vector2(0.070, 0.084), Vector2(0.064, 0.090), Vector2(0.050, 0.092)], "steel", 26))


## The key that reaches a valve under the street: a bar as tall as a person's chest with a handle across. The nut is at the origin.
static func key() -> ArrayMesh:
	return _of("key", func(s: Solid) -> void:
		s.box(Vector3(0, -0.02, 0), Vector3(0.031, 0.045, 0.031), "worn", 0.005)
		s.rod(Vector3(0, 0.02, 0), Vector3(0, 1.10, 0), 0.0125, "worn", 12)
		s.rod(Vector3(-0.30, 1.10, 0), Vector3(0.30, 1.10, 0), 0.0135, "worn", 12)
		for e: float in [-1.0, 1.0]:
			s.rod(Vector3(e * 0.18, 1.10, 0), Vector3(e * 0.305, 1.10, 0), 0.0175, "red", 12))


## What is left in the ground where a car took one off: the lower half of the flange, and bolts that did what they are for.
static func torn() -> ArrayMesh:
	return _of("torn", func(s: Solid) -> void:
		s.turned(Vector3(0, -0.10, 0), Vector3.UP, [Vector2(0.118, 0.0), Vector2(0.118, 0.134), Vector2(0.163, 0.134), Vector2(0.168, 0.138), Vector2(0.168, 0.157), Vector2(0.163, 0.161), Vector2(0.088, 0.161), Vector2(0.086, 0.05)], "#4a2a1c:0.8:0.2:0.6", 28)
		s.turned(Vector3(0, -0.05, 0), Vector3.UP, [Vector2(0.088, 0.0), Vector2(0.0, 0.0)], "black", 28)
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			s.rod(Vector3(cos(a) * 0.150, 0.055, sin(a) * 0.150), Vector3(cos(a) * 0.150 + 0.004, 0.066 + 0.012 * (k % 3), sin(a) * 0.150), 0.008, "steel", 7))


## The lid of a meter pit: cast rings and ribs, a finger hole, and the round plug the meter is read through.
static func pit_lid() -> ArrayMesh:
	return _of("pit_lid", func(s: Solid) -> void:
		const IRON := "#2b2826:0.62:0.4:0.9"
		s.turned(Vector3(0, -0.012, 0), Vector3.UP, [Vector2(0.285, 0.0), Vector2(0.285, 0.016), Vector2(0.279, 0.022), Vector2(0.262, 0.022), Vector2(0.260, 0.014), Vector2(0.256, 0.014), Vector2(0.254, 0.021), Vector2(0.0, 0.0212)], IRON, 40)
		for r: float in [0.225, 0.165, 0.105]:
			s.turned(Vector3(0, 0.0085, 0), Vector3.UP, [Vector2(r, 0.0), Vector2(r, 0.004), Vector2(r - 0.016, 0.004), Vector2(r - 0.016, 0.0)], IRON, 36)
		for k in 12:
			var a := TAU * k / 12.0
			s.rod(Vector3(cos(a) * 0.115, 0.0085, sin(a) * 0.115), Vector3(cos(a) * 0.218, 0.0085, sin(a) * 0.218), 0.0042, IRON, 6)
		s.turned(Vector3(0, 0.008, 0), Vector3.UP, [Vector2(0.040, 0.0), Vector2(0.040, 0.007), Vector2(0.036, 0.009), Vector2(0.0, 0.010)], "black", 22)
		s.turned(Vector3(0.195, 0.0088, 0.05), Vector3.UP, [Vector2(0.013, 0.0), Vector2(0.0, 0.0001)], "#050505:0.9", 14))


## The same where it never freezes: a long lid of gray composite in its rim, with a hole for the hook.
static func box_lid() -> ArrayMesh:
	return _of("box_lid", func(s: Solid) -> void:
		s.box(Vector3(0, 0, 0), Vector3(0.300, 0.014, 0.220), "#75726b:0.9:0.0:0.9", 0.006)
		s.box(Vector3(0, 0.004, 0), Vector3(0.262, 0.014, 0.182), "#8d8a82:0.86:0.0:0.9", 0.004)
		for k in 9:
			for j in 5:
				s.box(Vector3((k - 4) * 0.054, 0.0180, (j - 2) * 0.062), Vector3(0.017, 0.0014, 0.0035) if (k + j) % 2 else Vector3(0.0035, 0.0014, 0.017), "#97948c:0.84:0.0:0.9", 0.0008)
		s.box(Vector3(0.215, 0.0182, 0.0), Vector3(0.009, 0.0010, 0.022), "#050505:0.9", 0.0008)
		s.box(Vector3(-0.10, 0.0186, 0.0), Vector3(0.050, 0.0010, 0.028), "black", 0.0008))


## The lid of a curb stop: a small cap on its pipe with a brass screw of five sides.
static func curb_lid() -> ArrayMesh:
	return _of("curb_lid", func(s: Solid) -> void:
		s.turned(Vector3(0, -0.012, 0), Vector3.UP, [Vector2(0.062, 0.0), Vector2(0.062, 0.010), Vector2(0.076, 0.012), Vector2(0.076, 0.019), Vector2(0.070, 0.024), Vector2(0.030, 0.026), Vector2(0.028, 0.020), Vector2(0.0, 0.020)], "#1d3a55:0.6:0.2:0.9", 24)
		s.turned(Vector3(0, 0.007, 0), Vector3.UP, [Vector2(0.013, 0.0), Vector2(0.012, 0.010), Vector2(0.0, 0.010)], "#a8792e:0.36:0.8", 5, true))
