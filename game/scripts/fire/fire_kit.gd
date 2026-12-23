class_name FireKit
extends RefCounted
## What the life safety technician's van carries, and which part goes where.

## type: [name, price, how many the van holds]
const PARTS := {
	"smoke_detector": ["Smoke detector", 48, 3], "heat_detector": ["Heat detector", 36, 1],
	"horn_strobe": ["Horn strobe", 84, 3], "speaker_strobe": ["Speaker strobe", 132, 2], "horn": ["Horn", 58, 1],
	"pull_station": ["Pull station", 62, 1], "panel_battery": ["Panel batteries, a pair", 96, 1],
	"elight_battery": ["Emergency light battery", 34, 3], "sprinkler_head": ["Pendant sprinkler head", 14, 6],
	"ext_abc": ["Dry chemical extinguisher", 78, 2], "ext_water": ["Water extinguisher", 124, 1],
	"ext_co2": ["Carbon dioxide extinguisher", 168, 1], "ext_k": ["Kitchen extinguisher", 189, 1],
	"charger_board": ["Charger board", 58, 2], "lamp_head": ["Emergency lamp head", 31, 3], "sign_strip": ["Exit sign light strip", 27, 3],
	"sign_face": ["Exit sign face", 14, 3], "exit_sign": ["Exit sign", 92, 1],
	"wire_kit": ["Wire and terminal kit", 8, 6],
}
## The tools on keys 1, 2 and 3. The second takes the place of the signal technician's key ring.
const TOOLS := ["Hands", "Detector tester", "Meter", "Light meter"]


## "a" or "an", and the thing.
static func an(name_: String) -> String:
	return ("an " if name_.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + name_


## What people call a device, inside a sentence. The name on its label is the maker's.
static func title(d: Device) -> String:
	match d.kind():
		"riser": return "sprinkler riser"
		"valve": return "sprinkler valve"
		"elight": return "emergency light" if d.device_id != "emergency_remote_head" else "remote head"
		"exitsign": return "exit sign"
		"speaker": return "speaker"
		"sprinkler": return "sprinkler head"
	var part := part_for(d)
	return str(PARTS[part][0]).to_lower() if part != "" else d.label().get_slice("(", 0).strip_edges().to_lower()


## The room it is in, inside a sentence: "the electrical room", "Office A".
static func room(zone: String) -> String:
	var z := zone.capitalize()
	if z in ["", "Outside", "Exterior"]:
		return "the open"
	if z.begins_with("Office"):
		return z
	return "the " + z.to_lower() + (" room" if z in ["Electrical", "Conference"] else "")


static func spot(d: Device) -> String:
	return "%s in %s" % [title(d), room(d.zone_label())]


## The part that takes a device's place, or "".
static func part_for(d: Device) -> String:
	match d.kind():
		"detector": return "heat_detector" if Catalogue.sensing(d.device_id) == "heat" else "smoke_detector"
		"hornstrobe": return "horn_strobe"
		"speakerstrobe": return "speaker_strobe"
		"horn": return "horn" if d.device_id != "water_motor_gong" else ""
		"pull": return "pull_station"
		"sprinkler": return "sprinkler_head"
		"elight": return "elight_battery"
	if Hands.is_extinguisher_mount(d):
		return "ext_" + str(Hands.mount_contents(d)).trim_prefix("fire_extinguisher_")
	return ""
