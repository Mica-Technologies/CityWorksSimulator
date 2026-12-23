class_name Ceilings
extends RefCounted
## What hangs in and under each room's ceiling. A room's "ceiling" in the map says which kind:
## - "ceiling" (the default): a drop ceiling. Its grid is centred on the room, 2x2 and 2x4 ft
##   troffers and air diffusers take whole tiles, and detectors and heads sit mid-tile.
## - "plaster": smooth, with recessed downlights ("fixture": "downlight"), drum lights
##   ("drum", corridors and guest rooms) or a wraparound lamp ("wrap").
## - "coffered": plaster crossed by beams ("beams": a surface, walnut unless given), a downlight
##   in each coffer.
## - "none": open to the deck above: strip lights on rods, or high bays from 5 m up.

const CELL := 0.6
## A supply diffuser keeps this far from detectors, as the fire alarm code asks (3 ft).
const DIFFUSER_CLEAR := 0.95
const SURFACE := {"ceiling": "ceiling", "plaster": "plaster", "coffered": "plaster"}
## Device kinds that sit in the middle of a ceiling tile.
const MID_TILE := ["smoke", "heat", "co", "sprinkler", "detector", "horn", "strobe", "hornstrobe", "speaker", "speakerstrobe", "bell"]

var builder: MapBuilder
## Drop ceilings: {rect, y, origin} with origin a point where two tees cross.
var grids: Array[Dictionary] = []
## Beams devices keep off: {y, lo, hi, pad}.
var beams: Array[Dictionary] = []
var _taken := {}
static var _meshes := {}


func _init(b: MapBuilder) -> void:
	builder = b


static func surface_for(room: Dictionary) -> String:
	var kind: String = room.get("ceiling", "ceiling")
	return SURFACE.get(kind, kind)


## The fixture a room gets, unless its map says.
static func fixture_for(room: Dictionary, mount: float) -> String:
	if room.has("fixture"):
		return room.fixture
	var n: String = room.get("name", "").to_lower()
	match room.get("ceiling", "ceiling"):
		"none":
			return "highbay" if mount >= 5.0 else "strip"
		"coffered":
			return "downlight"
		"plaster":
			if n.contains("stair") or n.contains("laundry"):
				return "wrap"
			return "drum" if n.contains("corridor") or n.contains("guest") else "downlight"
	var small: float = minf(room.rect[2] - room.rect[0], room.rect[3] - room.rect[1])
	return "2x2" if n.contains("lobby") or n.contains("restroom") or small < 2.5 and not n.contains("corridor") else "2x4"


## Hang a room's lights. `y` is the ceiling, or the deck over a room open to it.
func furnish(room: Dictionary, slab: Node3D, y: float, mount: float) -> void:
	var r: Array = room.rect
	var size := Vector2(r[2] - r[0], r[3] - r[1])
	var spacing: float = room.get("light_spacing", 3.6)
	var n := Vector2i(maxi(1, roundi(size.x / spacing)), maxi(1, roundi(size.y / spacing)))
	var energy: float = room.get("light", 1.0)
	var kind := fixture_for(room, mount)
	var long_x := size.x >= size.y
	var spots: Array[Vector2] = []
	for i in n.x:
		for j in n.y:
			spots.append(Vector2(r[0] + size.x * (i + 0.5) / n.x, r[1] + size.y * (j + 0.5) / n.y))
	var warm := kind in ["downlight", "drum"]
	var ceiling: String = room.get("ceiling", "ceiling")
	if ceiling == "ceiling":
		var span := Vector2i.ONE
		if kind == "2x4":
			span = Vector2i(2, 1) if long_x else Vector2i(1, 2)
		var origin := Vector2(_tee(r[0], r[2], span.x, n.x), _tee(r[1], r[3], span.y, n.y))
		grids.append({"rect": r, "y": y, "origin": origin})
		for m in slab.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).set_instance_shader_parameter("grid_origin", origin)
		for i in spots.size():
			spots[i] = Vector2(_snap(spots[i].x, (r[0] + r[2]) / 2.0, origin.x, span.x), _snap(spots[i].y, (r[1] + r[3]) / 2.0, origin.y, span.y))
	if energy > 0.0:
		for p in spots:
			_lamp(Vector3(p.x, y - (0.55 if ceiling != "none" else 0.75), p.y), spacing, mount if ceiling == "none" else 0.0, energy, warm)
	var fixtures := spots
	if ceiling == "coffered":
		fixtures = _coffers(room, y)
	elif kind == "downlight":
		# Small cans go in closer together than the light they add up to.
		var k := Vector2i(maxi(1, roundi(size.x / 2.0)), maxi(1, roundi(size.y / 2.0)))
		fixtures = []
		for i in k.x:
			for j in k.y:
				fixtures.append(Vector2(r[0] + size.x * (i + 0.5) / k.x, r[1] + size.y * (j + 0.5) / k.y))
	if energy > 0.0:
		for p in fixtures:
			var half := _hang(kind, p, y, long_x)
			builder.light_panels.append({"y": y if ceiling != "none" else y - 0.4, "lo": p - half, "hi": p + half})
	if ceiling == "ceiling":
		_diffusers(room, y, spots, n)


## Where a tee line runs along one axis so `n` fixtures of `span` tiles sit evenly about the middle.
static func _tee(lo: float, hi: float, span: int, n: int) -> float:
	var c := (lo + hi) / 2.0
	if n % 2 == 1:
		return c if span == 2 else c + CELL / 2.0
	var w := (hi - lo) / 2.0
	return c if fmod(w, CELL) >= fmod(w + CELL / 2.0, CELL) else c + CELL / 2.0


static func _snap(at: float, c: float, tee: float, span: int) -> float:
	var phase := fposmod(tee + (0.0 if span == 2 else CELL / 2.0) - c + 0.001, CELL) - 0.001
	var d := absf(at - c)
	return c + signf(at - c) * (phase + CELL * roundf((d - phase) / CELL)) if d > 0.001 else c


func _lamp(p: Vector3, spacing: float, mount: float, energy: float, warm: bool) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.omni_range = maxf(maxf(spacing * 1.6, 4.5), mount + 3.0)
	l.omni_attenuation = 0.9
	l.light_energy = 0.46 * energy * maxf(1.0, mount / 3.0)   # high-bay lamps throw further
	l.light_color = Color(1.0, 0.92, 0.81) if warm else Color(1.0, 0.97, 0.92)
	l.light_specular = 0.3
	l.light_volumetric_fog_energy = 0.0
	l.add_to_group("room_lights")
	builder.root.add_child(l)


## Puts one fixture up; returns half its footprint.
func _hang(kind: String, p: Vector2, y: float, long_x: bool) -> Vector2:
	var turned := kind in ["2x4", "wrap", "strip"] and not long_x
	_show(kind, Vector3(p.x, y, p.y), PI / 2.0 if turned else 0.0)
	var half: Vector2 = {"2x4": Vector2(0.59, 0.29), "2x2": Vector2(0.29, 0.29), "downlight": Vector2(0.09, 0.09),
		"drum": Vector2(0.19, 0.19), "wrap": Vector2(0.61, 0.11), "strip": Vector2(0.61, 0.08), "highbay": Vector2(0.21, 0.21)}[kind]
	return Vector2(half.y, half.x) if turned else half


func _show(kind: String, at: Vector3, yaw := 0.0) -> MeshInstance3D:
	if not _meshes.has(kind):
		var k := Props.Parts.new()
		Callable(Ceilings, "_mesh_" + kind).call(k)
		_meshes[kind] = k.mesh(builder)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[kind]
	mi.position = at
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("light_fixtures" if kind != "diffuser" else "diffusers")
	builder.root.add_child(mi)
	return mi


## A lamp on a wall, for stairwells: "wall_lights": [[x, height, z, face]] on a room.
func wall_lights(room: Dictionary, floor_y: float) -> void:
	for w in room.get("wall_lights", []):
		var out: Vector3 = MapBuilder.FACES[w[3]]
		var mi := _show("wrap", Vector3(w[0], floor_y + w[1], w[2]))
		mi.basis = Basis(Vector3.UP.cross(-out), -out, Vector3.UP)
		_lamp(mi.position + out * 0.5, 3.6, 0.0, room.get("light", 1.0), false)


# ---------------------------------------------------------------- coffers and diffusers

func _coffers(room: Dictionary, y: float) -> Array[Vector2]:
	var r: Array = room.rect
	var size := Vector2(r[2] - r[0], r[3] - r[1])
	var n := Vector2i(maxi(1, roundi(size.x / 2.3)), maxi(1, roundi(size.y / 2.3)))
	var finish: String = room.get("beams", "walnut")
	for i in n.x + 1:
		var edge := i == 0 or i == n.x
		_beam(Vector2(r[0] + size.x * i / n.x, (r[1] + r[3]) / 2.0), size.y, y, false, finish, edge)
	for j in n.y + 1:
		var edge := j == 0 or j == n.y
		_beam(Vector2((r[0] + r[2]) / 2.0, r[1] + size.y * j / n.y), size.x, y, true, finish, edge)
	var out: Array[Vector2] = []
	for i in n.x:
		for j in n.y:
			out.append(Vector2(r[0] + size.x * (i + 0.5) / n.x, r[1] + size.y * (j + 0.5) / n.y))
	return out


## A beam under the ceiling with a stepped moulding each side; along the walls it is the cornice.
func _beam(p: Vector2, length: float, y: float, along_x: bool, finish: String, edge: bool) -> void:
	var wide := 0.44 if edge else 0.18
	var deep := 0.150 if along_x else 0.153   # crossing beams never share a face
	var k := Props.Parts.new()
	var h := length / 2.0
	k.box(finish, Vector3(-h, -deep, -wide / 2.0), Vector3(h, 0.0, wide / 2.0), 0.006)
	k.box(finish, Vector3(-h, -deep * 0.62, -wide / 2.0 - 0.022), Vector3(h, 0.0, wide / 2.0 + 0.022), 0.008)
	k.box(finish, Vector3(-h, -deep * 0.28, -wide / 2.0 - 0.050), Vector3(h, 0.0, wide / 2.0 + 0.050), 0.010)
	var mi := MeshInstance3D.new()
	mi.mesh = k.mesh(builder)
	mi.position = Vector3(p.x, y, p.y)
	mi.rotation.y = 0.0 if along_x else PI / 2.0
	mi.add_to_group("ceiling_beams")
	builder.root.add_child(mi)
	var half := Vector2(h, wide / 2.0 + 0.05) if along_x else Vector2(wide / 2.0 + 0.05, h)
	beams.append({"y": y, "lo": p - half, "hi": p + half, "pad": 0.1})


## Supply air diffusers in tiles between the lights, clear of every detector.
func _diffusers(room: Dictionary, y: float, lights: Array[Vector2], n: Vector2i) -> void:
	var r: Array = room.rect
	var g: Dictionary = grids[-1]
	var wanted: Array[Vector2] = []
	if n.x * n.y == 1:
		wanted.append(lights[0] + (Vector2(1.2, 0.0) if r[2] - r[0] > r[3] - r[1] else Vector2(0.0, 1.2)))
	else:
		for i in lights.size():
			for k in range(i + 1, lights.size()):
				var a := lights[i]
				var b := lights[k]
				# Every other gap along the rows, or along the column where there is one row.
				if (is_equal_approx(a.y, b.y) if n.x > 1 else is_equal_approx(a.x, b.x)) and a.distance_to(b) < 6.5 \
						and (i / n.y + i % n.y) % 2 == 0 and k - i == (n.y if n.x > 1 else 1):
					wanted.append((a + b) / 2.0)
	for w in wanted:
		var c := cell_centre(g, w)
		if c.x < r[0] + 0.45 or c.x > r[2] - 0.45 or c.y < r[1] + 0.45 or c.y > r[3] - 0.45 or _under_light(c, y, 0.25):
			continue
		var clear := true
		for d in builder.map.get("devices", []):
			if absf(float(d.at[1]) - y) < 0.7 and Vector2(d.at[0], d.at[2]).distance_to(c) < DIFFUSER_CLEAR + 0.3:
				clear = false
				break
		if clear:
			_show("diffuser", Vector3(c.x, y, c.y))
			_taken[_key(c, y)] = true


# ---------------------------------------------------------------- where devices go

static func cell_centre(g: Dictionary, p: Vector2) -> Vector2:
	var t: Vector2 = (p - g.origin) / CELL
	return g.origin + (t.floor() + Vector2(0.5, 0.5)) * CELL


static func _key(c: Vector2, y: float) -> String:
	return "%.1f %.1f %.1f" % [c.x, c.y, y]


func _under_light(p: Vector2, y: float, pad: float) -> bool:
	for lp in builder.light_panels:
		if absf(lp.y - y) < 0.5 and p.x > lp.lo.x - pad and p.x < lp.hi.x + pad and p.y > lp.lo.y - pad and p.y < lp.hi.y + pad:
			return true
	return false


## The middle of the nearest free tile, for a device going up at `at`.
func mid_tile(kind: String, at: Vector3) -> Vector3:
	if not kind in MID_TILE:
		return at
	var here := Vector2(at.x, at.z)
	for g in grids:
		var r: Array = g.rect
		if absf(g.y - at.y) > 0.3 or at.x < r[0] or at.x > r[2] or at.z < r[1] or at.z > r[3]:
			continue
		var best := Vector2.INF
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				var c := cell_centre(g, here + Vector2(dx, dz) * CELL)
				if c.x < r[0] + 0.2 or c.x > r[2] - 0.2 or c.y < r[1] + 0.2 or c.y > r[3] - 0.2:
					continue
				if _taken.has(_key(c, g.y)) or _under_light(c, g.y, 0.0):
					continue
				if c.distance_to(here) < best.distance_to(here):
					best = c
		if best != Vector2.INF:
			_taken[_key(best, g.y)] = true
			return Vector3(best.x, at.y, best.y)
	return at


# ---------------------------------------------------------------- the fixtures, hung from y 0

## A flat panel lying in the grid: a slim white frame round an even lens, level with the tiles.
static func _panel(k: Props.Parts, hx: float, hz: float) -> void:
	const RIM := 0.016
	k.quad("lens", Vector3(-hx + RIM, -0.002, -hz + RIM), Vector3(hx - RIM, -0.002, -hz + RIM), Vector3(hx - RIM, -0.002, hz - RIM), Vector3(-hx + RIM, -0.002, hz - RIM), Vector3.DOWN)
	for s in [-1.0, 1.0]:
		k.quad("trim", Vector3(-hx, -0.001, s * hz), Vector3(hx, -0.001, s * hz), Vector3(hx - RIM, -0.005, s * (hz - RIM)), Vector3(-hx + RIM, -0.005, s * (hz - RIM)), Vector3(0, -1, s * 0.3).normalized())
		k.quad("trim", Vector3(s * hx, -0.001, -hz), Vector3(s * hx, -0.001, hz), Vector3(s * (hx - RIM), -0.005, hz - RIM), Vector3(s * (hx - RIM), -0.005, -hz + RIM), Vector3(s * 0.3, -1, 0).normalized())


static func _mesh_2x4(k: Props.Parts) -> void:
	_panel(k, CELL - 0.012, CELL / 2.0 - 0.012)


static func _mesh_2x2(k: Props.Parts) -> void:
	_panel(k, CELL / 2.0 - 0.012, CELL / 2.0 - 0.012)


## A four-way diffuser: square louvres one inside the other, dark between.
static func _mesh_diffuser(k: Props.Parts) -> void:
	var h := CELL / 2.0 - 0.012
	k.quad("iron", Vector3(-h, -0.001, -h), Vector3(h, -0.001, -h), Vector3(h, -0.001, h), Vector3(-h, -0.001, h), Vector3.DOWN)
	var rings := [[h, h - 0.045, -0.002, -0.006]]
	for i in 4:
		var o := h - 0.06 - i * 0.055
		rings.append([o, o - 0.036, -0.018, -0.003])
	for g in rings:
		for q in 4:
			var keep := k.at
			k.at = Transform3D(Basis(Vector3.UP, q * PI / 2.0), Vector3.ZERO)
			k.quad("trim", Vector3(-g[0], g[2], -g[0]), Vector3(g[0], g[2], -g[0]), Vector3(g[1], g[3], -g[1]), Vector3(-g[1], g[3], -g[1]), Vector3(0, -1, 0.35).normalized())
			k.at = keep
	k.quad("trim", Vector3(-0.03, -0.012, -0.03), Vector3(0.03, -0.012, -0.03), Vector3(0.03, -0.012, 0.03), Vector3(-0.03, -0.012, 0.03), Vector3.DOWN)


static func _mesh_downlight(k: Props.Parts) -> void:
	k.turn("lens_warm", Vector3.ZERO, [[0.0, -0.002], [0.056, -0.002]], 24)
	k.turn("trim", Vector3.ZERO, [[0.056, -0.002], [0.064, -0.008], [0.080, -0.008], [0.086, 0.0]], 24)


## A frosted glass drum in a brushed band.
static func _mesh_drum(k: Props.Parts) -> void:
	k.turn("lens_warm", Vector3.ZERO, [[0.0, -0.098], [0.150, -0.094], [0.172, -0.078], [0.172, -0.030]], 32)
	k.turn("steel", Vector3.ZERO, [[0.168, -0.034], [0.186, -0.034], [0.186, 0.0]], 32)
	k.ball("steel", Vector3(0, -0.100, 0), 0.010)


static func _mesh_wrap(k: Props.Parts) -> void:
	k.box("lens", Vector3(-0.585, -0.075, -0.095), Vector3(0.585, -0.012, 0.095), 0.022)
	k.box("trim", Vector3(-0.60, -0.014, -0.105), Vector3(0.60, 0.0, 0.105), 0.003)
	for s in [-1.0, 1.0]:
		k.box("trim", Vector3(s * 0.592 - 0.014, -0.080, -0.103), Vector3(s * 0.592 + 0.014, 0.0, 0.103), 0.006)


## A strip light on two rods, half a metre under the deck.
static func _mesh_strip(k: Props.Parts) -> void:
	k.box("trim", Vector3(-0.60, -0.50, -0.045), Vector3(0.60, -0.44, 0.045), 0.005)
	for s in [-1.0, 1.0]:
		k.quad("trim", Vector3(-0.60, -0.475, s * 0.04), Vector3(0.60, -0.475, s * 0.04), Vector3(0.60, -0.515, s * 0.085), Vector3(-0.60, -0.515, s * 0.085), Vector3(0, 0.75, s * 0.65))
		k.quad("trim", Vector3(-0.60, -0.476, s * 0.04), Vector3(0.60, -0.476, s * 0.04), Vector3(0.60, -0.516, s * 0.085), Vector3(-0.60, -0.516, s * 0.085), Vector3(0, -0.75, s * -0.65))
		k.rod("steel", Vector3(s * 0.45, -0.44, 0), Vector3(s * 0.45, 0.0, 0), 0.004, 6)
	k.box("lens", Vector3(-0.59, -0.530, -0.032), Vector3(0.59, -0.498, 0.032), 0.012)


## A round LED high bay on its hook, half a metre under the roof.
static func _mesh_highbay(k: Props.Parts) -> void:
	k.turn("lens", Vector3(0, -0.56, 0), [[0.0, 0.0], [0.165, 0.0]], 32)
	k.turn("iron", Vector3(0, -0.56, 0), [[0.165, 0.0], [0.172, -0.012], [0.200, -0.012], [0.205, 0.02], [0.195, 0.05], [0.10, 0.065], [0.0, 0.065]], 32)
	k.cyl("iron", Vector3(0, -0.50, 0), 0.085, 0.09, 20)
	for i in 12:
		k.at = Transform3D(Basis(Vector3.UP, TAU * i / 12.0), Vector3(0, -0.50, 0))
		k.box("iron", Vector3(0.08, 0.0, -0.003), Vector3(0.165, 0.055, 0.003), 0.0)
	k.at = Transform3D.IDENTITY
	k.rod("steel", Vector3(0, -0.41, 0), Vector3(0, 0, 0), 0.006, 6)
