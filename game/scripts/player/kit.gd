class_name Kit
extends RefCounted
## What the technician carries and what the truck has left. Parts keep what is wrong with them, so a
## bad load switch moved to another socket takes its fault along.

const CARRY := 6
static var PARTS := {
	"load_switch": ["Load switch", 45, 6], "flasher": ["Flasher", 38, 2], "relay": ["Flash transfer relay", 24, 4],
	"supply": ["Cabinet power supply", 420, 1], "controller": ["Shelf controller", 2900, 1], "controller_rack": ["Rack controller, 2070", 3300, 1], "monitor": ["Malfunction monitor", 1150, 1],
	"contactor": ["Signal contactor", 85, 1], "surge": ["Surge protector", 160, 1], "detector_card": ["Detector card", 180, 3],
	"video_card": ["Video detector card", 1450, 1], "radar_card": ["Radar card", 980, 1], "hub_card": ["Radio hub card", 1100, 1],
	"det_camera": ["Detection camera", 890, 1], "det_thermal": ["Thermal camera", 2900, 1], "det_hybrid": ["Camera and radar unit", 3400, 1], "det_fisheye": ["Overhead camera", 3800, 1],
	"det_radar": ["Radar unit", 3100, 1], "det_puck": ["Wireless road sensor", 420, 4], "det_hub": ["Radio hub", 1650, 1], "det_motion": ["Motion unit", 540, 1],
	"evp_card": ["Preemption card", 640, 1], "evp_detector": ["Preemption detector", 310, 1], "rail_relay": ["Railroad interconnect relay", 58, 1],
	"led_red_ball": ["Red ball LED module", 62, 3], "led_yellow_ball": ["Yellow ball LED module", 66, 2], "led_green_ball": ["Green ball LED module", 78, 3],
	"led_red_arrow": ["Red arrow LED module", 64, 2], "led_yellow_arrow": ["Yellow arrow LED module", 66, 2], "led_green_arrow": ["Green arrow LED module", 72, 2],
	"led_red_bike": ["Red bicycle LED module", 74, 1], "led_yellow_bike": ["Yellow bicycle LED module", 74, 1], "led_green_bike": ["Green bicycle LED module", 82, 1],
	"head_ball": ["Round-lens signal head", 340, 2], "head_arrow": ["Left arrow signal head", 360, 1], "head_five": ["Five-light signal head", 560, 1], "head_four": ["Four-arrow signal head", 470, 1],
	"head_flash_left": ["Flashing left arrow signal head", 380, 1], "head_flash_right": ["Flashing right arrow signal head", 380, 1], "head_walk": ["Walk signal head", 290, 1],
	"ped_module": ["Pedestrian LED module", 140, 2], "strips": ["Backplate strips", 38, 4], "push_button": ["Pedestrian push button", 95, 2], "splice": ["Splice kit", 12, 6], "filter": ["Air filter", 9, 6],
	"solar_battery": ["Solar battery", 95, 2], "solar_panel": ["Solar panel", 180, 1], "solar_unit": ["Beacon controller", 410, 1], "led_beacon": ["Amber beacon module", 88, 2],
	"led_stop": ["Red beacon module", 92, 2], "sign_led": ["STOP sign with LEDs", 780, 1], "rapid_bar": ["Crossing light bar", 260, 1],
}
const KEYS := ["No. 2 cabinet key", "Police panel key", "P-17 padlock key"]
const TOOLS := ["hands", "keys", "meter"]

static var carried: Array[Dictionary] = []
static var stock := {}              # what the vehicle has: only the parts of this trade
static var sorts: Array = []        # the parts of this trade; empty for all in the table
static var chosen := 0
static var tool := "hands"
static var key := 0
static var spent := 0.0
static var used := {}               # new parts that went into the job in hand: they come back if it starts over


## What a key is called in the middle of a sentence: "the police panel key", but "the P-17 padlock key".
static func key_name(k: int) -> String:
	var name_: String = KEYS[k]
	var first := name_.get_slice(" ", 0)
	return name_ if first.to_upper() == first or first.ends_with(".") or first.contains("-") else name_.left(1).to_lower() + name_.substr(1)


static func reset() -> void:
	carried.clear()
	BikeBag.items.clear()
	stock.clear()
	for k: String in PARTS if sorts.is_empty() else sorts:
		stock[k] = PARTS[k][2]
	chosen = 0
	tool = "hands"
	begin_job()


## Nothing has been used yet.
static func begin_job() -> void:
	spent = 0.0
	used.clear()


static func use_up(type: String, n := 1) -> void:
	used[type] = int(used.get(type, 0)) + n


## A new part that went in and came out again as good as it was: it goes back on the truck, and nobody pays for it.
static func give_back(type: String) -> void:
	stock[type] = int(stock.get(type, 0)) + 1
	spent = maxf(0.0, spent - PARTS[type][1])
	used[type] = maxi(0, int(used.get(type, 0)) - 1)


## What comes by the can or the pair, inside a sentence.
const BY := {"sign_led": "STOP sign with LEDs", "strips": "set of backplate strips", "tack_can": "can of tack coat", "hot_mix": "load of hot mix", "joint_seal": "can of joint sealer", "crack_seal": "block of crack sealer",
	"r_cable": "reel of main antenna cable", "panel_battery": "pair of panel batteries",
	"chlorine": "jug of chlorine and swabs", "patch": "bag of cold patch", "meter_gaskets": "set of meter gaskets",
	"connector": "set of service connectors", "r_wire": "roll of alarm wire and mesh"}


## A part's name inside a sentence. A size comes before it, and what else the list says of it is left out.
static func low(type: String) -> String:
	if BY.has(type):
		return BY[type]
	var said := str(PARTS[type][0])
	if ", " in said:
		var more := said.get_slice(", ", 1)
		said = said.get_slice(", ", 0)
		if more.left(1).is_valid_int():
			said = more.replace(" inch", "-inch").replace(" amperes", "-amp").replace(" amp", "-amp") + " " + said
	var n := said.to_lower().replace("led ", "LED ").replace("kva", "kVA")
	return n.replace("rf ", "RF ") if n.begins_with("rf ") else (n.replace("iv ", "IV ") if n.begins_with("iv ") else n)


## The name of something with its article in front: an LED driver, a relay.
static func an(name_: String) -> String:
	var spelled := name_.left(name_.find(" ")) if " " in name_ else name_
	var vowel := name_.left(1).to_lower() in ["a", "e", "i", "o", "u"]
	if spelled.length() > 1 and spelled == spelled.to_upper() and spelled.to_lower() != spelled:
		vowel = name_.left(1) in ["A", "E", "F", "H", "I", "L", "M", "N", "O", "R", "S", "X"]
	if name_.left(1) == "8" or spelled.get_slice("-", 0) in ["11", "18"]:
		vowel = true
	return ("an " if vowel else "a ") + name_


static func a(type: String) -> String:
	return an(low(type))


static func title(item: Dictionary) -> String:
	return PARTS[item.type][0] + (", " + HeadSwap.PAINTS[item.spec.body].to_lower() if item.has("spec") else "") + ("" if item.new else (" (taken out)" if not item.has("tested") else (" (tested, good)" if item.tested else " (tested, bad)")))


## `spec`: how a signal head was asked for, see HeadSwap.
static func load_up(type: String, spec := {}) -> bool:
	if carried.size() >= CARRY or stock.get(type, 0) <= 0:
		return false
	stock[type] -= 1
	carried.append({"type": type, "new": true, "bad": {}})
	if HeadSwap.type_of(type) != "":
		carried[-1].spec = HeadSwap.clean(spec, HeadSwap.type_of(type))
	chosen = carried.size() - 1
	return true


static func put_back(i: int) -> void:
	var item: Dictionary = carried[i]
	if item.new:
		stock[item.type] += 1
	carried.remove_at(i)
	chosen = clampi(chosen, 0, maxi(0, carried.size() - 1))


## What the truck has, with the new parts now in the hand put back in it: this is what is kept between sessions.
static func all_told() -> Dictionary:
	var out := stock.duplicate()
	for c in carried:
		if c.new:
			out[c.type] = out.get(c.type, 0) + 1
	return out


static func has(type: String) -> bool:
	for c in carried:
		if c.type == type:
			return true
	return false


## The sort of part in the hand, or "".
static func in_hand() -> String:
	return str(carried[chosen].type) if chosen < carried.size() else ""


## The part to fit: the one in the hand if it is the right sort, else a new one, else any.
static func draw(type: String) -> Dictionary:
	var i := -1
	if chosen < carried.size() and carried[chosen].type == type:
		i = chosen
	else:
		for k in carried.size():
			if carried[k].type == type and (i < 0 or carried[k].new):
				i = k
	if i < 0:
		return {}
	var item: Dictionary = carried[i]
	carried.remove_at(i)
	chosen = clampi(chosen, 0, maxi(0, carried.size() - 1))
	if item.new:
		spent += PARTS[type][1]
		use_up(type)
	return item


static func take_out(type: String, bad: Dictionary) -> bool:
	if carried.size() >= CARRY:
		return false
	carried.append({"type": type, "new": false, "bad": bad})
	# A new one in the bag is what goes in next; with none, the one just pulled is in the hand.
	chosen = carried.size() - 1
	for i in carried.size():
		if carried[i].type == type and carried[i].new:
			chosen = i
			break
	return true
