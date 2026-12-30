class_name SolarPost
extends Node3D
## One post of the solar kit (`SolarKit`) as it works: whoever owns it says when it should flash (`wanted`), and gets back whether it
## does (`flashing`). What it is for, it is not told. It flashes by the clock that `show_` is given, so two that get the same
## clock are in step.
##
## Between the two stands what can go wrong with it: `state`. SolarBox is what a technician finds at it.

## Something was done at it: a deed, as GameState.deed tells it of a signal.
signal done(what: String, info: Variant)
## It is shown anew, as `state` has it.
signal shown

const RATE := 55.0 / 60.0         # flashes in a second. The manual has 50 to 60 a minute, each lit for half to two thirds of its time.
const LIT := 0.5
const TEST := 30.0                # seconds that the TEST key has it flash

## Its parts, as Kit.PARTS has them.
const NAMES := {"battery": "solar_battery", "unit": "solar_unit", "panel": "solar_panel", "button": "push_button", "bar": "rapid_bar"}
const SPOILS := {"battery": ["flat", "worn"], "unit": ["dead", "stuck"], "panel": ["cracked"], "button": ["dead", "stuck"], "bar": ["half"]}
const OWN := ["battery", "unit", "panel", "dirt", "turned", "twist", "lamps", "mode", "button", "bar"]

var spec: Dictionary
var wanted := false
var flashing := false             # and drivers see it
var box: SolarBox                 # while somebody is near
var clock := 0.0                  # the time of day it was last shown at, in seconds
## What differs from how it was put up, and nothing else. Of the kit's own: `battery`, `unit` and `panel` {in, bad}, `dirt` on the
## panel from 0 to 1, `turned` the panel away from the south, `twist` all of the post round its foot, `lamps` {which: "dead", "few" or "out"}, `mode` "ON" or "OFF" where the
## switch isn't on AUTO, and `door`. At a crossing also `button` and `bar` {in, bad}. Its owner may keep more in it, as what is wrong with the schedule.
var state := {}
## The pages on the controller's screen that belong to the owner, before the kit's own: [name, lines, what SET does, its hint].
var pages: Array = []
var _mat: ShaderMaterial          # of its heads, if it has any
var _edge: MeshInstance3D         # the LEDs in the border of its sign, if it has any
var _lit := PackedFloat32Array()
var _bar := -1.0                  # what the lamps of its bar were told last
var _home := Basis.IDENTITY       # the way it was put up
var _body: Mesh                   # the post without its box and its panel
var _whole: Mesh                  # and with them
var _until := -1.0                # the test goes on till then
var _dust: MeshInstance3D
var _crack: MeshInstance3D


## `spec` as SolarKit.build has it, and `lamps`: a number that says which build its LEDs are.
func setup(s: Dictionary) -> void:
	spec = s
	_home = basis
	_mat = SolarKit.build(self, s)
	_body = get_node("Body").get_meta("bare")
	_whole = (get_node("Body") as MeshInstance3D).mesh
	_come_apart()
	if s.has("edge"):
		_edge = SolarKit.edge(s)
		add_child(_edge)
	_lit.resize(160)
	_kinds()
	if _mat and not s.has("bar"):
		_mat.set_shader_parameter("lit", _lit)


## The wires in its box that go to a light.
func wires() -> int:
	return 2 if spec.has("bar") else lamps()


## How many lamps go by themselves. The LEDs of a border all go as one does.
func lamps() -> int:
	return maxi((spec.heads as Array).size(), 1 if spec.has("edge") else 0)


func _kinds() -> void:
	if _mat == null or spec.has("bar"):
		return
	# Nothing here was ever a bulb: a battery could not feed one.
	var kinds := PackedFloat32Array()
	kinds.resize(160)
	var h := hash("solar lamps %d" % int(spec.get("lamps", 0)))
	for i in (spec.heads as Array).size():
		var few := lamp(i) == "few"
		kinds[i] = LampKind.pack(LampKind.ROWS if few else [LampKind.ROWS, LampKind.FEW, LampKind.EVEN][h % 3], LampKind.BLOCK if few else 0, 11 if few else 0, (h / 3 + i * 37) % 256 / 256.0)
	_mat.set_shader_parameter("kind", kinds)


# ---------------------------------------------------------------- what is wrong with it

func item(what: String) -> Dictionary:
	return state.get(what, {"in": true, "bad": {}})


func good(what: String) -> bool:
	return item(what).in and item(what).bad.is_empty()


## What is wrong with a lamp: "" nothing, "dead", "few" where part of it stays dark, or "out" while there is none.
func lamp(i: int) -> String:
	return state.get("lamps", {}).get(i, "")


## How much of what the sun gives gets into the battery, 0 to 1.
func gain() -> float:
	if not good("panel") or not works():
		return 0.0
	return (1.0 - 0.9 * float(state.get("dirt", 0.0))) * maxf(0.06, cos(minf(PI / 2.0, absf(float(state.get("turned", 0.0))))))


## How much sun there is at a time of day in seconds, 0 to 1.
static func sun(at: float) -> float:
	return clampf(sin((at / 3600.0 - 6.0) / 12.0 * PI) * 1.3, 0.0, 1.0) if at > 21600.0 and at < 64800.0 else 0.0


func volts() -> float:
	var b := item("battery")
	if not b.in:
		return 0.0
	var charging := sun(clock) * gain()
	if b.bad.has("flat"):
		return 10.6 + 0.4 * charging
	if b.bad.has("worn"):
		return 11.3 + 0.2 * charging
	return 12.7 + 0.9 * charging - (0.1 if flashing else 0.0)


## Whether its controller does anything. A stuck one does, only that its lamps stay on.
func works() -> bool:
	return item("unit").in and not item("unit").bad.has("dead")


func alive() -> bool:
	return good("battery") and works()


func stuck() -> bool:
	return alive() and item("unit").bad.has("stuck")


## The part that a lamp of it is, as Kit.PARTS has them.
func lamp_part() -> String:
	return spec.get("part", "led_beacon")


func testing() -> bool:
	return _until >= 0.0


## Whether the controller has the lamps flash now.
func asked() -> bool:
	var mode: String = state.get("mode", "AUTO")
	return alive() and (testing() or mode == "ON" or (mode == "AUTO" and wanted))


func press_test() -> bool:
	if not alive():
		return false
	_until = fposmod(clock + TEST, 86400.0)
	return true


## Whether all of the kit is as it should be, but for the door. `also`: what its owner keeps in the state for trouble of its own.
func fine(also: Array = []) -> bool:
	return not state.keys().any(func(k: String) -> bool: return k in OWN or k in also)


## What is only another way of saying that nothing is wrong is left out.
static func tidy(s: Dictionary) -> Dictionary:
	for k: String in SPOILS:
		if s.has(k) and s[k].in and s[k].bad.is_empty():
			s.erase(k)
	for k: String in ["dirt", "turned", "twist"]:
		if s.has(k) and absf(s[k]) < 0.01:
			s.erase(k)
	if s.has("lamps") and s.lamps.is_empty():
		s.erase("lamps")
	if s.get("mode", "") == "AUTO":
		s.erase("mode")
	if not s.get("door", true):
		s.erase("door")
	return s


## Whether that can be one of the kit's own entries: it may come from another computer or out of a file.
func fits(k: Variant, v: Variant) -> bool:
	return may(k, v, lamps(), spec.has("bar"))


## The same without a post, for one with so many lamps that go by themselves, or with a `bar`.
static func may(k: Variant, v: Variant, n: int, bar: bool) -> bool:
	if not k is String:
		return false
	match k:
		"door": return v is bool
		"mode": return v is String and v in ["ON", "OFF"]
		"dirt": return Fit.num(v, 0.0, 1.0)
		"turned", "twist": return Fit.num(v, -PI, PI)
		"lamps": return v is Dictionary and v.keys().all(func(i: Variant) -> bool: return Fit.whole(i, 0, n - 1)) and v.values().all(func(w: Variant) -> bool: return w is String and w in ["dead", "few", "out"])
		"battery", "unit", "panel", "button", "bar":
			return (bar or k not in ["button", "bar"]) and v is Dictionary and v.size() == 2 and v.get("in") is bool and v.get("bad") is Dictionary and v.bad.keys().all(func(b: Variant) -> bool: return b is String and b in SPOILS[k] and v.bad[b] is bool)
	return false


func put(s: Dictionary) -> void:
	state = tidy(s.duplicate(true))
	follow()


## Changes one thing of it, or puts it right with null.
func change(what: String, v: Variant) -> void:
	var s := state.duplicate(true)
	if v == null:
		s.erase(what)
	else:
		s[what] = v
	put(s)


## The box and the panel are drawn by themselves only while somebody is near or something is wrong with it.
func _come_apart() -> bool:
	var yes := box != null or not state.is_empty()
	var body: MeshInstance3D = get_node("Body")
	body.mesh = _body if yes else _whole
	if yes == has_node("Panel"):
		return yes
	if not yes:
		for k: String in ["Case", "Panel", "Bar"]:
			if has_node(k):
				get_node(k).free()
		_dust = null
		_crack = null
		return yes
	var parts := SolarKit.parts(spec)
	if parts.size() > 1:
		var case := SolarKit.show_(self, parts[0][0], 200.0)
		case.name = "Case"
		case.transform = parts[0][1]
	var panel := Node3D.new()
	panel.name = "Panel"
	add_child(panel)
	SolarKit.show_(panel, parts[-1][0], SolarKit.REACH)
	if spec.has("bar"):
		var bar := SolarKit.show_(self, parts[1][0], SolarKit.REACH)
		bar.name = "Bar"
		bar.transform = parts[1][1]
	return yes


## Shows it as `state` has it, whoever changed that.
func follow() -> void:
	_kinds()
	basis = _home * Basis(Vector3.UP, state.get("twist", 0.0))
	if _edge:
		_edge.mesh = SolarKit._edge_mesh(spec, lamp(0) == "few")
	if _come_apart():
		(get_node("Case") as MeshInstance3D).mesh = SolarKit.case_of(state.get("door", false), SolarKit.coat(spec))
		var panel: Node3D = get_node("Panel")
		panel.transform = SolarKit.panel_at(spec, state.get("turned", 0.0))
		panel.visible = item("panel").in
		_crack = _over(_crack, item("panel").bad.has("cracked"), func() -> Mesh: return SolarKit.shared("cracks", SolarKit._cracks))
		_dust = _over(_dust, state.has("dirt"), SolarKit.dust)
	if spec.has("bar"):
		(get_node("Glass") as MeshInstance3D).visible = item("bar").in
		if has_node("Bar"):
			(get_node("Bar") as MeshInstance3D).visible = item("bar").in
		_mat.set_shader_parameter("half", item("bar").bad.has("half"))
		if has_node("Button"):
			(get_node("Button") as Node3D).visible = item("button").in
	if box:
		box.follow()
	shown.emit()


## Something that lies on the panel only sometimes.
func _over(was: MeshInstance3D, there: bool, mesh: Callable) -> MeshInstance3D:
	if not there:
		if was:
			was.queue_free()
		return null
	if was == null:
		was = SolarKit.show_(get_node("Panel"), mesh.call(), 160.0)
		# Both are drawn for the large panel.
		var size := SolarKit.size_of(spec) / SolarKit.PANEL
		was.scale = Vector3(size.x, 1.0, size.y)
	return was


## Has what can be touched at it only while somebody is near.
func near(yes: bool) -> void:
	if yes and box == null:
		box = SolarBox.new(self)
		add_child(box)
		follow()
	elif not yes and box and not box.up():
		box.queue_free()
		box = null
		follow()


## Shows it as it is at this second of the clock. Costs nothing as long as nothing changes.
func show_(at: float) -> void:
	clock = at
	if _until >= 0.0 and (fposmod(_until - at, 86400.0) > TEST + 1.0 or not alive()):
		_until = -1.0
	var held := stuck()
	var going := asked() and not held
	if spec.has("bar"):
		# The pattern is in the shader: here it is only on or off.
		flashing = (going or held) and item("bar").in
		if float(flashing) != _bar:
			_bar = float(flashing)
			_mat.set_shader_parameter("on", _bar)
			_mat.set_shader_parameter("calm", GameState.reduce_flashing)
		return
	var turn := fposmod(at * float(spec.get("rate", RATE * 60.0)) / 60.0, 1.0)
	var changed := false
	var seen := false
	for i in lamps():
		var has := lamp(i) in ["", "few"]
		seen = seen or has
		var on := false
		if held and has:
			on = true
		elif going and has:
			# Two take turns.
			on = GameState.reduce_flashing or (turn < LIT if i == 0 else fposmod(turn + 0.5, 1.0) < LIT)
		var v := (0.6 if GameState.reduce_flashing else 1.0) if on else 0.0
		if _lit[i] != v:
			_lit[i] = v
			changed = true
	flashing = going and seen
	if changed and _mat:
		_mat.set_shader_parameter("lit", _lit)
	if changed and _edge:
		_edge.set_instance_shader_parameter("on", _lit[0])


## Whether any of it is lit at this moment.
func lit() -> bool:
	return _lit[0] > 0.0 or _lit[1] > 0.0
