class_name SignArt
extends RefCounted
## Road signs: flat aluminium plates with their legends, sized in inches as the manual gives them.

const INCH := 0.0254
const GREEN := Color(0.0, 0.29, 0.16)
static var _mats := {}


static func paint(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.42
		# Sheeting throws headlights and street light back.
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.06
		_mats[c] = m
	return _mats[c]


## A plate w x h metres in the XY plane, facing +Z, with a border.
static func plate(root: Node3D, w: float, h: float, face: Color, border := Color.TRANSPARENT, z := 0.0, both := false) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(w, h, 0.004)
	mi.mesh = b
	mi.position.z = z
	mi.material_override = paint(border if border.a > 0.0 else face)
	mi.visibility_range_end = 260.0
	root.add_child(mi)
	if border.a > 0.0:
		for s: float in ([1.0, -1.0] if both else [1.0]):
			var q := MeshInstance3D.new()
			var m := BoxMesh.new()
			m.size = Vector3(w - 0.022, h - 0.022, 0.001)
			q.mesh = m
			q.position.z = z + s * 0.0024
			q.material_override = paint(face)
			q.visibility_range_end = 200.0
			root.add_child(q)


static func text(root: Node3D, t: String, height: float, color: Color, at: Vector3, max_w := 0.0, back := false) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.road_font()
	l.font_size = 72
	l.pixel_size = height / 51.0
	if max_w > 0.0:
		var w := UI.road_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * l.pixel_size
		if w > max_w:
			l.scale.x = max_w / w
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = at
	if back:
		l.rotation.y = PI
	l.visibility_range_end = 140.0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	root.add_child(l)
	return l


static func blade(root: Node3D, name: String, height := 0.2, letter := 0.105) -> float:
	var w := clampf(UI.road_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * letter / 51.0 + height * 0.8, 0.55, 2.6)
	plate(root, w, height, GREEN, Color(0.86, 0.88, 0.86), 0.0, true)
	text(root, name, letter, Color(0.95, 0.96, 0.95), Vector3(0, 0, 0.004), w - 0.1)
	text(root, name, letter, Color(0.95, 0.96, 0.95), Vector3(0, 0, -0.004), w - 0.1, true)
	return w


static func speed(root: Node3D, mph: String) -> void:
	plate(root, 0.61, 0.76, Color(0.93, 0.93, 0.91), Color(0.03, 0.03, 0.03))
	text(root, "SPEED", 0.095, Color(0.03, 0.03, 0.03), Vector3(0, 0.27, 0.005))
	text(root, "LIMIT", 0.095, Color(0.03, 0.03, 0.03), Vector3(0, 0.14, 0.005))
	text(root, mph, 0.27, Color(0.03, 0.03, 0.03), Vector3(0, -0.12, 0.005))
