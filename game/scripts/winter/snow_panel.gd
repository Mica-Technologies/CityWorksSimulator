class_name SnowPanel
extends CanvasLayer
## Beside the wheel of the plow truck: its keys, and how much salt and brine are left.

var crew: SnowCrew
var _rows := VBoxContainer.new()
var _bars := {}
var _caps := {}
var _grid := GridContainer.new()
var _set := 0                       # the keys as they were when they were written here
var _line: Label
var _t := 0.0
var _fills := [UI.box(UI.DARK.ACCENT, 3), UI.box(UI.DARK.RED, 3)]
var _short := {}                     # bar -> whether it is drawn as nearly empty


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
	p.add_to_group("hud_corner")
	root.add_child(p)
	_rows.add_theme_constant_override("separation", 4)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_rows)
	_line = UI.label("", 17, UI.DARK.TEXT)
	_rows.add_child(_line)
	for q: Array in [["hopper", "Hopper"], ["tank", "Brine"]]:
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
	for k: Array in PlowTruck.KEYS:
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
	if _set != Keys.times:
		_name_keys()
	_line.text = "%d lb a lane mile, %s, %s" % [PlowTruck.RATES[t.rate], "two lanes" if t.two else "one lane", "sand mix" if t.load_ == "sand" else "salt"]
	for q: Array in [["hopper", t.hopper / PlowTruck.HOPPER], ["tank", t.tank / PlowTruck.TANK]]:
		_bars[q[0]].value = clampf(q[1], 0.0, 1.0)
		var low: bool = q[1] < 0.08
		if _short.get(q[0]) != low:
			_short[q[0]] = low
			_bars[q[0]].add_theme_stylebox_override("fill", _fills[1 if low else 0])
	var on := {"blade": t.blade != "up", "press": t.blade == "press", "left": t.angle < 0, "right": t.angle > 0, "wing": t.wing, "scraper": t.scraper, "spread": t.spreading, "wide": t.two, "sand": t.load_ == "sand", "brine": t.brining}
	for k: String in _caps:
		_caps[k].modulate = UI.DARK.GREEN.lightened(0.35) if on.get(k, false) else Color.WHITE
