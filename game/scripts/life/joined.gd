class_name Joined
extends RefCounted
## The parts of a building that never move, drawn together: walls, floors, ceilings, window frames, light
## fixtures. One at a time a hospital has thousands of them, and each costs the renderer as much as a whole
## room does. They are gathered while the building goes up and put down at the end of it, one mesh for each
## stretch of a storey, and one body for all that stops people.

## How long and wide a stretch is. Longer: fewer meshes, but more of each is out of the picture.
const CELL := 24.0

var builder: MapBuilder
var _boxes := {}      # stretch: {material: [piece]}
var _copies := {}     # stretch: {mesh: [Transform3D]}
var _solid: StaticBody3D
var _skins := {}      # shape owner: which way the thin outer face on that wall looks
var _shapes := {}     # size: BoxShape3D

static var _unit: Array = []      # a box 1 m each way as triangles: points and normals


func _init(b: MapBuilder) -> void:
	builder = b


## A box to be drawn. What comes back can still be changed until the building is finished: "grid" is where the
## tees of a drop ceiling cross.
func box(at: Transform3D, size: Vector3, mat: Material, indoors := true) -> Dictionary:
	var long := (at.basis * size).abs()
	var piece := {"at": Transform3D(at.basis * Basis.from_scale(size), at.origin), "turn": at.basis, "grid": Vector2.ZERO}
	var where := _stretch(at.origin, long[long.max_axis_index()], indoors)
	if where[5] > 0.0:
		where[5] = 70.0     # small ones with the middling: fewer meshes
	(_boxes.get_or_add(where, {}).get_or_add(mat, []) as Array).append(piece)
	return piece


## One of many copies of the same mesh. It casts no shadow.
func copy(mesh: Mesh, at: Transform3D) -> void:
	var long := (at.basis * mesh.get_aabb().size).abs()
	var where := _stretch(at.origin, long[long.max_axis_index()], true)
	where[3] = false
	(_copies.get_or_add(where, {}).get_or_add(mesh, []) as Array).append(at)


## [column, storey, row, casts a shadow, inside the rooms, how far off it is still drawn].
## The last three are what Premises._far_away gives a thing of this size on its own.
func _stretch(p: Vector3, long: float, indoors: bool) -> Array:
	var storey := 0
	for i in builder.map.get("floors", []).size():
		if p.y > float(builder.map.floors[i].get("y", 0.0)) - 0.2:
			storey = maxi(storey, i)
	var q := (p - builder.origin) / CELL
	var inside: bool = indoors and builder.in_town and not builder.shell and builder._well_inside(p)
	var casts := not builder.in_town or long >= (1.6 if inside else 0.45)
	var reach := 0.0
	if builder.in_town and long < 2.6:
		reach = 20.0 if long < 0.45 else (36.0 if long < 1.3 else 70.0)
	return [floori(q.x), storey, floori(q.z), casts, inside, reach]


## Something that is in the way of people and vehicles. `skin` is which way its thin outer face looks, if it has one.
func solid(lo: Vector3, hi: Vector3, skin := Vector3.ZERO) -> void:
	if _solid == null:
		_solid = StaticBody3D.new()
		_solid.name = "Solid"
		_solid.position = builder.origin
		_solid.add_to_group("mountable")
	var size := (hi - lo).abs()
	if not _shapes.has(size):
		_shapes[size] = BoxShape3D.new()
		_shapes[size].size = size
	var o := _solid.create_shape_owner(_solid)
	_solid.shape_owner_set_transform(o, Transform3D(Basis.IDENTITY, (lo + hi) / 2.0 - builder.origin))
	_solid.shape_owner_add_shape(o, _shapes[size])
	if skin != Vector3.ZERO:
		_skins[o] = skin
		_solid.set_meta("skins", _skins)


## Puts it all in the building.
func finish() -> void:
	if _solid:
		builder.root.add_child(_solid)
		builder.root.move_child(_solid, 0)     # first, as the floor plan comes out a little different by the order
	for where: Array in _boxes:
		var made := ArrayMesh.new()
		var middle: Vector3 = _boxes[where].values()[0][0].at.origin
		for mat: Material in _boxes[where]:
			_surface(made, mat, _boxes[where][mat], middle)
			await builder._breathe()
			if not is_instance_valid(builder.root):
				return
		var mi := MeshInstance3D.new()
		mi.mesh = made
		_put(mi, where, middle, made.get_aabb())
	for where: Array in _copies:
		for mesh: Mesh in _copies[where]:
			_many(mesh, _copies[where][mesh], where)
		await builder._breathe()
		if not is_instance_valid(builder.root):
			return
	_boxes.clear()
	_copies.clear()


static func _surface(made: ArrayMesh, mat: Material, pieces: Array, middle: Vector3) -> void:
	if _unit.is_empty():
		var one := BoxMesh.new()
		one.size = Vector3.ONE
		var a := one.get_mesh_arrays()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
		_unit = [v, n]
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var grids := PackedVector2Array()
	var gridded := pieces.any(func(q: Dictionary) -> bool: return q.grid != Vector2.ZERO)
	for q: Dictionary in pieces:
		points.append_array(Transform3D(q.at.basis, q.at.origin - middle) * (_unit[0] as PackedVector3Array))
		normals.append_array(Transform3D(q.turn, Vector3.ZERO) * (_unit[1] as PackedVector3Array))
		if gridded:
			var g := PackedVector2Array()
			g.resize(_unit[0].size())
			g.fill(q.grid)
			grids.append_array(g)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	if gridded:
		arrays[Mesh.ARRAY_TEX_UV2] = grids
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	made.surface_set_material(made.get_surface_count() - 1, mat)


func _many(mesh: Mesh, at: Array, where: Array) -> void:
	var middle: Vector3 = at[0].origin
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	var box := AABB()
	for i in at.size():
		var x := Transform3D(at[i].basis, at[i].origin - middle)
		mm.set_instance_transform(i, x)
		box = x * mesh.get_aabb() if i == 0 else box.merge(x * mesh.get_aabb())
	mm.custom_aabb = box
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_put(mmi, where, middle, box)


func _put(g: GeometryInstance3D, where: Array, middle: Vector3, box: AABB) -> void:
	g.name = "Joined"
	g.position = middle
	if not where[3]:
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if where[5] > 0.0:
		# How far off is measured to the middle of it all, and none of it may go sooner than it did alone.
		g.visibility_range_end = where[5] + box.size.length() / 2.0
	(builder.indoors if where[4] and builder.indoors else builder.root).add_child(g)


## Which way the outer face looks on the wall that a ray has hit, or zero.
static func skin_at(hit: Dictionary) -> Vector3:
	var body := hit.collider as StaticBody3D
	if body == null or not body.has_meta("skins"):
		return Vector3.ZERO
	return body.get_meta("skins").get(body.shape_find_owner(hit.shape), Vector3.ZERO)
