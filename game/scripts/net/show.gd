class_name Show
extends RefCounted
## What stands in the street because of somebody's work, as plain values: the cones, the machines, the hole in the
## road. `Show` lists the nodes of it and says what has changed since the last time. `Shown` puts the same up on
## another computer.
##
## Shapes and materials are named by a key and are sent once, when the other side asks for them. Those that every
## copy of the game makes for itself have a name, and are never sent at all.

## Scripts that draw themselves from their own state: what they are made of, what changes, what changes by itself and
## is only sent along with the rest, and what tells them to draw again.
const OWN := {
	"RoadPatch": [["deep", "mask"], ["dirt", "tack", "fill", "tight"], ["heat"], "_stale"],
	"RoadPanel": [["size", "letter", "w", "h", "mask"], ["coat", "miss", "laid"], ["wet"], "_stale"],
	"RoadSlot": [["stages", "paths", "cells", "wide"], ["stage", "part", "bead"], [], "_stale"],
	"RoadStrip": [["pts", "cum", "length", "lines", "wide", "colour", "dash", "gap", "phase", "wants"], ["thick", "_strokes"], ["wet"], "_stale"],
	"Lay": [["_pts", "_cum", "_s0"], ["milled", "dust", "tack", "laid", "dens", "torn"], ["heat", "cured", "air"], "_dirty"],
	"Gush": [["up"], ["power", "brown"], [], ""],
	"BreakUp": [["half", "round_", "stuff"], ["from", "broken"], [], ""],
	"Human": [["seed_", "role"], ["umbrella"], [], ""],
}
const LABEL := ["text", "font_size", "pixel_size", "modulate", "outline_size", "outline_modulate", "billboard", "shaded", "double_sided", "alpha_cut", "no_depth_test", "horizontal_alignment", "vertical_alignment", "width", "autowrap_mode", "line_spacing", "visibility_range_end"]
const LIGHT := ["light_color", "light_energy", "omni_range", "omni_attenuation", "spot_range", "spot_angle", "spot_attenuation"]
const PAINT := ["dirt", "burn", "crush", "crush_dir", "crush_seed"]
const LAIN := ["give", "sag", "flat_a", "flat_b", "flat_c", "flat_d"]     # and for trash that lies in a pile: see TrashPile
## What may be made on somebody else's word.
const KINDS := ["PrimitiveMesh", "BaseMaterial3D", "Gradient", "GradientTexture1D", "GradientTexture2D", "NoiseTexture2D", "FastNoiseLite", "Curve", "CurveTexture"]
const BIGGEST := 1024                # pixels across; a larger picture is left out

static var _names := {}              # resource -> its name

var res := {}                        # key -> the resource, for when somebody asks
var _was := {}                       # node id -> [parent, place, state, hash]
var _crowds := {}                    # MultiMesh id -> [when it was read, what it said, how many]
var _going := {}                     # those that moved the last time


# ---------------------------------------------------------------- names and keys

static func _name_all() -> void:
	_names.clear()
	for q: Array in [["mats", Mats._m], ["vehicles", Vehicles._mats], ["hardware", Hardware._mats], ["radio", RadioArt._mats], ["rig", RigModels._done], ["trashy", TrashCloseup._made], ["snow", PlowModels._c]]:
		for k: Variant in q[1]:
			# A lamp's glow is made for its brightness: it is sent like any other.
			if q[1][k] is Resource and not (q[0] == "radio" and str(k).contains(".")):
				_names[q[1][k]] = "@%s:%s" % [q[0], k]
	for kind: String in TrashRig._cache:
		for k: String in TrashRig._cache[kind]:
			_names[TrashRig._cache[kind][k]] = "@trash:%s:%s" % [kind, k]
	for k: String in TowModels._c:
		if TowModels._c[k] is Mesh:
			_names[TowModels._c[k]] = "@tow:%s" % k
	for k: String in BusModels._c:
		# In the colors of this city: another map's are not asked for by name.
		var short := ":".join(k.split(":").slice(0, 2))
		if k == BusModels.key(k.get_slice(":", 0), k.get_slice(":", 1)):
			_names[BusModels._c[k]] = "@bus:%s" % short
	var duty := RoadModels.names() if not DutyCab._c.is_empty() else {}
	for m: Mesh in duty:
		_names[m] = "@duty:" + duty[m]
	_names[Solid.material()] = "@solid:"
	# In a hopper it knows where the plates are, and there is one of it for the player's own truck. Others get the other.
	_names[TrashCrush.material()] = "@pile:"
	_names[TrashPile.material()] = "@pile:"
	_names[Solid.glass()] = "@glass:"
	_names[Mats.grain()] = "@grain:"
	_names[Crashes.soft()] = "@soft:"


static func by_name(n: String) -> Resource:
	var k := n.substr(n.find(":") + 1)
	match n.get_slice(":", 0):
		"@mats": return Mats._m.get(k)
		"@vehicles": return Vehicles.mat(k)
		"@hardware": return Hardware.mat(k)
		"@radio": return RadioArt.mat(k)
		"@rig": return RigModels.mesh(k) if k in RigModels.KINDS else null
		"@trash": return TrashRig.parts(k.get_slice(":", 0)).get(k.get_slice(":", 1)) if TrashModels.SPEC.has(k.get_slice(":", 0)) else null
		"@trashy": return TrashCloseup.mesh(k)
		"@snow": return PlowModels.named(k)
		"@tow": return TowModels.named(k)
		"@duty": return RoadModels.named(k)
		"@bus": return BusModels.named(k)
		"@solid": return Solid.material()
		"@pile": return TrashPile.material()
		"@glass": return Solid.glass()
		"@grain": return Mats.grain()
		"@soft": return Crashes.soft()
	return null


## Stays the same as long as the thing does.
func key(r: Resource) -> String:
	if r == null:
		return ""
	if _names.has(r):
		return _names[r]
	if r.resource_path.begins_with("res://") and not r.resource_path.contains("::"):
		return r.resource_path
	var like := 0
	var big := false
	if r is Mesh:
		var n := [r.get_surface_count(), r.get_aabb()]
		if r is ArrayMesh:
			for i in r.get_surface_count():
				n.append(r.surface_get_array_len(i))
				big = big or r.surface_get_array_len(i) > 20000
				n.append(r.surface_get_material(i).get_instance_id() if r.surface_get_material(i) else 0)
		like = hash(n)
	elif r is ShaderMaterial:
		like = hash(_params(r))
	elif r is BaseMaterial3D:
		like = hash([r.albedo_color, r.emission_enabled, r.emission, snappedf(r.emission_energy_multiplier, 0.25), r.roughness, r.metallic])
	var k := "#%d.%d" % [r.get_instance_id(), like]
	if not res.has(k):
		# A body made a moment ago has a name by now: as a shape it could be more than anybody takes.
		if _names.is_empty() or big or res.size() % 40 == 0:
			_name_all()
			if _names.has(r):
				return _names[r]
		res[k] = r
	return k


func _params(m: ShaderMaterial) -> Dictionary:
	var out := {}
	if m.shader == null:
		return out
	for u: Dictionary in m.shader.get_shader_uniform_list():
		var v: Variant = m.get_shader_parameter(u.name)
		if v is Resource:
			out[u.name] = ["@k", key(v)]
		elif v is float:
			out[u.name] = snappedf(v, 0.02)
		elif v != null and Share.plain(v):
			out[u.name] = v
	return out


# ---------------------------------------------------------------- the nodes

static func own(n: Node) -> String:
	var s: Script = n.get_script()
	return s.get_global_name() if s != null and OWN.has(str(s.get_global_name())) else ""


func _state(n: Node3D) -> Array:
	if n is HoseLine:
		return ["hose", n.drawn, n._mat.albedo_color, HoseLine.RADIUS] if n.drawn.size() > 1 else []
	if n.has_meta("hose"):
		return ["hose"] + n.get_meta("hose")
	if n is GPUParticles3D:
		return ["fx", n.get_meta("fx"), n.emitting, snappedf(n.amount_ratio, 0.1)] if n.has_meta("fx") else []
	var c := own(n)
	if c != "":
		var live := {}
		for k: String in OWN[c][1]:
			var v: Variant = n.get(k)
			live[k] = snappedf(v, 0.04) if v is float else v
		return ["own", c, live]
	if n is MeshInstance3D:
		if n.mesh == null:
			return []
		var over := {}
		for i in n.get_surface_override_material_count():
			if n.get_surface_override_material(i):
				over[i] = key(n.get_surface_override_material(i))
		var paint := {}
		for p: String in PAINT:
			var v: Variant = n.get_instance_shader_parameter(p)
			if v != null:
				paint[p] = v
		if n.material_override is ShaderMaterial and (n.material_override == TrashPile.material() or n.material_override == TrashCrush.material()):
			for p: String in LAIN:
				var v: Variant = n.get_instance_shader_parameter(p)
				if v is Vector4 and v != Vector4.ZERO or v is float:
					paint[p] = v.snappedf(0.01) if v is Vector4 else v
		return ["mesh", key(n.mesh), key(n.material_override), over, paint, n.cast_shadow, n.visibility_range_end, n.visibility_range_begin]
	if n is MultiMeshInstance3D:
		var m: MultiMesh = n.multimesh
		if m == null or m.mesh == null or m.instance_count == 0:
			return []
		return ["many", key(m.mesh), key(n.material_override), m.transform_format, m.use_colors, m.use_custom_data, m.instance_count, m.visible_instance_count, _crowd(m), n.cast_shadow]
	if n is Label3D:
		var l := {}
		for k: String in LABEL:
			l[k] = n.get(k)
		return ["label", l, _font(n.font)]
	if n is OmniLight3D or n is SpotLight3D:
		var l := {}
		for k: String in LIGHT:
			if k in n:
				l[k] = snappedf(n.get(k), 0.1) if n.get(k) is float else n.get(k)
		return ["omni" if n is OmniLight3D else "spot", l]
	return []


## Where each of a crowd is. It may have to come back from the graphics card, so not every time.
func _crowd(m: MultiMesh) -> PackedFloat32Array:
	var id := m.get_instance_id()
	var now := Time.get_ticks_msec()
	if not _crowds.has(id) or now - int(_crowds[id][0]) > 2000 or _crowds[id][2] != m.instance_count:
		_crowds[id] = [now, m.buffer, m.instance_count]
	return _crowds[id][1]


static func _fonts() -> Array:
	return [UI.body_font(), UI.body_font(true), UI.display_font(), UI.meter_font(), UI.road_font(), UI.mono_font(), UI.sign_font(0), UI.sign_font(1), UI.sign_font(2)]


static func _font(f: Font) -> int:
	return _fonts().find(f) if f else -1


## All that is to be seen there: node id -> [parent, place, state, hash], parents first.
func gather(roots: Array) -> Dictionary:
	var out := {}
	for r: Variant in roots:
		if is_instance_valid(r) and r is Node3D and r.is_inside_tree():
			_walk(r, 0, out)
	return out


func _walk(n: Node3D, parent: int, out: Dictionary) -> bool:
	if not n.visible or n is Usable or n is Camera3D or n.is_queued_for_deletion() or n.has_meta("unseen"):
		return false
	var id := int(n.get_instance_id())
	var up := 0 if n.top_level else parent
	var st := _state(n)
	out[id] = [up, n.global_transform if up == 0 else n.transform, st, hash(st)]
	var any := not st.is_empty()
	if n is not HoseLine and (st.is_empty() or st[0] != "own"):
		for c in n.get_children():
			if c is Node3D and _walk(c, id, out):
				any = true
	if not any:
		out.erase(id)
	return any


## One node as it is sent: [id, parent, place, state], with all that its own script needs.
static func _full(id: int, q: Array) -> Array:
	var st: Array = q[2]
	if not st.is_empty() and st[0] == "own":
		var n: Object = instance_from_id(id)
		var made := {}
		for k: String in OWN[st[1]][0]:
			made[k] = n.get(k)
		var live: Dictionary = st[2].duplicate()
		for k: String in OWN[st[1]][2]:
			live[k] = n.get(k)
		st = ["own", st[1], live, made]
	return [id, q[0], q[1], st]


## What is different since the last time: {new, gone, rest, going}. `going` moves on; `rest` has come to a stop, and
## has to arrive.
func changes(roots: Array) -> Dictionary:
	var now := gather(roots)
	var out := {"new": [], "gone": [], "rest": [], "going": []}
	for id: int in now:
		var q: Array = now[id]
		var was: Variant = _was.get(id)
		if was == null or was[3] != q[3] or was[0] != q[0]:
			out.new.append(_full(id, q))
			_going.erase(id)
		elif not (was[1] as Transform3D).is_equal_approx(q[1]):
			out.going.append([id, q[1]])
			_going[id] = true
		elif _going.has(id):
			out.rest.append([id, q[1]])
			_going.erase(id)
	for id: int in _was:
		if not now.has(id):
			out.gone.append(id)
			_going.erase(id)
	_was = now
	return out


## Everything, for somebody who has just come near.
func all() -> Array:
	return _was.keys().map(func(id: int) -> Array: return _full(id, _was[id]))


# ---------------------------------------------------------------- shapes and materials

func pack(k: String) -> Variant:
	var r: Variant = res.get(k)
	return _open(r) if is_instance_valid(r) else null


func _open(r: Resource) -> Variant:
	if r is ShaderMaterial:
		return {"shader": r.shader.resource_path if r.shader else "", "params": _params(r)}
	if r is Mesh and not r is PrimitiveMesh:
		var l := []
		for i in r.get_surface_count():
			var prim: int = r.surface_get_primitive_type(i) if r is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES
			l.append([prim, r.surface_get_arrays(i), key(r.surface_get_material(i))])
		return {"surfaces": l}
	if r is ImageTexture:
		var im: Image = r.get_image()
		if im == null or maxi(im.get_width(), im.get_height()) > BIGGEST:
			return null
		return {"image": [im.get_width(), im.get_height(), im.has_mipmaps(), im.get_format(), im.get_data()]}
	var c := r.get_class()
	if not allowed(c):
		return null
	var out := {}
	for p: Dictionary in r.get_property_list():
		if not int(p.usage) & PROPERTY_USAGE_STORAGE or p.name in ["script", "resource_path", "resource_name", "resource_local_to_scene", "resource_scene_unique_id"]:
			continue
		var v: Variant = r.get(p.name)
		if v is Resource:
			out[p.name] = ["@k", key(v)]
		elif Share.plain(v) and v != ClassDB.class_get_property_default_value(c, p.name):
			out[p.name] = v
	return {"class": c, "props": out}


static func allowed(c: String) -> bool:
	return ClassDB.class_exists(c) and ClassDB.can_instantiate(c) and KINDS.any(func(k: String) -> bool: return c == k or ClassDB.is_parent_class(c, k))
