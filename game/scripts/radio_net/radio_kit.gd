class_name RadioKit
extends RefCounted
## What the radio technician's van carries, and which part goes where.

## type: [name, price, how many the van holds]
const PARTS := {
	"r_jumper": ["Antenna jumper", 64, 2], "r_cable": ["Main antenna cable, a reel", 690, 1], "r_arrestor": ["Lightning arrestor", 78, 2],
	"r_tower_amp": ["Tower-top amplifier", 1480, 1], "r_antenna": ["Transmit antenna", 1250, 1], "r_clamp": ["Clamp with a pad", 22, 4],
	"r_station": ["Base station drawer", 5200, 1], "r_repeater_amp": ["Repeater amplifier", 940, 1], "r_controller": ["Site controller", 3600, 1],
	"r_clock_antenna": ["Clock antenna", 145, 1], "r_splice": ["Fibre splice kit", 38, 3],
	"r_rectifier": ["Rectifier module", 410, 3], "r_battery": ["Battery string", 1180, 1], "r_start_battery": ["Starting battery", 165, 1], "r_capacitor": ["Compressor capacitor", 32, 2],
	"r_ground_bar": ["Copper ground bar", 95, 1], "r_wire": ["Alarm wire and mesh", 18, 3], "r_lock": ["Padlock and cylinder", 54, 3], "r_beacon": ["Tower light lamp", 210, 1],
	"r_mobile_cable": ["Vehicle antenna cable", 36, 2], "r_whip": ["Vehicle antenna and mount", 58, 2], "r_fuse": ["Fuse, 15 amperes", 2, 6],
}
## The tools on keys 1, 2 and 3.
const TOOLS := ["Hands", "Test set", "Meter"]
## What has to be in the bag to fit a part, by the part of the site it goes in.
const NEEDS := {
	"rect": "r_rectifier", "block": "r_battery", "gps": "r_clock_antenna", "station": "r_station", "arrestor_tx": "r_arrestor", "arrestor_rx": "r_arrestor", "ground": "r_ground_bar",
	"air": "r_capacitor", "gen_battery": "r_start_battery", "coax": "r_cable", "jumper": "r_jumper", "antenna": "r_antenna", "tower_amp": "r_tower_amp", "joint": "r_clamp",
	"beacon": "r_beacon", "repeater": "r_repeater_amp", "fuse": "r_fuse", "cable": "r_mobile_cable", "whip": "r_whip",
}
## The page the test set opens on at each part.
const PAGE := {
	"meter": "watts", "can": "watts", "breaker": "monitor", "arrestor_tx": "distance", "arrestor_rx": "distance", "coax": "distance", "jumper": "sweep", "antenna": "sweep", "tower_amp": "spectrum",
	"station": "monitor", "repeater": "monitor", "notch": "monitor", "splitter": "spectrum", "joint": "spectrum", "controller": "monitor",
}


## The part of a site without its number.
static func plain(part: String) -> String:
	return part.rstrip("0123456789")


## What fitting a new one of this takes from the bag, or "".
static func needs(part: String, action: String) -> String:
	if action == "lock" and part in ["gate", "door"]:
		return "r_lock"
	if action == "wire":
		return "r_wire"
	if action == "splice":
		return "r_splice"
	return NEEDS.get(plain(part), "") if action == "replace" else ""
