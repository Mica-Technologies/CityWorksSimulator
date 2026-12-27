class_name CabHelp
extends CanvasLayer
## What the levers do, beside the wheel: the keys for the truck in hand, and how full it is. Shown while driving, and
## put away with the same key as the walk-through's hints: see `help` in the settings.

var crew: Sanitation
var _root := Control.new()
var _rows := VBoxContainer.new()
var _bars := {}
var _kind := ""
var _set := 0                       # the keys as they were when the list was made
var _t := 0.0
var _fills := [UI.box(UI.DARK.ACCENT, 3), UI.box(UI.DARK.AMBER, 3), UI.box(UI.DARK.RED, 3)]     # by how full it is
var _full := {}                      # bar -> which of the fills it has
var _caps: Array = []                # the keys that light up when what they work is on


func _ready() -> void:
	layer = 5
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UI.theme(true)
	add_child(_root)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.80), 8, 12, UI.DARK.LINE, 1))
	p.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	p.offset_left = 24
	p.offset_bottom = -22
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_to_group("hud_corner")
	_root.add_child(p)
	_rows.add_theme_constant_override("separation", 4)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_rows)


func _build(t: TrashTruck) -> void:
	_kind = t.kind
	_set = Keys.times
	_bars = {}
	_full = {}
	_caps = []
	for c in _rows.get_children():
		c.free()
	for q: Array in [["hopper", "Hopper"], ["body", "Body"], ["psi", "Pressure"]]:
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
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	_rows.add_child(grid)
	var keys: Array = TrashTruck.KEYS + (TrashTruck.KEYS_SIDE if t.p.type == "side" else (TrashTruck.KEYS_FRONT if t.p.type == "front" else []))
	for k: Array in keys:
		var c := Hud.cap(Keys.title(k[0]), k[3], 15)
		c.set_meta("what", k[1])
		grid.add_child(c)
		_caps.append(c)


func _process(delta: float) -> void:
	var t := crew.truck
	visible = crew.mine() and t != null and is_instance_valid(t) and t.driver != null and not crew.game.windows.busy() and GameState.help >= 1
	if not visible:
		return
	if _kind != t.kind or _set != Keys.times:
		_build(t)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	var k := t.packer
	for q: Array in [["hopper", k.hopper_full()], ["body", k.full()], ["psi", k.psi / 3000.0]]:
		var b: ProgressBar = _bars[q[0]]
		b.value = clampf(q[1], 0.0, 1.0)
		var n := 2 if q[1] > 0.96 else (1 if q[1] > 0.8 else 0)
		if _full.get(q[0], -1) != n:
			_full[q[0]] = n
			b.add_theme_stylebox_override("fill", _fills[n])
	var lit := {"pto": k.pto, "throttle": k.throttle, "key": k.key, "stop": k.stop, "beacon": t.beacon_on, "pack": k.cycle == "pack", "reverse": k.cycle == "reverse"}
	var green: Color = UI.DARK.GREEN.lightened(0.35)
	for c: Control in _caps:
		var what: String = c.get_meta("what")
		c.modulate = green if lit.get(what, k.held.has(what)) else Color.WHITE
