class_name FireKit
extends RefCounted
## What the fire alarm technician's van carries, and which part goes where.

## type: [name, price, how many the van holds]
const PARTS := {
	"smoke_detector": ["Smoke detector", 48, 3], "heat_detector": ["Heat detector", 36, 1],
	"horn_strobe": ["Horn strobe", 84, 3], "speaker_strobe": ["Speaker strobe", 132, 1], "horn": ["Horn", 58, 1],
	"pull_station": ["Pull station", 62, 1], "panel_battery": ["Panel batteries, a pair", 96, 1],
	"elight_battery": ["Emergency light battery", 34, 3], "sprinkler_head": ["Pendant sprinkler head", 14, 6],
	"ext_abc": ["Dry chemical extinguisher", 78, 2], "ext_water": ["Water extinguisher", 124, 1],
	"ext_co2": ["Carbon dioxide extinguisher", 168, 1], "ext_k": ["Kitchen extinguisher, class K", 189, 1],
	"wire_kit": ["Wire and terminal kit", 8, 6],
}
## The tools on keys 1, 2 and 3. The second takes the place of the signal technician's key ring.
const TOOLS := ["Hands", "Detector tester", "Meter"]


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
