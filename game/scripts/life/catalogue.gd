extends Node
## Autoload "Catalogue": every device (adapted from City Super Mod), its mesh, and its sounds.

## Small devices are drawn a good half as big again as they are: at true size they read too small from
## eye height across a room. The largest dimension of each kind is given in metres.
const REAL_SIZE := {
	"hornstrobe": 0.143, "horn": 0.143, "strobe": 0.143, "speakerstrobe": 0.165, "speaker": 0.165,
	"pull": 0.13, "sprinkler": 0.07, "detector": 0.16, "residential": 0.15, "detectorstrobe": 0.17,
}
const REAL_SIZE_NAMED := [["Bell", 0.254], ["Gong", 0.25], ["Varihorn", 0.2], ["Beam", 0.25],
	["Duct", 0.36], ["Fire Box", 0.3], [["Tessmark", "Ceiling"], 0.173], ["Halvex HA", AS_REAL]]
const AS_REAL := 0.1175
const AS_SHOWN := 0.186
const READ_BOOST := AS_SHOWN / AS_REAL

## Kinds that make sound, flash, or both, when the panel is in alarm.
const NOTIFIERS := ["horn", "hornstrobe", "strobe", "speaker", "speakerstrobe", "beacon", "detectorstrobe"]
const INITIATORS := ["pull", "detector", "detectorstrobe", "residential", "riser"]
## Devices the panel watches for off-normal (not fire) conditions.
const SUPERVISORY := ["valve"]
const PANEL_KINDS := ["panel", "keypad", "annunciator"]
const KIND_LABELS := {
	"horn": "Horns & Bells", "hornstrobe": "Horn Strobes", "strobe": "Strobes",
	"speaker": "Speakers", "speakerstrobe": "Speaker Strobes", "beacon": "Beacons",
	"pull": "Pull Stations", "detector": "Detectors", "detectorstrobe": "Detectors",
	"residential": "Residential Alarms", "panel": "Control Panels", "keypad": "Control Panels",
	"annunciator": "Control Panels", "module": "Control Panels", "phone": "Control Panels",
	"sprinkler": "Sprinklers", "riser": "Sprinkler & Standpipe", "valve": "Sprinkler & Standpipe",
	"fdc": "Sprinkler & Standpipe", "hosevalve": "Sprinkler & Standpipe",
	"extinguisher": "Extinguishers & Cabinets", "cabinet": "Extinguishers & Cabinets",
	"exitsign": "Exit Signs", "elight": "Emergency Lights", "sign": "Safety Signs",
	"doorholder": "Door Holders", "prop": "Other",
}

## What a detecting device senses: "smoke" (spot smoke detector), "heat" (fixed temperature
## plus rate-of-rise), "beam" (projected beam across the room at its mounting height), "duct"
## (inside an air duct: it sees the room's smoke only once the whole room is smoky), "co" (carbon
## monoxide alarm), or "" for devices that sense nothing. Taken from the device id and its
## residential kind, which name the sensing in every device the importer brings in.
func sensing(id: String) -> String:
	var d: Dictionary = devices.get(id, {})
	match d.get("kind", ""):
		"detector", "detectorstrobe":
			if id.contains("heat"):
				return "heat"
			if id.contains("beam"):
				return "beam"
			if id.contains("duct"):
				return "duct"
			return "smoke"
		"residential":
			return "co" if d.get("residentialKind", "") == "CARBON_MONOXIDE" else "smoke"
	return ""


var devices := {}          # id -> Dictionary
var device_order := []     # ids, sorted by kind then name
var panel_info := {}       # voice evac messages, panel sounds
var _meshes := {}


func _ready() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/devices.json"))
	for d in data.devices:
		devices[d.id] = d
		device_order.append(d.id)
	panel_info = data.panel


func get_device(id: String) -> Dictionary:
	return devices.get(id, {})


## The device's real largest dimension in metres, or 0 for what is drawn at its own size.
func real_size(id: String) -> float:
	var d := get_device(id)
	var name := String(d.get("name", ""))
	for pair in REAL_SIZE_NAMED:
		var words: Array = pair[0] if pair[0] is Array else [pair[0]]
		if words.all(func(w): return name.contains(w)):
			return pair[1]
	return REAL_SIZE.get(d.get("kind", ""), 0.0)


## How much bigger than real a remodelled device is drawn: READ_BOOST for the small devices.
func boost(id: String) -> float:
	return READ_BOOST if real_size(id) > 0.0 else 1.0


## The mesh scaled by k about its origin, materials kept.
static func _scaled(m: ArrayMesh, k: float) -> ArrayMesh:
	if m == null or is_equal_approx(k, 1.0):
		return m
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var arrays := m.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for j in verts.size():
			verts[j] *= k
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(m.surface_get_primitive_type(i), arrays)
		out.surface_set_material(i, m.surface_get_material(i))
		out.surface_set_name(i, m.surface_get_name(i))
	return out


func _mount_basis(id: String) -> Basis:
	match get_device(id).get("mount", "back"):
		"top":
			return Basis(Vector3.RIGHT, PI / 2.0)
		"bottom":
			return Basis(Vector3.RIGHT, -PI / 2.0)
	return Basis.IDENTITY


func mesh(id: String, variant := "") -> ArrayMesh:
	var key := id + "|" + variant
	if _meshes.has(key):
		return _meshes[key]
	var d := get_device(id)
	var m: ArrayMesh = null
	if not d.is_empty():
		m = _scaled(Remodel.build(id, variant), boost(id))
	_meshes[key] = m
	return m


## Where a device's model sits relative to its mounting point: models that hang from above or
## stand on the floor are turned so the side that meets the surface is at +Z, and every model is
## moved so that side lies on the surface (z = 0). The device node's -Z faces out of the surface.
func mount_transform(id: String) -> Transform3D:
	var t := Transform3D(_mount_basis(id), Vector3.ZERO)
	var m := mesh(id)
	if m:
		var box := t * m.get_aabb()
		t.origin = Vector3(0, 0, -box.end.z)
		if not t.basis.is_equal_approx(Basis.IDENTITY):
			# Hung or standing models are centred in the block: centre them on the mounting point.
			var c := box.get_center()
			t.origin.x = -c.x
			t.origin.y = -c.y
	return t


func stream(sound: String, loop := true) -> AudioStream:
	return Tones.get_tone(sound, loop)


## Whether a kind belongs to a fire alarm system at all (the rest are signs, props and the like).
func is_system_kind(kind: String) -> bool:
	return kind in NOTIFIERS or kind in INITIATORS or kind in SUPERVISORY or kind in PANEL_KINDS


func is_notifier(id: String) -> bool:
	return get_device(id).get("kind", "") in NOTIFIERS


func has_strobe(id: String) -> bool:
	return get_device(id).has("lens")


## Display names of the selectable sounds of a device ("Code 3", "March Time"...).
func sound_names(id: String) -> Array:
	var d := get_device(id)
	var names: Array = d.get("soundNames", [])
	var sounds: Array = d.get("sounds", [])
	var out := []
	for i in sounds.size():
		out.append(names[i] if i < names.size() else sounds[i].replace("_", " ").capitalize())
	return out


func ids_of_kind(kinds: Array) -> Array:
	return device_order.filter(func(id): return devices[id].kind in kinds)
