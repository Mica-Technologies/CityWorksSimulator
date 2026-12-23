class_name Handheld
extends Node3D
## Something with a screen that is taken out, held up in the left hand and put away again.

var game: Game
var screen: TouchScreen
var up := false
var held := Vector3(0.0, -0.006, -0.158)
var away := Vector3(0.05, -0.30, -0.12)
var _k := 0.0
var _nudge := 0.0


func _ready() -> void:
	position = away
	visible = false


## All the way up, so the picture can be laid flat over the view.
func steady() -> bool:
	return up and _k >= 1.0 and _nudge <= 0.0


func lift() -> void:
	up = true
	visible = true
	screen.wake(true)


func lower() -> void:
	up = false
	screen.sharpen(null, null)


func _process(delta: float) -> void:
	if not visible:
		return
	_k = move_toward(_k, 1.0 if up else 0.0, delta * 3.6) if not GameState.automated else (1.0 if up else 0.0)
	_nudge = maxf(0.0, _nudge - delta)
	var e := smoothstep(0.0, 1.0, _k)
	position = away.lerp(held, e) + Vector3(sin(_nudge * 190.0) * 0.0004 * signf(_nudge), 0, 0)
	rotation = Vector3(lerpf(-1.1, 0.0, e), lerpf(0.5, 0.0, e), lerpf(-0.3, 0.0, e))
	if _k <= 0.0 and not up:
		visible = false
		screen.wake(false)


static func skin() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.42, 0.32)
	m.roughness = 0.62
	return m


static func sleeve() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.36, 0.06)
	m.roughness = 0.9
	return m


## A round limb through some points: a finger, a palm, a wrist.
func limb(pts: Array, r: float, m: Material) -> void:
	for i in pts.size():
		var s := MeshInstance3D.new()
		var b := SphereMesh.new()
		b.radius = r
		b.height = r * 2.0
		b.radial_segments = 20
		b.rings = 10
		s.mesh = b
		s.material_override = m
		s.position = pts[i]
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		if i == 0:
			continue
		var c := MeshInstance3D.new()
		var y := CylinderMesh.new()
		y.top_radius = r
		y.bottom_radius = r
		y.height = (pts[i] as Vector3).distance_to(pts[i - 1])
		y.radial_segments = 20
		c.mesh = y
		c.material_override = m
		var d: Vector3 = ((pts[i] as Vector3) - pts[i - 1]).normalized()
		c.transform = Transform3D(Basis(Quaternion(Vector3.UP, d)), ((pts[i] as Vector3) + pts[i - 1]) / 2.0)
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(c)
