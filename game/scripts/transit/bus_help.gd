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
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 3)
	_keys.add_child(_grid)
	for k: Array in CityBus.KEYS:
		var c := Hud.cap(OS.get_keycode_string(k[0]), k[2], 15)
		c.set_meta("what", k[1])
		_grid.add_child(c)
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


## Somebody aboard says something.
func say(text: String) -> void:
	_said.text = "\"%s\"" % text
	_left = 5.0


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
	var s := b.sys
	for c in _grid.get_children():
		var on: bool = {"front": s.front > 0.02, "rear": s.rear > 0.02, "kneel": s.kneel_want, "ramp": s.ramp > 0.01, "left": s.turn < 0, "right": s.turn > 0, "hazards": s.hazards, "park": s.parked}.get(c.get_meta("what"), false)
		c.modulate = UI.DARK.GREEN.lightened(0.35) if on else Color.WHITE


func _unhandled_input(e: InputEvent) -> void:
	if not visible or _for == null or not (e is InputEventKey) or not e.pressed or e.echo:
		return
	var n: int = [KEY_1, KEY_2, KEY_3].find(e.physical_keycode)
	if n >= 0 and n < _for.question.answers.size():
		crew.answer_rider(n)
		get_viewport().set_input_as_handled()
