class_name StopLights
extends Node3D
## The STOP signs with lights of their own (tools/world/stop_lights.mjs): a red head over the sign, or LEDs in its border. Each has its panel
## and its battery, so a power outage is nothing to them, and flashes day and night. The sign decides, and traffic does not look
## at them. A map without any has nothing here.
##
## What is wrong with one is in the state of its post, and `flashing` says what drivers see. All that are out of sight cost nothing.

## Something was done at one: a deed, as GameState.deed tells it of a signal.
signal done(l: Light, what: String, info: Variant)

const FIRST := 9000                   # the number of the first of them among all places that a technician is sent to
const NEAR := 45.0                    # so near somebody can soon touch it

const DRAW := 700.0
## From the middle of the face back to the middle of the post, m: it goes over the one that the sign has.
const BEHIND := 0.030

## One of them. A technician can be sent to it, so it has what is asked of a signal as well: `id`, `at`, `d` and `notes`.
class Light:
	var d: Dictionary                 # as world.json has it, with what is needed to park there
	var id := 0
	var at: Vector3
	var notes: Array[String] = []
	var post: SolarPost               # null until somebody comes near, or something is wrong with it
	var turns := false                # nothing else hangs on the post, so all of it can be drawn turned
	var hidden := false               # the city's own sign is, while the post is turned
	var all: StopLights
	var state: Dictionary:
		get: return post.state if post else {}

	func fine() -> bool:
		return post == null or post.fine()

	## Whether that can be its state: it may come from another computer or out of a file.
	func fits(s: Variant) -> bool:
		if not s is Dictionary or s.size() > 12:
			return false
		all.ready_(self)
		return s.keys().all(func(k: Variant) -> bool: return post.fits(k, s[k]) and (k is not String or k != "twist" or turns))

var signals: Signals
var world: World                      # null in a test without a city
var list: Array[Light] = []
var near: Array[Light] = []
var _look := 0.0


func setup(net: Dictionary, s: Signals, w: World = null) -> void:
	signals = s
	world = w
	for d: Dictionary in net.get("stop_lights", []):
		var l := Light.new()
		l.id = FIRST + list.size()
		l.all = self
		l.at = Vector3(d.p[0], d.p[1], d.p[2])
		# It stands at the corner, on the right of those who drive up to it: that is the way a truck comes too.
		var h := -Vector3(d.f[0], 0, d.f[1])
		var by := l.at + h.cross(Vector3.UP) * -3.6
		l.d = d.duplicate()
		l.d.merge({"poles": [{"p": d.p}], "approaches": [{"heading": [h.x, h.z], "stop": [by.x, l.at.y - 0.15, by.z], "lanes": [{"o": 0.0}]}]})
		# Names of streets stay where they are, and so does an ALL WAY under it.
		l.turns = not d.has("neck") and net.has("nodes") and not (net.nodes[int(d.node)].legs as Array).all(func(q: Dictionary) -> bool: return q.stops)
		list.append(l)
	set_process(not list.is_empty())


## What the kit is to build for one, whose own space has the south at `south`.
static func spec_of(d: Dictionary, south: Vector3) -> Dictionary:
	var s := {"slim": true, "high": float(d.high), "south": south, "heads": [], "rate": float(d.rate), "lamps": hash("stop light %d" % int(d.id)),
		"auto": "DAY AND NIGHT", "part": "led_stop", "lamp": "Red light"}
	if d.has("neck"):
		s.neck = float(d.neck)
	if d.has("heads"):
		s.heads = (d.heads as Array).map(func(h: Array) -> Vector2: return Vector2(h[0], h[1]))
		s.merge({"type": "oneR", "body": d.get("body", "black"), "visor": "cut"})
	if d.has("leds"):
		# The face stands a little before the post, see prefabs.mjs.
		s.merge({"part": "sign_led", "lamp": "STOP sign with LEDs"}, true)
		s.edge = {"n": int(d.leds.n), "flat": float(d.leds.flat), "up": float(d.up), "ahead": BEHIND + 0.012, "white": d.leds.color == "W"}
	return s


func _build(l: Light) -> void:
	var f := Vector3(l.d.f[0], 0, l.d.f[1])
	l.post = SolarPost.new()
	l.post.transform = Transform3D(Basis.looking_at(f, Vector3.UP), l.at - f * BEHIND)
	add_child(l.post)
	l.post.setup(spec_of(l.d, l.post.basis.inverse() * Vector3(0, 0, 1)))
	l.post.wanted = true
	l.post.done.connect(func(what: String, info: Variant) -> void: done.emit(l, what, info))
	l.post.shown.connect(_sign.bind(l))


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
		l.post.show_(now + (l.id - FIRST) * 0.41)          # no two of them keep step


## Looks which are within sight. One is built when somebody first comes near, and stays: at most one each time.
func refresh() -> void:
	near.clear()
	var pl := GameState.player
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
			if pl:
				l.post.near(pl.global_position.distance_squared_to(l.at) < NEAR * NEAR)


## The one at this junction and leg, or null.
func on_leg(node: int, leg: int) -> Light:
	for l in list:
		if int(l.d.node) == node and int(l.d.leg) == leg:
			return l
	return null


# ---------------------------------------------------------------- what can be wrong with them

## One whose post is there.
func ready_(l: Light) -> SolarPost:
	if l.post == null:
		_build(l)
		l.post.visible = false          # until the next look
	return l.post


## By its number among all places, or null.
func find(id: Variant) -> Light:
	return list[int(id) - FIRST] if id is int and id >= FIRST and id < FIRST + list.size() else null


## Makes one as `state` says, and shows it. An empty one is as it was put up.
func put(l: Light, state: Dictionary) -> void:
	if l.post or not state.is_empty():
		ready_(l).put(state)


## All that are not as they were put up, by number.
func changed() -> Dictionary:
	var out := {}
	for l in list:
		if not l.state.is_empty():
			out[l.id] = l.state
	return out


## The same as a table for the Ledger: everybody in the city sees the same.
func table() -> Array:
	return ["signal.stops", changed, func(k: int, v: Variant) -> void: put(find(k), (v as Dictionary).duplicate(true) if v else {}), false, Callable(),
		func(k: Variant, v: Variant) -> bool: return find(k) != null and (v == null or find(k).fits(v))]


## What can be touched at one, there at once: for somebody who stands at it.
func at_hand(l: Light) -> SolarBox:
	ready_(l).visible = true
	l.post.near(true)
	return l.post.box


## The sign itself is part of the city and stands still. While its post is turned, one that turns with it stands in for it.
func _sign(l: Light) -> void:
	var off: bool = l.state.has("twist")
	if off == l.hidden or world == null or world.grid == null:
		return
	l.hidden = off
	var prefab := "sign_stop_wide" if float(l.d.w) > 0.8 else "sign_stop"
	world.set_shown(prefab, l.at, not off)
	if off:
		var mi := SolarKit.show_(l.post, world._prefabs[prefab], 260.0)
		mi.name = "Sign"
		mi.position = Vector3(0, float(l.d.up) - (2.62 if float(l.d.w) > 0.8 else 2.56), -BEHIND)
	else:
		l.post.get_node("Sign").free()
