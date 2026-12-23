class_name Slate
extends Handheld
## The tablet that lives in the truck: a thick one in a rubber frame, with the job pages on it.

const SCREEN := Vector2(0.2600, 0.1640)
const PIXELS := Vector2i(1300, 820)


func _ready() -> void:
	held = Vector3(0.0, 0.0, -0.221)
	away = Vector3(0.10, -0.42, -0.16)
	add_child(body())
	screen = TouchScreen.make(SCREEN, PIXELS)
	screen.position.z = 0.0076
	add_child(screen)
	# Both hands: the palms behind, and a thumb on each side of the frame.
	for s: float in [-1.0, 1.0]:
		limb([Vector3(s * 0.115, -0.088, -0.024), Vector3(s * 0.108, -0.035, -0.024)], 0.027, skin())
		limb([Vector3(s * 0.158, -0.070, -0.012), Vector3(s * 0.1555, -0.046, 0.006), Vector3(s * 0.1425, -0.030, 0.0115)], 0.0092, skin())
		limb([Vector3(s * 0.128, -0.090, -0.028), Vector3(s * 0.160, -0.170, -0.036)], 0.027, skin())
		limb([Vector3(s * 0.156, -0.160, -0.036), Vector3(s * 0.205, -0.290, -0.030)], 0.042, sleeve())
	super()


static func body() -> MeshInstance3D:
	var kit := {}
	var flat := Transform3D(Basis.IDENTITY, Vector3.ZERO)
	Hardware.box(kit, "charcoal", flat, Vector3(0.1440, 0.0950, 0.0068))
	Hardware.box(kit, "dark", flat.translated(Vector3(0, 0, 0.0069)), Vector3(0.1335, 0.0850, 0.0004))
	# Rubber at the corners, and a strap across the back.
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			Hardware.box(kit, "dull", flat.translated(Vector3(x * 0.1370, y * 0.0885, 0)), Vector3(0.0110, 0.0100, 0.0088))
	Hardware.box(kit, "dull", flat.translated(Vector3(0, 0, -0.012)), Vector3(0.105, 0.018, 0.002))
	for i in 3:
		Hardware.box(kit, "face", flat.translated(Vector3(-0.02 + i * 0.02, -0.0902, 0.0070)), Vector3(0.0055, 0.0018, 0.0006))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
