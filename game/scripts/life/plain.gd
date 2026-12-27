class_name Plain
## Joins the surfaces of a model that differ only in their finish. A desk had one for its oak, one for each
## plastic, one for the chrome, and the renderer drew each by itself; now the finish is in the points.

static var _mats := {}


static func material(thin: bool) -> ShaderMaterial:
	if not _mats.has(thin):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/life/plain_thin.gdshader" if thin else "res://shaders/life/plain.gdshader")
		_mats[thin] = m
	return _mats[thin]


## Only a colour, a roughness, a metal and a shine: no picture, no glow, nothing to be seen through.
static func is_plain(mat: Material) -> bool:
	var m := mat as StandardMaterial3D
	return m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not m.emission_enabled \
		and m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and m.blend_mode == BaseMaterial3D.BLEND_MODE_MIX \
		and m.cull_mode != BaseMaterial3D.CULL_FRONT and m.albedo_texture == null and m.roughness_texture == null \
		and m.metallic_texture == null and not m.normal_enabled and not m.vertex_color_use_as_albedo \
		and not m.clearcoat_enabled and not m.rim_enabled and m.next_pass == null and m.render_priority == 0 \
		and m.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not m.no_depth_test


## A mesh out of `parts`, each [arrays, material, name]: the plain ones first, as one surface. With `soon` it gets simpler
## versions of itself a little later: see `lighten`.
static func mesh(parts: Array, soon := false) -> ArrayMesh:
	var out := ArrayMesh.new()
	var made := []
	for thin: bool in [false, true]:
		var some := parts.filter(func(q: Array) -> bool: return is_plain(q[1]) and (q[1].cull_mode == BaseMaterial3D.CULL_DISABLED) == thin)
		if some.is_empty():
			continue
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		var uv2 := PackedVector2Array()
		for q: Array in some:
			var m: StandardMaterial3D = q[1]
			var points: PackedVector3Array = q[0][Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = q[0][Mesh.ARRAY_NORMAL]
			if q[0][Mesh.ARRAY_INDEX] != null:
				var idx: PackedInt32Array = q[0][Mesh.ARRAY_INDEX]
				var p := PackedVector3Array()
				var o := PackedVector3Array()
				p.resize(idx.size())
				o.resize(idx.size())
				for i in idx.size():
					p[i] = points[idx[i]]
					o[i] = normals[idx[i]]
				points = p
				normals = o
			v.append_array(points)
			n.append_array(normals)
			c.append_array(_filled(PackedColorArray(), v.size() - c.size(), _whole(m.albedo_color)))
			uv.append_array(_filled(PackedVector2Array(), v.size() - uv.size(), Vector2(m.roughness, m.metallic)))
			uv2.append_array(_filled(PackedVector2Array(), v.size() - uv2.size(), Vector2(m.metallic_specular, 0.0)))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		_add(out, a, material(thin), "plain")
		made.append(a)
	for q: Array in parts:
		if not is_plain(q[1]):
			_add(out, q[0], q[1], q[2])
			made.append(q[0])
	if soon:
		lighten(out, made)
	return out


static var _one := Mutex.new()       # one thread at a time: see First

## A mesh out of `parts`, each [arrays, material, name], with simpler versions of itself, which the engine takes when it is small
## on the screen. That takes some milliseconds for each ten thousand triangles, and may be done on another thread: so it is given
## the numbers. To read them from a mesh a thread has to ask the renderer, which may be waiting for the thread.
static func lighter(parts: Array) -> ArrayMesh:
	_one.lock()
	var made := ImporterMesh.new()
	for q: Array in parts:
		made.add_surface(Mesh.PRIMITIVE_TRIANGLES, _indexed(q[0]), [], {}, q[1], q[2])
	var out := with_lods(made)
	_one.unlock()
	return out


## For the count of what is drawn (see shots.gd) it notes them: for each surface [how far it is off in metres, triangles].
static func with_lods(made: ImporterMesh) -> ArrayMesh:
	_one.lock()
	made.generate_lods(60.0, 25.0, [])
	var all := []
	for i in made.get_surface_count():
		all.append(range(made.get_surface_lod_count(i)).map(func(l: int) -> Array: return [made.get_surface_lod_size(i, l), made.get_surface_lod_indices(i, l).size() / 3]))
	var out := made.get_mesh()
	out.set_meta("lods", all)
	_one.unlock()
	return out


static func _indexed(arrays: Array) -> Array:
	var st := SurfaceTool.new()
	st.create_from_arrays(arrays)
	st.index()
	return st.commit_to_arrays()


static var _due := []                # [a weak hold on a mesh, the arrays of its surfaces]
static var _due_lock := Mutex.new()
static var _at_it := false
static var _task := -1
const FEW := 800                     # triangles: with fewer it is not worth it

## Gives a mesh that is in use already the simpler versions, without anybody waiting for them: they are worked out on
## another thread, one mesh after the other, and put into this one.
static func lighten(m: ArrayMesh, arrays: Array) -> void:
	var n := 0
	for a: Array in arrays:
		n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	if n < FEW:
		return
	_due_lock.lock()
	_due.append([weakref(m), arrays])
	var start := not _at_it
	_at_it = true
	_due_lock.unlock()
	if start:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)      # it has nothing left to do
		_task = WorkerThreadPool.add_task(_lighten_all)


## Whether some of them are still on their way: for a count of what is drawn.
static func busy() -> bool:
	_due_lock.lock()
	var yes := _at_it
	_due_lock.unlock()
	return yes


static func _lighten_all() -> void:
	while true:
		_due_lock.lock()
		if _due.is_empty():
			_at_it = false
			_due_lock.unlock()
			return
		var q: Array = _due.pop_front()
		_due_lock.unlock()
		_one.lock()
		var made := ImporterMesh.new()
		for a: Array in q[1]:
			made.add_surface(Mesh.PRIMITIVE_TRIANGLES, _indexed(a))
		made.generate_lods(60.0, 25.0, [])
		var all := []
		for i in made.get_surface_count():
			var by := {}
			for l in made.get_surface_lod_count(i):
				by[made.get_surface_lod_size(i, l)] = made.get_surface_lod_indices(i, l)
			all.append([made.get_surface_arrays(i), by])
		_one.unlock()
		_swap.call_deferred(q[0], all)


## The same surfaces again, with their materials and names, and now with the simpler versions.
static func _swap(hold: WeakRef, all: Array) -> void:
	var m: ArrayMesh = hold.get_ref()
	if m == null or m.get_surface_count() != all.size():
		return
	var looks := range(all.size()).map(func(i: int) -> Array: return [m.surface_get_material(i), m.surface_get_name(i)])
	m.clear_surfaces()
	var lods := []
	for i in all.size():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, all[i][0], [], all[i][1])
		m.surface_set_material(i, looks[i][0])
		m.surface_set_name(i, looks[i][1])
		lods.append(all[i][1].keys().map(func(k: float) -> Array: return [k, all[i][1][k].size() / 3]))
	m.set_meta("lods", lods)


## Before the game goes: no more of them.
static func settle() -> void:
	_due_lock.lock()
	_due.clear()
	_due_lock.unlock()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## A mesh keeps a colour in whole steps of 1/255 and drops what is over: just past the nearest one is that one.
static func _whole(c: Color) -> Color:
	return Color((roundf(c.r * 255.0) + 0.25) / 255.0, (roundf(c.g * 255.0) + 0.25) / 255.0, (roundf(c.b * 255.0) + 0.25) / 255.0)


static func _filled(a: Variant, count: int, with: Variant) -> Variant:
	a.resize(count)
	a.fill(with)
	return a


static func _add(out: ArrayMesh, arrays: Array, mat: Material, name: String) -> void:
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(out.get_surface_count() - 1, mat)
	out.surface_set_name(out.get_surface_count() - 1, name)
