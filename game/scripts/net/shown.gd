class_name Shown
extends Node3D
## Another player's work, as `Show` has listed it on their computer: put up here, moved as it moves there, and taken
## away with it. `wants` are the shapes and materials it still has to be sent.

const NODES := 4000                  # of one player, at most
const DEAR := {"omni": 60, "spot": 60, "fx": 40, "own": 200}       # and of these, which cost more
const KEEP := 3000                   # shapes and materials
const BYTES := 256 << 20             # and what they may come to
const WAITS := 300                   # of them, for others that they are made of

var world: World
var wants := {}                      # key -> true
var asked := {}
var nodes := {}                      # their id -> the node here
var _to := {}                        # their id -> the Glide that takes it where it is going
var _states := {}                    # their id -> its state, for those that wait for something
var _res := {}                       # key -> the resource
var _bytes := 0


func put(list: Array) -> void:
	for q: Variant in list:
		if Fit.node(q) and (nodes.has(q[0]) or _room(q[3])):
			_put(q[0], q[1], q[2], q[3])


## Whether one more like that may stand here.
func _room(st: Array) -> bool:
	if nodes.size() >= NODES:
		return false
	if st.is_empty() or not DEAR.has(st[0]):
		return true
	return nodes.values().filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.get_meta("kind") == st[0]).size() < DEAR[st[0]]


func drop(ids: Array) -> void:
	for id: Variant in ids:
		if nodes.has(id) and is_instance_valid(nodes[id]):
			nodes[id].queue_free()
		nodes.erase(id)
		_to.erase(id)
		_states.erase(id)


func move(list: Array, now := false) -> void:
	for q: Variant in list:
		if q is Array and q.size() == 2 and q[0] is int and Fit.place(q[1]) and is_instance_valid(nodes.get(q[0])):
			# What is flat in one direction has no turn to go by.
			if now or is_zero_approx(q[1].basis.determinant()) or is_zero_approx(_of(q[0]).basis.determinant()) or _of(q[0]).origin.distance_to(q[1].origin) > 8.0:
				_settle(q[0], q[1])
				continue
			if not _to.has(q[0]):
				_to[q[0]] = Glide.make(_of(q[0]))
			_to[q[0]].aim(q[1])


func clear() -> void:
	drop(nodes.keys())
	wants.clear()
	asked.clear()
	_waits.clear()
	if _res.size() > KEEP / 2 or _bytes > BYTES / 2:
		_res.clear()
		_bytes = 0


func _of(id: int) -> Transform3D:
	return nodes[id].transform


func _settle(id: int, t: Transform3D) -> void:
	nodes[id].transform = t
	_to.erase(id)


func _put(id: int, parent: int, at: Transform3D, st: Array) -> void:
	var kind: String = st[0] if not st.is_empty() else ""
	var n: Node3D = nodes.get(id) if is_instance_valid(nodes.get(id)) else null
	var up: Node3D = nodes.get(parent) if is_instance_valid(nodes.get(parent)) else self
	# Nothing hangs on itself, or on what hangs on it.
	if n != null and (up == n or n.is_ancestor_of(up)):
		up = self
	# What it is made of, where the node cannot be made over into another.
	var like := hash([st[1], st[3]]) if kind == "own" else (hash(st[1]) if kind == "fx" else (hash(st[2]) if kind == "hose" else 0))
	if n != null and (n.get_meta("kind") != kind or n.get_meta("like") != like):
		if kind in DEAR and n.get_meta("kind") != kind and not _room(st):
			return
		# What hangs on it is sent for itself, and stays.
		var m := _make(st)
		m.transform = n.transform
		n.get_parent().add_child(m)
		for c in n.get_children():
			if c.has_meta("kind"):
				c.reparent(m, false)
		n.queue_free()
		n = m
	if n == null:
		n = _make(st)
		n.transform = at
		up.add_child(n)
	elif n.get_parent() != up:
		n.reparent(up, false)
	n.set_meta("kind", kind)
	n.set_meta("like", like)
	nodes[id] = n
	_to.erase(id)
	n.transform = at
	_states[id] = st
	if _dress(n, st):
		_states.erase(id)


func _make(st: Array) -> Node3D:
	match st[0] if not st.is_empty() else "":
		"mesh": return MeshInstance3D.new()
		"many": return MultiMeshInstance3D.new()
		"label": return Label3D.new()
		"omni": return OmniLight3D.new()
		"spot": return SpotLight3D.new()
		"own": return _own(st)
		"hose":
			var m := MeshInstance3D.new()
			m.mesh = ImmediateMesh.new()
			m.material_override = HoseLine.paint(st[2])
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return m
		"fx":
			var by := Node3D.new()
			var p := TrashFx.stream(by, Vector3.ZERO, str(st[1][0]), st[1][1])
			by.remove_child(p)
			by.free()
			return p
	return Node3D.new()


func _own(st: Array) -> Node3D:
	var made: Dictionary = st[3]
	var n: Node3D
	match st[1]:
		"Human":
			return Human.make(int(made.seed_), str(made.role))
		"RoadPatch": n = RoadPatch.new()
		"RoadPanel": n = RoadPanel.new()
		"RoadSlot": n = RoadSlot.new()
		"RoadStrip": n = RoadStrip.new()
		"Gush": n = Gush.new()
		"BreakUp": n = BreakUp.new()
		"Lay":
			n = Lay.new()
			(n as Lay).setup(made._pts, made._cum, made._s0, world)
			return n
	for k: String in Show.OWN[st[1]][0]:
		n.set(k, made[k])
	for k: String in Show.OWN[st[1]][1] + Show.OWN[st[1]][2]:
		n.set(k, st[2][k])
	return n


## Makes the node look as it should. False while something of it has not come yet.
func _dress(n: Node3D, st: Array) -> bool:
	if st.is_empty():
		return true
	match st[0]:
		"mesh":
			var m: MeshInstance3D = n
			var mesh := _find(st[1])
			m.mesh = mesh as Mesh
			m.material_override = _find(st[2]) as Material
			for i: int in st[3]:
				if m.mesh and i < m.mesh.get_surface_count():
					m.set_surface_override_material(i, _find(st[3][i]) as Material)
			for p: String in st[4]:
				if p in Show.PAINT or p in Show.LAIN:
					m.set_instance_shader_parameter(p, st[4][p])
			m.cast_shadow = st[5]
			m.visibility_range_end = st[6]
			m.visibility_range_begin = st[7]
			return _here([st[1], st[2]] + st[3].values())
		"many":
			var mm := MultiMesh.new()
			mm.transform_format = st[3]
			mm.use_colors = st[4]
			mm.use_custom_data = st[5]
			mm.mesh = _find(st[1]) as Mesh
			mm.instance_count = clampi(st[6], 0, 5000)
			mm.visible_instance_count = st[7]
			if not st[8].is_empty() and st[8].size() == mm.instance_count * ((12 if mm.transform_format == MultiMesh.TRANSFORM_3D else 8) + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)):
				mm.buffer = st[8]
			(n as MultiMeshInstance3D).multimesh = mm
			n.material_override = _find(st[2]) as Material
			n.cast_shadow = st[9]
			return _here([st[1], st[2]])
		"label":
			for k: String in Show.LABEL:
				if st[1].has(k):
					n.set(k, st[1][k])
			(n as Label3D).font = Show._fonts()[st[2]] if int(st[2]) >= 0 and int(st[2]) < 9 else null
		"omni", "spot":
			for k: String in Show.LIGHT:
				if st[1].has(k):
					n.set(k, st[1][k])
		"hose":
			HoseLine.draw((n as MeshInstance3D).mesh as ImmediateMesh, st[1], st[3])
		"fx":
			(n as GPUParticles3D).amount_ratio = clampf(st[3], 0.0, 1.0)
			(n as GPUParticles3D).emitting = st[2]
		"own":
			for k: String in Show.OWN[st[1]][1] + Show.OWN[st[1]][2]:
				n.set(k, st[2][k])
			if n is RoadPanel and n.is_node_ready():
				n.lay(st[2].laid)
			var again: String = Show.OWN[st[1]][3]
			if again != "":
				n.set(again, true)
	return true


func _here(keys: Array) -> bool:
	return keys.all(func(k: String) -> bool: return k == "" or not wants.has(k))


func _find(k: Variant) -> Resource:
	if not k is String or k == "":
		return null
	if _res.has(k):
		return _res[k]
	var r: Resource = null
	if k.begins_with("@"):
		r = Show.by_name(k)
	elif k.begins_with("res://"):
		if not k.contains("..") and k.get_extension() in ["png", "svg", "jpg", "webp", "tres", "ttf"] and ResourceLoader.exists(k):
			r = load(k)
	else:
		if wants.size() < KEEP and _res.size() < KEEP:
			wants[k] = true
		return null
	_res[k] = r
	return r


## What to ask for now: each is asked for once.
func ask() -> Array:
	var out := wants.keys().filter(func(k: String) -> bool: return not asked.has(k))
	for k: String in out:
		asked[k] = true
	return out


## A shape or a material has come, so many bytes of it. One that does not fit is none at all, and is not asked for again.
func got(k: String, d: Variant, bytes := 0) -> void:
	if not wants.has(k):
		return
	_bytes += bytes
	if _bytes > BYTES or not Fit.shape(d):
		d = null
	# It may itself need something that has not come: then it is built when that has.
	if _lacks(d):
		if _waits.size() < WAITS:
			_waits[k] = d
			return
		d = null
	var here := {k: true}
	_put_by(k, d)
	var next := [k]
	while not next.is_empty():
		var just: String = next.pop_back()
		for w: String in _waits.keys():
			if just in _needs(_waits[w]) and not _lacks(_waits[w]):
				_put_by(w, _waits[w])
				here[w] = true
				next.append(w)
	for id: int in _states.keys():
		if is_instance_valid(nodes.get(id)) and _uses(_states[id], here) and _dress(nodes[id], _states[id]):
			_states.erase(id)


func _put_by(k: String, d: Variant) -> void:
	_waits.erase(k)
	wants.erase(k)
	_res[k] = _build(d) if d is Dictionary else null


## Whether it still needs something that has not come.
func _lacks(d: Variant) -> bool:
	var out := false
	for q: String in _needs(d):
		if _find(q) == null and wants.has(q):
			out = true
	return out


static func _uses(st: Array, keys: Dictionary) -> bool:
	return keys.has(st[1]) or keys.has(st[2]) or st[0] == "mesh" and st[3].values().any(func(k: String) -> bool: return keys.has(k))


var _waits := {}


static func _needs(d: Variant) -> Array:
	var out := []
	if d is Dictionary:
		for v: Variant in (d.get("params", {}) as Dictionary).values() + (d.get("props", {}) as Dictionary).values():
			if v is Array and v.size() == 2 and v[0] is String and v[0] == "@k":
				out.append(v[1])
		for s: Array in d.get("surfaces", []):
			if s[2] != "":
				out.append(s[2])
	return out


func _value(v: Variant) -> Variant:
	return _find(v[1]) if v is Array and v.size() == 2 and v[0] is String and v[0] == "@k" else v


func _build(d: Dictionary) -> Resource:
	if d.has("shader"):
		var m := ShaderMaterial.new()
		var f: String = d.shader
		if f.begins_with("res://shaders/") and not f.contains("..") and ResourceLoader.exists(f):
			m.shader = load(f)
		for k: String in d.params:
			var v: Variant = _value(d.params[k])
			if not v is Object or v is Texture:
				m.set_shader_parameter(k, v)
		return m
	if d.has("surfaces"):
		var m := ArrayMesh.new()
		for s: Array in d.surfaces:
			m.add_surface_from_arrays(s[0], s[1])
			if m.get_surface_count() > 0:
				m.surface_set_material(m.get_surface_count() - 1, _find(s[2]) as Material)
		return m
	if d.has("image"):
		var q: Array = d.image
		var im := Image.create_from_data(q[0], q[1], q[2], q[3], q[4])
		return ImageTexture.create_from_image(im) if im and not im.is_empty() else null
	if not d.has("class") or not Show.allowed(d["class"]):
		return null
	var r: Resource = ClassDB.instantiate(d["class"])
	var has := r.get_property_list().map(func(p: Dictionary) -> String: return p.name)
	for k: String in d.props:
		if k in has and k not in ["script", "resource_path"] and Fit.prop(d["class"], k, d.props[k]):
			var v: Variant = _value(d.props[k])
			if not v is Object or v is Resource and not v is Script and not v is Shader:
				r.set(k, v)
	return r


func _process(delta: float) -> void:
	for id: int in _to.keys():
		if not is_instance_valid(nodes.get(id)):
			_to.erase(id)
			continue
		var n: Node3D = nodes[id]
		var g: Glide = _to[id]
		var was := n.position
		n.transform = g.step(delta)
		if n is Human:
			(n as Human).walk(Vector2(n.position.x - was.x, n.position.z - was.z).length() / maxf(delta, 0.001), delta)
		if g.there():
			_to.erase(id)
