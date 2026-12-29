class_name CarView
extends Node3D
## Draws the cars: the real ones near the eye, and beyond that the plain ones of Vehicles.plain, each kind in one
## go. The near ones throw the shadow of a copy in one piece, and those too far off for shadows throw none. The
## parked cars near the eye, which the squares of the map leave out meanwhile, are drawn along with the traffic.

const NEAR := [42.0, 60.0, 80.0, 110.0]      # metres, by the setting for shadows
const BEHIND := 130.0                        # nobody sees one this far behind, not even a camera on a truck or a pole
const MOST := 400                            # of one kind
const LENS := 2.0                            # at most so many times as far through a long lens
enum { REAL, SHADE, PLAIN, FAINT, DIM }

static var parked: Array = []                # [kind, where, paint]
static var curb: Array = []                  # the same for those that somebody at work knows by their plates: CurbStreet

var _kinds := {}                             # kind -> its five Rows
var _eye := Vector3.ZERO
var _ahead := Vector3.FORWARD
var _near := 0.0
var _shaded := 0.0
var _laid: Array = []                        # the parked cars that are in the rows, and for whose eye
var _laid_near := -1.0
var _laid_shaded := -1.0
var _delta := 0.0                            # since the last picture


class Row:
	var mm: MultiMesh
	var node: MultiMeshInstance3D
	var n := 0
	var lo := Vector3.ZERO
	var hi := Vector3.ZERO
	# The parked ones come first, and stay from one frame to the next.
	var base := 0
	var base_lo := Vector3.ZERO
	var base_hi := Vector3.ZERO


## Room for so many of each kind.
func setup(kinds: Dictionary) -> void:
	for kind: String in kinds:
		Boot.breathe()
		var rows: Array[Row] = []
		for what in 5:
			var r := Row.new()
			r.mm = MultiMesh.new()
			r.mm.transform_format = MultiMesh.TRANSFORM_3D
			r.mm.use_colors = true
			r.mm.use_custom_data = true
			r.mm.mesh = [Vehicles.mesh, Vehicles.whole, Vehicles.plain, Vehicles.plain, Vehicles.plain][what].call(kind)
			r.mm.instance_count = kinds[kind]
			r.mm.visible_instance_count = 0
			r.node = MultiMeshInstance3D.new()
			r.node.multimesh = r.mm
			r.node.visible = false
			r.node.cast_shadow = [GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY][what]
			add_child(r.node)
			rows.append(r)
		_kinds[kind] = rows


## How near a car has to be to be drawn in full: farther with a long lens.
static func reach(cam: Camera3D) -> float:
	var near: float = NEAR[GameState.g_shadows]
	return near * clampf(0.767 / tan(deg_to_rad(cam.fov) / 2.0), 0.8, LENS) if cam else near


func begin(focus: Vector3) -> void:
	var cam := get_viewport().get_camera_3d()
	_eye = cam.global_position if cam else focus
	_ahead = -cam.global_basis.z if cam else Vector3.ZERO
	_near = reach(cam)
	_shaded = SkyDome.SHADED[GameState.g_shadows] + 12.0
	_delta = get_process_delta_time()
	# The world puts them together anew whenever the eye has moved by two metres.
	if not is_same(parked, _laid) or absf(_near - _laid_near) > 0.5 or _shaded != _laid_shaded:
		_lay()
	for rows: Array[Row] in _kinds.values():
		for r in rows:
			r.n = r.base
			r.lo = r.base_lo
			r.hi = r.base_hi


func _lay() -> void:
	_laid = parked
	_laid_near = _near
	_laid_shaded = _shaded
	for rows: Array[Row] in _kinds.values():
		for r in rows:
			r.n = 0
	for q: Array in parked:
		add(q[0], q[1], q[2], Color(0, 0, 0, 0))
	for rows: Array[Row] in _kinds.values():
		for r in rows:
			r.base = r.n
			r.base_lo = r.lo
			r.base_hi = r.hi


## Whether anybody could see one here.
func seen(p: Vector3) -> bool:
	return p.distance_squared_to(_eye) < BEHIND * BEHIND or (p - _eye).dot(_ahead) > 0.0


## `wheels` is how they have rolled, for one with a driver. Without it a car stands there empty.
func add(kind: String, at: Transform3D, paint: Color, lamps: Color, wheels: Rolling = null) -> void:
	var rows: Array[Row] = _kinds[kind]
	var far := at.origin.distance_to(_eye)
	if far < _near:
		if wheels:
			wheels.go(kind, at, _delta)
			paint = wheels.coat(paint, true)
			lamps = wheels.lamps(lamps)
		_put(rows[REAL], at, paint, lamps)
		# Through a long lens those drawn in full are far off, where the shadow of the plain one will do. The sun draws each
		# shadow several times over.
		if far < _shaded:
			_put(rows[SHADE if far < NEAR[GameState.g_shadows] else DIM], at, paint, lamps)
	else:
		_put(rows[PLAIN if far < _shaded else FAINT], at, paint, lamps)


func _put(r: Row, at: Transform3D, paint: Color, lamps: Color) -> void:
	if r.n >= r.mm.instance_count:
		return
	r.mm.set_instance_transform(r.n, at)
	r.mm.set_instance_color(r.n, paint)
	r.mm.set_instance_custom_data(r.n, lamps)
	r.lo = at.origin if r.n == 0 else r.lo.min(at.origin)
	r.hi = at.origin if r.n == 0 else r.hi.max(at.origin)
	r.n += 1


func finish() -> void:
	for q: Array in curb:
		if seen((q[1] as Transform3D).origin):
			add(q[0], q[1], q[2], Color(0, 0, 0, 0))
	for rows: Array[Row] in _kinds.values():
		for r in rows:
			r.node.visible = r.n > 0
			if r.n > 0:
				r.mm.visible_instance_count = r.n
				r.node.custom_aabb = AABB(r.lo - Vector3(7, 2, 7), r.hi - r.lo + Vector3(14, 8, 14))
