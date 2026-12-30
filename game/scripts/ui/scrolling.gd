class_name Scrolling
extends Node
## Two fingers on a trackpad. The system sends that as a gesture of its own, not as a mouse, so the glass of a device in the
## hand never got it. A mouse wheel works everywhere, so while a page is open the gesture is handed on as the turn of a
## wheel, as far as the fingers went. That is the one place for it: whatever answers the wheel answers the trackpad. With no
## page open it does nothing, as the tools are not chosen by it.

const ZOOM := 0.2                   # how much of the way counts on a map, or one stroke would go through all of it

static var fingers := false         # what is turning now is two fingers and not a wheel

var game: Game


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _input(e: InputEvent) -> void:
	if not e is InputEventPanGesture:
		return
	get_viewport().set_input_as_handled()
	if not game.windows.busy():
		return
	var by: Vector2 = e.delta
	fingers = true
	if by.y != 0.0:
		_turn(e, MOUSE_BUTTON_WHEEL_DOWN if by.y > 0.0 else MOUSE_BUTTON_WHEEL_UP, absf(by.y))
	if by.x != 0.0:
		_turn(e, MOUSE_BUTTON_WHEEL_RIGHT if by.x > 0.0 else MOUSE_BUTTON_WHEEL_LEFT, absf(by.x))
	fingers = false


func _turn(of: InputEventPanGesture, button: MouseButton, far: float) -> void:
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.factor = far
		e.pressed = down
		e.position = of.position
		e.global_position = of.position
		e.set_meta("pad", true)          # not a hand on the mouse: a controller in use stays in use
		get_viewport().push_input(e, true)


## The list that turns when nothing points at one: the one that holds `on`, or else the largest that has more than it shows.
static func list_of(on: Control, page: Node) -> ScrollContainer:
	var up: Node = on
	while up:
		if up is ScrollContainer and more(up):
			return up
		up = up.get_parent()
	var best: ScrollContainer = null
	for s: ScrollContainer in page.find_children("*", "ScrollContainer", true, false):
		if s.is_visible_in_tree() and not s.is_queued_for_deletion() and more(s) and (best == null or s.size.x * s.size.y > best.size.x * best.size.y):
			best = s
	return best


static func more(s: ScrollContainer) -> bool:
	var bar := s.get_v_scroll_bar()
	return bar.max_value > bar.page + 1.0
