class_name MetroSquares
extends Node3D
## The metro's own squares (tools/world/metro.mjs): what is seen from the street, `u`, and what is only seen from below, `d`. They are
## read on worker threads around whoever is there, and along the track ahead of a train.

const LAYER := 1 << 11              # tunnels: the sun does not shine on them
const UP := 520.0
const DOWN := 190.0

var dir := ""
var size := 200.0
var half := 5000.0
var focus := Vector3.ZERO
var under := false                  # below: only what is below is wanted
var near_way := false               # by a way in, from where the station can be seen
var ahead: Array[Vector3] = []      # places a train will be at soon
var _index := {"u": {}, "d": {}}
var _in := {}                       # "d 12_30": Node3D, or true while it loads
var _done: Array = []
var _lock := Mutex.new()
var _tasks: Array[int] = []
var _alive := true
var _t := 0.0
var _lamps: Array[OmniLight3D] = []


func setup(map: Dictionary, index: Dictionary) -> void:
	dir = map.dir.path_join("metro")
	size = map.chunk
	half = map.half
	for s: String in ["u", "d"]:
		for k: String in index[s]:
			_index[s][k] = true
	for i in 9:
		var l := OmniLight3D.new()
		l.omni_range = 12.0
		l.light_energy = 1.5
		l.light_color = Color(1.0, 0.95, 0.86)
		l.light_cull_mask = 0xFFFFF & ~LAYER
		l.light_specular = 0.0          # or they stand in every pane of a train as white balls
		l.visible = false
		add_child(l)
		_lamps.append(l)


func _exit_tree() -> void:
	_alive = false
	for id in _tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	_tasks.clear()
	for d: Array in _done:
		if d[1]:
			d[1].free()
	_done.clear()


func key(p: Vector3) -> String:
	return "%d_%d" % [floori((p.x + half) / size), floori((p.z + half) / size)]


func _process(delta: float) -> void:
	_add()
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		refresh()
		_light()


func _far(k: String, p: Vector3) -> float:
	var q := k.split("_")
	var x := int(q[0]) * size - half
	var z := int(q[1]) * size - half
	return Vector2(maxf(maxf(x - p.x, p.x - x - size), 0.0), maxf(maxf(z - p.z, p.z - z - size), 0.0)).length()


## Whether anything of the metro that shows on the street is this near.
func near(p: Vector3, far: float) -> bool:
	for k: String in _index.u:
		if _far(k, p) < far:
			return true
	return false


func _wanted(s: String, k: String, more := 0.0) -> bool:
	var d := _far(k, focus)
	if s == "u":
		if d < (DOWN if under else UP) + more:
			return true
	elif (under or near_way) and d < DOWN + more:
		return true
	for p in ahead:
		if _far(k, p) < 30.0 + more:
			return true
	return false


func refresh() -> void:
	for id: String in _in.keys():
		if _in[id] is Node3D:
			var s := id.left(1)
			if not _wanted(s, id.substr(2), 90.0):
				_in[id].queue_free()
				_in.erase(id)
			elif s == "d":
				_in[id].visible = under or near_way
	var list := []
	for s: String in ["d", "u"]:
		for k: String in _index[s]:
			if not _in.has(s + " " + k) and _wanted(s, k):
				list.append([_far(k, focus), s + " " + k])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for q: Array in list:
		if _tasks.size() >= 6:
			break
		_in[q[1]] = true
		_tasks.append(WorkerThreadPool.add_task(First.of("metro", _load.bind(q[1])), q[0] < 60.0))


## Whether what is around a place is there to stand on.
func settled(p: Vector3, far := 40.0) -> bool:
	for s: String in ["d", "u"]:
		for k: String in _index[s]:
			if _far(k, p) < far and _wanted(s, k) and not _in.get(s + " " + k) is Node3D:
				return false
	return true


func _load(id: String) -> void:
	var n: Node3D = null
	if _alive:
		var f := PackFile.open(FileAccess.get_file_as_bytes(dir.path_join(id.replace(" ", "_") + ".bin")))
		n = Node3D.new()
		var mi := MeshInstance3D.new()
		mi.mesh = f.mesh()
		var below := id.begins_with("d")
		if below:
			mi.set_instance_shader_parameter("below", 1.0)
			mi.layers = LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		var tri := f.faces()
		if tri.size() > 0:
			var body := StaticBody3D.new()
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(tri)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			n.add_child(body)
		n.set_meta("labels", f.head.get("labels", []))
		n.set_meta("lamps", f.head.get("lamps", []))
	_lock.lock()
	_done.append([id, n])
	_lock.unlock()


func _add() -> void:
	_lock.lock()
	var some := _done.slice(0, 2)
	_done = _done.slice(2)
	_lock.unlock()
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	for d: Array in some:
		var n: Node3D = d[1]
		if n == null:
			continue
		_in[d[0]] = n
		if d[0].begins_with("d"):
			n.visible = under or near_way
		add_child(n)
		for l: Dictionary in n.get_meta("labels"):
			n.add_child(sign_(l))


## Lettering, lit from within or by the lamps over it.
static func sign_(l: Dictionary) -> Node3D:
	var root := Node3D.new()
	var f := Vector3(l.f[0], 0, l.f[1])
	root.transform = Transform3D(Basis.looking_at(-f, Vector3.UP), Vector3(l.p[0], l.p[1], l.p[2]))
	var t := Label3D.new()
	t.font = UI.display_font()
	t.text = l.t
	t.font_size = 64
	t.pixel_size = float(l.h) / 46.0
	t.outline_size = 0
	t.shaded = false
	t.double_sided = false
	t.modulate = Color(str(l.c)).darkened(0.12)
	# Small print is only drawn where it can be read.
	t.visibility_range_end = minf(40.0 + float(l.h) * 260.0, float(l.h) * 420.0)
	root.add_child(t)
	if l.k == "next":
		t.set_meta("s", l.s)
		t.set_meta("way", int(l.way))
		t.add_to_group("metro_next")
		return root
	if l.has("v"):
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t.line_spacing = float(l.v) / t.pixel_size - t.font.get_height(64)
		return root
	var wide := UI.display_font().get_string_size(l.t, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * t.pixel_size
	if l.k == "logo":
		# A spindle: thread wound thick in the middle and thin at the ends.
		t.free()
		var m := MeshInstance3D.new()
		m.mesh = _spindle(float(l.h))
		root.add_child(m)
		return root
	if l.has("w") and wide > float(l.w):
		t.pixel_size *= float(l.w) / wide
		wide = float(l.w)
	if l.has("b"):
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(wide + float(l.h) * 0.9, float(l.h) * 1.7)
		m.mesh = q
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(str(l.b))
		mat.emission_enabled = true
		mat.emission = Color(str(l.b)) * 0.5
		m.material_override = mat
		m.position.z = -0.006
		root.add_child(m)
	return root


static var _logo: ArrayMesh


static func _spindle(h: float) -> ArrayMesh:
	if _logo == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.BACK)
		for i in 7:
			var y0 := lerpf(-0.34, 0.34, i / 7.0) * h
			var y1 := y0 + 0.062 * h
			for tilt in 1:
				var a := 0.36 * h * cos(PI * 0.5 * (y0 + 0.03 * h) / (0.42 * h))
				var up := 0.05 * h
				for p: Vector2 in [Vector2(-a, y0), Vector2(a, y1 + up), Vector2(a, y0 + up), Vector2(-a, y0), Vector2(-a, y1), Vector2(a, y1 + up)]:
					st.add_vertex(Vector3(p.x, p.y, 0))
		for y: float in [-0.5, 0.42]:
			for p: Vector2 in [Vector2(-0.03, 0), Vector2(0.03, 0.08), Vector2(0.03, 0), Vector2(-0.03, 0), Vector2(-0.03, 0.08), Vector2(0.03, 0.08)]:
				st.add_vertex(Vector3(p.x * h, (y + p.y) * h, 0))
		_logo = st.commit()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.94, 0.94, 0.92)
		_logo.surface_set_material(0, m)
	return _logo


## A few real lights stand where the lamps nearest the player are, for the people and the trains.
func _light() -> void:
	var near := []
	for id: String in _in:
		if not _in[id] is Node3D or not _in[id].visible or _far(id.substr(2), focus) > 40.0:
			continue
		if id.begins_with("u") and GameState.night < 0.05:
			continue
		for p: Array in _in[id].get_meta("lamps"):
			var at := Vector3(p[0], p[1], p[2])
			var d := at.distance_to(focus)
			if d < 42.0:
				near.append([d, at])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in _lamps.size():
		_lamps[i].visible = i < near.size()
		if i < near.size():
			_lamps[i].global_position = near[i][1]
