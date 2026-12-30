class_name StopLamp
extends OmniLight3D
## The light that falls out of a bus shelter onto the sidewalk after dark. There is one for the whole city: it hangs in the shelter
## nearest to whoever looks, if one is near at all. What it does to the shelter itself is in stop.gdshader.

const REACH := 70.0
const EVERY := 0.4

var world: World
var _at: PackedVector3Array = []
var _t := 0.0


static func hang(w: World) -> void:
	var l := StopLamp.new()
	l.world = w
	for q: Dictionary in StopShape.lines(w.info).get("stops", []):
		if q.has("shade"):
			l._at.append(Vector3(q.shade[0], q.shade[1], q.shade[2]))
	if l._at.is_empty():
		l.free()
		return
	l.light_color = Color(1.0, 0.88, 0.70) if StopShape.south(w.info) else Color(0.92, 0.96, 1.0)
	l.omni_range = 5.5
	l.light_energy = 1.6
	l.light_specular = 0.1
	l.visible = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = REACH - 25.0
	l.distance_fade_length = 20.0
	w.add_child(l)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = EVERY
	var cam := get_viewport().get_camera_3d()
	if GameState.night < 0.1 or cam == null:
		visible = false
		return
	var eye := cam.global_position
	var best := REACH * REACH
	var to := Vector3.INF
	for p in _at:
		var d := p.distance_squared_to(eye)
		if d < best:
			best = d
			to = p
	# Whoever drives a bus has a lamp of their own in the shelter ahead: see BusRiders.
	visible = to != Vector3.INF and not (world.grid and world.grid.cut_off(to)) and not get_tree().get_nodes_in_group("stop_lamp").any(func(l: Light3D) -> bool: return l.visible and l.global_position.distance_to(to) < 3.0)
	if visible:
		global_position = to + Vector3.UP * 2.3
