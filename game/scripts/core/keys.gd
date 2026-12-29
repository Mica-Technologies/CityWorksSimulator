class_name Keys
extends RefCounted
## The keys: what each is for, what it is set to, and how it is called in a sentence.

## [action, what it does, the group it is listed under, its key, a second key that always works].
const LIST := [
	["forward", "Walk or drive forward", "Moving", KEY_W, KEY_UP],
	["back", "Walk or drive back, brake", "Moving", KEY_S, KEY_DOWN],
	["left", "Step or steer left", "Moving", KEY_A, KEY_LEFT],
	["right", "Step or steer right", "Moving", KEY_D, KEY_RIGHT],
	["run", "Run", "Moving", KEY_SHIFT, 0],
	["jump", "Jump, brake hard", "Moving", KEY_SPACE, 0],
	["crouch", "Crouch", "Moving", KEY_CTRL, 0],
	["handbrake", "Handbrake", "Driving", KEY_SHIFT, 0],
	["use", "Use, open, get in and out", "Working", KEY_E, 0],
	["work", "Take out, put in, longer tasks", "Working", KEY_F, 0],
	["hands", "Bare hands", "Working", KEY_1, 0],
	["keys", "Keys, or your second tool", "Working", KEY_2, 0],
	["meter", "Meter, or your third tool", "Working", KEY_3, 0],
	["gauge", "Light meter, or your fourth tool", "Working", KEY_4, 0],
	["next_key", "Next key, put down", "Working", KEY_Q, 0],
	["down", "Come down, climb out, air mask", "Working", KEY_C, 0],
	["torch", "Flashlight", "Working", KEY_L, 0],
	["mop", "Mop up, open a lid, change a setting", "Working", KEY_R, 0],
	["snack", "Eat or drink", "Working", KEY_X, 0],
	["tablet", "Tablet", "Tablet and help", KEY_TAB, 0],
	["phone", "Phone", "Tablet and help", KEY_P, 0],
	["map", "Map", "Tablet and help", KEY_M, 0],
	["minimap", "Show or hide the small map", "Tablet and help", KEY_0, 0],
	["coach", "Walk me through it", "Tablet and help", KEY_H, 0],
	["go_on", "Next walk-through step", "Tablet and help", KEY_G, 0],
	["chat", "Message other players", "Playing together", KEY_ENTER, 0],
	["talk", "Talk to people nearby", "Playing together", KEY_V, 0],
	["talk_radio", "Talk on the radio", "Playing together", KEY_B, 0],
	["siren", "Lights, siren, off", "Ambulance", KEY_T, 0],
	["police_stop", "Hand up: stop", "Directing traffic", KEY_1, 0],
	["police_go", "Wave on: go", "Directing traffic", KEY_2, 0],
	["police_hold", "Go, but left turns wait", "Directing traffic", KEY_3, 0],
	["police_walk", "Wave people across", "Directing traffic", KEY_4, 0],
	["police_whistle", "Whistle", "Directing traffic", KEY_Z, 0],
	["desk_answer", "Answer the next call", "Dispatcher's desk", KEY_A, 0],
	["desk_emergency", "Priority: emergency", "Dispatcher's desk", KEY_1, 0],
	["desk_urgent", "Priority: urgent", "Dispatcher's desk", KEY_2, 0],
	["desk_routine", "Priority: routine", "Dispatcher's desk", KEY_3, 0],
	["desk_send", "Send the units you chose", "Dispatcher's desk", KEY_S, 0],
	["police_lights", "Light bar", "Patrol car", KEY_J, 0],
	["police_siren", "Siren", "Patrol car", KEY_T, 0],
	["police_board", "Message board", "Patrol car", KEY_N, 0],
	["engine_lights", "Warning lights", "Fire engine", KEY_1, 0],
	["engine_siren", "Siren: wail, yelp, off", "Fire engine", KEY_2, 0],
	["engine_horn", "Air horn", "Fire engine", KEY_F, 0],
	["plow_blade", "Blade down, up", "Snow plow", KEY_R, 0],
	["plow_press", "Down pressure", "Snow plow", KEY_T, 0],
	["plow_left", "Throw left", "Snow plow", KEY_COMMA, 0],
	["plow_right", "Throw right", "Snow plow", KEY_PERIOD, 0],
	["plow_wing", "Wing", "Snow plow", KEY_Y, 0],
	["plow_scraper", "Scraper", "Snow plow", KEY_U, 0],
	["plow_spread", "Spreader", "Snow plow", KEY_O, 0],
	["plow_rate", "Salt rate", "Snow plow", KEY_K, 0],
	["plow_wide", "One lane or two", "Snow plow", KEY_N, 0],
	["plow_sand", "Salt or sand mix", "Snow plow", KEY_J, 0],
	["plow_brine", "Brine", "Snow plow", KEY_I, 0],
	["sweep_brooms", "Brooms down, up", "Street sweeper", KEY_R, 0],
	["sweep_head", "Pickup head down, up", "Street sweeper", KEY_T, 0],
	["sweep_fan", "Fan", "Street sweeper", KEY_Y, 0],
	["sweep_water", "Water", "Street sweeper", KEY_U, 0],
	["sweep_tip", "Tip the hopper", "Street sweeper", KEY_O, 0],
	["bus_front", "Front door", "Bus", KEY_O, 0],
	["bus_rear", "Rear door", "Bus", KEY_I, 0],
	["bus_kneel", "Kneel", "Bus", KEY_K, 0],
	["bus_ramp", "Ramp", "Bus", KEY_J, 0],
	["bus_left", "Left signal", "Bus", KEY_Z, 0],
	["bus_right", "Right signal", "Bus", KEY_C, 0],
	["bus_hazards", "Hazards", "Bus", KEY_Y, 0],
	["bus_park", "Parking brake", "Bus", KEY_U, 0],
	["bus_horn", "Horn", "Bus", KEY_N, 0],
	["bus_call", "Call the garage", "Bus", KEY_T, 0],
	["tow_slide_out", "Bed back, boom out", "Tow truck", KEY_I, 0],
	["tow_slide_in", "Bed forward, boom in", "Tow truck", KEY_K, 0],
	["tow_tilt_up", "Bed or boom up", "Tow truck", KEY_U, 0],
	["tow_tilt_down", "Bed or boom down", "Tow truck", KEY_J, 0],
	["tow_winch_in", "Winch in", "Tow truck", KEY_Y, 0],
	["tow_winch_out", "Winch out", "Tow truck", KEY_N, 0],
	["tow_reach_out", "Wheel-lift out", "Tow truck", KEY_O, 0],
	["tow_reach_in", "Wheel-lift in", "Tow truck", KEY_PERIOD, 0],
	["tow_lift_up", "Wheel-lift up", "Tow truck", KEY_PAGEUP, 0],
	["tow_lift_down", "Wheel-lift down", "Tow truck", KEY_PAGEDOWN, 0],
	["tow_lights", "Light bar", "Tow truck", KEY_T, 0],
	["trash_pto", "Pump", "Garbage truck", KEY_T, 0],
	["trash_pack", "Pack", "Garbage truck", KEY_U, 0],
	["trash_reverse", "Reverse the packer", "Garbage truck", KEY_O, 0],
	["trash_stop", "Stop the packer", "Garbage truck", KEY_Z, 0],
	["trash_throttle", "Fast idle", "Garbage truck", KEY_Y, 0],
	["trash_key", "Tailgate key", "Garbage truck", KEY_K, 0],
	["trash_gate_up", "Tailgate up", "Garbage truck", KEY_PAGEUP, 0],
	["trash_gate_down", "Tailgate down", "Garbage truck", KEY_PAGEDOWN, 0],
	["trash_eject_out", "Blade out", "Garbage truck", KEY_HOME, 0],
	["trash_eject_in", "Blade in", "Garbage truck", KEY_END, 0],
	["trash_horn", "Horn", "Garbage truck", KEY_N, 0],
	["trash_beacon", "Beacon", "Garbage truck", KEY_J, 0],
	["trash_watch", "Watch the packer", "Garbage truck", KEY_I, 0],
	["arm_out", "Arm out", "Garbage truck, side arm", KEY_KP_6, 0],
	["arm_in", "Arm in", "Garbage truck, side arm", KEY_KP_4, 0],
	["arm_up", "Lift", "Garbage truck, side arm", KEY_KP_8, 0],
	["arm_down", "Lower", "Garbage truck, side arm", KEY_KP_2, 0],
	["arm_grip", "Grip", "Garbage truck, side arm", KEY_KP_0, 0],
	["arm_let_go", "Let go", "Garbage truck, side arm", KEY_KP_PERIOD, 0],
	["arms_up", "Arms up", "Garbage truck, front arms", KEY_KP_8, 0],
	["arms_down", "Arms down", "Garbage truck, front arms", KEY_KP_2, 0],
	["forks_back", "Forks back", "Garbage truck, front arms", KEY_KP_6, 0],
	["forks_forward", "Forks forward", "Garbage truck, front arms", KEY_KP_4, 0],
	["train_power", "Handle: more power", "Metro train", KEY_W, KEY_UP],
	["train_brake", "Handle: more brake", "Metro train", KEY_S, KEY_DOWN],
	["train_left", "Left doors (hold)", "Metro train", KEY_A, KEY_LEFT],
	["train_right", "Right doors (hold)", "Metro train", KEY_D, KEY_RIGHT],
	["train_stop", "Emergency brake", "Metro train", KEY_SPACE, 0],
	["train_horn", "Horn", "Metro train", KEY_R, 0],
	["train_stand", "Stand up", "Metro train", KEY_C, 0],
]
## Groups that are only for one vehicle. The same key may do something else in another one.
const VEHICLES := ["Ambulance", "Patrol car", "Fire engine", "Snow plow", "Street sweeper", "Bus", "Tow truck", "Garbage truck", "Garbage truck, side arm", "Garbage truck, front arms", "Metro train"]
## Those of anything with four wheels.
const DRIVING := "Driving"
## Those whose keys also work from beside the vehicle.
const BESIDE := ["Ambulance", "Tow truck"]
## What does nothing at the wheel, so a key of the plow, the bus or the garbage truck may be the same.
const ON_FOOT := ["run", "crouch", "work", "hands", "keys", "meter", "gauge", "next_key", "down", "mop"]
## What does nothing in the seat of a train either: it is on rails.
const SEATED := ["forward", "back", "left", "right", "jump"]

## What an officer who directs traffic does by hand. The keys that pick a tool wait until they are done.
const BY_HAND := "Directing traffic"
const TOOL_KEYS := ["hands", "keys", "meter", "gauge"]

## The console of the dispatcher is a page: while it is open only these work besides its own keys.
const DESK := "Dispatcher's desk"
const AT_DESK := ["tablet", "talk", "talk_radio"]

## What a key does where that depends on the trade, for the settings: action -> [who, what]. The tools are not here:
## each trade names its own.
const USES := {
	"work": [["Every trade", "Longer jobs, held down"], ["Paving", "Start and stop the machine you're on"], ["Work zone crew", "Turn the paddle"], ["Police traffic detail", "Clock a car with the radar"], ["On the bicycle", "Ring the bell"]],
	"next_key": [["Every trade", "Put down what you're holding"], ["Traffic signals", "Next key on the ring"], ["Work zone crew", "While flagging, call the far end on the radio"]],
	"down": [["Traffic signals and Power company", "Bring the bucket down"], ["Radio technician and Cell technician", "Climb down"], ["Paving", "Climb off the machine"], ["Paramedic", "Climb out of the back of the ambulance"], ["Firefighter", "Air mask on or off"]],
	"mop": [["Life safety", "Mop up water, or change the sound of a horn"], ["Sanitation", "Open a cart's lid, or tip a light cart by hand"], ["Firefighter", "Switch the nozzle between fog and a straight stream"]],
}

## Keys whose own names are long or odd.
const SHORT := {KEY_COMMA: ",", KEY_PERIOD: ".", KEY_PAGEUP: "PgUp", KEY_PAGEDOWN: "PgDn", KEY_KP_0: "Num 0", KEY_KP_1: "Num 1", KEY_KP_2: "Num 2", KEY_KP_3: "Num 3", KEY_KP_4: "Num 4", KEY_KP_5: "Num 5", KEY_KP_6: "Num 6", KEY_KP_7: "Num 7", KEY_KP_8: "Num 8", KEY_KP_9: "Num 9", KEY_KP_PERIOD: "Num .", KEY_F33: "Middle mouse", KEY_F34: "Mouse 4", KEY_F35: "Mouse 5"}
## The buttons of a mouse that mean nothing by themselves. Each counts as a key no keyboard has, so that it can be chosen
## like any other: `Pad` hands it on as that.
const MICE := {MOUSE_BUTTON_MIDDLE: KEY_F33, MOUSE_BUTTON_XBUTTON1: KEY_F34, MOUSE_BUTTON_XBUTTON2: KEY_F35}

const WAYS := ["move", "drive", "steer", "look_with", "left_mouse", "zoom", "click", "step_back", "wheel"]

static var times := 0               # goes up when the keys change: what shows them looks at it


## Tells the engine about every key, with the player's own choices in `own`: action to key.
static func set_up(own: Dictionary) -> void:
	times += 1
	for a: Array in LIST:
		if InputMap.has_action(a[0]):
			InputMap.action_erase_events(a[0])
		else:
			InputMap.add_action(a[0])
		for k: int in [int(own.get(a[0], a[3])), a[4]]:
			if k:
				var e := InputEventKey.new()
				e.physical_keycode = k as Key
				InputMap.action_add_event(a[0], e)


static func of(action: String) -> int:
	var l := InputMap.action_get_events(action)
	return (l[0] as InputEventKey).physical_keycode if not l.is_empty() else 0


## The name on the key, on this computer's keyboard.
## While a controller is in hand it is the button that does it.
static func title(action: String) -> String:
	return Pad.title(action) if Pad.on else name_of(of(action))


## Two keys that go together, or the one stick that does for both.
static func both(a: String, b: String) -> String:
	var one := title(a)
	return one if title(b) == one else one + " " + title(b)


## What is not a key of its own, by name in a sentence: {move} and so on.
static func _way(word: String) -> String:
	match word:
		"move": return title("forward") if Pad.on else "%s %s %s %s" % [title("forward"), title("left"), title("back"), title("right")]
		"drive": return "%s %s" % [Pad.trigger(true), Pad.trigger(false)] if Pad.on else both("forward", "back")
		"steer": return both("left", "right")
		"look_with": return "the right stick" if Pad.on else "the mouse"
		"left_mouse": return Pad.trigger(true) if Pad.on else "the left mouse button"
		"zoom": return Pad.trigger(false) if Pad.on else "Right mouse"
		"click": return Pad.title("use") if Pad.on else "Click"
		"step_back": return Pad.called(JOY_BUTTON_B) if Pad.on else "Right click"
		"wheel": return "D-pad left, right" if Pad.on else "Wheel"
	return ""


static func name_of(code: int) -> String:
	if SHORT.has(code):
		return SHORT[code]
	if code in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_TAB, KEY_SPACE, KEY_ESCAPE] or DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(code)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code as Key))


## Puts the names of keys where a sentence has {their action}.
static func fill(text: String) -> String:
	if "{" in text:
		text = text.replace("{engine}", Maps.yours("Engine"))
		for word: String in WAYS:
			if "{%s}" % word in text:
				text = text.replace("{%s}" % word, _way(word))
		for a: Array in LIST:
			var at := "{%s}" % a[0]
			if at in text:
				text = text.replace(at, title(a[0]))
	return text


## The action that already has a key, other than `but`, and gets in its way.
static func taken(code: int, but: String) -> String:
	var mine: Array = []
	for a: Array in LIST:
		if a[0] == but:
			mine = a
	for a: Array in LIST:
		if a[0] != but and of(a[0]) == code and (mine.is_empty() or _meet(a, mine)):
			return a[0]
	return ""


## Whether two actions of LIST can be wanted at the same moment.
static func _meet(a: Array, b: Array) -> bool:
	var g: String = a[2]
	var h: String = b[2]
	if DESK in [g, h]:
		return g == h or a[0] in AT_DESK or b[0] in AT_DESK
	if g != h and BY_HAND in [g, h]:
		return not (g in VEHICLES or h in VEHICLES or a[0] in TOOL_KEYS or b[0] in TOOL_KEYS)
	if g != h and DRIVING in [g, h]:
		return not ("Metro train" in [g, h] or a[0] in ON_FOOT or b[0] in ON_FOOT or DESK in [g, h] or BY_HAND in [g, h])
	if g == h or not (g in VEHICLES or h in VEHICLES):
		return true
	if g in VEHICLES and h in VEHICLES:
		return "Garbage truck" in [g, h] and g.begins_with("Garbage") and h.begins_with("Garbage")
	if "Metro train" in [g, h] and (a[0] in SEATED or b[0] in SEATED):
		return false
	return g in BESIDE or h in BESIDE or not (a[0] in ON_FOOT or b[0] in ON_FOOT)
