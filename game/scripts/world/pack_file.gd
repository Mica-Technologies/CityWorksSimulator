class_name PackFile
extends RefCounted
## Reads the packed files the world builder writes (tools/world/mesh.mjs): compressed meshes,
## instance lists and collision, straight into the arrays the engine takes. Safe on any thread.

var head: Dictionary
var _raw: PackedByteArray
var _base := 0


static func open(packed: PackedByteArray) -> PackFile:
	var f := PackFile.new()
	f._raw = packed.slice(4).decompress(packed.decode_u32(0), FileAccess.COMPRESSION_DEFLATE)
	var n := f._raw.decode_u32(0)
	f._base = 8 + n
	f.head = JSON.parse_string(f._raw.slice(8, 8 + n).get_string_from_utf8())
	return f


func _part(at: float, bytes: int) -> PackedByteArray:
	return _raw.slice(_base + int(at), _base + int(at) + bytes)


## One surface as the engine takes it. Read it here and not from the mesh: a mesh has to ask the renderer for
## it, which stops the graphics card, and a thread that asks waits for the main one.
func arrays(s: Dictionary) -> Array:
	var n := int(s.n)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _part(s.at[0], n * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = _part(s.at[1], n * 12).to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = _part(s.at[2], n * 8).to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2] = _part(s.at[3], n * 8).to_vector2_array()
	a[Mesh.ARRAY_INDEX] = _part(s.at[4], int(s.i) * 4).to_int32_array()
	return a


## The surfaces as one mesh, each with its material; `swap` replaces materials by name.
func mesh(only := PackedStringArray(), swap := {}) -> ArrayMesh:
	var m := ArrayMesh.new()
	for s: Dictionary in head.surfaces:
		if not only.is_empty() and not only.has(s.mat):
			continue
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(s))
		m.surface_set_material(m.get_surface_count() - 1, Mats.of(swap.get(s.mat, s.mat)))
	return m


## Many files' surfaces as one mesh, one surface for each material.
static func joined(files: Array[PackFile]) -> ArrayMesh:
	var all := {}
	for f in files:
		for s: Dictionary in f.head.surfaces:
			var n := int(s.n)
			if not all.has(s.mat):
				all[s.mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()]
			var to: Array = all[s.mat]
			var from: int = to[0].size()
			to[0].append_array(f._part(s.at[0], n * 12).to_vector3_array())
			to[1].append_array(f._part(s.at[1], n * 12).to_vector3_array())
			to[2].append_array(f._part(s.at[2], n * 8).to_vector2_array())
			to[3].append_array(f._part(s.at[3], n * 8).to_vector2_array())
			var ix := f._part(s.at[4], int(s.i) * 4).to_int32_array()
			for i in ix.size():
				ix[i] += from
			to[4].append_array(ix)
	var m := ArrayMesh.new()
	for mat: String in all:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = all[mat][0]
		a[Mesh.ARRAY_NORMAL] = all[mat][1]
		a[Mesh.ARRAY_TEX_UV] = all[mat][2]
		a[Mesh.ARRAY_TEX_UV2] = all[mat][3]
		a[Mesh.ARRAY_INDEX] = all[mat][4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, Mats.of(mat))
	return m


## Prefab name -> its instances, 12 numbers of placing and 4 of colour each.
func instances() -> Dictionary:
	var out := {}
	for i: Dictionary in head.instances:
		out[i.name] = _part(i.at, int(i.n) * 64).to_float32_array()
	return out


func faces() -> PackedVector3Array:
	return _part(head.faces.at, int(head.faces.n) * 12).to_vector3_array() if head.has("faces") else PackedVector3Array()


func boxes() -> PackedFloat32Array:
	return _part(head.boxes.at, int(head.boxes.n) * 28).to_float32_array() if head.has("boxes") else PackedFloat32Array()
