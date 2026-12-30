class_name TouchScreen
extends MeshInstance3D
## A screen on a thing in the world: a phone, a tablet, a computer. What is on it is ordinary controls in a
## viewport of its own, and the pointer works them where it meets the glass. While somebody looks straight at
## it the picture is laid over the view point for point, so that small print is as sharp as on a real one.

var port := SubViewport.new()
var root := Control.new()
var size_m := Vector2(0.066, 0.143)
var logical := Vector2i(430, 932)
var _last := Vector2.ZERO
var _over: TextureRect              # the same picture, drawn over the view


static func make(metres: Vector2, pixels: Vector2i) -> TouchScreen:
	var s := TouchScreen.new()
	s.size_m = metres
	s.logical = pixels
	s.port.size = pixels
	s.port.size_2d_override = pixels
	s.port.size_2d_override_stretch = true
	s.port.gui_embed_subwindows = true
	s.port.handle_input_locally = true
	s.port.disable_3d = true
	s.port.render_target_update_mode = SubViewport.UPDATE_DISABLED
	s.port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	s.add_child(s.port)
	s.root.size = pixels
	s.root.theme = UI.theme()
	s.port.add_child(s.root)
	var q := QuadMesh.new()
	q.size = metres
	s.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = s.port.get_texture()
	m.disable_fog = true
	m.disable_receive_shadows = true
	s.material_override = m
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


func wake(on: bool) -> void:
	port.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		sharpen(null, null)


## One picture is enough while nobody is near: what was on it stays.
func glance() -> void:
	port.render_target_update_mode = SubViewport.UPDATE_ONCE


## Lays the picture over the view where the glass is, or takes it away again. `layer` is what it is drawn on.
func sharpen(cam: Camera3D, layer: Node) -> void:
	if cam == null:
		if _over:
			_over.queue_free()
			_over = null
			port.size = logical
		return
	var f := global_transform
	var a := cam.unproject_position(f * Vector3(-size_m.x / 2.0, size_m.y / 2.0, 0))
	var b := cam.unproject_position(f * Vector3(size_m.x / 2.0, -size_m.y / 2.0, 0))
	var c := cam.unproject_position(f * Vector3(size_m.x / 2.0, size_m.y / 2.0, 0))
	# Only when it is seen square on.
	if absf(c.y - a.y) > 1.2 or absf(c.x - b.x) > 1.2 or b.x - a.x < 40.0:
		sharpen(null, null)
		return
	a = a.round()
	b = b.round()
	if _over == null:
		_over = TextureRect.new()
		_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_over.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_over.texture = port.get_texture()
		layer.add_child(_over)
	_over.position = a
	_over.size = b - a
	# The view may be drawn larger or smaller than it is laid out: match the screen's own dots.
	var k: float = cam.get_viewport().get_screen_transform().get_scale().x
	var want := Vector2i(((b - a) * k).round())
	if port.size != want:
		port.size = want


## Where a point on the player's own screen falls on this one, in its pixels, or null when it misses.
func under(cam: Camera3D, at: Vector2) -> Variant:
	var f := global_transform
	var hit: Variant = Plane(f.basis.z.normalized(), f.origin).intersects_ray(cam.project_ray_origin(at), cam.project_ray_normal(at))
	if hit == null:
		return null
	var p := f.affine_inverse() * (hit as Vector3)
	var uv := Vector2(p.x / size_m.x + 0.5, 0.5 - p.y / size_m.y)
	return uv * Vector2(port.size) if Rect2(0, 0, 1, 1).has_point(uv) else null


## The other way: where a point of the page is on the player's own screen.
func seen(at: Vector2, cam: Camera3D) -> Vector2:
	var uv := at / Vector2(logical)
	return cam.unproject_position(global_transform * Vector3((uv.x - 0.5) * size_m.x, (0.5 - uv.y) * size_m.y, 0.0))


## Hands on a click, a move or a key. True when the glass took it.
func poke(cam: Camera3D, e: InputEvent) -> bool:
	if e is InputEventMouse:
		var p: Variant = under(cam, e.position)
		if p == null:
			# A finger that slides off the edge has let go.
			if e is InputEventMouseButton and not e.pressed:
				p = _last
			else:
				return false
		var q := e.duplicate() as InputEventMouse
		q.position = p
		q.global_position = p
		if q is InputEventMouseMotion:
			q.relative = (p as Vector2) - _last
		_last = p
		port.push_input(q, false)
		return true
	if e is InputEventKey:
		port.push_input(e, false)
		return port.is_input_handled()
	return false


func clear() -> void:
	for c in root.get_children():
		root.remove_child(c)
		if not c.has_meta("kept"):
			c.queue_free()
