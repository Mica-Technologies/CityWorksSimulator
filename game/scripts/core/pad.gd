class_name Pad
extends CanvasLayer
## A game controller. What it does is handed on as the key or the mouse move it stands for, so whatever works by
## keyboard and mouse works by controller, on the screens of the devices too. The sticks and the triggers are smooth.
## The keys that have no button of their own are on a list at the side: the D-pad down opens it.
##
## It does nothing in a frame unless a stick, a trigger or the D-pad is being held.

enum { PLAY, CLOSE, MENU }

const MORE := JOY_BUTTON_DPAD_DOWN
## [button, what it does until the player changes it].
const FREE := [[JOY_BUTTON_A, "use"], [JOY_BUTTON_X, "work"], [JOY_BUTTON_B, "next_key"], [JOY_BUTTON_Y, "jump"], [JOY_BUTTON_LEFT_STICK, "run"], [JOY_BUTTON_RIGHT_STICK, "crouch"], [JOY_BUTTON_DPAD_UP, "torch"]]
const TOOLS := ["hands", "keys", "meter", "gauge"]
const MOVES := {"forward": 1, "back": 1, "left": 0, "right": 0, "train_power": 1, "train_brake": 1, "train_left": 0, "train_right": 0}
## What the buttons are called on the three kinds of controller there are.
const NAMES := {
	JOY_BUTTON_A: ["A", "Cross", "B"], JOY_BUTTON_B: ["B", "Circle", "A"], JOY_BUTTON_X: ["X", "Square", "Y"], JOY_BUTTON_Y: ["Y", "Triangle", "X"],
	JOY_BUTTON_LEFT_SHOULDER: ["LB", "L1", "L"], JOY_BUTTON_RIGHT_SHOULDER: ["RB", "R1", "R"], JOY_BUTTON_BACK: ["View", "Create", "Minus"], JOY_BUTTON_START: ["Menu", "Options", "Plus"],
	JOY_BUTTON_LEFT_STICK: ["Left stick in", "L3", "Left stick in"], JOY_BUTTON_RIGHT_STICK: ["Right stick in", "R3", "Right stick in"],
	JOY_BUTTON_DPAD_UP: ["D-pad up", "D-pad up", "D-pad up"], JOY_BUTTON_DPAD_DOWN: ["D-pad down", "D-pad down", "D-pad down"],
}
const TRIGGERS := [["LT", "RT"], ["L2", "R2"], ["ZL", "ZR"]]
## The keys that belong to what a trade drives or works at.
const OWN := {"medic": ["Ambulance"], "police": ["Patrol car", "Directing traffic"], "engine": ["Fire engine"], "snow": ["Snow plow"], "sweep": ["Street sweeper"], "bus": ["Bus"], "tow": ["Tow truck"], "sanitation": ["Garbage truck", "Garbage truck, side arm", "Garbage truck, front arms"], "metro": ["Metro train"], "dispatch": ["Dispatcher's desk"]}
const LOOK := 950.0                 # how far a stick held all the way moves the view in a second, as a mouse would
const POINT := 900.0
const ROWS := 9

static var on := false              # the controller was used last: prompts name its buttons

var game: Game
var _axis := {}                      # axis -> how far it is held, with the middle taken out
var _held := {}                      # button -> the events that let go of what it holds
var _pushed := {}                    # movement action -> held by a stick
var _again := 0.0                    # until a held direction in a menu moves once more
var _way := Vector2i.ZERO
var _cross := Vector2i.ZERO          # the D-pad
var _tilted := false                 # the D-pad is a stick, while something is written
var _points := false                 # the pointer was moved last, not the marked button
var _at := Vector2.INF
var _warped := -10000
var _scrolled := 0.0
var _panel := PanelContainer.new()
var _list := VBoxContainer.new()
var _rows: Array = []
var _row := 0
var board := Letters.new()


func _ready() -> void:
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)
	Input.joy_connection_changed.connect(_plugged)
	_panel.theme = UI.theme(true)
	_panel.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.94), 8, 14, UI.DARK.ACCENT.darkened(0.3), 1))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_panel.offset_right = -24
	_panel.offset_left = -24
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.visible = false
	_panel.add_child(_list)
	add_child(_panel)
	add_child(board)
	get_viewport().gui_focus_changed.connect(_focused)


# ---------------------------------------------------------------- what the buttons are called

static func bound(button: int) -> String:
	for q: Array in FREE:
		if q[0] == button:
			return str(GameState.pad_binds.get(button, q[1]))
	return ""


static func called(button: int) -> String:
	return NAMES[button][clampi(GameState.pad_names, 0, 2)]


static func trigger(right: bool) -> String:
	return TRIGGERS[clampi(GameState.pad_names, 0, 2)][int(right)]


static func title(action: String) -> String:
	if MOVES.has(action):
		var p: Player = GameState.player
		if action in ["forward", "back"] and is_instance_valid(p) and (p.truck or p.bike):
			return trigger(action == "forward")
		return "Left stick"
	if action == "tablet":
		return called(JOY_BUTTON_BACK)
	if action == "handbrake":
		return called(JOY_BUTTON_RIGHT_SHOULDER)
	if action in TOOLS:
		return "%s %s" % [called(JOY_BUTTON_LEFT_SHOULDER), called(JOY_BUTTON_RIGHT_SHOULDER)]
	for q: Array in FREE:
		if bound(q[0]) == action:
			return called(q[0])
	return called(MORE)


# ---------------------------------------------------------------- what comes in

func _plugged(_device: int, there: bool) -> void:
	if there or not on:
		return
	_let_go()
	_use(false)
	if game.started and not game.windows.busy():
		game.windows.show_("pause")
		GameState.toast.emit("The controller was disconnected.", "warn")


func _use(yes: bool) -> void:
	if yes == on:
		return
	on = yes
	Keys.times += 1
	if not yes:
		_open(false)
		board.close(false)


func _mode() -> int:
	if game.windows.busy() or not game.started:
		return MENU
	return CLOSE if game.player.close_up else PLAY


func _seat() -> bool:
	return game.player.truck != null or game.player.bike != null or game.work.get("riding") != null


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:
		_stick(e.axis, e.axis_value)
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton:
		_use(true)
		_button(e.button_index, e.pressed)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and Keys.MICE.has(e.button_index):
		_send(_key(Keys.MICE[e.button_index], e.pressed))
	if on and not e.has_meta("pad"):
		if e is InputEventKey and e.pressed or e is InputEventMouseButton and e.pressed or e is InputEventMouseMotion and e.relative.length() > 3.0 and Time.get_ticks_msec() - _warped > 250:
			_points = false
			_at = Vector2.INF
			_use(false)


func _stick(axis: int, x: float) -> void:
	var dead := GameState.pad_dead
	var v := signf(x) * clampf((absf(x) - dead) / (0.97 - dead), 0.0, 1.0)
	if v == _axis.get(axis, 0.0):
		return
	_axis[axis] = v
	if v != 0.0:
		_use(true)
	if axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_trigger(axis, v)
	set_process(true)


## On foot the triggers are the two mouse buttons. At the wheel they are the pedals.
func _trigger(axis: int, v: float) -> void:
	if v > 0.4 and not _held.has(1000 + axis) and not (_mode() == PLAY and _seat()):
		_click(MOUSE_BUTTON_RIGHT if axis == JOY_AXIS_TRIGGER_LEFT else MOUSE_BUTTON_LEFT, true)
		_held[1000 + axis] = [MOUSE_BUTTON_RIGHT if axis == JOY_AXIS_TRIGGER_LEFT else MOUSE_BUTTON_LEFT]
	elif v < 0.25 and _held.has(1000 + axis):
		_click(_held[1000 + axis][0], false)
		_held.erase(1000 + axis)


func _button(b: int, down: bool) -> void:
	if not down:
		if _held.has(b):
			for q: Variant in _held[b]:
				if q is InputEventKey:
					_send(q)
				else:
					_click(q, false)
			_held.erase(b)
		if b in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			_cross = Vector2i.ZERO
		return
	var mode := _mode()
	if _panel.visible and mode == MENU:
		_open(false)
	var way: Vector2i = {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}.get(b, Vector2i.ZERO)
	if board.visible:
		if way != Vector2i.ZERO:
			_cross = way
			set_process(true)
		else:
			board.button(b)
		return
	if _panel.visible:
		if way.y != 0:
			_cross = way
			set_process(true)
		elif b == JOY_BUTTON_A:
			_press(b, Keys.of(_rows[_row][0]))
		elif b == JOY_BUTTON_B:
			_open(false)
		elif b == JOY_BUTTON_START:
			_open(false)
			game.windows.show_("pause")
		return
	if mode == MENU:
		if way != Vector2i.ZERO:
			_cross = way
			_points = false
			set_process(true)
			return
		match b:
			JOY_BUTTON_A:
				var field := _marked() as LineEdit
				if field and (not _points or field.get_global_rect().has_point(_spot())):
					_write_in(field)
				elif _points:
					_click(MOUSE_BUTTON_LEFT, true)
					_held[b] = [MOUSE_BUTTON_LEFT]
				else:
					_press(b, KEY_ENTER)
			JOY_BUTTON_B, JOY_BUTTON_START: _press(b, KEY_ESCAPE)
			JOY_BUTTON_BACK: _press(b, Keys.of("tablet"))
			JOY_BUTTON_LEFT_SHOULDER: _turn_tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _turn_tab(1)
			JOY_BUTTON_X: _press(b, Keys.of("use"))
		return
	match b:
		JOY_BUTTON_START: game.windows.show_("pause")
		JOY_BUTTON_BACK: _press(b, Keys.of("tablet"))
		JOY_BUTTON_LEFT_SHOULDER: _tool(-1)
		JOY_BUTTON_RIGHT_SHOULDER:
			if game.player.truck:
				_press(b, Keys.of("handbrake"))
			else:
				_tool(1)
		JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT: _click(MOUSE_BUTTON_WHEEL_UP if b == JOY_BUTTON_DPAD_LEFT else MOUSE_BUTTON_WHEEL_DOWN, true)
		MORE: _open(true)
		_:
			if b == JOY_BUTTON_B and mode == CLOSE:
				_press(b, KEY_ESCAPE)
			elif b == JOY_BUTTON_B and not game.player.perch.is_empty() and not game.player.perch.has("metro"):
				_press(b, Keys.of("down"))
			elif bound(b) != "":
				_press(b, Keys.of(bound(b)))


# ---------------------------------------------------------------- what goes out

## Presses a key for as long as the button is down.
func _press(b: int, code: int) -> void:
	if code == 0:
		return
	_send(_key(code, true))
	_held[b] = [_key(code, false)]


func _key(code: int, down: bool) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = down
	return e


func _send(e: InputEvent) -> void:
	e.set_meta("pad", true)
	Input.parse_input_event(e)


func _tap(code: int) -> void:
	_send(_key(code, true))
	_send(_key(code, false))


func _screen() -> Transform2D:
	return get_viewport().get_final_transform()


func _click(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.button_mask = (1 << (b - 1)) as MouseButtonMask if down and b <= MOUSE_BUTTON_MIDDLE else 0 as MouseButtonMask
	e.position = _screen() * (_at if _at != Vector2.INF else get_viewport().get_mouse_position())
	e.global_position = e.position
	_send(e)


## The button or field that is marked, on the screen of what is in the hand or on the desk if the pages are there.
func _marked() -> Control:
	var s := _glass()
	return (s.port if s else get_viewport()).gui_get_focus_owner()


## Marks a first button. The phone has pages of its own, which the big pages know nothing of.
func _mark() -> void:
	game.windows._focus()
	var s := _glass()
	if s == null or _marked():
		return
	for b: Button in s.port.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus()
			return


func _glass() -> TouchScreen:
	return null if game.windows.over_all() else game.devices.screen()


## The next tool, or the one before.
func _tool(d: int) -> void:
	var list: Array = TOOLS.slice(0, 3)
	if game.crew:
		list = []
		for i in game.crew.tools.size():
			if str(game.crew.tools[i]) != "":
				list.append(TOOLS[i])
	if list.is_empty():
		return
	var now: int = list.find("gauge" if Kit.tool == "light" else Kit.tool)
	_tap(Keys.of(list[posmod(now + d, list.size())]))


## The page beside the one that is open, where a page has others along its top.
func _turn_tab(d: int) -> void:
	for row: Node in get_tree().get_nodes_in_group("tabs"):
		if not (row as Control).is_visible_in_tree():
			continue
		var all := row.get_children()
		for i in all.size():
			if all[i].has_meta("lead"):
				(all[posmod(i + d, all.size())] as Button).pressed.emit()
				return


func _let_go() -> void:
	for b: int in _held.keys():
		if b >= 1000:
			_click(_held[b][0], false)
			_held.erase(b)
		else:
			_button(b, false)
	for a: String in _pushed.keys():
		_push(a, 0.0)
	_axis = {}
	_cross = Vector2i.ZERO


# ---------------------------------------------------------------- while something is held

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var l := Vector2(_axis.get(JOY_AXIS_LEFT_X, 0.0), _axis.get(JOY_AXIS_LEFT_Y, 0.0))
	var r := Vector2(_axis.get(JOY_AXIS_RIGHT_X, 0.0), _axis.get(JOY_AXIS_RIGHT_Y, 0.0))
	var mode := _mode()
	if mode == MENU and _panel.visible:
		_open(false)
	if board.visible:
		# Here either stick is a D-pad. Nobody walks or turns while writing.
		for a: String in _pushed.keys():
			_push(a, 0.0)
		var s := l if l.length() > r.length() else r
		var by := Vector2i.ZERO if s.length() < 0.5 else (Vector2i(int(signf(s.x)), 0) if absf(s.x) > absf(s.y) else Vector2i(0, int(signf(s.y))))
		if by != Vector2i.ZERO or _tilted:
			_cross = by
		_tilted = by != Vector2i.ZERO
	elif mode == PLAY:
		var seat := _seat()
		var gas: float = _axis.get(JOY_AXIS_TRIGGER_RIGHT, 0.0) if seat else 0.0
		var brake: float = _axis.get(JOY_AXIS_TRIGGER_LEFT, 0.0) if seat else 0.0
		if game.player.perch.has("metro"):
			_hold("train_power", l.y < -0.5)
			_hold("train_brake", l.y > 0.5)
			_hold("train_left", l.x < -0.5)
			_hold("train_right", l.x > 0.5)
		_push("forward", maxf(-l.y, gas))
		_push("back", maxf(l.y, brake))
		_push("left", maxf(0.0, -l.x))
		_push("right", maxf(0.0, l.x))
		if r != Vector2.ZERO:
			_look(r * r.length() * LOOK * GameState.pad_look * delta)
	else:
		for a: String in _pushed.keys():
			_push(a, 0.0)
		for a: String in ["train_power", "train_brake", "train_left", "train_right"]:
			_hold(a, false)
		if mode == CLOSE and l == Vector2.ZERO:
			l = r
		if l != Vector2.ZERO:
			_point(l * l.length() * POINT * GameState.pad_look * delta)
		if mode == MENU and r.y != 0.0:
			_scrolled += r.y * delta * 14.0
			while absf(_scrolled) >= 1.0:
				_scroll(signf(_scrolled) > 0.0)
				_scrolled -= signf(_scrolled)
	if _cross != _way:
		_way = _cross
		_again = 0.42
		_step()
	elif _way != Vector2i.ZERO:
		_again -= delta
		if _again <= 0.0:
			_again = 0.11
			_step()
	if _way == Vector2i.ZERO and l == Vector2.ZERO and r == Vector2.ZERO and _axis.get(JOY_AXIS_TRIGGER_LEFT, 0.0) == 0.0 and _axis.get(JOY_AXIS_TRIGGER_RIGHT, 0.0) == 0.0:
		set_process(false)


func _step() -> void:
	if _way == Vector2i.ZERO:
		return
	if board.visible:
		board.move(_way)
	elif _panel.visible:
		_row = posmod(_row + _way.y, _rows.size())
		_draw_rows()
	elif _mode() == MENU:
		if _marked() == null:
			_mark()
		# A field that is being written in keeps the arrows to itself.
		var field := _marked() as LineEdit
		if field and field.is_editing():
			field.unedit()
		_tap({Vector2i.UP: KEY_UP, Vector2i.DOWN: KEY_DOWN, Vector2i.LEFT: KEY_LEFT, Vector2i.RIGHT: KEY_RIGHT}[_way])


func _push(action: String, x: float) -> void:
	if x > 0.0:
		Input.action_press(action, x)
		_pushed[action] = true
	elif _pushed.has(action):
		Input.action_release(action)
		_pushed.erase(action)


## A key that a stick stands for.
func _hold(action: String, yes: bool) -> void:
	var id := 2000 + int(["train_power", "train_brake", "train_left", "train_right"].find(action))
	if yes and not _held.has(id):
		_press(id, Keys.of(action))
	elif not yes and _held.has(id):
		_send(_held[id][0])
		_held.erase(id)


func _look(by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = by * _screen().get_scale() / maxf(0.05, GameState.mouse_sensitivity)
	e.position = _screen() * get_viewport().get_mouse_position()
	e.global_position = e.position
	_send(e)


func _point(by: Vector2) -> void:
	var view := get_viewport().get_visible_rect().size
	if _at == Vector2.INF:
		_at = get_viewport().get_mouse_position()
		if not Rect2(Vector2.ZERO, view).has_point(_at) or _mode() == CLOSE and not _points:
			_at = view / 2.0
	var was := _at
	_at = (_at + by).clamp(Vector2.ONE, view - Vector2.ONE)
	_points = true
	_warped = Time.get_ticks_msec()
	get_viewport().warp_mouse(_at)
	var e := InputEventMouseMotion.new()
	e.position = _screen() * _at
	e.global_position = e.position
	e.relative = (_at - was) * _screen().get_scale()
	if _held.has(JOY_BUTTON_A) or _held.has(1000 + JOY_AXIS_TRIGGER_RIGHT):
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	_send(e)


## Where the pointer is, as the page under it counts.
func _spot() -> Vector2:
	var s := _glass()
	if s == null:
		return _at
	var p: Variant = s.under(game.player.cam, _at)
	return (p as Vector2) * Vector2(s.logical) / Vector2(s.port.size) if p != null else Vector2.INF


## Turns the page under the pointer, or the one the marked button is on.
func _scroll(down: bool) -> void:
	var on_it := get_viewport().gui_get_focus_owner()
	var was := _at
	if not _points:
		var glass := _glass()
		if glass:
			on_it = glass.port.gui_get_focus_owner()
		var list := Scrolling.list_of(on_it, glass.port if glass else game.windows._root)
		var spot: Control = list if list else on_it
		_at = spot.get_global_rect().get_center() if spot else (Vector2(glass.logical) if glass else get_viewport().get_visible_rect().size) / 2.0
		if glass:
			_at = glass.seen(_at, game.player.cam)
		_at = _at.clamp(Vector2.ONE, get_viewport().get_visible_rect().size - Vector2.ONE)
	_click(MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP, true)
	_click(MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP, false)
	_at = was


# ---------------------------------------------------------------- the keys on the screen

## A field that is clicked, or that opens over the city to write a message in.
func _focused(c: Control) -> void:
	if on and c is LineEdit and (_points or _mode() != MENU):
		_open(false)
		_write_in.call_deferred(c)


func _write_in(e: LineEdit) -> void:
	if is_instance_valid(e) and e.has_focus():
		e.set_meta("stay", _mode() == MENU)
		board.open(e)


# ---------------------------------------------------------------- the list of everything else

## The keys that can be used here and have no button of their own.
func rest() -> Array:
	var out := []
	var groups: Array = OWN.get(game.trade, []).duplicate()
	groups.append_array(["Working", "Tablet and help"])
	if Party.on:
		groups.append("Playing together")
	for g: String in groups:
		for a: Array in Keys.LIST:
			if a[2] == g and title(a[0]) == called(MORE):
				out.append(a)
	return out


func _open(yes: bool) -> void:
	if _panel.visible == yes:
		return
	if yes:
		_rows = rest()
		_row = mini(_row, _rows.size() - 1)
		_draw_rows()
	else:
		_cross = Vector2i.ZERO
	_panel.visible = yes


func _draw_rows() -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var first := clampi(_row - ROWS / 2, 0, maxi(0, _rows.size() - ROWS))
	var group := ""
	for i in range(first, mini(first + ROWS, _rows.size())):
		if _rows[i][2] != group:
			group = _rows[i][2]
			_list.add_child(UI.label(group, 15, UI.DARK.MUTED, true))
		var p := PanelContainer.new()
		p.custom_minimum_size.x = 300
		p.add_theme_stylebox_override("panel", UI.box(UI.DARK.ACCENT if i == _row else Color.TRANSPARENT, 5, 7))
		p.add_child(UI.label(_rows[i][1], 18, UI.DARK.ON_ACCENT if i == _row else UI.DARK.TEXT))
		_list.add_child(p)
	_list.add_child(Hud.cap(called(JOY_BUTTON_A), "press or hold", 15))
	_list.add_child(Hud.cap(called(JOY_BUTTON_B), "close", 15))
	_panel.reset_size()
