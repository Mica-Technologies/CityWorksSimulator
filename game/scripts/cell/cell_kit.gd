class_name CellKit
extends RefCounted
## What the cell technician's van carries, and which part goes where.

## type: [name, price, how many the van holds]
const PARTS := {
	"c_radio": ["Radio head", 6400, 1], "c_jumper": ["Jumper with weatherproofing", 58, 3], "c_clean": ["Connector cleaning kit", 14, 4],
	"c_fiber": ["Fiber cleaning kit", 9, 5], "c_splice": ["Fiber splice kit", 38, 3], "c_rectifier": ["Rectifier module", 410, 3], "c_battery": ["Battery string", 1180, 1],
	"c_start_battery": ["Starting battery", 165, 1], "c_fans": ["Fan tray", 240, 1], "c_filter": ["Cabinet air filter", 16, 4], "c_gps": ["Clock antenna", 145, 1],
	"c_modem": ["Small cell modem", 520, 2], "c_sign": ["RF warning sign", 24, 3],
}
const TOOLS := ["Hands", "Laptop", "Meters"]
const NEEDS := {
	"radio_a": "c_radio", "radio_b": "c_radio", "radio_c": "c_radio", "jumper_a": "c_jumper", "jumper_b": "c_jumper", "jumper_c": "c_jumper",
	"rect": "c_rectifier", "block": "c_battery", "gen_battery": "c_start_battery", "fan": "c_fans", "filter": "c_filter", "gps": "c_gps", "sc_modem": "c_modem",
}


## What doing this takes from the bag, or "".
static func needs(part: String, action: String) -> String:
	match action:
		"splice": return "c_splice"
		"sign": return "c_sign"
		"clean": return "c_fiber" if part == "panel" else "c_clean"
		"replace": return NEEDS.get(part.rstrip("0123456789"), "")
	return ""
