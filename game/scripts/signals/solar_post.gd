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
var _mat: ShaderMaterial
var _lit := PackedFloat32Array()
var _bar := -1.0


## `spec` as SolarKit.build has it, and `lamps`: a number that says which build its LEDs are.
func setup(s: Dictionary) -> void:
	spec = s
	_mat = SolarKit.build(self, s)
	if s.has("bar"):
		return
	_lit.resize(160)
	# Nothing here was ever a bulb: a battery could not feed one.
	var kinds := PackedFloat32Array()
	kinds.resize(160)
	var h := hash("solar lamps %d" % int(s.get("lamps", 0)))
	for i in (s.heads as Array).size():
		kinds[i] = LampKind.pack([LampKind.ROWS, LampKind.FEW, LampKind.EVEN][h % 3], 0, 0, (h / 3 + i * 37) % 256 / 256.0)
	_mat.set_shader_parameter("kind", kinds)
	_mat.set_shader_parameter("lit", _lit)


## Shows it as it is at this second of the clock. Costs nothing as long as nothing changes.
func show_(clock: float) -> void:
	flashing = wanted
	if spec.has("bar"):
		# The pattern is in the shader: here it is only on or off.
		if float(flashing) != _bar:
			_bar = float(flashing)
			_mat.set_shader_parameter("on", _bar)
			_mat.set_shader_parameter("calm", GameState.reduce_flashing)
		return
	var turn := fposmod(clock * RATE, 1.0)
	var changed := false
	for i in (spec.heads as Array).size():
		var on := false
		if flashing:
			# Two take turns.
			on = GameState.reduce_flashing or (turn < LIT if i == 0 else fposmod(turn + 0.5, 1.0) < LIT)
		var v := (0.6 if GameState.reduce_flashing else 1.0) if on else 0.0
		if _lit[i] != v:
			_lit[i] = v
			changed = true
	if changed:
		_mat.set_shader_parameter("lit", _lit)
