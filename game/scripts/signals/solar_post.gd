class_name SolarPost
extends Node3D
## One post of the solar kit (`SolarKit`) as it works: whoever owns it says when it should flash (`wanted`), and gets back whether it
## does (`flashing`). What it is for, it is not told. It flashes by the clock that `show_` is given, so two that get the same
## clock are in step.

const RATE := 55.0 / 60.0         # flashes in a second. The manual has 50 to 60 a minute, each lit for half to two thirds of its time.
const LIT := 0.5

var spec: Dictionary
var wanted := false
var flashing := false             # and drivers see it
var _mat: ShaderMaterial          # of its heads, if it has any
var _edge: MeshInstance3D         # the LEDs in the border of its sign, if it has any
var _lit := PackedFloat32Array()


## `spec` as SolarKit.build has it, and `lamps`: a number that says which build its LEDs are.
func setup(s: Dictionary) -> void:
	spec = s
	_mat = SolarKit.build(self, s)
	if s.has("edge"):
		_edge = SolarKit.edge(s)
		add_child(_edge)
	_lit.resize(160)
	# Nothing here was ever a bulb: a battery could not feed one.
	var kinds := PackedFloat32Array()
	kinds.resize(160)
	var h := hash("solar lamps %d" % int(s.get("lamps", 0)))
	for i in (s.heads as Array).size():
		kinds[i] = LampKind.pack([LampKind.ROWS, LampKind.FEW, LampKind.EVEN][h % 3], 0, 0, (h / 3 + i * 37) % 256 / 256.0)
	if _mat:
		_mat.set_shader_parameter("kind", kinds)
		_mat.set_shader_parameter("lit", _lit)


## Shows it as it is at this second of the clock. Costs nothing as long as nothing changes.
func show_(clock: float) -> void:
	flashing = wanted
	var turn := fposmod(clock * float(spec.get("rate", RATE * 60.0)) / 60.0, 1.0)
	var changed := false
	# The LEDs of a border all go as one lamp does.
	for i in maxi((spec.heads as Array).size(), 1 if _edge else 0):
		var on := false
		if flashing:
			# Two take turns.
			on = GameState.reduce_flashing or (turn < LIT if i == 0 else fposmod(turn + 0.5, 1.0) < LIT)
		var v := (0.6 if GameState.reduce_flashing else 1.0) if on else 0.0
		if _lit[i] != v:
			_lit[i] = v
			changed = true
	if changed and _mat:
		_mat.set_shader_parameter("lit", _lit)
	if changed and _edge:
		_edge.set_instance_shader_parameter("on", _lit[0])


## Whether any of it is lit at this moment.
func lit() -> bool:
	return _lit[0] > 0.0 or _lit[1] > 0.0
