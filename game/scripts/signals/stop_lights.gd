class_name StopLights
extends Node3D
## The STOP signs with lights of their own (tools/world/stop_lights.mjs): a red head over the sign, or LEDs in its border. Each has its panel
## and its battery, so a power outage is nothing to them, and flashes day and night. The sign decides, and traffic does not look
## at them. A map without any has nothing here.
##
## Whoever has work with one sets `wanted` of its post, and `flashing` says what drivers see. All that are out of sight cost nothing.

const DRAW := 700.0
## From the middle of the face back to the middle of the post, m: it goes over the one that the sign has.
const BEHIND := 0.030

## One of them.
class Light:
	var d: Dictionary                 # as world.json has it
	var id := 0
	var at: Vector3
	var post: SolarPost               # null until somebody comes near

var signals: Signals
var list: Array[Light] = []
var near: Array[Light] = []
var _look := 0.0


func setup(net: Dictionary, s: Signals) -> void:
	signals = s
	for d: Dictionary in net.get("stop_lights", []):
		var l := Light.new()
		l.d = d
		l.id = int(d.id)
		l.at = Vector3(d.p[0], d.p[1], d.p[2])
		list.append(l)
	set_process(not list.is_empty())


## What the kit is to build for one, whose own space has the south at `south`.
static func spec_of(d: Dictionary, south: Vector3) -> Dictionary:
	var s := {"slim": true, "high": float(d.high), "south": south, "heads": [], "rate": float(d.rate), "lamps": hash("stop light %d" % int(d.id))}
	if d.has("neck"):
		s.neck = float(d.neck)
	if d.has("heads"):
		s.heads = (d.heads as Array).map(func(h: Array) -> Vector2: return Vector2(h[0], h[1]))
		s.merge({"type": "oneR", "body": d.get("body", "black"), "visor": "cut"})
	if d.has("leds"):
		# The face stands a little before the post, see prefabs.mjs.
		s.edge = {"n": int(d.leds.n), "flat": float(d.leds.flat), "up": float(d.up), "ahead": BEHIND + 0.012, "white": d.leds.color == "W"}
	return s


func _build(l: Light) -> void:
	var f := Vector3(l.d.f[0], 0, l.d.f[1])
	l.post = SolarPost.new()
	l.post.transform = Transform3D(Basis.looking_at(f, Vector3.UP), l.at - f * BEHIND)
	add_child(l.post)
	l.post.setup(spec_of(l.d, l.post.basis.inverse() * Vector3(0, 0, 1)))
	l.post.wanted = true


func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.5
		refresh()
	if near.is_empty():
		return
	# Between two of its tenths of a second the clock of the signals stands still.
	var now := signals.clock + signals.since()
	for l in near:
		l.post.show_(now + l.id * 0.41)          # no two of them keep step


## Looks which are within sight. One is built when somebody first comes near, and stays: at most one each time.
func refresh() -> void:
	near.clear()
	var built := false
	for l in list:
		var far := Vector2(l.at.x - signals.focus.x, l.at.z - signals.focus.z).length()
		if far < DRAW and l.post == null and not built:
			_build(l)
			built = true
		if l.post:
			l.post.visible = far < DRAW
			if l.post.visible:
				near.append(l)


## The one at this junction and leg, or null.
func on_leg(node: int, leg: int) -> Light:
	for l in list:
		if int(l.d.node) == node and int(l.d.leg) == leg:
			return l
	return null
