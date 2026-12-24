class_name DashDials
extends MeshInstance3D
## The speedometer and the fuel gauge on a dash, the same in every truck: one flat piece drawn by one shader. It costs
## one draw, and it only looks at the truck while somebody drives it.

const SIZE := Vector2(0.352, 0.11)

static var _face: QuadMesh

var truck: Truck
var mph := -1.0
var fuel := -1.0


## Puts them on something of the truck's: `at` is their middle, `tilt` how far they lean back, in radians.
static func put(t: Truck, on: Node3D, at: Vector3, tilt: float) -> DashDials:
	if _face == null:
		_face = QuadMesh.new()
		_face.size = SIZE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/gauges.gdshader")
		_face.material = m
	var d := DashDials.new()
	d.name = "Gauges"
	d.truck = t
	d.mesh = _face
	d.position = at
	d.rotation.x = -tilt
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.visibility_range_end = 8.0
	d.set_meta("unseen", true)       # by other players: it is for whoever drives
	on.add_child(d)
	d.set_process(t.driver != null)
	t.dials = d
	return d


func _process(_delta: float) -> void:
	var v := roundf(absf(truck.speed) * 2.237 * 4.0) / 4.0
	if v != mph:
		mph = v
		set_instance_shader_parameter("mph", v)
	if absf(truck.fuel - fuel) > 0.002:
		fuel = truck.fuel
		set_instance_shader_parameter("fuel", fuel)


## Whether the figure between the dials is on the screen, so that nothing else has to say it.
func seen(cam: Camera3D) -> bool:
	var all := cam.get_viewport().get_visible_rect()
	all = all.grow(-all.size.y * 0.01)
	for x: float in [-0.035, 0.035]:
		var p := global_transform * Vector3(x, -0.012, 0)
		if cam.is_position_behind(p) or not all.has_point(cam.unproject_position(p)):
			return false
	return true
