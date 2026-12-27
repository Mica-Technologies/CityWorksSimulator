class_name Letters
extends CanvasLayer
## The keys on the screen, for a name, an address or a message written with a controller. What is typed goes into the
## field it was opened for. It stands over every page, so it shows the text itself.

const ROWS := ["1234567890", "qwertyuiop", "asdfghjkl'", "zxcvbnm,.?"]
## The last row: [what is on the key, how many letters wide it is].
const LAST := [["-", 1], ["!", 1], ["Shift", 2], ["Space", 2], ["Delete", 2], ["Done", 2]]
const KEY := Vector2(50, 42)

var edit: LineEdit = null
var at := Vector2i.ZERO              # the column, in letters, and the row
var shift := false
var _panel := PanelContainer.new()
var _text: Label
var _keys: Array[Array] = []         # row -> [first column, how wide, its panel, its label]
var _hints := HBoxContainer.new()


func _ready() -> void:
	layer = 36
	visible = false
	_panel.theme = UI.theme(true)
	_panel.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.98), 8, 14, UI.DARK.ACCENT.darkened(0.3), 1))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -20
	_panel.offset_bottom = -20
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	_text = UI.label("", 22, UI.DARK.TEXT)
	_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_text.custom_minimum_size = Vector2(KEY.x * 10.0, 36)
	v.add_child(_text)
	for y in ROWS.size() + 1:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		v.add_child(row)
		_keys.append([])
		var x := 0
		for q: Array in (LAST if y == ROWS.size() else Array(ROWS[y].split("")).map(func(c: String) -> Array: return [c, 1])):
			var p := PanelContainer.new()
			p.custom_minimum_size = Vector2(KEY.x * q[1], KEY.y)
			var l := UI.label(q[0], 20, UI.DARK.TEXT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			p.add_child(l)
			row.add_child(p)
			_keys[y].append([x, q[1], p, l])
			x += q[1]
	_hints.add_theme_constant_override("separation", 18)
	v.add_child(_hints)


func open(e: LineEdit) -> void:
	if e == edit or not e.editable:
		return
	close(false)
	edit = e
	e.focus_exited.connect(close)
	e.tree_exiting.connect(close)
	e.caret_column = e.text.length()
	# An address begins with a figure, a name with a capital.
	var figures := e.placeholder_text.left(1).is_valid_int()
	at = Vector2i(0, 0 if figures else 1)
	shift = e.text == "" and not figures
	for c in _hints.get_children():
		_hints.remove_child(c)
		c.queue_free()
	for q: Array in [[JOY_BUTTON_A, "type"], [JOY_BUTTON_X, "delete"], [JOY_BUTTON_Y, "space"], [JOY_BUTTON_START, "done"], [JOY_BUTTON_B, "close"]]:
		_hints.add_child(Hud.cap(Pad.called(q[0]), q[1], 15))
	visible = true
	_draw_keys()


## `leave` gives the field up as well: over the city nothing else would take the keyboard from it.
func close(leave := true) -> void:
	if edit == null:
		return
	var e := edit
	edit = null
	visible = false
	if is_instance_valid(e):
		e.focus_exited.disconnect(close)
		e.tree_exiting.disconnect(close)
		if leave and e.has_focus() and e.is_inside_tree():
			e.release_focus()


func move(way: Vector2i) -> void:
	var y := posmod(at.y + way.y, _keys.size())
	var i := _key_at(at.x, y)
	if way.x != 0:
		i = posmod(i + way.x, _keys[y].size())
		at.x = _keys[y][i][0]
	at.y = y
	_draw_keys()


func _key_at(x: int, y: int) -> int:
	for i in _keys[y].size():
		if x < _keys[y][i][0] + _keys[y][i][1]:
			return i
	return _keys[y].size() - 1


## A button of the controller. The D-pad goes to move().
func button(b: int) -> void:
	match b:
		JOY_BUTTON_A: _press((_keys[at.y][_key_at(at.x, at.y)][3] as Label).text)
		JOY_BUTTON_X: _press("Delete")
		JOY_BUTTON_Y: _press("Space")
		JOY_BUTTON_START: _press("Done")
		JOY_BUTTON_B: close(not edit.get_meta("stay", false))
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER: _press("Shift")


func _press(what: String) -> void:
	var c := edit.caret_column
	match what:
		"Shift":
			shift = not shift
			_draw_keys()
			return
		"Done":
			var e := edit
			close(false)
			e.text_submitted.emit(e.text)
			return
		"Delete":
			if c == 0:
				return
			_write(edit.text.left(c - 1) + edit.text.substr(c), c - 1)
		_:
			var s := " " if what == "Space" else what
			if edit.max_length > 0 and edit.text.length() >= edit.max_length:
				return
			_write(edit.text.insert(c, s), c + 1)
			shift = false
	_draw_keys()


func _write(text: String, caret: int) -> void:
	edit.text = text
	edit.caret_column = caret
	edit.text_changed.emit(text)


func _draw_keys() -> void:
	_text.text = (edit.text if edit.text != "" else edit.placeholder_text) + "|"
	_text.add_theme_color_override("font_color", UI.DARK.TEXT if edit.text != "" else UI.DARK.MUTED)
	for y in _keys.size():
		var on := _key_at(at.x, y) if y == at.y else -1
		for i in _keys[y].size():
			var l: Label = _keys[y][i][3]
			var lit := i == on
			(_keys[y][i][2] as PanelContainer).add_theme_stylebox_override("panel", UI.box(UI.DARK.ACCENT if lit else (Color(UI.DARK.ACCENT, 0.3) if l.text == "Shift" and shift else Color.TRANSPARENT), 5, 4))
			l.add_theme_color_override("font_color", UI.DARK.ON_ACCENT if lit else UI.DARK.TEXT)
			if l.text.length() == 1:
				l.text = l.text.to_upper() if shift else l.text.to_lower()
	_panel.reset_size()
