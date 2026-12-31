class_name JobMix
extends RefCounted
## Which kind of job comes in next, for every trade. What came lately is much less likely, and so is what is done with the same
## hands: after one switch that was left on, another is no change. What has never come is more likely. In the long run each kind still
## comes as often as its trade says it should: only the order is evened out.
##
## A trade says what can come now and how common each is, asks `pick`, and tells `note` what it has put on the list.

const EVEN := 1.4                   # how evenly a kind comes round: at 1 it is back to its usual odds after its average gap over this
const LEAST := 0.002                # what is left of the odds of one that has only just come
const OVERDUE := 6.0                # and at the most, for one that has been passed over: without it, those with relatives would come too seldom
const KIN := 0.2                    # and of one that is the same work as the last
const NEW := 2.5                    # how much likelier one is that has never come
const PLACES := 14                  # so many places are remembered, to send somebody elsewhere

## Kinds that the player works in the same way, by trade. A kind that is in no list here stands for itself.
const SAME := {
	"signal": [
		["stop_time", "police_flash", "door_flash", "police_manual", "police_off", "controller_off", "breaker", "transfer"], ["card", "card_dirty", "card_wrong"],
		["ls_open", "ls_short", "controller_dead", "supply", "supply_weak", "contactor", "monitor", "relay_open", "relay_flash", "flasher", "surge", "evp_dead", "rail_stuck", "det_card"],
		["yellow", "ped", "walk_short", "split", "passage", "bike_min", "rail_short"],
		["clock", "free_run"], ["max_recall", "ped_recall", "omit", "loop"],
		["led", "led_part", "walk_led", "walk_half", "count_dark", "count_wrong", "relamp", "relamp_all"],
		["turned", "cam_aim", "radar_aim", "zones", "cam_dirty"], ["cam_dead", "fish_dead", "radar_dead", "puck_flat", "puck_hub"],
		["button_dead", "button_stuck", "button_wire"], ["splice", "ground"], ["head", "walk_head", "housings"],
		["fl_dead", "fl_lens", "sz_lamp", "st_lamp", "rb_half"], ["fl_turned", "sz_aim", "st_twist"],
		["sz_battery", "st_battery", "rb_battery", "bbs"], ["sz_dirty", "sz_panel", "st_panel", "rb_panel"], ["sz_unit", "st_unit", "st_stuck", "rb_on"],
		["sz_clock", "sz_step", "sz_always", "sz_plan", "sz_calendar", "rb_link"], ["rb_button", "rb_stuck"],
	],
	"fire": [
		["elight_battery", "el_charger", "el_90", "batteries"], ["el_lamp", "ex_dark"], ["el_aim", "ex_arrow", "ex_blocked", "ex_missing"], ["el_breaker", "ac_power"], ["el_switched", "zone_disabled"],
		["nac_dead", "nac_open", "device_missing"], ["ground"], ["valve_closed", "pull_latched"],
	],
	"power": [
		["light_lamp", "light_led", "light_ballast", "light_driver", "light_violet"], ["light_day", "light_cycle"], ["light_fuse", "light_street", "light_block"], ["squirrel", "recloser", "tree"], ["tx_dead", "tx_over"], ["wire_down", "neutral"],
	],
	"water": [["break", "leak", "valve_shut"], ["hydrant_hit", "hydrant_seat"], ["curb_shut", "meter_stuck"], ["rusty", "flow_test"]],
	"paving": [["pothole", "trench", "manhole"], ["overlay", "mill_fill"], ["screed_fuse", "screed_igniter"]],
	"sanitation": [["trash", "recycling", "dumpsters", "bulky"], ["jam", "latch", "slow", "hose", "stow", "air"]],
	"bus": [["run", "short", "full"]],
	"road": [["pothole", "potholes"], ["crosswalk", "stencil", "centre", "lanes"], ["cracks", "loopcut"], ["debris", "signdown"]],
	"snow": [["priority", "storm"], ["hill", "brine"], ["hydrant", "stop", "drain"]],
	"sweep": [["route", "leaves", "alley", "bikes"], ["curve", "thaw", "spill"], ["drains", "inlets", "flood"], ["service", "pretrip"]],
	"tow": [["battery", "starter", "fuel", "flat", "lockout"], ["illegal", "bike", "blocking"], ["crash", "crash2", "pole"], ["stuck", "rollover"]],
	"radio": [
		["plug_order", "plug_scan", "plug_alias", "plug_controls", "plug_group", "plug_nac", "plug_id", "plug_key", "plug_emergency", "wrong_tone", "bricked"], ["car_coax", "car_whip", "car_fuse"],
		["rectifier", "battery"], ["generator_fuel", "generator_battery"], ["wet_jumper", "crushed_coax", "arrestor", "rust"], ["door_wire", "door_lock"], ["amp", "base_station", "tower_amp"], ["cavity", "duplexer"], ["gps", "clock_slip"], ["fibre_cut", "dish"],
	],
	"cell": [["small_breaker", "breaker"], ["small_modem", "radio"], ["filter", "fan"], ["gen_fuel", "gen_battery"], ["rectifier", "battery"], ["fibre_dirty", "fibre_cut"], ["vswr", "pim"]],
	"engine": [["room_fire", "car_fire"], ["false_alarm", "pipe"]],
	"medic": [["chest", "arrest"], ["asthma", "allergy", "overdose"], ["fall", "worker", "crash"]],
	"police": [["dark", "flagger", "gates", "letout", "school"]],
	"zone": [["onelane", "flag", "flag_busy"], ["shift", "lane"], ["walk", "shoulder"], ["inspect", "takedown"]],
	"parking": [["hydrant", "bus", "driveway", "double", "access"], ["limit", "marks", "meters"], ["round", "clean"]],
	"metro": [["first", "trip", "round"], ["door", "brake", "power", "alarm"], ["held", "slow"], ["relief", "weft"]],
}

var _kin := {}                      # kind: number of the list it is in
var _pools := {}                    # what is drawn from: {n: how many have come, last: {kind: when}}
var _been: Array = []               # numbers of the places, the latest last
var _latest := ""


func _init(trade := "") -> void:
	var l: Array = SAME.get(trade, [])
	for i in l.size():
		for k: String in l[i]:
			_kin[k] = i


func clear() -> void:
	_pools = {}
	_been = []
	_latest = ""


func _pool(name_: String) -> Dictionary:
	return _pools.get_or_add(name_, {"n": 0, "last": {}})


## How likely each of these is next: {kind: weight}. `common` is (kind) -> how common it is, 1 where nothing is said.
func odds(kinds: Array, common := Callable(), pool := "") -> Dictionary:
	var p := _pool(pool)
	var w := {}
	var total := 0.0
	var family := {}
	var last := {}
	for k: String in kinds:
		w[k] = maxf(0.0, float(common.call(k))) if common.is_valid() else 1.0
		total += w[k]
		if _kin.has(k):
			family[_kin[k]] = float(family.get(_kin[k], 0.0)) + w[k]
	# Also one that can't come now counts as the last of its family.
	for k: String in p.last:
		if _kin.has(k):
			last[_kin[k]] = maxi(int(last.get(_kin[k], -1)), int(p.last[k]))
	for k: String in kinds:
		var f := NEW
		if p.last.has(k):
			f = clampf(pow((p.n - p.last[k]) * w[k] / maxf(total, 0.001) * EVEN, 3.0), LEAST, OVERDUE)
		if _kin.has(k) and last.has(_kin[k]):
			var x := clampf((p.n - last[_kin[k]]) * family[_kin[k]] / maxf(total, 0.001) * EVEN, 0.0, 1.0)
			f *= lerpf(KIN, 1.0, x * x)
		w[k] *= f
	return w


## One of these kinds, or "" when there are none.
func pick(kinds: Array, rng: RandomNumberGenerator, common := Callable(), pool := "") -> String:
	var w := odds(kinds, common, pool)
	var at: float = rng.randf() * w.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	var out := ""
	for k: String in w:
		if w[k] > 0.0:
			out = k
			at -= w[k]
			if at <= 0.0:
				break
	return out if out != "" or kinds.is_empty() else str(kinds[rng.randi() % kinds.size()])


## It has come: it is on the list. The numbers are kept small, however long the career.
func note(kind: String, pool := "") -> void:
	var p := _pool(pool)
	p.n = int(p.n) + 1
	p.last[kind] = p.n


## The player has it in hand. That may be long after it came in, and it is what they remember.
func done(kind: String, pool := "") -> void:
	var p := _pool(pool)
	p.last[kind] = p.n
	if pool == "":
		_latest = kind


## The kind that was in hand last.
func latest() -> String:
	return _latest


## Somebody has been sent to a place.
func went(id: int) -> void:
	_been.erase(id)
	_been.append(id)
	if _been.size() > PLACES:
		_been.pop_front()


## Those of these places where nobody has been lately, or all of them when that is none. `number` is (place) -> id.
func elsewhere(list: Array, number: Callable) -> Array:
	var out := list.filter(func(q: Variant) -> bool: return int(number.call(q)) not in _been)
	return out if not out.is_empty() else list


# ---------------------------------------------------------------- kept with the career

func pack() -> Dictionary:
	return {"pools": _pools.duplicate(true), "been": _been.duplicate(), "latest": _latest}


## An older save has none, and one that somebody has written into counts only as far as it makes sense.
func bring_back(d: Variant) -> void:
	clear()
	if not d is Dictionary:
		return
	var pools: Variant = d.get("pools")
	for name_: Variant in pools if pools is Dictionary else {}:
		var q: Variant = pools[name_]
		if not (name_ is String and name_.length() < 40 and q is Dictionary and _whole(q.get("n")) and q.get("last") is Dictionary):
			continue
		var p := _pool(name_)
		p.n = int(q.n)
		for k: Variant in q.last:
			if k is String and k.length() < 40 and p.last.size() < 400 and _whole(q.last[k]) and int(q.last[k]) <= p.n:
				p.last[k] = int(q.last[k])
	if d.get("latest") is String and d.latest.length() < 40:
		_latest = d.latest
	for id: Variant in d.get("been") if d.get("been") is Array else []:
		if _whole(id):
			went(int(id))


static func _whole(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v) and v >= 0 and v < 1e9
