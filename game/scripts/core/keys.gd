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
	["jump", "Jump, hard brake", "Moving", KEY_SPACE, 0],
	["crouch", "Crouch", "Moving", KEY_CTRL, 0],
	["use", "Use, open, get in and out", "Working", KEY_E, 0],
	["work", "Take out, put in, longer tasks", "Working", KEY_F, 0],
	["hands", "Bare hands", "Working", KEY_1, 0],
	["keys", "Keys", "Working", KEY_2, 0],
	["meter", "Meter", "Working", KEY_3, 0],
	["gauge", "Light meter", "Working", KEY_4, 0],
	["next_key", "Next key, put down", "Working", KEY_Q, 0],
	["down", "Come down in the bucket", "Working", KEY_C, 0],
	["torch", "Flashlight", "Working", KEY_L, 0],
	["mop", "Mop up, change the tone", "Working", KEY_R, 0],
	["snack", "Eat or drink", "Working", KEY_X, 0],
	["tablet", "Tablet", "Tablet and help", KEY_TAB, 0],
	["phone", "Phone", "Tablet and help", KEY_P, 0],
	["chat", "Message other players", "Playing together", KEY_ENTER, 0],
	["talk", "Talk to people nearby", "Playing together", KEY_V, 0],
	["talk_radio", "Talk on the radio", "Playing together", KEY_B, 0],
	["map", "Map", "Tablet and help", KEY_M, 0],
	["coach", "Walk me through it", "Tablet and help", KEY_H, 0],
	["go_on", "Next walk-through step", "Tablet and help", KEY_G, 0],
]


## Tells the engine about every key, with the player's own choices in `own`: action to key.
static func set_up(own: Dictionary) -> void:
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
static func title(action: String) -> String:
	return name_of(of(action))


static func name_of(code: int) -> String:
	if code in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_TAB, KEY_SPACE, KEY_ESCAPE] or DisplayServer.get_name() == "headless":
		return OS.get_keycode_string(code)
	return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(code as Key))


## Puts the names of keys where a sentence has {their action}.
static func fill(text: String) -> String:
	if "{" in text:
		for a: Array in LIST:
			text = text.replace("{%s}" % a[0], title(a[0]))
	return text


## The action that already has a key, other than `but`.
static func taken(code: int, but: String) -> String:
	for a: Array in LIST:
		if a[0] != but and of(a[0]) == code:
			return a[0]
	return ""
