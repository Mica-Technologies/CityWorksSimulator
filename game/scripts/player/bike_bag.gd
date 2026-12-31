class_name BikeBag
extends RefCounted
## The supply bag on the work bicycle: a few small parts, and which jobs they are enough for. The tools and the
## keys are in the technician's pockets either way. What goes in comes out of the vehicle's own stock, and an old
## part that has been pulled can ride home in it.

const ROOM := 6
## How much room a part takes. One that is not here does not fit at all.
const SIZES := {
	# The signal shop.
	"load_switch": 1, "flasher": 1, "relay": 1, "detector_card": 1, "video_card": 1, "radar_card": 1, "hub_card": 1, "evp_card": 1,
	"rail_relay": 1, "surge": 1, "splice": 1, "filter": 2, "push_button": 2, "supply": 2, "contactor": 2, "monitor": 3, "solar_unit": 2,
	# Life safety.
	"smoke_detector": 1, "heat_detector": 1, "horn_strobe": 1, "speaker_strobe": 1, "horn": 1, "pull_station": 1, "elight_battery": 1,
	"sprinkler_head": 1, "charger_board": 1, "lamp_head": 1, "sign_strip": 1, "sign_face": 1, "wire_kit": 1, "exit_sign": 3,
	# Water.
	"chlorine": 1, "water_meter": 2,
	# Paving, for the machines in the yard.
	"screed_fuse": 1, "igniter": 1,
	# The power company.
	"photocell": 1, "light_fuse": 1, "splice_kit": 1, "link_10": 1, "link_40": 1, "connector": 1, "guard": 1, "contactor_coil": 2,
	# Radio.
	"r_fuse": 1, "r_wire": 1, "r_splice": 1, "r_arrestor": 1, "r_clamp": 1, "r_lock": 1, "r_capacitor": 1, "r_mobile_cable": 1, "r_whip": 2,
	"r_jumper": 2, "r_clock_antenna": 2,
	# The cell carrier.
	"c_clean": 1, "c_fiber": 1, "c_splice": 1, "c_modem": 1, "c_sign": 1, "c_filter": 2, "c_gps": 2,
}
## The calls that need nothing but tools and small parts, by trade. A trade that is not here says nothing about it.
const LIGHT := {
	"signal": ["fl_solid", "fl_dead", "sz_clock", "sz_step", "sz_always", "sz_plan", "sz_calendar", "st_twist", "rb_button", "rb_stuck", "rb_link", "rb_on", "flasher", "relay_flash", "relay_open", "supply_weak", "walk_led", "walk_half", "count_dark", "count_wrong", "stop_time", "police_manual", "door_flash", "card_dirty", "card_wrong", "breaker", "transfer", "power_dip", "walk_short", "ped_recall", "free_run", "max_recall", "omit", "passage", "police_flash", "controller_off", "card", "ls_open", "ls_short", "button_dead", "button_stuck", "button_wire", "police_off", "clock", "yellow", "ped",
		"det_card", "loop", "zones", "split", "surge", "supply", "contactor", "monitor", "splice", "ground", "evp_dead", "rail_stuck", "rail_short", "bike_min", "inspect"],
	"fire": ["pull_latched", "ac_power", "elight_battery", "valve_closed", "device_missing", "zone_disabled", "head_fused", "nac_dead", "nac_open", "detector_dusty",
		"ground", "el_breaker", "ex_blocked", "el_lamp", "ex_dark", "ex_missing", "el_charger", "el_aim", "ex_arrow", "el_90", "el_switched"],
	"water": ["curb_shut", "meter_stuck"],
	"paving": ["screed_fuse", "screed_igniter"],
	"radio": ["plug_order", "plug_scan", "plug_alias", "plug_controls", "wrong_tone", "plug_group", "plug_nac", "plug_id", "plug_key", "bricked", "plug_emergency",
		"car_coax", "car_whip", "car_fuse", "gps", "door_wire", "door_lock", "air", "fibre_cut"],
	"cell": ["small_breaker", "small_modem", "breaker", "filter", "gps", "fibre_dirty", "fibre_cut", "audit"],
	"power": [], "road": [], "sanitation": [], "snow": [], "sweep": [], "zone": [],
}
## What most people of a trade put in it in the morning.
const USUAL := {
	"signal": ["load_switch", "load_switch", "relay", "detector_card", "surge", "splice"],
	"fire": ["elight_battery", "lamp_head", "smoke_detector", "sprinkler_head", "sign_strip", "wire_kit"],
	"water": ["water_meter", "water_meter", "chlorine", "chlorine"],
	"paving": ["screed_fuse", "igniter"],
	"power": ["light_fuse", "light_fuse", "splice_kit", "photocell", "link_10"],
	"radio": ["r_fuse", "r_fuse", "r_wire", "r_lock", "r_mobile_cable", "r_splice"],
	"cell": ["c_clean", "c_fiber", "c_splice", "c_modem", "c_modem"],
}

static var items: Array[Dictionary] = []


static func size(type: String) -> int:
	return SIZES.get(type, 0)


static func used() -> int:
	var n := 0
	for q in items:
		n += size(q.type)
	return n


static func fits(type: String) -> bool:
	return size(type) > 0 and used() + size(type) <= ROOM


## A new one of these is in the bag.
static func has(type: String) -> bool:
	return items.any(func(q: Dictionary) -> bool: return q.type == type and q.new)


## From the hands into the bag.
static func stow(i: int) -> bool:
	if i < 0 or i >= Kit.carried.size() or not fits(Kit.carried[i].type):
		return false
	items.append(Kit.carried[i])
	Kit.carried.remove_at(i)
	Kit.chosen = clampi(Kit.chosen, 0, maxi(0, Kit.carried.size() - 1))
	return true


## From the bag into the hands.
static func take(i: int) -> bool:
	if i < 0 or i >= items.size() or Kit.carried.size() >= Kit.CARRY:
		return false
	Kit.carried.append(items[i])
	Kit.chosen = Kit.carried.size() - 1
	items.remove_at(i)
	return true


## A new one from the vehicle's stock.
static func pack(type: String) -> bool:
	if not fits(type) or int(Kit.stock.get(type, 0)) <= 0:
		return false
	Kit.stock[type] -= 1
	items.append({"type": type, "new": true, "bad": {}})
	return true


## A new one goes back to the stock; an old one goes in the scrap.
static func unpack(i: int) -> void:
	var q := items[i]
	if q.new:
		Kit.stock[q.type] = int(Kit.stock.get(q.type, 0)) + 1
	items.remove_at(i)


## Fills up to what is usual, as far as there is room and stock.
static func usual(trade: String) -> void:
	var want := {}
	for k: String in USUAL.get(trade, []):
		want[k] = want.get(k, 0) + 1
	for k: String in want:
		var have := items.filter(func(q: Dictionary) -> bool: return q.type == k and q.new).size()
		for i in int(want[k]) - have:
			if not pack(k):
				break


## Getting on: nobody rides with their hands full. What was in them goes in the bag, or this says why it does not,
## and then nothing has moved.
static func clear_hands() -> String:
	var room := ROOM - used()
	for q in Kit.carried:
		if size(q.type) == 0:
			return "The %s won't fit in the bike's bag. Put it back in the truck, or drive." % Kit.low(q.type)
		room -= size(q.type)
	if room < 0:
		return "The bike's bag is too full for what you're carrying."
	while not Kit.carried.is_empty():
		stow(0)
	return ""


## The stock as it is saved: with the new parts that are out in the bag and in the hands. They are taken out of it again
## when the career is opened. A call in hand starts over then, and what went into it so far is counted too.
static func kept(on_call := false) -> Dictionary:
	var all := Kit.all_told()
	for q in items:
		if q.new:
			all[q.type] = int(all.get(q.type, 0)) + 1
	if on_call:
		for k: String in Kit.used:
			all[k] = int(all.get(k, 0)) + int(Kit.used[k])
	return all


## Whether a call can be done from the bicycle: 1 yes, -1 no, 0 when this trade does not say.
static func suits(trade: String, kind: String) -> int:
	if not LIGHT.has(trade):
		return 0
	return 1 if kind in LIGHT[trade] else -1


## The same in words, for the job page and the phone.
static func says(trade: String, kind: String, vehicle := "truck") -> String:
	match suits(trade, kind):
		1: return "Fine by bike"
		-1: return "Needs the %s" % vehicle
	return ""
