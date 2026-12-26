class_name Remodel
## The devices, as real-size models made in code. Every one keeps the same frame: metres, centred on x and y, the side that meets the
## surface at z = 0 and the device facing -Z (seen from the front, +x is on the viewer's left).
## Ceiling-hung and pipe-standing models (sprinklers) are built so that Catalogue's mount turn
## brings them out of the ceiling or up off the pipe.

## Distances in Device's strobe code were set for a larger model: these are about a third of that.
const K := 0.35

const RED := Color(0.72, 0.06, 0.07)
const WHITE := Color(0.92, 0.91, 0.87)
const EXIT_SIGN_SHADER := preload("res://shaders/life/exit_sign.gdshader")
const EXIT_SIGN_CLEAR_SHADER := preload("res://shaders/life/exit_sign_clear.gdshader")

## Device id -> [builder, options]. `size` is the real size it is drawn to (width, height, depth,
## metres; 0 skips that dimension), checked by the self-test.
const BUILDERS := {
	"panel_vx": ["_panel", {"size": Vector3(0.42, 0.56, 0.0)}, true],
	"remote_annunciator": ["_annunciator", {"size": Vector3(0.20, 0.15, 0.0)}, true],
	"beacon_red": ["_beacon", {"size": Vector3(0.11, 0.11, 0.08)}, true],
	"water_motor_gong": ["_gong", {"size": Vector3(0.254, 0.254, 0.09)}, true],
	"sprinkler_alarm_valve": ["_riser", {"top": 3.6, "size": Vector3(0.0, 3.6, 0.0)}, true],
	"osy_gate_valve": ["_gate", {"across": -0.8, "size": Vector3(0.0, 1.016, 0.0)}, true],
	"fdc_brass": ["_fdc", {"size": Vector3(0.38, 0.25, 0.0)}, true],
	"fdc_sign": ["_sign", {"lines": [["FDC", 0.085], ["FIRE DEPARTMENT", 0.018], ["CONNECTION", 0.018]], "size": Vector3(0.30, 0.25, 0.0)}, true],
	"riser_sign": ["_sign", {"lines": [["SPRINKLER", 0.034], ["RISER ROOM", 0.034], ["CONTROL VALVE INSIDE", 0.014]], "size": Vector3(0.36, 0.20, 0.0)}, true],
	"fire_extinguisher_abc": ["_extinguisher", {"kind": "abc", "size": Vector3.ZERO}, true],
	"fire_extinguisher_co2": ["_extinguisher", {"kind": "co2", "size": Vector3.ZERO}, true],
	"fire_extinguisher_water": ["_extinguisher", {"kind": "water", "size": Vector3.ZERO}, true],
	"fire_extinguisher_k": ["_extinguisher", {"kind": "k", "size": Vector3.ZERO}, true],
	"extinguisher_cabinet_steel": ["_cabinet", {"size": Vector3(0.324, 0.684, 0.0)}, true],
	"fire_hose_cabinet": ["_cabinet", {"hose": true, "size": Vector3(0.744, 0.784, 0.0)}, true],
	"c49_horn_red": ["_c49", {"red": true, "horn": true, "size": Vector3(0.152, 0.108, 0.0)}],
	"c49_outdoor_red": ["_c49", {"red": true, "out": 0.045, "size": Vector3(0.0, 0.0, 0.0)}],
	"smoke_trivant": ["_trivant", {"size": Vector3(0.135, 0.135, 0.051)}],
	"heat_ts56": ["_heat", {"size": Vector3(0.116, 0.116, 0.043)}],
	"c49_hornstrobe_red": ["_c49", {"red": true, "size": Vector3(0.152, 0.108, 0.0)}],
	"c49_hornstrobe_white": ["_c49", {"red": false, "size": Vector3(0.152, 0.108, 0.0)}],
	"c49_speakerstrobe_red": ["_c49", {"red": true, "size": Vector3(0.152, 0.108, 0.0)}],
	"c49_speakerstrobe_white": ["_c49", {"red": false, "size": Vector3(0.152, 0.108, 0.0)}],
	"c49v_hornstrobe_red": ["_c49", {"red": true, "vertical": true, "size": Vector3(0.108, 0.152, 0.0)}],
	"c49v_hornstrobe_white": ["_c49", {"red": false, "vertical": true, "size": Vector3(0.108, 0.152, 0.0)}],
	"c49v_speakerstrobe_red": ["_c49", {"red": true, "vertical": true, "size": Vector3(0.108, 0.152, 0.0)}],
	"c49v_speakerstrobe_white": ["_c49", {"red": false, "vertical": true, "size": Vector3(0.108, 0.152, 0.0)}],
	"pull_crossbar": ["_pull", {"handle": "tbar", "size": Vector3(0.103, 0.135, 0.0)}],
	"pull_wedgeline": ["_pull", {"handle": "chevron", "size": Vector3(0.103, 0.135, 0.0)}],
	"sprinkler_pendant_white": ["_sprinkler", {"finish": "white", "size": Vector3(0.075, 0.0, 0.075)}],
	"sprinkler_pendant_chrome": ["_sprinkler", {"finish": "chrome", "size": Vector3(0.075, 0.0, 0.075)}],
	"sprinkler_pendant_black": ["_sprinkler", {"finish": "black", "size": Vector3(0.075, 0.0, 0.075)}],
	"sprinkler_upright_white": ["_sprinkler", {"finish": "white", "upright": true, "size": Vector3(0.028, 0.0, 0.028)}],
	"sprinkler_upright_chrome": ["_sprinkler", {"finish": "chrome", "upright": true, "size": Vector3(0.028, 0.0, 0.028)}],
	"sprinkler_upright_black": ["_sprinkler", {"finish": "black", "upright": true, "size": Vector3(0.028, 0.0, 0.028)}],
	"emergency_light_twin_head_white": ["_twin_head", {"color": Color(0.92, 0.91, 0.88), "size": Vector3(0.247, 0.0, 0.0)}],
	"emergency_light_twin_head_gray": ["_twin_head", {"color": Color(0.5, 0.5, 0.5), "size": Vector3(0.247, 0.0, 0.0)}],
	"emergency_light_twin_head_black": ["_twin_head", {"color": Color(0.08, 0.08, 0.08), "size": Vector3(0.247, 0.0, 0.0)}],
	"emergency_light_led": ["_side_head", {"color": WHITE, "size": Vector3(0.439, 0.110, 0.0)}],
	"emergency_remote_head": ["_remote_head", {"size": Vector3(0.09, 0.09, 0.0)}],
	"exit_edge_green": ["_edge_lit", {"arrows": "", "color": EXIT_GREEN_LIT, "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_box_red": ["_exit_box", {"style": "flat", "size": Vector3(0.35, 0.215, 0.045)}],
	"exit_box_green": ["_exit_box", {"style": "flat", "color": EXIT_GREEN_LIT, "size": Vector3(0.35, 0.215, 0.045)}],
	"exit_combo_red": ["_exit_box", {"style": "flat", "heads": "sides", "size": Vector3(0.549, 0.215, 0.0)}],
	"exit_combo_green": ["_exit_box", {"style": "flat", "heads": "sides", "color": EXIT_GREEN_LIT, "size": Vector3(0.549, 0.215, 0.0)}],
	"exit_flag_red": ["_exit_flag", {"size": Vector3(0.10, 0.26, 0.0)}],
	"exit_flag_green": ["_exit_flag", {"color": EXIT_GREEN_LIT, "size": Vector3(0.10, 0.26, 0.0)}],
	"elight": ["_side_head", {"color": WHITE, "size": Vector3(0.439, 0.110, 0.0)}],
	"elightblack": ["_side_head", {"color": Color(0.07, 0.07, 0.07), "size": Vector3(0.439, 0.110, 0.0)}],
	"exit_edge": ["_edge_lit", {"arrows": "", "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_edge_left": ["_edge_lit", {"arrows": "left", "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_edge_right": ["_edge_lit", {"arrows": "right", "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_edge_dual": ["_edge_lit", {"arrows": "both", "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_edge_single": ["_edge_lit", {"arrows": "", "white": true, "size": Vector3(0.36, 0.28, 0.07)}],
	"exit_edge_access": ["_edge_lit", {"arrows": "", "isa": true, "size": Vector3(0.56, 0.28, 0.07)}],
	"exit_edge_access_left": ["_edge_lit", {"arrows": "left", "isa": true, "size": Vector3(0.56, 0.28, 0.07)}],
	"exit_edge_access_right": ["_edge_lit", {"arrows": "right", "isa": true, "size": Vector3(0.56, 0.28, 0.07)}],
	"exit_edge_access_dual": ["_edge_lit", {"arrows": "both", "isa": true, "size": Vector3(0.56, 0.28, 0.07)}],
	"exit_edge_access_single": ["_edge_lit", {"arrows": "", "isa": true, "white": true, "size": Vector3(0.56, 0.28, 0.07)}],
	"greenmanexitsigndownarrow": ["_running_man", {"angle": -90.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"greenmanexitsigndownarrowsinglesided": ["_running_man", {"angle": -90.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"greenmanexitsignleftarrow": ["_running_man", {"angle": 180.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"greenmanexitsignrightarrow": ["_running_man", {"angle": 0.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"greenmanexitsignupleftarrow": ["_running_man", {"angle": 135.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"greenmanexitsignuprightarrow": ["_running_man", {"angle": 45.0, "size": Vector3(0.36, 0.235, 0.07)}],
	"exit_sign_traditional_flat": ["_exit_box", {"style": "flat", "heads": "sides", "size": Vector3(0.549, 0.215, 0.0)}],
	"exit_sign_traditional_rounded": ["_exit_box", {"style": "rounded", "heads": "sides", "size": Vector3(0.549, 0.215, 0.0)}],
	"exit_sign_combo_compact": ["_exit_box", {"style": "flat", "heads": "top", "size": Vector3(0.35, 0.0, 0.0)}],
	"exit_sign_diecast": ["_exit_box", {"style": "diecast", "size": Vector3(0.35, 0.215, 0.045)}],
	"exit_sign_vandal_resistant": ["_exit_box", {"style": "vandal", "size": Vector3(0.4, 0.265, 0.066)}],
	"exit_sign_explosion_proof": ["_exit_box", {"style": "explosion", "size": Vector3(0.41, 0.0, 0.1)}],
	"exit_sign_photoluminescent": ["_exit_box", {"style": "photoluminescent", "size": Vector3(0.35, 0.215, 0.008)}],
}

## Where each remodelled device's status LED sits (model space), for Device to blink.
const LEDS := {
	"smoke_trivant": Vector3(0.0, -0.0526, -0.0335),
}

## Looks a device can take besides its normal one, by kind: a pulled station, a fused head.
## (Emergency lights use Catalogue's "powered=false" variant, lit heads.)
const STATES := ["pull", "sprinkler"]


static func has(id: String) -> bool:
	return BUILDERS.has(id)


static func build(id: String, variant := "") -> ArrayMesh:
	if not BUILDERS.has(id):
		return null
	var b: Array = BUILDERS[id]
	return Callable(Gear if b.size() > 2 else Remodel, b[0]).call(variant, b[1])


static func size(id: String) -> Vector3:
	return BUILDERS[id][1].size


## What a unit shows, from a variant such as "unit=Ld|10|left": each head (L lit, D dark, and small letters
## for one knocked out of aim), each side of a sign, and its arrow.
static func _unit(variant: String, o: Dictionary) -> Dictionary:
	var u := {"heads": "LL" if variant == "powered=false" else "DD", "faces": "11", "arrow": o.get("arrows", "")}
	if variant.begins_with("unit="):
		var q := variant.trim_prefix("unit=").split("|")
		u.heads = q[0] if q[0] != "" else "DD"
		u.faces = q[1] if q[1] != "" else "11"
		u.arrow = q[2]
	return u


## Where head `i` of a unit is and the way it looks (its -Z). A head knocked round looks at the ceiling.
static func head_at(id: String, i: int, astray: bool) -> Transform3D:
	var s := -1.0 if i == 0 else 1.0
	var b := Basis(Vector3.UP, -0.44 * s) * Basis(Vector3.RIGHT, 0.75 if astray else -0.6)
	if id.begins_with("emergency_light_twin"):
		return Transform3D(b, Vector3(0.075 * s, 0.065, -0.040))
	if id == "emergency_remote_head":
		return Transform3D(Basis(Vector3.RIGHT, 0.75 if astray else -0.7), Vector3(0, 0, -0.050))
	b = Basis(Vector3.UP, -0.3 * s) * Basis(Vector3.RIGHT, 0.8 if astray else -0.55)
	return Transform3D(b, Vector3((0.1755 if id == "emergency_light_led" or id.begins_with("elight") else 0.2305) * s, 0.0, -0.030))


## An exit sign with emergency lamp heads built in.
static func has_lamp_heads(id: String) -> bool:
	return BUILDERS.has(id) and BUILDERS[id][1].has("heads")


static func led(id: String) -> Variant:
	return LEDS.get(id)


## The strobe lens box in model space, [lo, hi]; null for what has none.
static func lens(id: String) -> Variant:
	if id == "beacon_red":
		return [Vector3(-0.026, -0.026, -0.068), Vector3(0.026, 0.026, -0.034)]
	if not BUILDERS.has(id) or BUILDERS[id][0] != "_c49":
		return null
	var out := Vector3(0, 0, BUILDERS[id][1].get("out", 0.0))
	if BUILDERS[id][1].get("vertical", false):
		return [Vector3(-0.040, 0.040, -0.054), Vector3(0.040, 0.066, -0.038)]
	return [Vector3(-0.067, -0.040, -0.054) - out, Vector3(-0.041, 0.040, -0.038) - out]


# ---------------------------------------------------------------- materials

static func _plastic(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


# ---------------------------------------------------------------- shapes

## A band of a lathe around the Z axis between (r0, z0) and (r1, z1), as one surface.
static func _band(st: SurfaceTool, r0: float, z0: float, r1: float, z1: float, segs: int,
		a0 := 0.0, a1 := TAU) -> void:
	var dr := r1 - r0
	var dz := z1 - z0
	for i in segs:
		var t0 := a0 + (a1 - a0) * i / segs
		var t1 := a0 + (a1 - a0) * (i + 1) / segs
		var p := [Vector3(cos(t0) * r0, sin(t0) * r0, z0), Vector3(cos(t1) * r0, sin(t1) * r0, z0),
			Vector3(cos(t1) * r1, sin(t1) * r1, z1), Vector3(cos(t0) * r1, sin(t0) * r1, z1)]
		# The profile's outward normal, turned to each edge's angle.
		var n0 := Vector3(cos(t0) * dz, sin(t0) * dz, -dr).normalized() * signf(dz if dz != 0.0 else -1.0)
		var n1 := Vector3(cos(t1) * dz, sin(t1) * dz, -dr).normalized() * signf(dz if dz != 0.0 else -1.0)
		if absf(dz) < 1e-6:
			n0 = Vector3(0, 0, -1)
			n1 = n0
		_tri(st, p[0], p[1], p[2], n0, n1, n1)
		_tri(st, p[0], p[2], p[3], n0, n1, n0)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	st.set_normal(na)
	st.add_vertex(a)
	st.set_normal(nb)
	st.add_vertex(b)
	st.set_normal(nc)
	st.add_vertex(c)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_tri(st, a, b, c, n, n, n)
	_tri(st, a, c, d, n, n, n)


## A flat disk facing -Z at depth z.
static func _disk(st: SurfaceTool, r: float, z: float, segs: int) -> void:
	_band(st, 0.0, z, r, z, segs)


## An axis-aligned box (all six faces).
static func _box(st: SurfaceTool, lo: Vector3, hi: Vector3) -> void:
	var c := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(lo.x, hi.y, lo.z),
		Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
	_quad(st, c[0], c[1], c[2], c[3], Vector3(0, 0, -1))
	_quad(st, c[5], c[4], c[7], c[6], Vector3(0, 0, 1))
	_quad(st, c[4], c[0], c[3], c[7], Vector3(-1, 0, 0))
	_quad(st, c[1], c[5], c[6], c[2], Vector3(1, 0, 0))
	_quad(st, c[3], c[2], c[6], c[7], Vector3(0, 1, 0))
	_quad(st, c[4], c[5], c[1], c[0], Vector3(0, -1, 0))


static func _commit(st: SurfaceTool, m: Material, mesh: ArrayMesh) -> void:
	st.set_material(m)
	st.commit(mesh)


# ---------------------------------------------------------------- devices

## Tessmark Triveldt: a photoelectric smoke detector, 135 mm across and 51 mm deep.
## A wide thin base flange, a drum about two thirds as wide with smoke vents all round its
## side, a flat centre disk, and a small LED window on the rim (green blink in standby).
static func _trivant(_variant: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var ivory := _plastic(Color(0.9, 0.89, 0.84))
	var shade := _plastic(Color(0.87, 0.86, 0.81), 0.9)
	var vent := _plastic(Color(0.16, 0.16, 0.16), 0.9)
	const SEG := 64
	var r_base := 0.0675
	var r_drum := 0.046
	var r_vent := 0.0425
	var r_disk := 0.031
	var z_flange := -0.009
	var z_drum0 := -0.013
	var z_drum1 := -0.045
	var z_disk := -0.051

	# Base flange: an edge, the face that steps in to the drum, then the drum's solid top band.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(st, r_base, 0.0, r_base, z_flange + 0.002, SEG)
	_band(st, r_base, z_flange + 0.002, r_base - 0.003, z_flange, SEG)
	_band(st, r_base - 0.003, z_flange, r_drum + 0.003, z_flange, SEG)
	_band(st, r_drum + 0.003, z_flange, r_drum, z_drum0, SEG)
	# The drum below the vents, rounding into the face.
	_band(st, r_drum, z_drum1, r_drum - 0.002, z_drum1 - 0.004, SEG)
	_band(st, r_drum - 0.002, z_drum1 - 0.004, r_disk + 0.004, z_drum1 - 0.004, SEG)
	# The vent band: solid posts between the slots, each slot set in as a dark recess.
	const SLOTS := 32
	for i in SLOTS:
		var a0 := TAU * i / SLOTS
		var a_post := a0 + TAU / SLOTS * 0.45
		var a1 := TAU * (i + 1) / SLOTS
		_band(st, r_drum, z_drum0, r_drum, z_drum1, 2, a0, a_post)
		# Slot jambs, from the drum face into the recess.
		for a in [a_post, a1]:
			var o := Vector3(cos(a), sin(a), 0)
			var side := Vector3(-sin(a), cos(a), 0) * (1.0 if a == a_post else -1.0)
			_quad(st, o * r_drum + Vector3(0, 0, z_drum0), o * r_vent + Vector3(0, 0, z_drum0),
				o * r_vent + Vector3(0, 0, z_drum1), o * r_drum + Vector3(0, 0, z_drum1), side)
	_commit(st, ivory, mesh)

	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SLOTS:
		var a_post := TAU * i / SLOTS + TAU / SLOTS * 0.45
		_band(st, r_vent, z_drum0, r_vent, z_drum1, 2, a_post, TAU * (i + 1) / SLOTS)
	# The chamber behind the vents, seen through them.
	_disk(st, r_vent, z_drum0 - 0.0005, SEG)
	_commit(st, vent, mesh)

	# The centre disk, standing a little proud of the face.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_band(st, r_disk + 0.004, z_drum1 - 0.004, r_disk, z_disk + 0.001, SEG)
	_band(st, r_disk, z_disk + 0.001, r_disk - 0.0015, z_disk, SEG)
	_disk(st, r_disk - 0.0015, z_disk, SEG)
	_commit(st, shade, mesh)

	# The LED window on the rim: a small dark lens the LED shows through.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(-0.0045, -0.0525, -0.036), Vector3(0.0045, -0.047, -0.031))
	_commit(st, _plastic(Color(0.12, 0.14, 0.12), 0.25), mesh)
	return mesh


# ---------------------------------------------------------------- more shapes

## A box of `size` centred at `at`, turned by `basis` (all six faces).
static func _obox(st: SurfaceTool, at: Vector3, sz: Vector3, basis := Basis.IDENTITY) -> void:
	var h := sz / 2.0
	var c := []
	for k in [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]:
		c.append(at + basis * k)
	_quad(st, c[0], c[1], c[2], c[3], basis * Vector3(0, 0, -1))
	_quad(st, c[5], c[4], c[7], c[6], basis * Vector3(0, 0, 1))
	_quad(st, c[4], c[0], c[3], c[7], basis * Vector3(-1, 0, 0))
	_quad(st, c[1], c[5], c[6], c[2], basis * Vector3(1, 0, 0))
	_quad(st, c[3], c[2], c[6], c[7], basis * Vector3(0, 1, 0))
	_quad(st, c[4], c[5], c[1], c[0], basis * Vector3(0, -1, 0))


## Adds the surface built in `st`, moved by `xf`, with material `m`.
static func _commit_xf(st: SurfaceTool, m: Material, mesh: ArrayMesh, xf: Transform3D) -> void:
	var arrays := st.commit_to_arrays()
	_add_arrays(mesh, arrays, m, xf)


static func _add_arrays(mesh: ArrayMesh, arrays: Array, m: Material, xf: Transform3D) -> void:
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = xf * v[i]
	arrays[Mesh.ARRAY_VERTEX] = v
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in n.size():
			n[i] = (xf.basis * n[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TANGENT] = null
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, m)


static var _font: Font


## Raised lettering: `text` with capitals `cap` metres tall, centred on `at`, facing -Z (or turned
## by `basis`), standing `depth` proud.
static func _text(mesh: ArrayMesh, text: String, cap: float, at: Vector3, m: Material,
		depth := 0.0006, basis := Basis.IDENTITY) -> void:
	var arrays := letters(text, cap, depth)
	if not arrays.is_empty():
		_add_arrays(mesh, arrays, m, Transform3D(basis * Basis(Vector3.UP, PI), at))


## The letters by themselves, reading from +Z.
static func letters(text: String, cap: float, depth: float) -> Array:
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "DejaVu Sans"])
		f.font_weight = 700
		_font = f
	var tm := TextMesh.new()
	tm.font = _font
	tm.font_size = 64
	tm.pixel_size = cap / (0.716 * 64.0)
	tm.depth = depth
	tm.text = text
	tm.curve_step = 1.0
	var arrays := tm.get_mesh_arrays()
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return []
	return arrays


static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _metal(c: Color, rough := 0.2) -> StandardMaterial3D:
	var m := _plastic(c, rough)
	m.metallic = 1.0
	m.metallic_specular = 0.6
	return m


static func _clear(c: Color, alpha: float) -> StandardMaterial3D:
	var m := _plastic(Color(c.r, c.g, c.b, alpha), 0.08)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 0.8
	return m


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2.ZERO)   # a sign face in the surface sets its own
	return st


# ---------------------------------------------------------------- heat detector

## Tessmark TS-56: a fixed-temperature / rate-of-rise heat detector, 116 mm
## across and 43 mm deep: a low solid disk (no smoke vents) with a small raised thermal element.
static func _heat(_variant: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	const SEG := 56
	var st := _begin()
	_band(st, 0.058, 0.0, 0.058, -0.010, SEG)
	_band(st, 0.058, -0.010, 0.055, -0.013, SEG)
	_band(st, 0.055, -0.013, 0.050, -0.013, SEG)
	_band(st, 0.050, -0.013, 0.044, -0.031, SEG)
	_band(st, 0.044, -0.031, 0.040, -0.034, SEG)
	_band(st, 0.040, -0.034, 0.016, -0.034, SEG)
	_commit(st, _plastic(WHITE), mesh)
	# The thermal element: a small dome on a collar, with ribs round it.
	st = _begin()
	_band(st, 0.016, -0.034, 0.012, -0.038, SEG)
	_band(st, 0.012, -0.038, 0.008, -0.042, SEG)
	_band(st, 0.008, -0.042, 0.0, -0.043, SEG)
	for i in 6:
		var a := TAU * i / 6.0
		_obox(st, Vector3(cos(a), sin(a), 0) * 0.024 + Vector3(0, 0, -0.0355), Vector3(0.012, 0.002, 0.003),
			Basis(Vector3.BACK, a))
	_commit(st, _plastic(Color(0.85, 0.84, 0.8), 0.6), mesh)
	return mesh


# ---------------------------------------------------------------- C-49 horn strobe

## Corvessin C-49: a horn (or speaker) strobe of the classic rectangular kind, about
## 146 x 102 mm: a tall clear prismatic lens over a chrome reflector at one side, a slotted grille,
## and F I R E stacked down the other side. The vertical version has the lens across the top and
## FIRE along the bottom.
static func _c49(_variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var red: bool = o.red
	var vertical: bool = o.get("vertical", false)
	var body_c := RED if red else WHITE
	var letter_c := Color(0.96, 0.96, 0.94) if red else RED
	var w := 0.102 if vertical else 0.146
	var h := 0.146 if vertical else 0.102
	var z_face := -0.038
	# Housing: a skirt on the wall, the body, and a slightly smaller front plate.
	var st := _begin()
	_box(st, Vector3(-w / 2 - 0.003, -h / 2 - 0.003, -0.006), Vector3(w / 2 + 0.003, h / 2 + 0.003, 0.0))
	_box(st, Vector3(-w / 2, -h / 2, -0.035), Vector3(w / 2, h / 2, -0.006))
	_box(st, Vector3(-w / 2 + 0.002, -h / 2 + 0.002, z_face), Vector3(w / 2 - 0.002, h / 2 - 0.002, -0.035))
	_commit(st, _plastic(body_c, 0.55), mesh)
	if o.get("horn", false):
		_horn_front(mesh, z_face)
		return mesh
	# The lens: a frame, the reflector inside, the clear prism with vertical ribs.
	var l: Array = lens("c49v_hornstrobe_red" if vertical else "c49_hornstrobe_red")
	var lo: Vector3 = l[0]
	var hi: Vector3 = l[1]
	st = _begin()
	_box(st, Vector3(lo.x + 0.004, lo.y + 0.004, -0.050), Vector3(hi.x - 0.004, hi.y - 0.004, z_face))
	_commit(st, _metal(Color(0.82, 0.82, 0.84), 0.22), mesh)
	st = _begin()
	_box(st, Vector3(lo.x, lo.y, -0.042), Vector3(hi.x, hi.y, z_face))
	_box(st, Vector3(lo.x + 0.003, lo.y + 0.003, -0.052), Vector3(hi.x - 0.003, hi.y - 0.003, -0.042))
	var ribs := 6
	for i in ribs:
		if vertical:
			var x := lerpf(lo.x + 0.006, hi.x - 0.006, (i + 0.5) / ribs)
			_box(st, Vector3(x - 0.002, lo.y + 0.004, lo.z), Vector3(x + 0.002, hi.y - 0.004, -0.052))
		else:
			var y := lerpf(lo.y + 0.006, hi.y - 0.006, (i + 0.5) / ribs)
			_box(st, Vector3(lo.x + 0.004, y - 0.002, lo.z), Vector3(hi.x - 0.004, y + 0.002, -0.052))
	_commit(st, _clear(Color(0.93, 0.95, 0.97), 0.45), mesh)
	# The grille: dark slots across the rest of the face.
	st = _begin()
	var dark := _plastic(Color(0.1, 0.04, 0.04) if red else Color(0.25, 0.25, 0.25), 0.9)
	if vertical:
		for i in 9:
			var y := lerpf(-0.030, 0.026, i / 8.0)
			_box(st, Vector3(-0.034, y - 0.0016, z_face - 0.0004), Vector3(0.034, y + 0.0016, z_face + 0.0002))
	else:
		for i in 9:
			var y := lerpf(-0.034, 0.034, i / 8.0)
			_box(st, Vector3(-0.030, y - 0.0016, z_face - 0.0004), Vector3(0.042, y + 0.0016, z_face + 0.0002))
	_commit(st, dark, mesh)
	# F I R E.
	var ink := _plastic(letter_c, 0.6)
	if vertical:
		_text(mesh, "F I R E", 0.012, Vector3(0, -0.056, z_face - 0.0003), ink)
	else:
		var letters := ["F", "I", "R", "E"]
		for i in 4:
			_text(mesh, letters[i], 0.013, Vector3(0.058, 0.03 - i * 0.02, z_face - 0.0003), ink)
	if o.has("out"):
		# Outdoors it stands on a deep box with a gasket.
		var far := ArrayMesh.new()
		for i in mesh.get_surface_count():
			_add_arrays(far, mesh.surface_get_arrays(i), mesh.surface_get_material(i), Transform3D(Basis.IDENTITY, Vector3(0, 0, -o.out)))
		st = _begin()
		_box(st, Vector3(-w / 2 - 0.004, -h / 2 - 0.004, -o.out + 0.003), Vector3(w / 2 + 0.004, h / 2 + 0.004, 0.0))
		_commit(st, _plastic(body_c, 0.55), far)
		st = _begin()
		_box(st, Vector3(-w / 2 - 0.002, -h / 2 - 0.002, -o.out), Vector3(w / 2 + 0.002, h / 2 + 0.002, -o.out + 0.003))
		_commit(st, _plastic(Color(0.05, 0.05, 0.05), 0.9), far)
		return far
	return mesh


## The same housing with no strobe: the grille across the whole front.
static func _horn_front(mesh: ArrayMesh, z_face: float) -> void:
	var st := _begin()
	for i in 9:
		var y := lerpf(-0.034, 0.034, i / 8.0)
		_box(st, Vector3(-0.058, y - 0.0016, z_face - 0.0004), Vector3(0.042, y + 0.0016, z_face + 0.0002))
	_commit(st, _plastic(Color(0.1, 0.04, 0.04), 0.9), mesh)
	var ink := _plastic(Color(0.96, 0.96, 0.94), 0.6)
	for i in 4:
		_text(mesh, ["F", "I", "R", "E"][i], 0.013, Vector3(0.058, 0.03 - i * 0.02, z_face - 0.0003), ink)


# ---------------------------------------------------------------- pull stations

## Corvessin Crossbar (a T-bar single-action station) and Wedgeline (the same
## housing with a chevron handle): 95 x 127 mm, red with white raised lettering, a white handle in
## a dark recess reading PULL DOWN. Pulled: the handle drops and stands out, and a yellow
## ACTIVATED strip shows above it.
static func _pull(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var pulled := variant == "pulled"
	var w := 0.095
	var h := 0.127
	var z_face := -0.025
	var st := _begin()
	_box(st, Vector3(-w / 2 - 0.004, -h / 2 - 0.004, -0.004), Vector3(w / 2 + 0.004, h / 2 + 0.004, 0.0))
	_box(st, Vector3(-w / 2, -h / 2, z_face), Vector3(w / 2, h / 2, -0.004))
	_commit(st, _plastic(RED, 0.55), mesh)
	var ink := _plastic(Color(0.96, 0.96, 0.94), 0.6)
	var red_ink := _plastic(RED, 0.6)
	# The handle window.
	st = _begin()
	_box(st, Vector3(-0.034, -0.040, z_face - 0.0004), Vector3(0.034, 0.030, z_face + 0.0002))
	_commit(st, _plastic(Color(0.08, 0.06, 0.06), 0.9), mesh)
	# The handle, white.
	var drop := Vector3(0, -0.018, -0.006) if pulled else Vector3.ZERO
	st = _begin()
	if o.handle == "tbar":
		_box(st, Vector3(-0.028, 0.008, -0.034) + drop, Vector3(0.028, 0.022, z_face) + drop)
		_box(st, Vector3(-0.010, -0.030, -0.031) + drop, Vector3(0.010, 0.008, z_face) + drop)
	else:
		for s in [-1.0, 1.0]:
			_obox(st, Vector3(0.0135 * s, -0.004, -0.029) + drop, Vector3(0.034, 0.011, 0.008), Basis(Vector3.BACK, 0.55 * s))
	_commit(st, _plastic(Color(0.95, 0.95, 0.93), 0.5), mesh)
	if o.handle == "tbar":
		_text(mesh, "PULL DOWN", 0.0045, Vector3(0, 0.015, -0.0343) + drop, red_ink)
		_text(mesh, "FIRE", 0.0075, Vector3(0.025, 0.046, z_face - 0.0003), ink)
		_text(mesh, "ALARM", 0.0075, Vector3(-0.0245, 0.046, z_face - 0.0003), ink)
		# The key lock between the labels.
		st = _begin()
		_band(st, 0.004, z_face, 0.004, z_face - 0.003, 20)
		_disk(st, 0.004, z_face - 0.003, 20)
		_commit_xf(st, _metal(Color(0.75, 0.75, 0.77)), mesh, Transform3D(Basis.IDENTITY, Vector3(0, 0.046, 0)))
	else:
		_text(mesh, "FIRE ALARM", 0.009, Vector3(0, 0.046, z_face - 0.0003), ink)
		_text(mesh, "PULL DOWN", 0.0055, Vector3(0, -0.0465, z_face - 0.0003), ink)
	if pulled:
		st = _begin()
		_box(st, Vector3(-0.030, 0.008, z_face - 0.002), Vector3(0.030, 0.026, z_face))
		_commit(st, _glow(Color(1.0, 0.82, 0.1), 0.6), mesh)
		_text(mesh, "ACTIVATED", 0.005, Vector3(0, 0.017, z_face - 0.0023), _plastic(Color(0.05, 0.05, 0.05)))
	# A small maker's plate at the bottom.
	st = _begin()
	_box(st, Vector3(-0.014, -0.0605, z_face - 0.0005), Vector3(0.014, -0.0545, z_face))
	_commit(st, _metal(Color(0.7, 0.7, 0.72), 0.35), mesh)
	return mesh


# ---------------------------------------------------------------- sprinklers

## A K5.6 glass-bulb sprinkler head, about 57 mm long with a 25 mm deflector and a red (68 C)
## bulb between the arms of its yoke. A pendant hangs from a 75 mm escutcheon with a flat toothed
## deflector at the bottom; an upright stands on its pipe with the deflector curled over the top.
## Fused: the bulb has burst.
static func _sprinkler(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var upright: bool = o.get("upright", false)
	var finish: Material
	match o.finish:
		"chrome":
			finish = _metal(Color(0.78, 0.78, 0.8), 0.32)
			(finish as StandardMaterial3D).metallic = 0.65
		"black":
			finish = _plastic(Color(0.07, 0.07, 0.07), 0.6)
		_:
			finish = _plastic(Color(0.94, 0.94, 0.92), 0.5)
	# Built along -Z from the ceiling (or pipe) at z = 0, then stood up for Catalogue's mount turn.
	var xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0) if upright else Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO)
	const SEG := 32
	var st := _begin()
	var z_body := -0.006
	if upright:
		# The fitting and hex on the pipe.
		_band(st, 0.012, 0.0, 0.012, -0.004, 6)
		_band(st, 0.012, -0.004, 0.009, -0.006, 6)
	else:
		# The escutcheon: a shallow dish against the ceiling.
		_band(st, 0.0375, 0.0, 0.0375, -0.0015, SEG)
		_band(st, 0.0375, -0.0015, 0.030, -0.004, SEG)
		_band(st, 0.030, -0.004, 0.011, -0.006, SEG)
	# The body boss, the two yoke arms and the boss they meet at.
	_band(st, 0.009, z_body, 0.008, -0.014, SEG)
	_band(st, 0.008, -0.014, 0.004, -0.016, SEG)
	for s in [-1.0, 1.0]:
		_obox(st, Vector3(0.0085 * s, 0, -0.031), Vector3(0.003, 0.004, 0.032), Basis(Vector3.UP, 0.06 * s))
		_obox(st, Vector3(0.006 * s, 0, -0.0455), Vector3(0.008, 0.004, 0.003), Basis(Vector3.UP, -0.35 * s))
	_band(st, 0.0035, -0.044, 0.0035, -0.049, 12)
	if upright:
		# Deflector curled over the top, like a small umbrella.
		_band(st, 0.0, -0.052, 0.009, -0.0515, SEG)
		_band(st, 0.009, -0.0515, 0.014, -0.0475, SEG)
	else:
		_disk(st, 0.0125, -0.050, SEG)
		_band(st, 0.0125, -0.050, 0.0125, -0.0515, SEG)
		_disk(st, 0.0125, -0.0515, SEG)
	_commit_xf(st, finish, mesh, xf)
	if not upright:
		# The deflector's teeth: notches cut into its rim, drawn dark.
		st = _begin()
		for i in 16:
			var a := TAU * (i + 0.5) / 16.0
			_obox(st, Vector3(cos(a), sin(a), 0) * 0.0115 + Vector3(0, 0, -0.0508), Vector3(0.003, 0.0014, 0.0018),
				Basis(Vector3.BACK, a))
		_commit_xf(st, _plastic(Color(0.15, 0.15, 0.15)), mesh, xf)
	if variant != "fused":
		st = _begin()
		_band(st, 0.0018, -0.017, 0.0026, -0.020, 10)
		_band(st, 0.0026, -0.020, 0.0026, -0.040, 10)
		_band(st, 0.0026, -0.040, 0.0016, -0.043, 10)
		var bulb := _clear(Color(0.95, 0.08, 0.06), 0.8)
		bulb.emission_enabled = true
		bulb.emission = Color(0.9, 0.05, 0.03)
		bulb.emission_energy_multiplier = 0.4
		_commit_xf(st, bulb, mesh, xf)
	return mesh


# ---------------------------------------------------------------- emergency light

## A twin-head emergency light ("bug-eye"): a 247 x 119 x 79 mm battery box on the wall with two
## round lamp heads on top, aimed down and out, a test button and a green charge LED. On battery
## ("powered=false") the heads light and the charge LED is out.
static func _twin_head(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var body := _plastic(o.color, 0.7)
	var w := 0.247
	var y0 := -0.080
	var y1 := 0.039
	var st := _begin()
	_box(st, Vector3(-w / 2, y0, -0.072), Vector3(w / 2, y1, 0.0))
	_box(st, Vector3(-w / 2 + 0.005, y0 + 0.005, -0.079), Vector3(w / 2 - 0.005, y1 - 0.005, -0.072))
	# The two posts the heads swivel on.
	for s in [-1.0, 1.0]:
		_box(st, Vector3(0.075 * s - 0.009, y1, -0.050), Vector3(0.075 * s + 0.009, y1 + 0.012, -0.030))
	_commit(st, body, mesh)
	for i in 2:
		# Aimed about 35 degrees down and 25 degrees out to its side.
		var lens_m := _glow(Color(1.0, 0.97, 0.88), 4.0) if u.heads[i] in ["L", "l"] else _clear(Color(0.9, 0.92, 0.94), 0.7)
		var xf := head_at("emergency_light_twin", i, u.heads[i] in ["l", "d"])
		st = _begin()
		_band(st, 0.024, 0.018, 0.030, 0.006, 24)
		_band(st, 0.030, 0.006, 0.030, -0.022, 24)
		_band(st, 0.030, -0.022, 0.027, -0.024, 24)
		_commit_xf(st, body, mesh, xf)
		st = _begin()
		_disk(st, 0.027, -0.0235, 24)
		_commit_xf(st, lens_m, mesh, xf)
		st = _begin()
		_disk(st, 0.024, 0.018, 24)
		_commit_xf(st, body, mesh, xf)
	# Test button and charge LED on the front.
	st = _begin()
	_band(st, 0.004, -0.079, 0.004, -0.082, 16)
	_disk(st, 0.004, -0.082, 16)
	_commit_xf(st, _plastic(Color(0.35, 0.35, 0.35)), mesh, Transform3D(Basis.IDENTITY, Vector3(-0.012, -0.060, 0)))
	st = _begin()
	_box(st, Vector3(0.008, -0.062, -0.0805), Vector3(0.012, -0.058, -0.079))
	if not variant.begins_with("unit="):
		_commit(st, _plastic(Color(0.05, 0.1, 0.05)) if variant != "" else _glow(Color(0.2, 1.0, 0.3), 3.0), mesh)
	return mesh


## An LED emergency light: a slim battery box with a square lamp head on each side, a test button
## and a charge LED. On battery the heads light and the charge LED is out.
static func _side_head(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var body := _plastic(o.color, 0.6)
	var st := _begin()
	var line := _housing(st, Vector2(0.120, 0.055), 0.010, 0.005, 0.045)
	_face(st, line, -0.045)
	for s in [-1.0, 1.0]:
		_box(st, Vector3(minf(0.119 * s, 0.145 * s), -0.012, -0.034), Vector3(maxf(0.119 * s, 0.145 * s), 0.012, -0.012))
	_commit(st, body, mesh)
	for i in 2:
		var h := head_at("elight", i, u.heads[i] in ["l", "d"])
		_lamp_head(mesh, h.origin, h.basis, body, u.heads[i] in ["L", "l"])
	st = _begin()
	_band(st, 0.004, -0.045, 0.004, -0.0475, 16)
	_disk(st, 0.004, -0.0475, 16)
	_commit_xf(st, _plastic(Color(0.35, 0.35, 0.35)), mesh, Transform3D(Basis.IDENTITY, Vector3(-0.012, -0.038, 0)))
	st = _begin()
	_box(st, Vector3(0.008, -0.040, -0.0462), Vector3(0.012, -0.036, -0.045))
	if not variant.begins_with("unit="):
		_commit(st, _plastic(Color(0.05, 0.1, 0.05)) if variant != "" else _glow(Color(0.2, 1.0, 0.3), 3.0), mesh)
	return mesh


## A single head on a round plate, fed from the battery of a unit somewhere else: over a door outside, or
## where a unit would be in the way.
static func _remote_head(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var body := _plastic(Color(0.86, 0.86, 0.84), 0.55)
	var st := _begin()
	_band(st, 0.043, 0.0, 0.043, -0.010, 32)
	_disk(st, 0.043, -0.010, 32)
	_box(st, Vector3(-0.009, -0.009, -0.034), Vector3(0.009, 0.009, -0.010))
	_commit(st, body, mesh)
	var h := head_at("emergency_remote_head", 0, u.heads[0] in ["l", "d"])
	_lamp_head(mesh, h.origin, h.basis, body, u.heads[0] in ["L", "l"])
	return mesh


# ---------------------------------------------------------------- exit signs

const EXIT_RED := Color(1.0, 0.0, 0.02)
const EXIT_GREEN := Color(0.0, 0.47, 0.19)
const EXIT_GREEN_LIT := Color(0.02, 0.92, 0.28)


## The lettering of a sign: its colour, its chevrons, and dark when nothing lights it from behind.
static func _letters(o: Dictionary, u: Dictionary, side := 0) -> Dictionary:
	var on: bool = u.faces[side] == "1"
	var c: Color = o.get("color", EXIT_RED)
	return {"knockouts": true, "lit_color": c if on else c.darkened(0.72).lerp(Color(0.16, 0.13, 0.12), 0.5), "energy": 1.0 if on else 0.0,
		"chevron_left": u.arrow in ["left", "both"], "chevron_right": u.arrow in ["right", "both"]}.merged({} if on else {"leak": 0.0})


## A sign that stands out from the wall on an arm, to be read from both ends of a corridor.
static func _exit_flag(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var white := _plastic(WHITE, 0.55)
	var st := _begin()
	_box(st, Vector3(-0.045, -0.06, -0.014), Vector3(0.045, 0.06, 0.0))
	_box(st, Vector3(-0.014, -0.02, -0.045), Vector3(0.014, 0.02, -0.014))
	_box(st, Vector3(-0.0215, -0.1075, -0.395), Vector3(0.0215, 0.1075, -0.045))
	_commit(st, white, mesh)
	for i in 2:
		st = _begin()
		_face(st, _outline(Vector2(0.172, 0.1045), 0.004), -0.0222)
		_commit_xf(st, _legend(_letters(o, u, i)), mesh, Transform3D(Basis(Vector3.UP, (-PI if i == 0 else PI) / 2.0), Vector3(0, 0, -0.220)))
	return mesh


## A sign face's material: the legend is drawn by the shader (see
## exit_sign.gdshaderinc). `clear` leaves the face out, for a legend etched in acrylic.
static func _legend(params: Dictionary, clear := false) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = EXIT_SIGN_CLEAR_SHADER if clear else EXIT_SIGN_SHADER
	if clear:
		m.render_priority = 1   # over the panel it is etched in
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


## The outline of a rounded rectangle, half sizes `h`, corner radius `r`.
static func _outline(h: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	if r <= 0.0005:
		return PackedVector2Array([Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y), Vector2(-h.x, -h.y)])
	var mid := [Vector2(h.x - r, -h.y + r), Vector2(h.x - r, h.y - r), Vector2(-h.x + r, h.y - r), Vector2(-h.x + r, -h.y + r)]
	for c in 4:
		for i in 9:
			out.append(mid[c] + Vector2.from_angle(PI / 2.0 * (c - 1 + i / 8.0)) * r)
	return out


## A flat face of that outline at depth z, its UVs in metres (x to the viewer's right).
static func _face(st: SurfaceTool, line: PackedVector2Array, z: float) -> void:
	st.set_normal(Vector3(0, 0, -1))
	for i in line.size():
		for p in [Vector2.ZERO, line[i], line[(i + 1) % line.size()]]:
			st.set_uv(Vector2(-p.x, p.y))
			st.add_vertex(Vector3(p.x, p.y, z))


## The wall between two outlines of as many points, `a` at depth za to `b` at zb. It faces out when
## b is nearer the front, and in (the side of a recess) when b is further back.
static func _skirt(st: SurfaceTool, a: PackedVector2Array, za: float, b: PackedVector2Array, zb: float) -> void:
	for i in a.size():
		var j := (i + 1) % a.size()
		var n := _skirt_normal(a[i], a[j], za, b[i], zb)
		if n == Vector3.ZERO:
			continue
		_quad(st, Vector3(b[i].x, b[i].y, zb), Vector3(a[i].x, a[i].y, za), Vector3(a[j].x, a[j].y, za), Vector3(b[j].x, b[j].y, zb), n)


static func _skirt_normal(a0: Vector2, a1: Vector2, za: float, b0: Vector2, zb: float) -> Vector3:
	var along := Vector3(a1.x - a0.x, a1.y - a0.y, 0)
	return (Vector3(b0.x - a0.x, b0.y - a0.y, zb - za)).cross(along).normalized()


## A housing with rounded corners and a bevelled front edge, from the wall out to `depth`; the
## front itself is left open for a face.
static func _housing(st: SurfaceTool, h: Vector2, r: float, bevel: float, depth: float, z0 := 0.0) -> PackedVector2Array:
	var outer := _outline(h, r)
	var inner := _outline(h - Vector2(bevel, bevel), maxf(r - bevel, 0.0006) if r > 0.0005 else 0.0)
	_skirt(st, outer, z0, outer, -(depth - bevel))
	_skirt(st, outer, -(depth - bevel), inner, -depth)
	return inner


## A dome-headed screw, for frames and covers.
static func _screw(st: SurfaceTool, at: Vector3, r: float) -> void:
	for i in 12:
		var a := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0) * r
		var b := Vector3(cos(TAU * (i + 1) / 12.0), sin(TAU * (i + 1) / 12.0), 0) * r
		var top := Vector3(0, 0, -r * 0.45)
		_quad(st, at + a, at + b, at + b * 0.6 + top, at + a * 0.6 + top, (a + b).normalized() * 0.7 + Vector3(0, 0, -0.7))
		_tri(st, at + top, at + a * 0.6 + top, at + b * 0.6 + top, Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1))


## An emergency lamp head: a square bezel round a reflector with rows of LEDs under a clear lens.
static func _lamp_head(mesh: ArrayMesh, at: Vector3, basis: Basis, body: Material, lit: bool) -> void:
	var xf := Transform3D(basis, at)
	var st := _begin()
	var rim := _housing(st, Vector2(0.036, 0.031), 0.008, 0.003, 0.030, 0.012)
	var well := _outline(Vector2(0.030, 0.025), 0.005)
	_skirt(st, rim, -0.030, well, -0.030)
	_face(st, _outline(Vector2(0.036, 0.031), 0.008), 0.012)
	_commit_xf(st, body, mesh, xf)
	st = _begin()
	_skirt(st, well, -0.030, _outline(Vector2(0.025, 0.020), 0.004), -0.018)
	_face(st, _outline(Vector2(0.025, 0.020), 0.004), -0.018)
	_commit_xf(st, _glow(Color(1.0, 0.97, 0.88), 1.6) if lit else _metal(Color(0.85, 0.85, 0.86), 0.25), mesh, xf)
	st = _begin()
	for x in 4:
		for y in 3:
			var c := Vector3((x - 1.5) * 0.012, (y - 1) * 0.012, -0.020)
			_box(st, c - Vector3(0.0028, 0.0028, 0.001), c + Vector3(0.0028, 0.0028, 0.001))
	_commit_xf(st, _glow(Color(1.0, 0.98, 0.92), 6.0) if lit else _plastic(Color(0.93, 0.86, 0.45), 0.4), mesh, xf)
	st = _begin()
	_face(st, well, -0.0285)
	_commit_xf(st, _clear(Color(0.9, 0.93, 0.95), 0.10), mesh, xf)


## A box exit sign: 152 mm stencil letters in a housing by `style`, with chevron knock-outs left
## blank (these hang at the door itself). `heads` adds emergency lamps, lit on battery.
static func _exit_box(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var style: String = o.style
	var half := Vector2(0.175, 0.1075)
	var white := _plastic(WHITE, 0.55)
	var cast := _metal(Color(0.62, 0.63, 0.65), 0.42)
	var st := _begin()
	match style:
		"flat", "rounded":
			var r := 0.030 if style == "rounded" else 0.006
			var line := _housing(st, half, r, 0.008 if style == "rounded" else 0.003, 0.045)
			_commit(st, white, mesh)
			st = _begin()
			_face(st, line, -0.045)
			_commit(st, _legend(_letters(o, u)), mesh)
			# Test button and charge LED under the housing.
			st = _begin()
			_box(st, Vector3(-0.150, -0.1075, -0.026), Vector3(-0.143, -0.1070, -0.019))
			_commit(st, _plastic(Color(0.3, 0.3, 0.3)), mesh)
		"diecast":
			# A cast frame standing proud round a brushed face.
			var line := _housing(st, half, 0.004, 0.003, 0.045)
			var inner := _outline(half - Vector2(0.011, 0.011), 0.002)
			_skirt(st, line, -0.045, inner, -0.045)
			_skirt(st, inner, -0.045, inner, -0.040)
			_commit(st, cast, mesh)
			st = _begin()
			_face(st, inner, -0.0405)
			_commit(st, _legend({"knockouts": true, "lit_color": EXIT_RED, "metal": 1.0, "face_roughness": 0.38,
				"face_color": Color(0.74, 0.75, 0.77), "leak": 0.05}), mesh)
		"vandal":
			# The sign behind a thick clear cover, held by a steel frame with tamper screws.
			var big := Vector2(0.2, 0.1325)
			var line := _housing(st, big, 0.010, 0.004, 0.066)
			var inner := _outline(big - Vector2(0.021, 0.021), 0.006)
			_skirt(st, line, -0.066, inner, -0.066)
			_skirt(st, inner, -0.066, inner, -0.040)
			_commit(st, _metal(Color(0.5, 0.51, 0.53), 0.45), mesh)
			st = _begin()
			_face(st, inner, -0.044)
			_commit(st, _legend({"knockouts": true, "lit_color": EXIT_RED}), mesh)
			st = _begin()
			_face(st, inner, -0.060)
			_commit(st, _clear(Color(0.85, 0.9, 0.93), 0.04), mesh)
			st = _begin()
			for x in [-0.189, 0.0, 0.189]:
				for y in [-0.1215, 0.1215]:
					_screw(st, Vector3(x, y, -0.0635), 0.005)
			_commit(st, _metal(Color(0.8, 0.8, 0.82), 0.25), mesh)
		"explosion":
			# A heavy cast box: a bolted flange round the glass and a conduit hub on top.
			var paint := _plastic(Color(0.47, 0.49, 0.51), 0.5)
			var back := _outline(Vector2(0.185, 0.120), 0.018)
			_skirt(st, back, 0.0, back, -0.058)
			var big := Vector2(0.205, 0.140)
			var plate := _outline(big, 0.022)
			_skirt(st, back, -0.058, plate, -0.058)
			var line := _housing(st, big, 0.022, 0.005, 0.082, -0.058)
			var inner := _outline(Vector2(0.172, 0.105), 0.010)
			var lip := _outline(Vector2(0.178, 0.111), 0.014)
			_skirt(st, line, -0.082, lip, -0.082)
			_skirt(st, lip, -0.082, inner, -0.074)
			_commit(st, paint, mesh)
			st = _begin()
			for at in [Vector2(0.19, 0.125), Vector2(0.065, 0.125), Vector2(0.19, 0.0)]:
				for k in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
					if at.y == 0.0 and k.y < 0.0:
						continue
					var hex := Transform3D(Basis.IDENTITY, Vector3(at.x * k.x, at.y * k.y, 0))
					for i in 6:
						var a := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0) * 0.0085
						var b := Vector3(cos(TAU * (i + 1) / 6.0), sin(TAU * (i + 1) / 6.0), 0) * 0.0085
						var front := Vector3(0, 0, -0.1)
						var base := Vector3(0, 0, -0.080)
						_quad(st, hex * (a + front), hex * (a + base), hex * (b + base), hex * (b + front), (a + b).normalized())
						_tri(st, hex * front, hex * (a + front), hex * (b + front), Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1))
			_commit(st, _plastic(Color(0.55, 0.56, 0.57), 0.5), mesh)
			st = _begin()
			var hub := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.118, -0.030))
			_band(st, 0.021, 0.0, 0.021, -0.055, 24)
			_band(st, 0.021, -0.055, 0.0, -0.055, 24)
			_commit_xf(st, paint, mesh, hub)
			st = _begin()
			_face(st, inner, -0.066)
			_commit(st, _legend({"knockouts": true, "lit_color": EXIT_RED, "face_color": Color(0.80, 0.81, 0.80)}), mesh)
			st = _begin()
			_face(st, inner, -0.074)
			_commit(st, _clear(Color(0.8, 0.9, 0.88), 0.04), mesh)
		"photoluminescent":
			# No lamp: a rigid plate that glows after the lights go out, on four screws.
			var line := _housing(st, half, 0.004, 0.001, 0.005)
			_commit(st, _plastic(Color(0.75, 0.78, 0.72), 0.6), mesh)
			st = _begin()
			_face(st, line, -0.005)
			_commit(st, _legend({"legend": 3, "lit_color": Color(0.0, 0.26, 0.10), "face_color": Color(0.80, 0.88, 0.66), "energy": 0.05}), mesh)
			st = _begin()
			for x in [-0.165, 0.165]:
				for y in [-0.0975, 0.0975]:
					_screw(st, Vector3(x, y, -0.005), 0.00667)
			_commit(st, _metal(Color(0.75, 0.75, 0.77), 0.3), mesh)
	var heads: String = o.get("heads", "")
	if heads != "":
		for i in 2:
			# Aimed down and a little out to its own side.
			var s := -1.0 if i == 0 else 1.0
			var lit: bool = u.heads[i] in ["L", "l"]
			var aim := head_at("exit_combo", i, u.heads[i] in ["l", "d"]).basis
			st = _begin()
			if heads == "top":
				_box(st, Vector3(0.125 * s - 0.010, 0.107, -0.032), Vector3(0.125 * s + 0.010, 0.120, -0.014))
				_commit(st, white, mesh)
				_lamp_head(mesh, Vector3(0.125 * s, 0.143, -0.030), aim, white, lit)
			else:
				_box(st, Vector3(minf(0.174 * s, 0.200 * s), -0.012, -0.034), Vector3(maxf(0.174 * s, 0.200 * s), 0.012, -0.012))
				_commit(st, white, mesh)
				_lamp_head(mesh, Vector3(0.2305 * s, 0.0, -0.030), aim, white, lit)
	return mesh


## An edge-lit exit sign: a brushed aluminium canopy on the wall and a clear acrylic panel below
## it (white-backed on the single-sided ones), EXIT etched in it and lit red from the edge, with
## the accessible symbol beside it on the ISA ones.
static func _edge_lit(variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var u := _unit(variant, o)
	var on: bool = u.faces[0] == "1"
	var isa: bool = o.get("isa", false)
	var hw: float = o.size.x / 2.0
	_canopy(mesh, hw, 0.165)
	var half := Vector2(hw - 0.012, 0.115)
	var line := _outline(half, 0.004)
	var arrows: String = u.arrow
	var glow: Color = o.get("color", EXIT_RED)
	var params := {"legend": 1 if isa else 0, "lit_color": glow if on else glow.darkened(0.6).lerp(Color(0.4, 0.42, 0.42), 0.6), "energy": 1.0 if on else 0.0,
		"chevron_left": arrows in ["left", "both"], "chevron_right": arrows in ["right", "both"]}
	var st := _begin()
	if o.get("white", false):
		_skirt(st, line, -0.030, line, -0.040)
		_commit(st, _plastic(WHITE, 0.4), mesh)
	else:
		_face(st, line, -0.032)
		_commit(st, _clear(Color(0.80, 0.88, 0.88), 0.20), mesh)
		# The light runs out at the acrylic's cut edges.
		st = _begin()
		_skirt(st, line, -0.032, line, -0.040)
		var edge := _plastic(Color(0.55, 0.62, 0.62), 0.2)
		edge.emission_enabled = on
		edge.emission = glow
		edge.emission_energy_multiplier = 0.30
		_commit(st, edge, mesh)
		params["leak"] = 0.10 if on else 0.0
	st = _begin()
	_face(st, line, -0.040)
	_commit(st, _legend(params, not o.get("white", false)), mesh)
	return mesh


## The brushed aluminium canopy an edge-lit panel hangs from, with a shadow gap along the panel.
static func _canopy(mesh: ArrayMesh, hw: float, top: float) -> void:
	var st := _begin()
	var line := _housing(st, Vector2(hw, 0.025), 0.005, 0.003, 0.07)
	_face(st, line, -0.07)
	_commit_xf(st, _metal(Color(0.72, 0.73, 0.75), 0.36), mesh, Transform3D(Basis.IDENTITY, Vector3(0, top - 0.025, 0)))
	st = _begin()
	_box(st, Vector3(-hw + 0.008, top - 0.052, -0.046), Vector3(hw - 0.008, top - 0.0498, -0.026))
	_commit(st, _plastic(Color(0.12, 0.12, 0.13), 0.6), mesh)


## A running man sign: a green panel lit from behind (a person making for a doorway, and an arrow
## at `angle` degrees) under an aluminium canopy.
static func _running_man(_variant: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_canopy(mesh, 0.18, 0.1175)
	var st := _begin()
	var h := Vector2(0.17, 0.0915)
	var line := _outline(h, 0.004)
	var inner := _outline(h - Vector2(0.005, 0.005), 0.002)
	_skirt(st, line, -0.024, line, -0.048)
	_skirt(st, line, -0.048, inner, -0.048)
	_commit_xf(st, _plastic(Color(0.93, 0.94, 0.93), 0.4), mesh, Transform3D(Basis.IDENTITY, Vector3(0, -0.026, 0)))
	st = _begin()
	_face(st, inner, -0.0478)
	_commit_xf(st, _legend({"legend": 2, "arrow_angle": o.angle, "lit_color": EXIT_GREEN, "energy": 0.9}), mesh,
		Transform3D(Basis.IDENTITY, Vector3(0, -0.026, 0)))
	return mesh
