class_name Fleet
extends RefCounted
## The city's own: a crew-cab pickup with a work cap over its bed, the signal technicians' bucket truck, and the small
## car of parking enforcement. They have one family of front, white paint, a reflective stripe, the city's seal on the
## doors and a number on the fender.
##
## They are drawn by the name of their kind, "crew", "bucket" or "parking", and what is different about one just now after
## a colon:
##   up       the boom is off its rest and the legs are down: the arms are drawn by themselves then, see Truck
##   bare     its cones are out in the street
##   left     the doors on that side are open: the parts behind them show, and the doors are drawn by themselves
##   right    the same on the other side
##   plain    somebody else's: no seal and no lettering
##   lit      its lamps flash; it is drawn as it was
## A part is built once, and a truck is put together from the parts, so that a change costs next to nothing.
##
## A map gives its own paint in `livery` of its settings:
##   works        [the stripe, the letters and the rim of the seal, its ground, what is on it]
##   works_words  [over the seal, under it]; {CITY} is the city's name
##   works_seal   "mill" or "mesa"

const KINDS := ["bucket", "crew", "parking"]
const SAYS := ["up", "bare", "left", "right", "plain", "lit"]
const PAINT := ["#dd4708", "#1d2b4a", "#efe8d2", "#9c4326"]
const WORDS := ["CITY OF {CITY}", "PUBLIC WORKS"]
const SHEETING := 0.5                # the alpha of what throws light back: see livery.gdshader
const NUMBER := {"bucket": "151", "crew": "118", "parking": "142"}

const FOOT := Vector3(0, 2.2, -0.30)            # where the boom turns
const SHORT := Vector2(2.6, 3.4)                # its two arms slid together
const LONG := Vector2(6.6, 8.0)                 # and all the way out
const REST := [Vector3(0, 2.66, 2.27), Vector3(0, 2.76, -1.12), Vector3(0, 2.26, -1.67)]      # the knuckle, the end of the boom, the bucket

## Doors by kind: [from, to along the truck, bottom, top, the edge it hangs from]. They are on both sides.
const DOORS := {
	"bucket": [[-0.555, 0.435, 0.69, 1.635, "front"], [0.485, 1.475, 0.69, 1.635, "back"], [1.545, 2.615, 1.065, 1.635, "bottom"], [2.685, 3.395, 0.69, 1.635, "back"]],
	"crew": [[1.27, 2.66, 1.33, 1.82, "top"]],
	"parking": [],
}


# ---------------------------------------------------------------- shapes of the bodies

## The cab: that of the pickup with four doors, or the higher one of a chassis, which ends behind its two doors.
static func shape(crew: bool) -> Dictionary:
	if not crew:
		return {"l": 1.5, "w": 1.02, "sill": 0.50, "r": 0.42, "axles": [-0.40], "lean": 0.13, "taper": 0.07, "solid": true, "cab": true, "masked": true, "seat": 0.15,
			"belt": [[-1.5, 1.15], [-1.40, 1.26], [-1.0, 1.31], [-0.10, 1.36], [1.5, 1.37]],
			"roof": [[-0.14, 1.35], [0.25, 1.67], [0.70, 1.99], [1.02, 2.08], [1.35, 2.075], [1.5, 2.03]],
			"screen": [-0.14, 0.70], "back": [1.46, 1.5], "glass": [0.24, 1.22], "posts": [], "seams": [[0.12, 0.0], [1.28, -0.14]]}
	var l: float = Vehicles.LENGTH.crew / 2.0
	return {"l": l, "w": 1.0, "sill": 0.44, "r": 0.40, "axles": [-l + 0.95, 1.68], "lean": 0.13, "taper": 0.07,
		"belt": [[-l, 1.03], [-l + 0.10, 1.13], [-l + 0.50, 1.175], [-l + 1.40, 1.22], [l, 1.23]],
		"roof": [[-l + 1.36, 1.21], [-l + 1.75, 1.52], [-l + 2.20, 1.84], [-l + 2.55, 1.925], [0.55, 1.92], [0.80, 1.86], [0.96, 1.22]],
		"mirrors": "trim", "masked": true, "seat": 0.11, "screen": [-l + 1.36, -l + 2.22], "back": [0.80, 0.96], "glass": [-l + 1.74, 0.78], "posts": [0.06], "seams": [[-l + 1.62, 0.0], [0.06, -0.14], [0.90, -0.14], [1.02, 0.0]]}


## Parking enforcement's: short, upright and easy to leave at a curb.
static func small() -> Dictionary:
	var l: float = Vehicles.LENGTH.parking / 2.0
	return {"l": l, "w": 0.845, "sill": 0.21, "r": 0.31, "axles": [-l + 0.72, l - 0.66], "under": [0.46, -0.86, 0.94], "lean": 0.17, "taper": 0.07, "mirrors": "trim", "masked": true, "tone": ["tone:" + paint(0).linear_to_srgb().to_html(false), -l, l, false],
		"belt": [[-l, 0.775], [-l + 0.10, 0.872], [-l + 0.50, 0.925], [-l + 1.05, 0.975], [l - 0.6, 1.02], [l, 1.0]],
		"roof": [[-l + 0.90, 0.955], [-l + 1.28, 1.26], [-l + 1.66, 1.50], [-l + 2.15, 1.575], [l - 0.62, 1.55], [l - 0.34, 1.42], [l - 0.03, 0.99]],
		"screen": [-l + 0.90, -l + 1.62], "back": [l - 0.44, l - 0.03], "glass": [-l + 1.28, l - 0.42], "posts": [0.24, l - 0.93], "seams": [[-l + 1.17, 0.0], [0.235, -0.14], [l - 0.935, -0.14]]}


## Whether the lamps of one by that name flash.
static func flashes(name_: String) -> bool:
	return has(name_) and ["up", "bare", "lit"].any(func(s: String) -> bool: return s in name_.get_slice(":", 1).split(","))


# ---------------------------------------------------------------- putting one together

static func has(kind: String) -> bool:
	return kind.get_slice(":", 0) in KINDS


## The name of a kind with only what is known said about it, always in the same order. Another player's comes over the network.
static func tidy(kind: String) -> String:
	var said := kind.get_slice(":", 1).split(",") if kind.contains(":") else PackedStringArray()
	var car := kind.begins_with("parking")
	var l := SAYS.filter(func(s: String) -> bool: return s in said and (not car or s in ["plain", "lit"]))
	return kind.get_slice(":", 0) + (":" + ",".join(l) if not l.is_empty() else "")


static func mesh(name_: String) -> ArrayMesh:
	name_ = tidy(name_)
	var kind := name_.get_slice(":", 0)
	var said := name_.get_slice(":", 1).split(",") if name_.contains(":") else PackedStringArray()
	if "lit" in said:
		return Vehicles.mesh(tidy(name_.replace("lit", "")))
	var parts := ["base"]
	if "plain" not in said:
		parts.append("city")
	if "bare" not in said and kind != "parking":
		parts.append("cones")
	if kind == "bucket":
		parts.append_array(["down"] if "up" in said else ["rest", "legs"])
	for s: String in ["left", "right"]:
		parts.append("in_" + s if s in said else "shut_" + s + ("_plain" if "plain" in said else ""))
	var sum := {}
	for q: String in parts:
		var a := part(kind, q)
		for key: String in a:
			_join(sum, key, a[key])
	return Vehicles.from_surfaces(_sorted(sum))


## The color a truck by that name has.
static func colour(name_: String) -> Color:
	return Color(0.05, 0.17, 0.22) if name_.contains("plain") else Color(0.84, 0.84, 0.82)


## The paint first: that is the surface with the color of the truck.
static func _sorted(sum: Dictionary) -> Array:
	var keys := sum.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a == "paint" and b != "paint" or b != "paint" and a < b)
	return keys.map(func(k: String) -> Array: return [k, sum[k]])


static func _join(sum: Dictionary, key: String, a: Array) -> void:
	if not sum.has(key):
		sum[key] = a.duplicate()
		return
	var o: Array = sum[key]
	var n := (o[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var index: PackedInt32Array = o[Mesh.ARRAY_INDEX].duplicate()
	for i: int in a[Mesh.ARRAY_INDEX]:
		index.append(i + n)
	o[Mesh.ARRAY_VERTEX] = (o[Mesh.ARRAY_VERTEX] as PackedVector3Array) + (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	o[Mesh.ARRAY_NORMAL] = (o[Mesh.ARRAY_NORMAL] as PackedVector3Array) + (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	o[Mesh.ARRAY_COLOR] = (o[Mesh.ARRAY_COLOR] as PackedColorArray) + (a[Mesh.ARRAY_COLOR] as PackedColorArray)
	for uv: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if o[uv] != null:            # glass and wheels
			o[uv] = (o[uv] as PackedVector2Array) + (a[uv] as PackedVector2Array)
	o[Mesh.ARRAY_INDEX] = index


## One part, as {material: arrays}. Kept with the shapes of the other vehicles, and forgotten with them.
static func part(kind: String, name_: String) -> Dictionary:
	var key := "fleet/%s/%s" % [kind, name_]
	if not Vehicles._surfaces.has(key):
		var kit := {}
		var side := -1.0 if name_.contains("left") else 1.0
		match name_:
			"base":
				match kind:
					"crew": _crew(kit)
					"parking": _parking(kit)
					_: _bucket(kit)
			"city": _city(kit, kind)
			"cones": _cones(kit, kind)
			"rest": _rest(kit)
			"legs": _legs(kit, 0.36)
			"down": _legs(kit, 0.0)
			"shut_left", "shut_right", "shut_left_plain", "shut_right_plain":
				for i in DOORS[kind].size():
					_door(kit, kind, i, side, Vector3.ZERO, not name_.ends_with("plain"))
			"in_left", "in_right": _stock(kit, kind, side)
		Vehicles._surfaces[key] = _arrays(kit)
	return Vehicles._surfaces[key]


static func _arrays(kit: Dictionary) -> Dictionary:
	var out := {}
	for key: String in kit:
		if not key.begins_with("_"):
			var st: SurfaceTool = kit[key]
			st.generate_normals()
			var a := Vehicles.arrays(st)
			if key.begins_with("col:"):
				# Plain colors go in with the lettering, so that each is not drawn by itself.
				var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
				c.fill(Color.html(key.substr(4)).srgb_to_linear())
				a[Mesh.ARRAY_COLOR] = c
				_join(out, "livery", a)
			elif out.has(key):
				_join(out, key, a)
			else:
				out[key] = a
	return out


static func _commit(kit: Dictionary) -> ArrayMesh:
	return Vehicles.from_surfaces(_sorted(_arrays(kit)))


# ---------------------------------------------------------------- things in plain colours, all of one material

static func _tint(kit: Dictionary, col: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var st := Vehicles._st(kit, "livery")
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_smooth_group(-1)
		st.set_color(col)
		st.add_vertex(v)


static func _brick(kit: Dictionary, html: String, lo: Vector3, hi: Vector3) -> void:
	var col := Color.html(html).srgb_to_linear()
	var b := [lo, Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var up := Vector3(0, hi.y - lo.y, 0)
	for i in 4:
		var j := (i + 1) % 4
		_tint(kit, col, b[i], b[j], b[j] + up, b[i] + up)
	_tint(kit, col, b[0] + up, b[1] + up, b[2] + up, b[3] + up)


## A flat shape, its corners turning the way a clock does as one looks at it.
static func _flat(kit: Dictionary, col: Color, by: Transform3D, line: Array) -> void:
	var st := Vehicles._st(kit, "livery")
	for i in range(1, line.size() - 1):
		for p: Vector2 in [line[0], line[i], line[i + 1]]:
			st.set_smooth_group(-1)
			st.set_color(col)
			st.add_vertex(by * Vector3(p.x, p.y, 0))


static func _disc(r: float, up := 0.0, n := 20) -> Array:
	var l := []
	for i in n:
		l.append(Vector2(sin(TAU * i / n) * r, cos(TAU * i / n) * r + up))
	return l


static var _face: SystemFont         # its own: a test without the game running cannot load the shop kit
static var _type := {}               # letters and words -> [corners, how wide]

## Lettering that looks along +Z of `by`, its middle there and `high` metres tall.
static func _text(kit: Dictionary, say: String, high: float, by: Transform3D, col: Color, most := 0.0) -> void:
	var q := _word(say)
	var w: float = float(q[1]) * high
	var thin := most / w if most > 0.0 and w > most else 1.0
	var st := Vehicles._st(kit, "livery")
	for v: Vector3 in q[0]:
		st.set_smooth_group(-1)
		st.set_color(col)
		st.add_vertex(by * Vector3(v.x * high * thin, v.y * high, 0))


static func _word(say: String) -> Array:
	if not _type.has(say):
		var m := TextMesh.new()
		if _face == null:
			_face = SystemFont.new()
			_face.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "DejaVu Sans"])
			_face.font_weight = 700
		m.font = _face
		m.font_size = 64
		m.pixel_size = 1.0 / (0.70 * 64.0)
		m.depth = 0.0
		m.curve_step = 6.0
		m.text = say
		var a := m.get_mesh_arrays()
		var out := PackedVector3Array()
		var wide := 0.0
		if not a.is_empty() and a[Mesh.ARRAY_VERTEX] != null:
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for i in ix:
				out.append(v[i])
				wide = maxf(wide, absf(v[i].x) * 2.0)
		_type[say] = [out, wide]
	return _type[say]


# ---------------------------------------------------------------- the city's paint

static func _look(what: String, plain: Array) -> Array:
	var own: Variant = Maps.here().get("livery", {}).get(what, plain)
	return own if own is Array and own.size() == plain.size() else plain


static func paint(i: int) -> Color:
	return Color.html(str(_look("works", PAINT)[i])).srgb_to_linear()


## The stripe and the thin line over it, along one side.
static func stripe(kit: Dictionary, s: float, x: float, y: float, z0: float, z1: float) -> void:
	var col := Color(paint(0), SHEETING)
	for q: Array in [[y, y + 0.09], [y + 0.107, y + 0.121]]:
		var c := [Vector3(s * x, q[0], z0), Vector3(s * x, q[0], z1), Vector3(s * x, q[1], z1), Vector3(s * x, q[1], z0)]
		if s < 0.0:
			c.reverse()
		_tint(kit, col, c[0], c[1], c[2], c[3])


## The seal with words round the top of it and a line under it. `by` looks out from the door; `r` is the seal's size.
static func seal(kit: Dictionary, by: Transform3D, r: float) -> void:
	var ink := paint(1)
	var on := func(z: float) -> Transform3D: return by.translated_local(Vector3(0, 0, z))
	_flat(kit, ink, on.call(0.0), _disc(r))
	_flat(kit, paint(2), on.call(0.0008), _disc(r * 0.86))
	_flat(kit, ink, on.call(0.0016), _disc(r * 0.80))
	_flat(kit, paint(2), on.call(0.0024), _disc(r * 0.76))
	var f := func(z: float, col: Color, l: Array) -> void: _flat(kit, col, on.call(z), l.map(func(p: Vector2) -> Vector2: return p * r))
	var thing := paint(3)
	if str(Maps.here().get("livery", {}).get("works_seal", "mill")) == "mesa":
		f.call(0.0032, paint(0), _disc(0.20, 0.28, 14))
		f.call(0.0040, thing, [Vector2(-0.68, -0.12), Vector2(-0.42, 0.24), Vector2(0.16, 0.24), Vector2(0.34, -0.12)])
		f.call(0.0040, thing, [Vector2(0.24, -0.12), Vector2(0.36, 0.10), Vector2(0.56, 0.10), Vector2(0.70, -0.12)])
		f.call(0.0040, ink, [Vector2(-0.72, -0.12), Vector2(0.72, -0.12), Vector2(0.66, -0.26), Vector2(-0.66, -0.26)])
	else:
		# A mill with its tower, over the river that drives it.
		f.call(0.0032, thing, [Vector2(-0.60, -0.10), Vector2(-0.60, 0.22), Vector2(0.62, 0.22), Vector2(0.62, -0.10)])
		f.call(0.0032, thing, [Vector2(-0.30, 0.20), Vector2(-0.30, 0.46), Vector2(-0.18, 0.62), Vector2(-0.06, 0.46), Vector2(-0.06, 0.20)])
		for i in 6:
			var x := -0.52 + i * 0.20
			f.call(0.0040, paint(2), [Vector2(x, 0.0), Vector2(x, 0.13), Vector2(x + 0.08, 0.13), Vector2(x + 0.08, 0.0)])
	for i in 3:
		var y := -0.24 - i * 0.15
		var w := 0.66 - i * 0.13
		var line := []
		for k in 7:
			line.append(Vector2(lerpf(-w, w, k / 6.0), y + (0.035 if k % 2 else -0.005)))
		for k in 6:
			f.call(0.0032, ink, [line[k], line[k + 1], line[k + 1] - Vector2(0, 0.055), line[k] - Vector2(0, 0.055)])
	var words := _look("works_words", WORDS)
	var top := str(words[0]).format({"CITY": Maps.city().to_upper()}).to_upper()
	var high := r * 0.36
	var gap := high * 0.10
	var wide := 0.0
	for c in top:
		wide += (high * 0.34 if c == " " else float(_word(c)[1]) * high) + gap
	var far := r * 1.20 + high / 2.0
	# Not farther round than from nine to three.
	var narrow := minf(1.0, far * 2.75 / wide)
	var a := -wide * narrow / far / 2.0
	for c in top:
		var half := ((high * 0.34 if c == " " else float(_word(c)[1]) * high) + gap) * narrow / far / 2.0
		a += half
		if c != " ":
			_text(kit, c, high, by * Transform3D(Basis(Vector3.BACK, -a) * Basis.from_scale(Vector3(narrow, 1, 1)), Vector3(sin(a) * far, cos(a) * far, 0)), ink)
		a += half
	_text(kit, str(words[1]).to_upper(), high, by.translated_local(Vector3(0, -r * 1.20 - high / 2.0, 0)), ink, r * 4.6)


## Looks out from one side of a truck, at a place on it.
static func out(s: float, x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0 * s), Vector3(s * x, y, z))


## The same paint for the door of one of the city's other trucks: `long` metres of stripe, and the seal over it `aside`
## of its middle.
static func badge(s: float, long: float, aside := 0.0) -> ArrayMesh:
	var key := "fleet/badge/%s/%s/%s" % [s, long, aside]
	if not Vehicles._meshes.has(key):
		var kit := {}
		stripe(kit, s, 0.0, 0.0, -long / 2.0, long / 2.0)
		seal(kit, out(s, 0.0, 0.335, aside), 0.10)
		Vehicles._meshes[key] = _commit(kit)
	return Vehicles._meshes[key]


## Puts that on both doors: `x` is how far out they are, `y` where the stripe begins, `z` its middle.
static func wear(on: Node3D, x: float, y: float, z: float, long: float, aside := 0.0) -> void:
	for s: float in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		m.name = "Seal" + ("L" if s < 0.0 else "R")
		m.mesh = badge(s, long, aside)
		m.position = Vector3(s * x, y, z)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 90.0
		on.add_child(m)


## The stripe as it is drawn from far off: [side, x, bottom, from, to].
static func far_stripe(kind: String) -> Array:
	var out_ := []
	for s: float in [-1.0, 1.0]:
		if kind == "police":
			out_.append([s, 0.985, 0.545, -1.03, 0.94])
		elif not has(kind):
			continue
		elif kind.begins_with("parking"):
			out_.append([s, 0.855, 0.345, -0.80, 0.93, 0.355])
		elif kind.begins_with("crew"):
			out_.append_array([[s, 1.01, 0.655, -1.52, 1.21], [s, 1.01, 0.885, 1.17, 2.63]])
		else:
			out_.append_array([[s, 1.03, 0.80, -2.18, -0.83], [s, 1.18, 0.80, -0.55, 1.47], [s, 1.18, 1.10, 1.55, 2.61], [s, 1.18, 0.80, 2.69, 3.39]])
	return out_


static func _city(kit: Dictionary, kind: String) -> void:
	var ink := paint(1)
	for s: float in [-1.0, 1.0]:
		if kind == "parking":
			# Half the side in the works' color with one large word in it, to be known from across the street.
			var col := Color(paint(0), SHEETING)
			for z: Array in [[-0.795, 0.232], [0.247, 0.93]]:
				for y: Array in [[0.345, 0.655], [0.672, 0.700]]:
					var c := [Vector3(s * 0.848, y[0], z[0]), Vector3(s * 0.848, y[0], z[1]), Vector3(s * 0.848, y[1], z[1]), Vector3(s * 0.848, y[1], z[0])]
					if s < 0.0:
						c.reverse()
					_tint(kit, col, c[0], c[1], c[2], c[3])
			_text(kit, "PARKING", 0.215, out(s, 0.8505, 0.500, 0.07), Color(0.92, 0.92, 0.89), 1.45)
			seal(kit, out(s, 0.848, 0.842, -0.27), 0.070)
			_text(kit, NUMBER.parking, 0.07, out(s, 0.846, 0.79, -1.25), ink)
			_text(kit, "ENFORCEMENT", 0.075, out(s, 0.848, 0.785, 0.60), ink, 0.62)
		elif kind == "crew":
			stripe(kit, s, 1.003, 0.655, -1.52, 1.21)
			stripe(kit, s, 1.003, 0.885, 1.17, Vehicles.LENGTH.crew / 2.0 - 0.32)
			seal(kit, out(s, 1.003, 0.972, -0.63), 0.098)
			_text(kit, NUMBER.crew, 0.085, out(s, 1.003, 1.03, -1.53), ink)
			_text(kit, "4x4", 0.075, out(s, 1.003, 0.76, 2.48), Color(0.03, 0.03, 0.035))
		else:
			stripe(kit, s, 1.023, 0.80, -2.18, -0.83)
			seal(kit, out(s, 1.023, 1.115, -1.60), 0.105)
			_text(kit, NUMBER.bucket, 0.09, out(s, 1.023, 1.13, -2.42), ink)
			_text(kit, NUMBER.bucket, 0.10, Transform3D(Basis.IDENTITY, Vector3(s * 0.92, 1.44, 3.455)), ink)
	if kind == "parking":
		var l: float = Vehicles.LENGTH.parking / 2.0
		_text(kit, "PARKING ENFORCEMENT", 0.066, Transform3D(Basis.IDENTITY, Vector3(0, 0.865, l + 0.004)), ink, 0.80)
	if kind == "crew":
		_text(kit, NUMBER.crew, 0.085, Transform3D(Basis.IDENTITY, Vector3(0.60, 0.80, 2.953)), ink)


# ---------------------------------------------------------------- the pickup

static func _crew(kit: Dictionary) -> void:
	var p := shape(true)
	var l: float = p.l
	Vehicles.body(kit, p)
	_nose(kit, l, 0.985, 0.725, 1.055, 0.60, false)
	for z: float in p.axles:
		for s: float in [-1.0, 1.0]:
			Coachwork.truck_wheel(kit, Vector3(s * 0.865, 0.40, z), 0.40, 0.25)
			Coachwork._flare(kit, s * 0.992, 0.40, z, 0.455)
	# Bumpers, front and back, and the step under the doors.
	Coachwork.pillow(kit, "steel", Vector3(-0.96, 0.50, l - 0.06), Vector3(0.96, 0.68, l + 0.13), 0.05, 0.02)
	Vehicles.block(kit, "white", Vector3(-0.152, 0.51, l + 0.129), Vector3(0.152, 0.662, l + 0.137))
	for s: float in [-1.0, 1.0]:
		Coachwork.pillow(kit, "trim", Vector3(s * 0.96 - 0.09, 0.37, -1.36), Vector3(s * 0.96 + 0.09, 0.42, 1.0), 0.03, 0.012, 2)
		for z: float in [-0.08, 0.76]:
			Coachwork.pillow(kit, "trim", Vector3(s * 0.985 - 0.02, 1.115, z - 0.095), Vector3(s * 0.985 + 0.02, 1.150, z + 0.075), 0.012, 0.008, 2)
	# The tailgate: its gap and its handle.
	Vehicles.block(kit, "trim", Vector3(-0.78, 0.74, l - 0.004), Vector3(-0.772, 1.19, l + 0.003))
	Vehicles.block(kit, "trim", Vector3(0.772, 0.74, l - 0.004), Vector3(0.78, 1.19, l + 0.003))
	Coachwork.pillow(kit, "trim", Vector3(-0.13, 1.10, l - 0.01), Vector3(0.13, 1.16, l + 0.018), 0.01, 0.008, 2)
	_text(kit, "HOLLENROOK", 0.065, Transform3D(Basis.IDENTITY, Vector3(0, 0.94, l + 0.003)), Color(0.05, 0.05, 0.055))
	_text(kit, "HL 15", 0.045, Transform3D(Basis.IDENTITY, Vector3(-0.62, 0.80, l + 0.003)), Color(0.05, 0.05, 0.055))
	_cap(kit)


# ---------------------------------------------------------------- the small car

static func _parking(kit: Dictionary) -> void:
	var p := small()
	var l: float = p.l
	Vehicles.body(kit, p)
	_nose(kit, l, 0.83, 0.50, 0.80, 0.36, false, "paint")
	Vehicles._wheels(kit, 0.735, p.r, p.axles, 0.20, Vehicles.STYLES.parking)
	for s: float in [-1.0, 1.0]:
		for z: float in p.axles:
			Coachwork._flare(kit, s * 0.836, 0.31, z, 0.362)
		# A strip along the sill, and the rails of the roof.
		Coachwork.pillow(kit, "trim", Vector3(s * 0.838 - 0.02, 0.24, -0.86), Vector3(s * 0.838 + 0.02, 0.33, 0.90), 0.012, 0.01, 2)
		Hardware.tube(kit, "trim", [Vector3(s * 0.555, 1.555, -0.22), Vector3(s * 0.555, 1.605, -0.12), Vector3(s * 0.555, 1.605, 0.98), Vector3(s * 0.555, 1.545, 1.10)], [0.013, 0.013, 0.013, 0.013], 6)
		# What reads the plates of parked cars: one eye ahead and one behind on each side, in a hood on the rail.
		Coachwork.pillow(kit, "trim", Vector3(s * 0.60 - 0.050, 1.600, 0.46), Vector3(s * 0.60 + 0.050, 1.700, 0.72), 0.025, 0.018)
		for q: Array in [[0.475, -1.0], [0.705, 1.0]]:
			Coachwork.lathe(kit, "glass", Vector3(s * 0.625, 1.650, q[0]), Vector3(s * 0.75, 0.0, q[1]), [[0.033, 0.0], [0.031, 0.022], [0.0, 0.026]], 12)
		Coachwork.lathe(kit, "tail", Vector3(s * 0.62, 0.42, l + 0.062), Vector3.BACK, [[0.032, 0.0], [0.030, 0.008], [0.0, 0.010]], 10)
	# The bumper behind, a dark valance under it, the handle of the hatch and its wiper.
	Coachwork.pillow(kit, "paint", Vector3(-0.79, 0.34, l - 0.10), Vector3(0.79, 0.54, l + 0.065), 0.06, 0.025)
	Coachwork.pillow(kit, "trim", Vector3(-0.72, 0.22, l - 0.10), Vector3(0.72, 0.35, l + 0.045), 0.05, 0.02)
	Coachwork.pillow(kit, "trim", Vector3(-0.11, 0.745, l - 0.01), Vector3(0.11, 0.780, l + 0.020), 0.01, 0.008, 2)
	Hardware.tube(kit, "trim", [Vector3(0.0, 1.03, l - 0.035), Vector3(-0.32, 1.06, l - 0.062)], [0.009, 0.006], 5)
	Vehicles.block(kit, "trim", Vector3(-0.19, 0.53, l - 0.002), Vector3(0.19, 0.705, l + 0.003))
	_text(kit, "HOLLENROOK", 0.034, Transform3D(Basis.IDENTITY, Vector3(-0.36, 0.655, l + 0.004)), Color(0.05, 0.05, 0.055))
	_text(kit, "WRENLET", 0.034, Transform3D(Basis.IDENTITY, Vector3(0.36, 0.655, l + 0.004)), Color(0.05, 0.05, 0.055))
	# The bar on its roof: two amber lenses on a dark base, on feet.
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "trim", Vector3(s * 0.36 - 0.03, 1.565, 0.02), Vector3(s * 0.36 + 0.03, 1.62, 0.16))
		Coachwork.pillow(kit, "amber", Vector3(s * 0.25 - 0.19, 1.640, 0.0), Vector3(s * 0.25 + 0.19, 1.705, 0.18), 0.03, 0.02)
	Coachwork.pillow(kit, "trim", Vector3(-0.45, 1.612, -0.01), Vector3(0.45, 1.645, 0.19), 0.03, 0.01, 2)


# ---------------------------------------------------------------- the front they have in common

const WRAP := 0.32                   # how far back round the corner it goes
const BOW := 0.05                    # how far it stands before the end of the body

## A place on the front: `x` from the middle, and `out` metres off it. It bows, and goes round the corner to the wheel.
static func _on(l: float, w: float, x: float, y: float, out_ := 0.0) -> Vector3:
	var u := clampf(absf(x) / w, 0.0, 1.0)
	var back := 1.0 - pow(1.0 - pow(u, 4.0), 0.25)
	var o := Vector2(pow(u, 3.0) / w, pow(1.0 - back, 3.0) / WRAP).normalized() * out_
	return Vector3(signf(x) * (u * w + o.x), y, -l - BOW + WRAP * back - o.y)


## Places across it from x0 to x1, closer together where it turns.
static func _across(w: float, x0: float, x1: float, n: int) -> Array:
	var turn := func(x: float) -> float: return signf(x) * asin(pow(clampf(absf(x) / w, 0.0, 1.0), 2.0))
	var a: float = turn.call(x0)
	var b: float = turn.call(x1)
	return range(n + 1).map(func(i: int) -> float:
		var t := lerpf(a, b, float(i) / n)
		return signf(t) * sqrt(sin(absf(t))) * w)


## A skin over a part of it: `rows` are [height, how far out], from the bottom up.
static func _skin(kit: Dictionary, key: String, l: float, w: float, x0: float, x1: float, rows: Array, n := 8, g := 1) -> void:
	var xs := _across(w, x0, x1, n)
	for i in n:
		for k in rows.size() - 1:
			var p := _on(l, w, xs[i], rows[k][0], rows[k][1])
			var q := _on(l, w, xs[i + 1], rows[k][0], rows[k][1])
			var r := _on(l, w, xs[i + 1], rows[k + 1][0], rows[k + 1][1])
			var t := _on(l, w, xs[i], rows[k + 1][0], rows[k + 1][1])
			Coachwork.face(kit, key, p, q, r, t, Vector3(0.0, (float(rows[0][0]) + float(rows[-1][0])) / 2.0, -l + 0.9), g)


## Something flat let into it, `out` metres proud, with its edges.
static func _patch(kit: Dictionary, key: String, l: float, w: float, x0: float, x1: float, y0: float, y1: float, out_: float, n := 6) -> void:
	_skin(kit, key, l, w, x0, x1, [[y0, out_], [y1, out_]], n)
	_skin(kit, key, l, w, x0, x1, [[y0, -0.004], [y0 + 0.0001, out_]], n, -1)
	_skin(kit, key, l, w, x0, x1, [[y1 - 0.0001, out_], [y1, -0.004]], n, -1)
	for x: float in [x0, x1]:
		var mid := _on(l, w, (x0 + x1) / 2.0, (y0 + y1) / 2.0)
		Coachwork.face(kit, key, _on(l, w, x, y0, -0.004), _on(l, w, x, y0, out_), _on(l, w, x, y1, out_), _on(l, w, x, y1, -0.004), mid)


## The nose from bumper to hood: a rounded clip in the truck's paint, a dark grille of level bars with an upright each side
## of a plain round badge, and lamps that go round the corner. `x` is half the grille, `steel` the bumper of the big one.
static func _nose(kit: Dictionary, l: float, w: float, y0: float, y1: float, x: float, steel: bool, bumper := "", coat := "paint") -> void:
	_skin(kit, coat, l, w, -w, w, [[y0 - 0.10, -0.03], [y0 - 0.06, 0.0], [y1, 0.0], [y1 + 0.030, -0.012], [y1 + 0.050, -0.045], [y1 + 0.058, -0.10], [y1 + 0.030, -0.24]], 20)
	_patch(kit, "trim", l, w, -x, x, y0, y1, 0.020, 10)
	_patch(kit, "col:08090a", l, w, -x + 0.035, x - 0.035, y0 + 0.035, y1 - 0.035, 0.022, 10)
	var bars := 5 if steel else 4
	for i in bars:
		var y := lerpf(y0 + 0.035, y1 - 0.035, (i + 0.5) / bars)
		_patch(kit, "col:4a4d51", l, w, -x + 0.035, x - 0.035, y - 0.011, y + 0.011, 0.034, 8)
	for s: float in [-1.0, 1.0]:
		_patch(kit, "col:4a4d51", l, w, s * x * 0.42 - 0.014, s * x * 0.42 + 0.014, y0 + 0.02, y1 - 0.02, 0.038, 1)
		# The lamp in its black frame: the wide one above, the blinker under it and round the side.
		var a := s * (x + 0.012)
		var b := s * w * 0.9985
		_patch(kit, "trim", l, w, minf(a, b), maxf(a, b), y0 + 0.02, y1 - 0.005, 0.014, 7)
		a = s * (x + 0.035)
		b = s * w * 0.985
		_patch(kit, "head", l, w, minf(a, b), maxf(a, b), y0 + 0.125, y1 - 0.030, 0.026, 6)
		_patch(kit, "amber", l, w, minf(a, b), maxf(a, b), y0 + 0.045, y0 + 0.100, 0.022, 6)
		# Low lamps in the bumper.
		_patch(kit, "col:c9ced2", l, w, s * 0.60 - 0.065, s * 0.60 + 0.065, y0 - 0.215, y0 - 0.145, 0.082, 2)
	var c := _on(l, w, 0.0, (y0 + y1) / 2.0, 0.030)
	Coachwork.lathe(kit, "steel", c, Vector3(0, 0, -1), [[0.066, 0.0], [0.062, 0.016], [0.0, 0.021]], 16)
	# The bumper is bent round the same way, with a dark apron under it.
	_skin(kit, bumper if bumper != "" else ("steel" if steel else "trim"), l, w, -w, w, [[y0 - 0.30, 0.02], [y0 - 0.275, 0.062], [y0 - 0.25, 0.076], [y0 - 0.11, 0.076], [y0 - 0.085, 0.062], [y0 - 0.070, 0.0]], 16)
	_skin(kit, "trim", l, w, -w * 0.86, w * 0.86, [[y0 - 0.40, -0.06], [y0 - 0.29, 0.03]], 12)
	var p := _on(l, w, 0.0, y0 - 0.18, 0.078)
	Vehicles.block(kit, "white", p - Vector3(0.152, 0.076, 0.010), p + Vector3(0.152, 0.076, 0.004))


## Half the outline of the cap, from the rail of the bed to the middle of its roof, and how much of it draws in at the ends.
const CAP := [Vector2(0.955, 1.225), Vector2(0.946, 1.33), Vector2(0.905, 1.82), Vector2(0.893, 1.872), Vector2(0.868, 1.922), Vector2(0.828, 1.962), Vector2(0.768, 1.992), Vector2(0.45, 2.026), Vector2(0.0, 2.038)]
const DRAWN := [0.0, 0.0, 0.35, 0.65, 0.9, 1.0, 1.0, 1.0, 1.0]
const ROUND_ := 0.11                 # the radius of its edges, front and back

static func _cap(kit: Dictionary) -> void:
	var z0 := 1.045
	var z1: float = Vehicles.LENGTH.crew / 2.0 - 0.03
	var d: Array = DOORS.crew[0]
	var inside := Vector3(0, 1.6, 2.0)
	var at := func(s: float, k: int, z: float) -> Vector3:
		var e := maxf(0.0, ROUND_ - minf(z - z0, z1 - z))
		var in_: float = (ROUND_ - sqrt(maxf(0.0, ROUND_ * ROUND_ - e * e))) * DRAWN[k]
		return Vector3(maxf(0.0, CAP[k].x - in_ * 0.7) * s, CAP[k].y - (in_ if k > 2 else 0.0), z)
	var zs := []
	for q: float in [0.0, 0.010, 0.030, 0.060, ROUND_]:
		zs.append(z0 + q)
		zs.append(z1 - q)
	zs.append_array([d[0], d[1]])
	zs.sort()
	for s: float in [-1.0, 1.0]:
		for i in zs.size() - 1:
			for k in CAP.size() - 1:
				if k == 1 and zs[i] > float(d[0]) - 0.001 and zs[i + 1] < float(d[1]) + 0.001:
					continue
				Coachwork.face(kit, "paint", at.call(s, k, zs[i]), at.call(s, k, zs[i + 1]), at.call(s, k + 1, zs[i + 1]), at.call(s, k + 1, zs[i]), inside, 1 if k > 1 else -1)
		for k in CAP.size() - 1:
			var flat := func(z: float, by: float) -> Array:
				var a: Vector3 = at.call(s, k, z)
				var b: Vector3 = at.call(s, k + 1, z)
				return [a + Vector3(0, 0, by), Vector3(0, a.y, z + by), Vector3(0, b.y, z + by), b + Vector3(0, 0, by)]
			for z: float in [z0, z1]:
				var q: Array = flat.call(z, 0.0)
				Coachwork.face(kit, "paint", q[0], q[1], q[2], q[3], inside)
			# What one sees of its inside with a door open.
			var q: Array = flat.call(z0, 0.01)
			Coachwork.face(kit, "white", q[0], q[1], q[2], q[3], Vector3(0, 1.6, z0 - 1.0))
		# A black line where it sits on the bed and where the roof begins.
		for q: Array in [[0.956, 1.215, 1.245, 0.0], [0.908, 1.838, 1.852, 0.07]]:
			Vehicles.block(kit, "trim", Vector3(s * float(q[0]) - 0.006, q[1], z0 + float(q[3])), Vector3(s * float(q[0]) + 0.006, q[2], z1 - float(q[3])))
	# The window in its back, over the tailgate.
	Coachwork.pillow(kit, "trim", Vector3(-0.78, 1.30, z1 - 0.02), Vector3(0.78, 1.84, z1 + 0.010), 0.009, 0.006, 2)
	Vehicles.block(kit, "glass", Vector3(-0.74, 1.34, z1), Vector3(0.74, 1.80, z1 + 0.014))
	Vehicles.block(kit, "steel", Vector3(-0.06, 1.315, z1), Vector3(0.06, 1.34, z1 + 0.035))
	_advisor(kit, "crew")
	Coachwork.lathe(kit, "trim", Vector3(-0.30, 2.028, 1.20), Vector3.UP, [[0.085, 0.0], [0.085, 0.035], [0.07, 0.04]], 14)
	Coachwork.lathe(kit, "amber", Vector3(-0.30, 2.068, 1.20), Vector3.UP, [[0.07, 0.0], [0.066, 0.07], [0.045, 0.11], [0.0, 0.12]], 14)


# ---------------------------------------------------------------- the bucket truck

static func _bucket(kit: Dictionary) -> void:
	var l: float = Vehicles.LENGTH.bucket / 2.0
	var ax := [-l + 1.1, l - 1.7]
	kit[Vehicles.SHIFT] = Vector3(0, 0, -l + 1.5)
	Vehicles.body(kit, shape(false))
	kit.erase(Vehicles.SHIFT)
	_nose(kit, l, 1.005, 0.80, 1.185, 0.63, true)
	Vehicles.block(kit, "glass", Vector3(-0.62, 1.46, -0.805), Vector3(0.62, 1.88, -0.793))
	for s: float in [-1.0, 1.0]:
		Coachwork.truck_mirror(kit, s, 1.0, 1.68, -2.02)
		Coachwork.pillow(kit, "trim", Vector3(s * 0.98 - 0.10, 0.40, -2.14), Vector3(s * 0.98 + 0.10, 0.47, -0.90), 0.03, 0.015, 2)
		Coachwork._flare(kit, s * 1.03, 0.42, ax[0], 0.49)
		Coachwork.pillow(kit, "trim", Vector3(s * 1.004 - 0.02, 1.245, -1.255), Vector3(s * 1.004 + 0.02, 1.28, -1.085), 0.012, 0.008, 2)
	for i in 5:
		Coachwork.pillow(kit, "amber", Vector3(-0.52 + i * 0.26 - 0.045, 2.085, -1.43), Vector3(-0.52 + i * 0.26 + 0.045, 2.125, -1.33), 0.015, 0.01, 2)
	# The frame, the tank and the axle.
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "trim", Vector3(s * 0.42 - 0.05, 0.56, -l + 0.4), Vector3(s * 0.42 + 0.05, 0.80, l - 0.1))
	Vehicles.block(kit, "trim", Vector3(-0.42, 0.46, -l + 0.5), Vector3(0.42, 0.78, -0.4))
	Hardware.tube(kit, "trim", [Vector3(-0.85, 0.42, ax[1]), Vector3(0.85, 0.42, ax[1])], [0.07, 0.07], 8)
	Coachwork.lathe(kit, "trim", Vector3(0, 0.42, ax[1] - 0.17), Vector3(0, 0, 1), [[0.0, 0.0], [0.13, 0.02], [0.17, 0.10], [0.17, 0.24], [0.13, 0.32], [0.0, 0.34]], 12)
	# The service body: a steel deck, and down each side a row of lockers as deep as an arm, open where the doors go.
	var z0 := -0.61
	var z1 := 3.45
	Vehicles.block(kit, "steel", Vector3(-0.68, 0.80, z0), Vector3(0.68, 0.98, l - 0.10))
	for i in 8:
		Vehicles.block(kit, "rim", Vector3(-0.64, 0.98, 0.35 + i * 0.44), Vector3(0.64, 0.986, 0.38 + i * 0.44))
	for s: float in [-1.0, 1.0]:
		var bar := func(x0: float, x1: float, y0: float, y1: float, a: float, b: float) -> void:
			Vehicles.block(kit, "paint", Vector3(minf(s * x0, s * x1), y0, a), Vector3(maxf(s * x0, s * x1), y1, b))
		bar.call(0.66, 1.15, 1.645, 1.74, z0, z1)
		bar.call(0.66, 0.70, 0.62, 1.645, z0, z1)
		bar.call(0.70, 1.15, 0.62, 0.68, z0, 1.535)
		bar.call(0.70, 1.15, 0.62, 0.68, 2.675, z1)
		bar.call(0.70, 1.15, 0.985, 1.055, 1.535, 2.675)
		for q: Array in [[z0, -0.565], [0.445, 0.475], [1.485, 1.535], [2.625, 2.675], [3.405, z1]]:
			bar.call(0.70, 1.15, 0.68, 1.645, q[0], q[1])
		Vehicles.block(kit, "trim", Vector3(s * 1.06 - 0.09, 1.74, z0 + 0.02), Vector3(s * 1.06 + 0.09, 1.748, z1 - 0.02))
		Coachwork._flare(kit, s * 1.15, 0.42, ax[1], 0.51)
		Hardware.tube(kit, "steel", [Vector3(s * 0.74, 1.72, z0 + 0.95), Vector3(s * 0.74, 1.86, z0 + 0.99), Vector3(s * 0.74, 1.86, z1 - 0.10), Vector3(s * 0.74, 1.72, z1 - 0.06)], [0.016, 0.016, 0.016, 0.016], 6)
		Vehicles.block(kit, "trim", Vector3(s * 0.93 - 0.16, 0.24, ax[1] + 0.56), Vector3(s * 0.93 + 0.16, 0.80, ax[1] + 0.575))
		for q: Array in [[0.98, "tail"], [0.80, "amber"], [0.65, "white"]]:
			Coachwork.lathe(kit, q[1], Vector3(s * float(q[0]), 0.57, l + 0.05), Vector3(0, 0, 1), [[0.06, 0.0], [0.055, 0.010], [0.0, 0.014]], 12)
		Coachwork.pillow(kit, "tail", Vector3(s * 1.09 - 0.03, 1.56, z1 - 0.012), Vector3(s * 1.09 + 0.03, 1.66, z1 + 0.014), 0.012, 0.008, 2)
	Coachwork.pillow(kit, "trim", Vector3(-1.1, 0.48, l - 0.30), Vector3(1.1, 0.66, l + 0.05), 0.03, 0.02)
	Vehicles.block(kit, "white", Vector3(-0.152, 0.50, l + 0.048), Vector3(0.152, 0.645, l + 0.058))
	for z: float in ax:
		for s: float in [-1.0, 1.0]:
			Coachwork.truck_wheel(kit, Vector3(s * (0.96 if z > 0.0 else 0.92), 0.42, z), 0.42, 0.24, z > 0.0)
	# The pedestal, with its box of levers, and the turret on it.
	Vehicles.block(kit, "paint", Vector3(-0.36, 0.98, FOOT.z - 0.28), Vector3(0.36, 1.66, FOOT.z + 0.34), 0.05, 0.05, 0.05)
	Vehicles.block(kit, "trim", Vector3(0.10, 1.20, FOOT.z + 0.325), Vector3(0.28, 1.50, FOOT.z + 0.36))
	Coachwork.lathe(kit, "trim", Vector3(0, 1.66, FOOT.z), Vector3.UP, [[0.27, 0.0], [0.27, 0.07], [0.0, 0.07]], 18)
	Coachwork.lathe(kit, "white", Vector3(0, 1.73, FOOT.z), Vector3.UP, [[0.22, 0.0], [0.20, 0.26], [0.0, 0.26]], 18)
	Coachwork.lathe(kit, "trim", Vector3(-0.62, 2.07, -1.10), Vector3.UP, [[0.085, 0.0], [0.085, 0.045], [0.07, 0.05]], 16)
	Coachwork.lathe(kit, "amber", Vector3(-0.62, 2.115, -1.10), Vector3.UP, [[0.07, 0.0], [0.066, 0.08], [0.045, 0.12], [0.0, 0.135]], 16)
	_advisor(kit, "bucket")
	_text(kit, "HL 55", 0.05, out(1.0, 1.023, 1.03, -2.42), Color(0.05, 0.05, 0.055))
	_text(kit, "HL 55", 0.05, out(-1.0, 1.023, 1.03, -2.42), Color(0.05, 0.05, 0.055))


## The legs that steady it, their feet so high off the road.
static func _legs(kit: Dictionary, y: float) -> void:
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "steel", Vector3(s * 0.50 - 0.06, 0.52, 3.52), Vector3(s * 0.50 + 0.06, 1.30, 3.64))
		Vehicles.block(kit, "rim", Vector3(s * 0.50 - 0.045, y + 0.03, 3.535), Vector3(s * 0.50 + 0.045, 0.60, 3.625))
		Coachwork.pillow(kit, "trim", Vector3(s * 0.50 - 0.15, y, 3.44), Vector3(s * 0.50 + 0.15, y + 0.04, 3.72), 0.03, 0.012, 2)


# ---------------------------------------------------------------- doors and what is behind them

static func hinge(kind: String, i: int, s: float) -> Vector3:
	var d: Array = DOORS[kind][i]
	if kind == "crew":
		return Vector3(s * CAP[2].x, d[3], 0)
	match d[4]:
		"front": return Vector3(s * 1.15, 0, d[0])
		"back": return Vector3(s * 1.15, 0, d[1])
	return Vector3(s * 1.15, d[2], 0)


## A door that is open by `t`, from 0 to 1.
static func swing(kind: String, i: int, s: float, t: float) -> Transform3D:
	var b := Basis.IDENTITY
	match DOORS[kind][i][4]:
		"front": b = Basis(Vector3.UP, s * 1.9 * t)
		"back": b = Basis(Vector3.UP, -s * (1.9 if i == 3 else 1.5) * t)       # the second one stays clear of the flap beside it
		"bottom": b = Basis(Vector3.BACK, -s * PI / 2.0 * t)
		"top": b = Basis(Vector3.BACK, s * 1.75 * t)
	return Transform3D(b, hinge(kind, i, s))


## A door by itself, about its hinge.
static func leaf(kind: String, i: int, s: float, lined := true) -> ArrayMesh:
	var key := "fleet/leaf/%s/%d/%s/%s" % [kind, i, s, lined]
	if not Vehicles._meshes.has(key):
		var kit := {}
		_door(kit, kind, i, s, -hinge(kind, i, s), lined)
		Vehicles._meshes[key] = _commit(kit)
	return Vehicles._meshes[key]


static func _door(kit: Dictionary, kind: String, i: int, s: float, by := Vector3.ZERO, lined := true) -> void:
	var d: Array = DOORS[kind][i]
	var own := {}
	var mid: float = (d[0] + d[1]) / 2.0
	if kind == "crew":
		var c := func(o: float, y: float, z: float) -> Vector3:
			var t := inverse_lerp(CAP[1].y, CAP[2].y, y)
			return Vector3(s * (lerpf(CAP[1].x, CAP[2].x, t) + o), y, z)
		for q: Array in [["trim", 0.004, 0.0], ["paint", 0.010, 0.016]]:
			var a := [c.call(q[1], d[2] + q[2], d[0] + q[2]), c.call(q[1], d[2] + q[2], d[1] - q[2]), c.call(q[1], d[3] - q[2], d[1] - q[2]), c.call(q[1], d[3] - q[2], d[0] + q[2])]
			Coachwork.face(own, q[0], a[0], a[1], a[2], a[3], Vector3(0, 1.6, mid))
			Coachwork.face(own, "paint", c.call(-0.012, d[2], d[0]), c.call(-0.012, d[2], d[1]), c.call(-0.012, d[3], d[1]), c.call(-0.012, d[3], d[0]), Vector3(s * 3.0, 1.6, mid))
		var h: Vector3 = c.call(0.014, d[2] + 0.11, mid)
		Vehicles.block(own, "steel", h - Vector3(0.008, 0.045, 0.06), h + Vector3(0.008, 0.045, 0.06))
		Vehicles.block(own, "trim", h - Vector3(0.016, 0.010, 0.045), h + Vector3(0.016, 0.010, 0.045))
	else:
		Coachwork.pillow(own, "paint", Vector3(s * 1.153 - 0.016, d[2], d[0]), Vector3(s * 1.153 + 0.016, d[3], d[1]), 0.011, 0.008, 2)
		var y := 1.30 if i != 2 else 1.50
		Coachwork.pillow(own, "steel", Vector3(s * 1.171 - 0.006, y - 0.07, mid - 0.045), Vector3(s * 1.171 + 0.006, y + 0.07, mid + 0.045), 0.005, 0.004, 2)
		Vehicles.block(own, "trim", Vector3(s * 1.179 - 0.004, y - 0.045, mid - 0.018), Vector3(s * 1.179 + 0.004, y + 0.03, mid + 0.018))
		if lined:
			stripe(own, s, 1.1715, 0.80 if i != 2 else 1.10, float(d[0]) + 0.012, float(d[1]) - 0.012)
	# Moved here, so that it does not matter which of the shapes know of a shift.
	for key: String in own:
		var a: Array = (own[key] as SurfaceTool).commit_to_arrays()
		var st := Vehicles._st(kit, key)
		for k in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			st.set_smooth_group(-1)
			st.set_color(a[Mesh.ARRAY_COLOR][k])
			st.add_vertex(a[Mesh.ARRAY_VERTEX][k] + by)


## Shelves and what the trade keeps on them: bins of small parts, lens modules, cable, tools.
static func _stock(kit: Dictionary, kind: String, s: float) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(kind + str(s))
	const BINS := ["#b3271e", "#1f4f8f", "#d8a21c", "#4a4f55", "#2f6b3c", "#8a6a45"]
	var x0 := 0.71 if kind == "bucket" else 0.42
	var x1 := 1.12 if kind == "bucket" else 0.86
	var row := func(y: float, a: float, b: float, deep: float, tall: float) -> void:
		_brick(kit, "#8d9194", Vector3(minf(s * x0, s * x1), y - 0.012, a), Vector3(maxf(s * x0, s * x1), y, b))
		var z := a + 0.02
		while z < b - 0.12:
			var w := r.randf_range(0.10, 0.19)
			var x := x1 - r.randf_range(0.03, 0.07)
			if z + w < b and r.randf() < 0.86:
				_brick(kit, BINS[r.randi() % BINS.size()], Vector3(minf(s * (x - deep), s * x), y, z), Vector3(maxf(s * (x - deep), s * x), y + tall * r.randf_range(0.55, 1.0), z + w))
			z += w + 0.015
	if kind == "crew":
		_brick(kit, "#d6d6d2", Vector3(minf(s * 0.40, s * 0.42), 1.25, 1.27), Vector3(maxf(s * 0.40, s * 0.42), 1.86, 2.66))
		row.call(1.36, 1.29, 2.64, 0.30, 0.17)
		row.call(1.59, 1.29, 2.64, 0.26, 0.15)
		return
	for i in 4:
		var d: Array = DOORS.bucket[i]
		if i == 2:
			row.call(1.07, d[0], d[1], 0.30, 0.20)
			row.call(1.36, d[0], d[1], 0.26, 0.18)
			continue
		row.call(0.99, d[0], d[1], 0.30, 0.20)
		row.call(1.30, d[0], d[1], 0.28, 0.20)
		var z: float = float(d[0]) + 0.17
		if i == 0:
			# Lens modules, on edge.
			for k in 4:
				Coachwork.lathe(kit, ["tail", "amber", "col:0a5a34", "tail"][k], Vector3(s * 0.98, 0.835, z + k * 0.19), Vector3(s, 0, 0.35), [[0.14, 0.0], [0.11, 0.025], [0.0, 0.035]], 12)
		elif i == 1:
			for k in 2:
				Coachwork.lathe(kit, "trim", Vector3(s * 0.90, 0.69 + k * 0.09, z + 0.12), Vector3.UP, [[0.10, 0.0], [0.17, 0.01], [0.18, 0.045], [0.17, 0.08], [0.10, 0.09]], 12)
			_brick(kit, "#b3271e", Vector3(minf(s * 0.76, s * 1.06), 0.685, z + 0.36), Vector3(maxf(s * 0.76, s * 1.06), 0.90, z + 0.78))
			_brick(kit, "#26272a", Vector3(minf(s * 0.89, s * 0.93), 0.90, z + 0.46), Vector3(maxf(s * 0.89, s * 0.93), 0.93, z + 0.68))
		else:
			_brick(kit, "#d8a21c", Vector3(minf(s * 0.76, s * 1.06), 0.685, z - 0.08), Vector3(maxf(s * 0.76, s * 1.06), 0.93, z + 0.42))


# ---------------------------------------------------------------- cones

static func _cones(kit: Dictionary, kind: String) -> void:
	if kind == "crew":
		_holder(kit, Vehicles.LENGTH.crew / 2.0, 0.985, 0.725, 3)
		return
	_holder(kit, Vehicles.LENGTH.bucket / 2.0, 1.005, 0.80, 3)
	_stack(kit, Vector3(-0.86, 0.66, 3.66), 6)


## Short cones at the curb end of the front bumper, on a tray and in a hoop bolted to it: low enough to leave the grille,
## the lamp and the driver's view free. `l`, `w` and `y0` are those of the nose.
static func _holder(kit: Dictionary, l: float, w: float, y0: float, n: int) -> void:
	var on := _on(l, w, w * 0.815, y0 - 0.18, 0.07)
	var at := Vector3(on.x, y0 - 0.39, on.z - 0.150)
	_stack(kit, at, n, 0.78)
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "steel", Vector3(at.x + s * 0.10 - 0.02, at.y - 0.03, on.z - 0.015), Vector3(at.x + s * 0.10 + 0.02, y0 - 0.12, on.z + 0.03))
	var hoop := []
	for i in 13:
		var a := TAU * i / 12.0
		hoop.append(Vector3(at.x + sin(a) * 0.105, at.y + 0.20, at.z + cos(a) * 0.105))
	Hardware.tube(kit, "steel", hoop, hoop.map(func(_p: Vector3) -> float: return 0.008), 6)
	Vehicles.block(kit, "steel", Vector3(at.x - 0.03, at.y + 0.188, at.z + 0.10), Vector3(at.x + 0.03, at.y + 0.212, on.z + 0.02))


## Cones one over another on a small shelf. `k` is their size: 1 for the tall ones.
static func _stack(kit: Dictionary, at: Vector3, n: int, k := 1.0) -> void:
	Vehicles.block(kit, "trim", at + Vector3(-0.17, -0.03, -0.17) * k, at + Vector3(0.17, 0.0, 0.19) * k)
	for i in n:
		var y := at.y + i * 0.045 * k
		Vehicles.block(kit, "trim", Vector3(at.x - 0.15 * k, y, at.z - 0.15 * k), Vector3(at.x + 0.15 * k, y + 0.018 * k, at.z + 0.15 * k))
		Coachwork.lathe(kit, "stripe", Vector3(at.x, y + 0.018 * k, at.z), Vector3.UP, [[0.115 * k, 0.0], [0.103 * k, 0.05 * k]] if i < n - 1 else [[0.115 * k, 0.0], [0.075 * k, 0.24 * k]], 12)
	var top := at + Vector3(0, ((n - 1) * 0.045 + 0.258) * k, 0)
	Coachwork.lathe(kit, "white", top, Vector3.UP, [[0.075 * k, 0.0], [0.055 * k, 0.12 * k]], 12)
	Coachwork.lathe(kit, "stripe", top + Vector3(0, 0.12 * k, 0), Vector3.UP, [[0.055 * k, 0.0], [0.024 * k, 0.20 * k], [0.0, 0.205 * k]], 12)


# ---------------------------------------------------------------- lamps

## The row of lamps at the back that sends traffic round to the left: its housing here, the light in `lamps`.
const ROW := {"bucket": [1.90, 3.45, 0.70], "crew": [1.895, 2.93, 0.56]}

static func _advisor(kit: Dictionary, kind: String) -> void:
	var q: Array = ROW[kind]
	Coachwork.pillow(kit, "trim", Vector3(-q[2] - 0.06, q[0] - 0.045, float(q[1]) - 0.05), Vector3(q[2] + 0.06, q[0] + 0.045, float(q[1]) + 0.03), 0.012, 0.01, 2)
	for i in 8:
		var x: float = lerpf(-q[2], q[2], i / 7.0)
		Vehicles.block(kit, "amber", Vector3(x - 0.055, q[0] - 0.028, float(q[1]) + 0.02), Vector3(x + 0.055, q[0] + 0.028, float(q[1]) + 0.034))
	if kind == "bucket":
		for s: float in [-1.0, 1.0]:
			Vehicles.block(kit, "steel", Vector3(s * 0.70 - 0.02, 1.72, 3.40), Vector3(s * 0.70 + 0.02, 1.87, 3.44))


## Every lamp that flashes while it works, in one piece whose shader has the time of each in UV.x. See strobe.gdshader.
static func lamps(kind: String) -> ArrayMesh:
	var key := "fleet/lamps/" + kind
	if not Vehicles._meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var put := func(kit: Dictionary, uv: Vector2) -> void:
			for k: String in kit:
				var a: Array = (kit[k] as SurfaceTool).commit_to_arrays()
				for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
					st.set_uv(uv)
					st.add_vertex(v)
		var q: Array = ROW.get(kind, [])
		for i in 8 if not q.is_empty() else 0:
			var one := {}
			var x: float = lerpf(q[2], -q[2], i / 7.0)
			Vehicles.block(one, "x", Vector3(x - 0.048, q[0] - 0.024, float(q[1]) + 0.03), Vector3(x + 0.048, q[0] + 0.024, float(q[1]) + 0.040))
			put.call(one, Vector2(i / 8.0, 1.0))
		if kind == "parking":
			_car_lamps(put)
		var dome := {}
		var at := Vector3(-0.62, 2.112, -1.10) if kind == "bucket" else Vector3(-0.30, 2.065, 1.20)
		Coachwork.lathe(dome, "x", at, Vector3.UP, [[0.076, 0.0], [0.072, 0.085], [0.05, 0.128], [0.0, 0.143]], 12)
		if kind != "parking":
			put.call(dome, Vector2(0.0, 0.0))
		for s: float in [-1.0, 1.0] if kind != "parking" else []:
			var pair := {}
			var nose: float = _on(Vehicles.LENGTH[kind] / 2.0, 1.0, 0.45, 0.0, 0.052).z
			var y := 1.15 if kind == "bucket" else 1.02
			Vehicles.block(pair, "x", Vector3(s * 0.45 - 0.05, y - 0.018, nose), Vector3(s * 0.45 + 0.05, y + 0.018, nose + 0.02))
			var tail := Vector3(s * 0.80, 0.57, 3.866) if kind == "bucket" else Vector3(s * 0.80, 1.80, 2.925)
			Vehicles.block(pair, "x", tail - Vector3(0.045, 0.02, 0.0), tail + Vector3(0.045, 0.02, 0.012))
			put.call(pair, Vector2(0.25 if s < 0.0 else 0.75, 0.0))
		st.generate_normals()
		var m := st.commit()
		m.surface_set_material(0, strobe())
		Vehicles._meshes[key] = m
	return Vehicles._meshes[key]


## The two halves of the bar on the small car, and a pair low in its grille.
static func _car_lamps(put: Callable) -> void:
	for s: float in [-1.0, 1.0]:
		var one := {}
		Coachwork.pillow(one, "x", Vector3(s * 0.25 - 0.192, 1.643, -0.004), Vector3(s * 0.25 + 0.192, 1.708, 0.184), 0.03, 0.02)
		var nose: float = _on(Vehicles.LENGTH.parking / 2.0, 0.83, 0.23, 0.0, 0.052).z
		Vehicles.block(one, "x", Vector3(s * 0.23 - 0.045, 0.692, nose), Vector3(s * 0.23 + 0.045, 0.722, nose + 0.02))
		put.call(one, Vector2(0.0 if s < 0.0 else 0.5, 0.0))


static var _strobe: ShaderMaterial

## What all such lamps are made of.
static func strobe() -> ShaderMaterial:
	if _strobe == null:
		_strobe = ShaderMaterial.new()
		_strobe.shader = load("res://shaders/strobe.gdshader")
	return _strobe


## With "Less flashing" on they glow instead.
static func calm(yes: bool) -> void:
	if strobe().get_shader_parameter("calm") != yes:
		strobe().set_shader_parameter("calm", yes)


# ---------------------------------------------------------------- the boom

## How long its two arms are when the bucket is so far from the foot.
static func arms(d: float) -> Vector2:
	var need := clampf(d * 1.04 + 0.3, SHORT.x + SHORT.y, LONG.x + LONG.y)
	return SHORT.lerp(LONG, (need - SHORT.x - SHORT.y) / (LONG.x + LONG.y - SHORT.x - SHORT.y))


## The knuckle for a bucket held at `hand`: bent upward.
static func knuckle(foot: Vector3, hand: Vector3, side: Vector3) -> Vector3:
	var way := hand - foot
	var long := arms(way.length())
	var d := clampf(way.length(), 1.0, long.x + long.y - 0.01)
	var u := way.normalized()
	var a := (long.x * long.x - long.y * long.y + d * d) / (2.0 * d)
	return foot + u * a + side.cross(u) * sqrt(maxf(0.0, long.x * long.x - a * a))


## Where every piece of it goes. Each arm is three boxes that slide in one another; then the knuckle, and the bucket.
static func pose(foot: Vector3, knee: Vector3, hand: Vector3, side: Vector3, at: Transform3D) -> Array[Transform3D]:
	var l: Array[Transform3D] = []
	for q: Array in [[foot, knee, SHORT.x], [knee, hand, SHORT.y]]:
		var way: Vector3 = q[1] - q[0]
		var y := way.normalized()
		var x := (side - y * side.dot(y)).normalized()
		var more := maxf(0.0, way.length() - float(q[2])) / 2.0
		for i in 3:
			l.append(Transform3D(Basis(x, y, x.cross(y)), q[0] + y * more * i))
	var u := (hand - foot).normalized()
	var x := (side - u * side.dot(u)).normalized()
	l.append(Transform3D(Basis(x, u, x.cross(u)), knee))
	l.append(at)
	return l


const PIECES := 8

static func boom(i: int) -> ArrayMesh:
	var key := "fleet/boom/%d" % i
	if not Vehicles._meshes.has(key):
		var kit := {}
		_piece(kit, i)
		Vehicles._meshes[key] = _commit(kit)
	return Vehicles._meshes[key]


static func _piece(kit: Dictionary, i: int) -> void:
	var box := func(key: String, w: float, h: float, a: float, b: float) -> void: Coachwork.pillow(kit, key, Vector3(-w, a, -h), Vector3(w, b, h), 0.025, 0.01, 2)
	match i:
		0:
			box.call("white", 0.125, 0.145, -0.12, SHORT.x)
			box.call("trim", 0.135, 0.155, SHORT.x - 0.08, SHORT.x + 0.01)
			# The turret's cheeks and the ram that lifts it.
			for s: float in [-1.0, 1.0]:
				Vehicles.block(kit, "white", Vector3(s * 0.155 - 0.02, -0.24, -0.20), Vector3(s * 0.155 + 0.02, 0.34, 0.20))
			Hardware.tube(kit, "trim", [Vector3(0, 0.05, 0.22), Vector3(0, 0.95, 0.22)], [0.05, 0.05], 8)
			Hardware.tube(kit, "rim", [Vector3(0, 0.95, 0.22), Vector3(0, 1.5, 0.17)], [0.028, 0.028], 8)
		1: box.call("white", 0.105, 0.122, 0.06, SHORT.x)
		2: box.call("rim", 0.085, 0.10, 0.10, SHORT.x)
		3:
			box.call("white", 0.105, 0.125, 0.0, SHORT.y)
			box.call("trim", 0.115, 0.135, SHORT.y - 0.08, SHORT.y + 0.01)
		4: box.call("rim", 0.088, 0.105, 0.06, SHORT.y)
		5: box.call("hose_white", 0.070, 0.085, 0.10, SHORT.y)        # fiberglass: it does not carry current to the ground
		6:
			for s: float in [-1.0, 1.0]:
				Coachwork.lathe(kit, "white", Vector3(s * 0.140, 0, 0), Vector3(s, 0, 0), [[0.0, 0.0], [0.24, 0.0], [0.24, 0.022], [0.0, 0.022]], 14)
			Hardware.tube(kit, "trim", [Vector3(-0.19, 0, 0), Vector3(0.19, 0, 0)], [0.09, 0.09], 12)
		7: _basket(kit)


## The bucket: one deep tub, with a lip, the levers at its front edge and a tray for tools outside it.
static func _basket(kit: Dictionary) -> void:
	for w: Array in [[0.0, -0.40, 0.42, 0.014], [0.0, 0.40, 0.42, 0.014], [-0.42, 0.0, 0.014, 0.40], [0.42, 0.0, 0.014, 0.40]]:
		Vehicles.block(kit, "white", Vector3(w[0] - w[2], 0.0, w[1] - w[3]), Vector3(w[0] + w[2], 0.98, w[1] + w[3]))
		Coachwork.pillow(kit, "white", Vector3(w[0] - w[2] - 0.022, 0.945, w[1] - w[3] - 0.022), Vector3(w[0] + w[2] + 0.022, 0.995, w[1] + w[3] + 0.022), 0.02, 0.012, 2)
	Vehicles.block(kit, "trim", Vector3(-0.42, -0.02, -0.40), Vector3(0.42, 0.02, 0.40))
	Vehicles.block(kit, "trim", Vector3(-0.12, 0.30, 0.41), Vector3(0.12, 0.72, 0.60))
	Vehicles.block(kit, "trim", Vector3(0.21, 0.96, -0.40), Vector3(0.39, 1.05, -0.26))
	for x: float in [0.25, 0.30, 0.35]:
		Hardware.tube(kit, "engine_red", [Vector3(x, 1.05, -0.33), Vector3(x, 1.12, -0.33)], [0.008, 0.012], 6)
	Vehicles.block(kit, "steel", Vector3(-0.62, 0.84, -0.26), Vector3(-0.445, 0.97, 0.26))


## The boom on its rest, the bucket over the roof of the cab, and the post that carries it.
static func _rest(kit: Dictionary) -> void:
	var l := pose(FOOT, REST[0], REST[1], Vector3.RIGHT, Transform3D(Basis.IDENTITY, REST[2]))
	for i in PIECES:
		var one := {}
		_piece(one, i)
		for key: String in one:
			var a: Array = (one[key] as SurfaceTool).commit_to_arrays()
			var st := Vehicles._st(kit, key)
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				st.set_smooth_group(-1)
				st.set_color(Color.WHITE)
				st.add_vertex(l[i] * v)
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "steel", Vector3(s * 0.20 - 0.025, 0.95, 2.02), Vector3(s * 0.20 + 0.025, 2.44, 2.07))
	Vehicles.block(kit, "steel", Vector3(-0.225, 2.40, 2.0), Vector3(0.225, 2.445, 2.09))
