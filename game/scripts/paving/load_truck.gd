class_name LoadTruck
extends Node3D
## The truck that brings the hot mix: the cab and the wheels of the city's other trucks, and a bed that tips slowly and
## lets its load slide out under the gate. It works only while the bed moves or it rolls.

const WHEELS := [-3.05, 1.60, 2.78]
const TIP := 0.60

var up := false: set = _set_up
var _tip := 0.0
var _bed := Node3D.new()
var _gate := MeshInstance3D.new()
var _load := MeshInstance3D.new()
var _wheels: Array[Node3D] = []


func _init() -> void:
	set_process(false)


func _ready() -> void:
	_part(self, "dump", 0.5)
	Rig.cab(self)
	_wheels = Rig.wheels(self, WHEELS)
	_bed.position = RigBodies.HINGE
	add_child(_bed)
	_part(_bed, "dump_bed", 0.6)
	_load.mesh = RigModels.mesh("dump_load")
	_load.position = Vector3(0, 0.12, 0)
	_bed.add_child(_load)
	_gate.mesh = RigModels.mesh("dump_gate")
	_gate.set_instance_shader_parameter("dirt", 0.6)
	_gate.position = Vector3(0, 1.44, 0.59)
	_bed.add_child(_gate)


func _part(on: Node3D, kind: String, dirt: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = RigModels.mesh(kind)
	mi.set_instance_shader_parameter("dirt", dirt)
	on.add_child(mi)


func _set_up(v: bool) -> void:
	if v != up:
		up = v
		set_process(true)


## Rolled along by this much.
func roll(by: float) -> void:
	for w in _wheels:
		w.rotate_x(-by / TrashModels.TYRE)


func _process(delta: float) -> void:
	_tip = move_toward(_tip, TIP if up else 0.0, delta * 0.14)
	_bed.rotation.x = _tip
	_gate.rotation.x = -_tip
	if up and _tip > 0.25 and _load.visible:
		_load.scale.y = maxf(0.02, _load.scale.y - delta * 0.22)
		_load.visible = _load.scale.y > 0.03
	if _tip == (TIP if up else 0.0) and not (up and _load.visible):
		set_process(false)
