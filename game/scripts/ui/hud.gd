class_name Hud
extends CanvasLayer
## What is on the screen while working: what is under the crosshair, the tool in hand, the job.

var game: Game
var _root := Control.new()
var _dot := Panel.new()
var _prompt := VBoxContainer.new()
var _name: Label
var _act: Label
var _second: Label
var _ring := ProgressBar.new()
var _meter := PanelContainer.new()
var _volts: Label
var _tools: Array[PanelContainer] = []
var _tool_names: Array[Label] = []
var _bag: Label
var _clock: Label
var _job := PanelContainer.new()
var _job_box := VBoxContainer.new()
var _job_title: Label
var _job_place: Label
var _job_way: Label
var _job_time: Label
var _checks: Array[Label] = []
var _keys: Label
var _speed: Label
var _toasts := VBoxContainer.new()
var _coach := PanelContainer.new()
var _coach_top: Label
var _coach_do: Label
var _coach_why: Label
var _coach_how: Label
var _coach_known: Label
var _coach_foot: Label
var _mark := Control.new()
var _mark_at := Vector3.INF
var _t := 0.0


func _ready() -> void:
	layer = 5
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme()
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dot.add_theme_stylebox_override("panel", UI.box(Color(1, 1, 1, 0.85), 3, 0, Color(0, 0, 0, 0.5), 1))
	_dot.size = Vector2(6, 6)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dot)
	_prompt.add_theme_constant_override("separation", 1)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt)
	_name = _line(20, UI.TEXT, true)
	_act = _line(17, UI.TEXT)
	_second = _line(17, UI.TEXT)
	for l: Label in [_name, _act, _second]:
		_prompt.add_child(l)
	_ring.show_percentage = false
	_ring.max_value = 1.0
	_ring.custom_minimum_size = Vector2(170, 5)
	_ring.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ring.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 2))
	_ring.add_theme_stylebox_override("fill", UI.box(UI.ACCENT, 2))
	_prompt.add_child(_ring)
	# The meter.
	_meter.add_theme_stylebox_override("panel", UI.box(Color(0.90, 0.66, 0.08), 8, 8))
	_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.position = Vector2(-110, -130)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", UI.box(Color(0.70, 0.75, 0.66), 4, 10))
	_volts = UI.label("0 V AC", 30, Color(0.08, 0.10, 0.08))
	_volts.add_theme_font_override("font", UI.mono_font())
	_volts.custom_minimum_size.x = 190
	_volts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.add_child(_volts)
	_meter.add_child(screen)
	_root.add_child(_meter)
	# Tools and parts, bottom left.
	var left := VBoxContainer.new()
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.offset_left = 24
	left.offset_bottom = -22
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	_bag = _line(16, UI.TEXT)
	left.add_child(_bag)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(row)
	for i in 3:
		var p := PanelContainer.new()
		var l := UI.label("", 16)
		p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(p)
		_tools.append(p)
		_tool_names.append(l)
	# The job, top left.
	_clock = _line(18, UI.TEXT, true)
	_clock.position = Vector2(24, 16)
	_root.add_child(_clock)
	_job.position = Vector2(24, 48)
	_job.custom_minimum_size.x = 330
	_job.add_theme_stylebox_override("panel", UI.box(Color(UI.SURFACE, 0.86), 8, 14, UI.LINE, 1))
	_job.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_job_box.add_theme_constant_override("separation", 3)
	_job.add_child(_job_box)
	_root.add_child(_job)
	_job_title = UI.label("", 20, UI.TEXT, true)
	_job_place = UI.label("", 16, UI.TEXT)
	_job_way = UI.label("", 16, UI.AMBER)
	_job_time = UI.label("", 15, UI.MUTED)
	for l: Label in [_job_title, _job_place, _job_way, _job_time]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 302
		_job_box.add_child(l)
	for i in 7:
		var l := UI.label("", 15, UI.MUTED)
		_checks.append(l)
		_job_box.add_child(l)
	_keys = _line(15, Color(1, 1, 1, 0.85))
	_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_right = -24
	_keys.offset_bottom = -22
	_root.add_child(_keys)
	_speed = _line(38, UI.TEXT, true)
	_speed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_speed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_speed.position.y -= 24
	_root.add_child(_speed)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = 22
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_toasts)
	GameState.toast.connect(toast)
	_coach_card()


## The walk-through: a card at the top right, and a ring round the thing it talks about.
func _coach_card() -> void:
	_coach.add_theme_stylebox_override("panel", UI.box(Color(UI.SURFACE, 0.93), 8, 16, UI.ACCENT.darkened(0.3), 1))
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coach.custom_minimum_size.x = 400
	_coach.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_coach.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_coach.offset_right = -24
	_coach.offset_top = 20
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	_coach.add_child(v)
	_coach_top = UI.label("", 14, UI.ACCENT, true)
	_coach_do = UI.label("", 21, UI.TEXT, true)
	_coach_why = UI.label("", 17, UI.TEXT)
	_coach_how = UI.label("", 17, UI.AMBER)
	_coach_known = UI.label("", 15, UI.GREEN)
	_coach_foot = UI.label("H  hide the walk-through", 14, UI.MUTED)
	for l: Label in [_coach_top, _coach_do, _coach_why, _coach_how, _coach_known, _coach_foot]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 368
		v.add_child(l)
	_root.add_child(_coach)
	_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mark.draw.connect(_draw_mark)
	_root.add_child(_mark)
	_root.move_child(_mark, 0)


func _show_coach() -> void:
	var c := game.coach
	var s := c.step
	_coach.visible = not s.is_empty()
	_mark.visible = _coach.visible
	if s.is_empty():
		return
	_coach_top.text = "LESSON: " + str(Coach.LESSONS[c.lesson][0]).to_upper() if c.lesson != "" else "WALK-THROUGH"
	_coach_do.text = s.do
	_coach_why.text = s.why
	_coach_why.visible = s.why != ""
	_coach_how.text = c.how()
	_coach_how.visible = _coach_how.text != ""
	_coach_known.text = "\n".join(c.known.slice(-4).map(func(t: String) -> String: return "✓  " + t))
	_coach_known.visible = not c.known.is_empty()
	_coach.reset_size()


func _draw_mark() -> void:
	if _mark_at == Vector3.INF:
		return
	var cam := game.player.cam
	var room := _root.size
	var far := cam.global_position.distance_to(_mark_at)
	var p := cam.unproject_position(_mark_at) * room / Vector2(get_viewport().get_visible_rect().size)
	var behind := cam.is_position_behind(_mark_at)
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var edge := Rect2(Vector2(40, 40), room - Vector2(80, 80))
	if not behind and edge.has_point(p):
		var r := lerpf(17.0, 22.0, beat) if game.player.close_up else lerpf(20.0, 27.0, beat)
		_mark.draw_arc(p, r, 0, TAU, 40, Color(0, 0, 0, 0.55), 6.0, true)
		_mark.draw_arc(p, r, 0, TAU, 40, UI.ACCENT, 3.0, true)
		if far > 7.0:
			var t := Hud.distance(far) if far > 15.0 else "%d ft" % roundi(far * 3.281)
			_mark.draw_string_outline(UI.display_font(), p + Vector2(32, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, Color(0, 0, 0, 0.75))
			_mark.draw_string(UI.display_font(), p + Vector2(32, 6), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UI.TEXT)
		return
	# Out of sight: an arrow at the edge, on the side to turn to.
	var l := cam.global_transform.affine_inverse() * _mark_at
	var d := Vector2(l.x, -l.y * 0.4 if not behind else 0.0)
	d = Vector2(1, 0) if d.length() < 0.01 else d.normalized()
	var q := room / 2.0 + d * Vector2(room.x * 0.36, room.y * 0.36)
	var n := Vector2(-d.y, d.x)
	_mark.draw_colored_polygon(PackedVector2Array([q + d * (22.0 + beat * 6.0), q + n * 14.0, q - n * 14.0]), UI.ACCENT)


func _line(size: int, color: Color, heading := false) -> Label:
	var l := UI.label("", size, color, heading)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 5)
	return l


func toast(text: String, kind: String) -> void:
	var p := PanelContainer.new()
	var edge: Color = {"warn": UI.AMBER, "danger": UI.RED, "good": UI.GREEN}.get(kind, UI.BLUE)
	var b := UI.box(Color(UI.SURFACE, 0.94), 6, 12)
	b.border_color = edge
	b.border_width_left = 4
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(620.0, 12.0 + UI.theme().default_font_size + text.length() * 8.6)
	p.add_child(l)
	_toasts.add_child(p)
	if _toasts.get_child_count() > 3:
		_toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(3.0 + text.length() * 0.05)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func _process(delta: float) -> void:
	var pl := game.player
	visible = not game.windows.busy()
	if not visible:
		return
	var free_mouse := pl.close_up != null
	var at := _root.get_local_mouse_position() if free_mouse else _root.size / 2.0
	_dot.visible = not free_mouse and pl.truck == null
	_dot.position = _root.size / 2.0 - Vector2(3, 3)
	var u := pl.target
	var show_u := u != null and not pl.frozen
	_prompt.visible = show_u or pl.target_far != null
	_prompt.position = (at + Vector2(22, 14)).min(_root.size - Vector2(360, 120))
	if show_u:
		var hint := Usable.say(u.hint)
		var second := Usable.say(u.second_hint)
		var label := Usable.say(u.label)
		_name.text = label if GameState.help >= 1 or label.length() < 1 else ""
		_name.visible = _name.text != ""
		_act.visible = u.act.is_valid() and hint != "" and GameState.help >= 1
		_act.text = ("Click  " if free_mouse else "E  ") + hint
		_second.visible = u.second.is_valid() and second != "" and GameState.help >= 1
		_second.text = "Hold F  " + second
		_ring.visible = pl.held > 0.0
		_ring.value = pl.held / maxf(u.hold, 0.01)
	elif pl.target_far:
		_name.visible = GameState.help >= 1
		_name.text = Usable.say(pl.target_far.label)
		_act.visible = false
		_second.visible = false
		_ring.visible = false
	_meter.visible = Kit.tool == "meter" and pl.truck == null
	_volts.text = pl.reading if pl.reading != "" else "0 V"
	var names := ["1  Hands", "2  " + Kit.KEYS[Kit.key], "3  Meter"]
	for i in 3:
		var on: bool = Kit.tool == Kit.TOOLS[i]
		_tools[i].add_theme_stylebox_override("panel", UI.box(Color(UI.ACCENT if on else UI.SURFACE, 0.95 if on else 0.8), 6, 8))
		_tool_names[i].text = names[i]
		_tool_names[i].add_theme_color_override("font_color", Color(0.07, 0.05, 0.02) if on else UI.TEXT)
		_tools[i].visible = pl.truck == null
	var bag := ""
	for i in Kit.carried.size():
		bag += ("> " if i == Kit.chosen else "   ") + Kit.title(Kit.carried[i]) + "\n"
	_bag.text = bag.trim_suffix("\n")
	_bag.visible = bag != "" and pl.truck == null
	_speed.visible = pl.truck != null
	if pl.truck:
		_speed.text = "%d mph" % roundi(absf(pl.truck.speed) * 2.237)
	var w: Variant = game.coach.where()
	_mark_at = w if w != null else Vector3.INF
	_mark.queue_redraw()
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_slow()
		_show_coach()


func _slow() -> void:
	var pl := game.player
	_clock.text = "%s%s   %s" % ["" if game.jobs.practice else game.career.weekday().left(3) + "  ", clock(game.signals.clock), "PRACTICE" if game.jobs.practice else "$%s" % money(game.jobs.money)]
	var j := game.jobs.active
	_job.visible = not j.is_empty() and pl.close_up == null
	if not j.is_empty():
		_job_title.text = j.title
		_job_place.text = j.site.d.name
		var to: Vector3 = j.site.at - pl.cam.global_position
		var far := Vector2(to.x, to.z).length()
		var f := -pl.cam.global_basis.z
		var turn := rad_to_deg(Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z)))
		_job_way.visible = far > 45.0
		_job_way.text = "%s   %s" % [distance(far), "ahead" if absf(turn) < 25 else ("behind you" if absf(turn) > 140 else ("to the right" if turn > 0 else "to the left"))]
		_job_time.text = "%d min on the job, target %d" % [int(game.jobs.minutes), j.limit]
		var list := game.jobs.checks()
		for i in 7:
			_checks[i].visible = GameState.help >= 1 and far < 120.0 and i < list.size()
			if i >= list.size():
				continue
			_checks[i].text = ("✓  " if list[i][1] else "○  ") + list[i][0]
			_checks[i].add_theme_color_override("font_color", UI.GREEN if list[i][1] else UI.MUTED)
		if game.jobs.ready_to_close():
			_job_way.visible = true
			_job_way.text = "Ready. Press Tab to file the report."
	elif not game.storms.active.is_empty() and pl.close_up == null:
		_storm_card(pl)
	var s := ""
	if GameState.help >= 1:
		if pl.truck:
			s = "W S  drive and brake    Space  hard brake    E  get out    Tab  tablet"
		elif pl.close_up:
			s = "Right click or Esc  step back" + ("    Arrows, digits, Enter, Backspace work the keys" if pl.close_up.info.get("keys", false) else "")
		elif not pl.perch.is_empty():
			s = "C  come down    1 2 3  tools    Wheel  choose a part"
		else:
			s = "Tab  tablet    Q  next key    L  light    Ctrl  crouch    Right mouse  look closely"
		if not j.is_empty() and not game.coach.on:
			s = "H  walk me through it    " + s
	_keys.text = s
	_job.reset_size()


## With no call in hand during a storm: the affected signal the player is at, or the one in most need.
func _storm_card(pl: Player) -> void:
	var st := game.storms
	var list := st.worst()
	var near: Dictionary = list[0]
	for r: Dictionary in list:
		if r.site.at.distance_to(pl.global_position) < 90.0:
			near = r
	var s: SignalSite = near.site
	var far := Vector2(s.at.x - pl.global_position.x, s.at.z - pl.global_position.z).length()
	_job.visible = true
	var dark := list.filter(func(r: Dictionary) -> bool: return Storms.state(r.site) == "dark").size()
	_job_title.text = "Storm: %s dark" % ("no signal" if dark == 0 else ("1 signal" if dark == 1 else "%d signals" % dark))
	_job_place.text = ("" if far < 90.0 else "Worst: ") + s.d.name
	_job_way.visible = true
	_job_way.text = Storms.WORD[Storms.state(s)] + ("   %s away" % distance(far) if far >= 90.0 else "")
	_job_time.text = "On the truck: %d stop signs, %s" % [st.signs_left(), "the generator" if st.generators_left() > 0 else "no generator"]
	var todo := st.steps(near)
	for i in 7:
		_checks[i].visible = far < 90.0 and i < todo.size()
		if i < todo.size():
			_checks[i].text = ("✓  " if todo[i][1] else "○  ") + todo[i][0]
			_checks[i].add_theme_color_override("font_color", UI.GREEN if todo[i][1] else UI.MUTED)


static func clock(t: float) -> String:
	var h := int(t / 3600.0) % 24
	return "%d:%02d %s" % [(h + 11) % 12 + 1, int(t / 60.0) % 60, "AM" if h < 12 else "PM"]


static func money(v: float) -> String:
	var s := str(absi(roundi(v)))
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return ("-" if v < 0 else "") + s


static func distance(m: float) -> String:
	return "%d ft" % (roundi(m * 3.281 / 50.0) * 50) if m < 300.0 else "%.1f mi" % (m / 1609.0)
