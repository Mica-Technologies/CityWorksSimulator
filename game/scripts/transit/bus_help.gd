class_name BusHelp
extends CanvasLayer
## At the wheel of the bus: its keys, what somebody aboard has just said, and what may be answered.

var crew: BusTrade
var _root := Control.new()
var _keys := PanelContainer.new()
var _grid := GridContainer.new()
var _talk := PanelContainer.new()
var _said := UI.label("", 21, UI.DARK.TEXT)
var _answers := VBoxContainer.new()
var _left := 0.0
var _caps: Array[Control] = []
var _lit: Array[int] = []             # of each key: 1 lit, 2 asked for, 0 not, -1 not known yet
var _set := -1                       # Keys.times when the panel was made
var _for: Passenger


func _ready() -> void:
	layer = 5
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UI.theme(true)
	add_child(_root)
	for p: PanelContainer in [_keys, _talk]:
		p.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.80), 8, 12, UI.DARK.LINE, 1))
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(p)
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_left = 24
	_keys.offset_bottom = -22
	_keys.add_to_group("hud_corner")
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 3)
	_keys.add_child(_grid)
	_talk.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_talk.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_talk.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_talk.offset_bottom = -120
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_talk.add_child(v)
	v.add_child(_said)
	v.add_child(_answers)
	_talk.visible = false
	_talk.add_to_group("hud_over")


func _build() -> void:
	_set = Keys.times
	for c in _caps:
		c.free()
	_caps.clear()
	_lit.clear()
	for k: Array in CityBus.KEYS:
		var c := Hud.cap(Keys.title(k[0]), k[2], 15)
		_grid.add_child(c)
		_caps.append(c)
		_lit.append(-1)


static func _on(s: BusSystems, what: String) -> bool:
	match what:
		"front": return s.front > 0.02
		"rear": return s.rear > 0.02
		"kneel": return s.kneel_want
		"ramp": return s.ramp > 0.01
		"left": return s.turn < 0
		"right": return s.turn > 0
		"hazards": return s.hazards
		"park": return s.parked
	return false


## The bus itself says something.
func tell(text: String) -> void:
	_said.text = text
	_left = 4.0 * GameState.toast_time


## Somebody aboard says something.
func say(text: String) -> void:
	_said.text = "\"%s\"" % text
	_left = 5.0 * GameState.toast_time


func _process(delta: float) -> void:
	var b := crew.bus
	visible = crew.mine() and b != null and is_instance_valid(b) and b.driver != null and not crew.game.windows.busy()
	if not visible:
		return
	_left -= delta
	var r: Passenger = crew.riders.asking if crew.riders and is_instance_valid(crew.riders) else null
	if r != _for:
		_for = r
		for c in _answers.get_children():
			c.queue_free()
		if r:
			_said.text = "\"%s\"" % r.question.text
			for i in r.question.answers.size():
				_answers.add_child(Hud.cap(str(i + 1), r.question.answers[i], 18))
	_talk.visible = r != null or _left > 0.0
	_keys.visible = GameState.help >= 1
	if not _keys.visible:
		return
	if _set != Keys.times:
		_build()
	_show(b.sys, crew.riders.wanted() if crew.riders and is_instance_valid(crew.riders) else "")


## The keys in their colors: green for what is on, amber for what somebody waits for.
func _show(s: BusSystems, asked: String) -> void:
	for i in _caps.size():
		var on := 2 if CityBus.KEYS[i][1] == asked else int(_on(s, CityBus.KEYS[i][1]))
		if on != _lit[i]:
			_lit[i] = on
			_caps[i].modulate = [Color.WHITE, UI.DARK.GREEN.lightened(0.35), UI.DARK.AMBER][on]


func _unhandled_input(e: InputEvent) -> void:
	if not visible or _for == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var n: int = [KEY_1, KEY_2, KEY_3].find(e.physical_keycode)
	if n >= 0 and n < _for.question.answers.size():
		crew.answer_rider(n)
		get_viewport().set_input_as_handled()
