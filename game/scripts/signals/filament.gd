class_name Filament
extends RefCounted
## How a bulb comes on and goes out. It is worked out as how hot its filament is, as a part of how hot it runs: a cold one has
## little resistance and draws many times its current, then the heat goes out as light. For the first instant nothing is seen, then it
## climbs steeply; switched off, it halves at once and a dim glow stays on for a fifth of a second. Green goes first and red last,
## for a filament that cools loses its blue first.

const COLD := 300.0 / 2650.0
const STEP := 0.002                     # seconds from one entry of a table to the next
const SPEED := 13.0                     # so that red is at nine tenths after about an eighth of a second
const RED := 8.69                       # 14388 / (wavelength in micrometres x 2650 K), for 0.625, 0.592 and 0.505
const YELLOW := 9.17
const GREEN := 10.75

static var _up := PackedFloat32Array()
static var _down := PackedFloat32Array() # negative, so that both go up and can be searched


static func _ready_up() -> void:
	if not _up.is_empty():
		return
	for heats: bool in [true, false]:
		var out := PackedFloat32Array()
		var hot := COLD if heats else 1.0
		for i in 400:
			out.append(hot if heats else -hot)
			for k in 20:
				hot += SPEED * ((pow(hot, -1.2) if heats else 0.0) - hot * hot * hot * hot) / (0.7 + 0.3 * hot) * STEP / 20.0
		if heats:
			_up = out
		else:
			_down = out


## How hot it is `dt` seconds later.
static func after(hot: float, on: bool, dt: float) -> float:
	_ready_up()
	var way := _up if on else _down
	var to := hot if on else -hot
	var i := clampi(way.bsearch(to), 1, way.size() - 1)
	var gap := way[i] - way[i - 1]
	var at := i - 1 + (clampf((to - way[i - 1]) / gap, 0.0, 1.0) if gap > 0.0 else 1.0) + dt / STEP
	var k := mini(int(at), way.size() - 2)
	return absf(lerpf(way[k], way[k + 1], minf(at - k, 1.0)))


## The light it gives through a lens, 0 to 1. What nobody can tell from dark or from full is just that.
static func light(hot: float, lens := RED) -> float:
	var v := exp(lens * (1.0 - 1.0 / maxf(hot, 0.05)))
	return 1.0 if v > 0.985 else (0.0 if v < 0.002 else v)
