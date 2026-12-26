class_name SweepPanel
extends CanvasLayer
## Beside the wheel of the sweeper: its keys, how full the hopper is and how much water is left.

var crew: SweepCrew
var _rows := VBoxContainer.new()
var _bars := {}
var _caps := {}
var _grid := GridContainer.new()
var _of := "sweeper"                 # the truck they are written for
var _set := 0                       # the keys as they were when they were written here
var _line: Label
var _t := 0.0
var _fills := [UI.box(UI.DARK.ACCENT, 3), UI.box(UI.DARK.RED, 3)]
var _short := {}                     # bar -> whether it is drawn in red


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UI.theme(true)
	add_child(root)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.80), 8, 12, UI.DARK.LINE, 1))
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 24
	p.offset_bottom = -22
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(p)
	_rows.add_theme_constant_override("separation", 4)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_rows)
	_line = UI.label("", 17, UI.DARK.TEXT)
	_rows.add_child(_line)
	for q: Array in [["hopper", "Hopper"], ["tank", "Water"]]:
		var row := HBoxContainer.new()
		var l := UI.label(q[1], 17, UI.DARK.TEXT)
		l.custom_minimum_size.x = 78
		row.add_child(l)
		var b := ProgressBar.new()
		b.show_percentage = false
		b.max_value = 1.0
		b.custom_minimum_size = Vector2(150, 9)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 3))
		row.add_child(b)
		_rows.add_child(row)
		_bars[q[0]] = b
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 3)
	_rows.add_child(_grid)
	_name_keys()


func _name_keys() -> void:
	_set = Keys.times
	for c in _grid.get_children():
		c.free()
	_caps.clear()
	for k: Array in (crew.truck.keys() if crew.truck else SweeperTruck.KEYS):
		var c := Hud.cap(Keys.title(k[0]), k[2], 15)
		_grid.add_child(c)
		_caps[k[1]] = c


func _process(delta: float) -> void:
	var t := crew.truck
	visible = crew.mine() and t != null and is_instance_valid(t) and t.driver != null and not crew.game.windows.busy() and GameState.help >= 1
	_t -= delta
	if not visible or _t > 0.0:
		return
	_t = 0.1
	if _set != Keys.times or _of != t.kind:
		_of = t.kind
		_name_keys()
	var v := absf(t.speed)
	var far := t.curb_feet()
	if t is VacTruck:
		_line.text = "Boom in its rest" if (t as VacTruck).rested() else "Wait for the boom"
	else:
		_line.text = "Brooms up" if not t.brooms else ("Brooms down" if v < 0.5 else "%d mph. %s" % [roundi(v * 2.237), "Too fast, you're leaving a trail" if v > SweeperTruck.GOOD + 1.0 else ("Good speed" if far > 12.0 else ("%.1f ft off the curb" % far))])
	for q: Array in [["hopper", t.load_ / t.room], ["tank", t.tank / t.cask]]:
		_bars[q[0]].value = clampf(q[1], 0.0, 1.0)
		# One is bad when it is full, the other when it is empty.
		var low: bool = q[1] > 0.92 if q[0] == "hopper" else q[1] < 0.08
		if _short.get(q[0]) != low:
			_short[q[0]] = low
			_bars[q[0]].add_theme_stylebox_override("fill", _fills[1 if low else 0])
	var on := {"brooms": t.brooms, "head": t.head, "fan": t.fan, "water": t.water, "tip": t.tip}
	for k: String in _caps:
		_caps[k].modulate = UI.DARK.GREEN.lightened(0.35) if on.get(k, false) else Color.WHITE
