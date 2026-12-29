class_name Hud
extends CanvasLayer
## What is on the screen while working: what is under the crosshair, the tool in hand, the job.

const GAP := 16.0                    # from a message to the page beside it and to the edge
const SIDE := 24.0                   # from the edge of the view to what stands along it

var game: Game
var _root := Control.new()
var _dot := Control.new()
var _prompt := VBoxContainer.new()
var _name: Label
var _act: HBoxContainer
var _second: HBoxContainer
var _ring := ProgressBar.new()
var _meter := PanelContainer.new()
var _volts: Label
var _tools: Array[PanelContainer] = []
var _tool_names: Array[Label] = []
var _tools_were := []           # what they last showed
var _bag: Label
var _clock: Label
var _job := PanelContainer.new()
var _job_box := VBoxContainer.new()
var _job_title: Label
var _job_place: Label
var _job_way: Label
var _job_time: Label
var _checks: Array[HBoxContainer] = []
var _keys := HFlowContainer.new()
var _left := VBoxContainer.new()     # the tools and what is carried
var _speed: Label
var _toasts := BoxContainer.new()
var _thin := false                   # they stand in one line, in the margin below an open page
var _low := false
var _wide := 0.0                     # the room beside an open page that the messages have, or 0 for the whole width
var _strip := Rect2(0, 22, 0, 0)     # where the messages stand over the city: how far right of the middle, how far down, how wide
var lift := 0.0                      # how much higher than usual what is over the row of keys stands: the keys take more than one row
var _brief := false                  # the walk-through leaves out the reasons while a message needs its room
var aside := 0.0                     # and how far to the right of the middle, clear of what is in the corner
var _coach := PanelContainer.new()
var _coach_top: Label
var _coach_do: Label
var _coach_why: Label
var _coach_how: Label
var _coach_known: Label
var _coach_foot: Label
var _mark := Control.new()
var _mark_at := Vector3.INF
var _mark_now := [Vector2.ZERO, false]     # where it belongs on the screen, and whether the thing is seen there
var _mark_q := Vector2.INF          # where it is drawn
var _mark_way := Vector2.DOWN       # and where the arrow points
var _slide := Vector2.ZERO
const EDGE := 48.0
var _t := 0.0
var _on_it := false
var _hints := []
var _flash := ColorRect.new()
var _hands: Label                   # what is in the hands: an extinguisher, a hose
var _debug: Label
var map := Minimap.new()


## What the buildings and their devices have to say comes in through the group "hud".
func open_panel(system: FireSystem, _device: Node) -> void:
	game.windows.panel(system)


func flash_screen(color: Color) -> void:
	if GameState.reduce_flashing:
		return
	_flash.color = color
	_flash.create_tween().tween_property(_flash, "color:a", 0.0, 0.5)


func set_hands_text(text: String) -> void:
	_hands.text = text


func set_fire_debug(text: String) -> void:
	_debug.text = text


func _ready() -> void:
	layer = 5
	add_to_group("hud")
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme(true)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dot.draw.connect(_draw_dot)
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_dot)
	_prompt.add_theme_constant_override("separation", 1)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_prompt)
	_name = _line(23, UI.DARK.TEXT, true)
	_act = cap("", "", 18)
	_second = cap("", "", 18)
	_prompt.add_theme_constant_override("separation", 6)
	for l: Control in [_name, _act, _second]:
		_prompt.add_child(l)
	_ring.show_percentage = false
	_ring.max_value = 1.0
	_ring.custom_minimum_size = Vector2(170, 5)
	_ring.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_ring.add_theme_stylebox_override("background", UI.box(Color(0, 0, 0, 0.5), 2))
	_ring.add_theme_stylebox_override("fill", UI.box(UI.DARK.ACCENT, 2))
	_prompt.add_child(_ring)
	# The meter.
	_meter.add_theme_stylebox_override("panel", UI.box(Color(0.90, 0.66, 0.08), 8, 8))
	_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_meter.position = Vector2(-110, -130)
	var screen := PanelContainer.new()
	screen.add_theme_stylebox_override("panel", UI.box(Color(0.70, 0.75, 0.66), 4, 10))
	_volts = UI.label("0 V AC", 26, Color(0.08, 0.10, 0.08))
	_volts.add_theme_font_override("font", UI.meter_font())
	_volts.custom_minimum_size.x = 190
	_volts.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	screen.add_child(_volts)
	_meter.add_child(screen)
	_root.add_child(_meter)
	# Tools and parts, bottom left.
	var left := _left
	left.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.offset_left = 24
	left.offset_bottom = -22
	left.add_theme_constant_override("separation", 8)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(left)
	_bag = _line(18, UI.DARK.TEXT)
	_bag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_bag)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(row)
	for i in 4:
		var p := PanelContainer.new()
		var l := UI.label("", 18, UI.DARK.TEXT)
		p.add_child(l)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(p)
		_tools.append(p)
		_tool_names.append(l)
	# The job, top left.
	_clock = _line(22, UI.DARK.TEXT, true)
	_clock.position = Vector2(28, 18)
	_root.add_child(_clock)
	_job.position = Vector2(28, 56)
	_job.custom_minimum_size.x = 330
	_job.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.86), 8, 14, UI.DARK.LINE, 1))
	_job.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_job_box.add_theme_constant_override("separation", 3)
	_job.add_child(_job_box)
	_root.add_child(_job)
	_job_title = UI.label("", 23, UI.DARK.TEXT, true)
	_job_place = UI.label("", 18, UI.DARK.TEXT)
	_job_way = UI.label("", 18, UI.DARK.ACCENT)
	_job_time = UI.label("", 17, UI.DARK.MUTED)
	for l: Label in [_job_title, _job_place, _job_way, _job_time]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 302
		_job_box.add_child(l)
	for i in 7:
		var l := UI.check("", false, 17, UI.DARK.MUTED)
		_checks.append(l)
		_job_box.add_child(l)
	_keys.add_theme_constant_override("h_separation", 20)
	_keys.add_theme_constant_override("v_separation", 6)
	_keys.alignment = FlowContainer.ALIGNMENT_END
	_keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_keys.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_keys.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_keys.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_keys.offset_right = -24
	_keys.offset_bottom = -22
	_root.add_child(_keys)
	_speed = _line(38, UI.DARK.TEXT, true)
	_speed.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_speed.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# Over the row of keys, which can be as wide as the screen.
	_speed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_speed.offset_bottom = -64
	_root.add_child(_speed)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = 22
	_toasts.add_theme_constant_override("separation", 6)
	_toasts.vertical = true
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Over the tablet too: what was said there would be missed otherwise.
	var over := CanvasLayer.new()
	over.layer = 30
	var hold := Control.new()
	hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.theme = _root.theme
	add_child(over)
	over.add_child(hold)
	hold.add_child(_toasts)
	GameState.toast.connect(toast)
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_flash)
	_hands = _line(18, UI.DARK.TEXT)
	_hands.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hands.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hands.grow_vertical = Control.GROW_DIRECTION_BEGIN
	# Over the row of keys, like the speed.
	_hands.offset_bottom = -76
	_hands.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_hands)
	_debug = _line(17, UI.DARK.MUTED)
	_debug.position = Vector2(400, 90)
	_root.add_child(_debug)
	map.game = game
	_root.add_child(map)
	_coach_card()


## The walk-through: a card at the top right, and a ring round the thing it talks about.
func _coach_card() -> void:
	_coach.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.SURFACE, 0.93), 8, 16, UI.DARK.ACCENT.darkened(0.3), 1))
	_coach.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coach.custom_minimum_size.x = 400
	_coach.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_coach.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_coach.offset_right = -24
	_coach.offset_top = 20
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	_coach.add_child(v)
	_coach_top = UI.label("", 17, UI.DARK.ACCENT, true)
	_coach_do = UI.label("", 23, UI.DARK.TEXT, true)
	_coach_why = UI.label("", 18, UI.DARK.TEXT)
	_coach_how = UI.label("", 18, UI.DARK.ACCENT)
	_coach_known = UI.label("", 17, UI.DARK.GREEN)
	_coach_foot = UI.label("", 17, UI.DARK.MUTED)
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
	var c: Node = game.helper
	var s: Dictionary = c.step
	if game.first.leads():
		s = game.first.step
		_coach_top.text = "GETTING STARTED"
		_coach_do.text = Keys.fill(s.do)
		_coach_why.text = Keys.fill(s.why)
		_coach_why.visible = s.why != "" and not _brief
		_coach_how.text = Keys.fill(s.how)
		_coach_how.visible = true
		_coach_known.visible = false
		_coach_foot.text = Keys.fill("{go_on}  skip this")
		_coach.visible = true
		_mark.visible = true
		_coach.reset_size()
		return
	_coach.visible = not s.is_empty()
	_mark.visible = _coach.visible
	if s.is_empty():
		return
	_coach_top.text = "LESSON: " + str((game.crew.lessons() if game.crew else Coach.all()).get(c.lesson, [""])[0]).to_upper() if c.lesson != "" else "WALK-THROUGH"
	_coach_do.text = Keys.fill(s.do)
	_coach_why.text = Keys.fill(s.why)
	_coach_foot.text = Keys.fill("{coach}  hides this")
	_coach_why.visible = s.why != "" and not _brief
	_coach_how.text = Keys.fill(c.how())
	_coach_how.visible = _coach_how.text != ""
	_coach_known.text = "\n".join(c.known.slice(-4).map(func(t: String) -> String: return "·  " + t))
	_coach_known.visible = not c.known.is_empty() and not _brief
	_coach.reset_size()


## The mark in the middle: a dot, and a ring round it when there is something to use.
func _draw_dot() -> void:
	var c := _root.size / 2.0
	var r: float = [2.6, 5.0, 2.6][GameState.dot]
	if GameState.dot == 2:
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			_dot.draw_line(c + d * 5.0, c + d * 15.0, Color(0, 0, 0, 0.6), 5.0)
			_dot.draw_line(c + d * 6.0, c + d * 14.0, Color.WHITE, 2.5)
	_dot.draw_circle(c, r + 1.4, Color(0, 0, 0, 0.55), true, -1.0, true)
	_dot.draw_circle(c, r, Color(1, 1, 1, 0.95), true, -1.0, true)
	if _on_it:
		_dot.draw_arc(c, r + 8.0, 0, TAU, 32, Color(0, 0, 0, 0.5), 4.5, true)
		_dot.draw_arc(c, r + 8.0, 0, TAU, 32, Color.WHITE, 2.2, true)


## A key as it looks on the keyboard, and what it does.
static func cap(key: String, text: String, size := 17) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	var sb := UI.box(Color(0.95, 0.95, 0.94, 0.95), 4, 0)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.border_width_bottom = 3
	sb.border_color = Color(0.68, 0.69, 0.70)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(UI.label(key, size - 1, Color(0.09, 0.10, 0.11), true))
	row.add_child(p)
	var l := UI.label(text, size, UI.DARK.TEXT)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	row.add_child(l)
	return row


## Where the mark goes on a screen this big: [place, whether the thing itself is seen there]. `l` is the thing as the camera
## has it and `p` where it falls on the screen. Out of sight it stands at the edge, on the side to turn to: as they turn
## around it runs along the bottom from one side to the other, and never jumps across.
static func mark_place(l: Vector3, p: Vector2, room: Vector2) -> Array:
	var edge := Rect2(Vector2(EDGE, EDGE), room - Vector2(EDGE, EDGE) * 2.0)
	if l.z < -0.05 and edge.has_point(p):
		return [p, true]
	var d := Vector2(l.x, -l.y + maxf(0.0, l.z) * 0.6)
	d = Vector2.DOWN if d.length() < 0.001 else d.normalized()
	var half := edge.size / 2.0
	return [room / 2.0 + d * minf(half.x / maxf(absf(d.x), 0.0001), half.y / maxf(absf(d.y), 0.0001)), false]


## On which side of somebody who looks along `face` a thing is that lies this way from them.
static func side(to: Vector3, face: Vector3) -> String:
	var flat := Vector2(to.x, to.z)
	if flat.length() < 1.5:
		return "above you" if to.y > 1.5 else "right by your feet" if to.y < -1.0 else "right next to you"
	var a := rad_to_deg(Vector2(face.x, face.z).angle_to(flat))
	var hand := "right" if a > 0.0 else "left"
	a = absf(a)
	if a < 25.0:
		return "ahead"
	return "ahead on your " + hand if a < 65.0 else "on your " + hand if a < 115.0 else "behind you on your " + hand if a < 155.0 else "behind you"


## Clear of the cards, by the shortest way.
func _clear_of_cards(q: Vector2) -> Vector2:
	for c: Control in [_job, _coach, map, _keys, _clock, _hands, _meter]:
		if not c.is_visible_in_tree():
			continue
		var r := Rect2(c.position, c.size * c.scale).grow(30.0)
		if not r.has_point(q):
			continue
		var best := Vector2.INF
		for w: Vector2 in [Vector2(r.end.x, q.y), Vector2(r.position.x, q.y), Vector2(q.x, r.end.y), Vector2(q.x, r.position.y)]:
			if w.x > 20.0 and w.y > 20.0 and w.x < _root.size.x - 20.0 and w.y < _root.size.y - 20.0 and q.distance_squared_to(w) < q.distance_squared_to(best):
				best = w
		if best != Vector2.INF:
			q = best
	return q


## Each frame: where the mark belongs, and how much of the way there from where it was is left.
func _move_mark(at: Vector3, delta: float) -> void:
	if at == Vector3.INF:
		_mark_at = at
		_mark_q = Vector2.INF
		return
	var cam := game.player.cam
	var room := _root.size
	var p := cam.unproject_position(at) * room / Vector2(get_viewport().get_visible_rect().size)
	var was: Array = _mark_now
	_mark_now = mark_place(cam.global_transform.affine_inverse() * at, p, room)
	var q := _clear_of_cards(_mark_now[0])
	if q != _mark_now[0]:
		_mark_now = [q, false]
	_mark_way = p - q if q.distance_to(p) > 1.0 and not cam.is_position_behind(at) else q - room / 2.0
	if _mark_q != Vector2.INF:
		# Another thing, or the edge instead of the thing: it slides there.
		if _mark_at.distance_to(at) > 1.0 or was[1] != _mark_now[1] or (was[0] as Vector2).distance_to(q) > 80.0:
			_slide = _mark_q - q
		_slide *= exp(-9.0 * delta)
	else:
		_slide = Vector2.ZERO
	_mark_q = q + _slide
	_mark_at = at


func _draw_mark() -> void:
	if _mark_at == Vector3.INF:
		return
	var cam := game.player.cam
	var far := cam.global_position.distance_to(_mark_at)
	var q := _mark_q
	var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
	var t := Hud.distance(far) if far > 15.0 else "%d ft" % roundi(far * 3.281)
	if _mark_now[1]:
		var r := lerpf(17.0, 22.0, beat) if game.player.close_up else lerpf(20.0, 27.0, beat)
		_mark.draw_arc(q, r, 0, TAU, 40, Color(0, 0, 0, 0.55), 6.0, true)
		_mark.draw_arc(q, r, 0, TAU, 40, UI.DARK.ACCENT, 3.0, true)
		if far <= 7.0:
			return
	else:
		var d := _mark_way.normalized() if _mark_way.length() > 0.01 else Vector2.DOWN
		var n := Vector2(-d.y, d.x)
		_mark.draw_colored_polygon(PackedVector2Array([q + d * (22.0 + beat * 6.0), q + n * 14.0, q - n * 14.0]), UI.DARK.ACCENT)
		t += ", " + side(_mark_at - cam.global_position, -cam.global_basis.z)
	var wide := UI.display_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	var at := q + Vector2(32.0 if q.x + wide + 50.0 < _root.size.x else -32.0 - wide, 6)
	_mark.draw_string_outline(UI.display_font(), at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 5, Color(0, 0, 0, 0.75))
	_mark.draw_string(UI.display_font(), at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.DARK.TEXT)


func _line(size: int, color: Color, heading := false) -> Label:
	var l := UI.label("", size, color, heading)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("outline_size", 4)
	return l


func toast(text: String, kind := "info") -> void:
	var p := PanelContainer.new()
	var edge: Color = {"warn": UI.DARK.AMBER, "danger": UI.DARK.RED, "good": UI.DARK.GREEN}.get(kind, UI.DARK.ACCENT)
	p.set_meta("edge", edge)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, 18, UI.DARK.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.set_meta("wide", minf(620.0, 12.0 + UI.theme().default_font_size + text.length() * 9.4))
	p.add_child(l)
	_fit(p)
	_toasts.add_child(p)
	_t = minf(_t, 0.03)                # room is found for it at once
	if _toasts.get_child_count() > 3:
		_toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval((3.0 + text.length() * 0.05) * GameState.toast_time)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


## Takes messages back that begin like this, once a page says the same.
func unsay(begins: String) -> void:
	for p in _toasts.get_children():
		if (p.get_child(0) as Label).text.begins_with(begins):
			_toasts.remove_child(p)
			p.queue_free()


func _fit(p: Control) -> void:
	var b := UI.box(Color(UI.DARK.SURFACE, 0.94), 6, 12)
	b.border_color = p.get_meta("edge")
	b.border_width_left = 4
	if _thin:
		b.content_margin_top = 3
		b.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", b)
	var l := p.get_child(0) as Label
	if _thin:
		var line := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 4.0
		l.custom_minimum_size.x = minf(line, _root.size.x - 68.0)
		return
	var most := _wide if _wide > 0.0 else _strip.size.x
	l.custom_minimum_size.x = l.get_meta("wide") if most <= 0.0 else minf(l.get_meta("wide"), most - 28.0)


## How wide the strip to the right of an open page is, for messages to stand in. 0 when it is too narrow for words.
static func beside(page: Rect2, view: Vector2) -> float:
	var free_ := view.x - page.end.x - 2.0 * GAP
	return free_ if page.has_area() and free_ >= 170.0 else 0.0


## Messages come in at the top. With a page open they stand beside it, so that they never cover its buttons, or at the
## in one line in the margin below it, when it leaves no room.
func _place_toasts() -> void:
	var low := not visible
	var wide := beside(game.windows.page(), _root.size) if low and _toasts.get_child_count() > 0 else (_wide if low else 0.0)
	var strip := Rect2(0, 22, 0, 0) if low else _between()
	var thin := low and wide <= 0.0 and game.windows.over_all()
	if thin == _thin and low == _low and is_equal_approx(wide, _wide) and strip.is_equal_approx(_strip):
		return
	_low = low
	_wide = wide
	_strip = strip
	_thin = thin
	_toasts.vertical = not thin
	_toasts.grow_vertical = Control.GROW_DIRECTION_BEGIN if low else Control.GROW_DIRECTION_END
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN if wide > 0.0 else Control.GROW_DIRECTION_BOTH
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT if wide > 0.0 else (Control.PRESET_CENTER_BOTTOM if low else Control.PRESET_CENTER_TOP))
	for p in _toasts.get_children():
		p.visible = true
		_fit(p)
	_toasts.offset_top = (-4.0 if thin else -14.0) if low else strip.position.y
	_toasts.offset_bottom = _toasts.offset_top
	if not low:
		_toasts.offset_left = strip.position.x
		_toasts.offset_right = strip.position.x
	if wide > 0.0:
		_toasts.offset_right = -GAP
		_toasts.offset_left = -GAP - wide


## As many of the messages as there is room for in the one line, the newest first.
func _line_up() -> void:
	var left := _root.size.x - 24.0
	for i in range(_toasts.get_child_count() - 1, -1, -1):
		var p := _toasts.get_child(i) as Control
		left -= p.get_combined_minimum_size().x + 6.0
		p.visible = left >= 0.0 or i == _toasts.get_child_count() - 1


## Over the city the messages stand in the middle, or as near to it as the job and the walk-through leave room. With
## large words there may be too little between the two: then they go below the walk-through.
func _between() -> Rect2:
	var from := _job.position.x + _job.size.x + GAP if _job.visible else _clock.position.x + _clock.size.x + GAP
	var to := _coach.position.x - GAP if _coach.visible else _root.size.x - GAP
	var half_ := _root.size.x / 2.0
	if to - from >= 300.0:
		var wide := minf(to - from, 648.0)
		return Rect2(clampf(half_, from + wide / 2.0, to - wide / 2.0) - half_, 22, wide, 0)
	return Rect2(_coach.position.x + _coach.size.x / 2.0 - half_, _coach.position.y + _coach.size.y + 10.0, _coach.size.x, 0)


## With large words in a small window the messages can come down as far as the crosshair. What is looked at is then told
## below them.
func _clear(spot: Vector2) -> float:
	var y := spot.y
	for p: Control in _toasts.get_children():
		var r := p.get_global_rect()
		if p.visible and r.end.y > spot.y - 8.0 and r.position.y < spot.y + _prompt.size.y and r.position.x < spot.x + _prompt.size.x and r.end.x > spot.x:
			y = maxf(y, r.end.y + 8.0)
	return y


## Finds room for everything along the bottom, whatever the size of the window and of the words. A few times a second.
func _arrange() -> void:
	var room := _root.size
	var brief := _coach.visible and _toasts.get_child_count() > 0 and _strip.position.y > 40.0
	if brief != _brief:
		_brief = brief
		_show_coach()
		_place_toasts()
	var corner := Rect2(SIDE, room.y - 22.0, 0, 0)
	for c: Control in [_left] + get_tree().get_nodes_in_group("hud_corner"):
		if c.is_visible_in_tree() and c.size.y > 4.0:
			corner = corner.merge(c.get_global_rect())
	# The job is told in short where the corner needs the room.
	if _job.visible and _job.position.y + _job.get_combined_minimum_size().y > corner.position.y - 8.0:
		for c in _checks:
			c.visible = false
	# The keys: in one row beside the corner, or in as many as it takes.
	var long := -20.0
	for c: Control in _keys.get_children():
		long += c.get_combined_minimum_size().x + 20.0
	_keys.custom_minimum_size.x = clampf(long, 0.0, room.x - SIDE - (corner.end.x + 20.0 if corner.size.y > 4.0 else SIDE))
	lift = maxf(0.0, _keys.size.y - 34.0)
	aside = maxf(0.0, corner.end.x + 12.0 - (room.x / 2.0 - 280.0)) if corner.size.y > 60.0 else 0.0
	_speed.offset_bottom = -64.0 - lift
	_hands.offset_bottom = -76.0 - lift
	_meter.offset_top = -130.0 - lift
	_meter.offset_bottom = _meter.offset_top
	for c: Control in [_speed, _hands]:
		c.offset_left = aside
		c.offset_right = aside
	# What is said on the air, and over it what the others write: at the left, or beside the job if that comes down so far.
	var low: Array[Rect2] = []
	for c: Control in [_left, _keys, _speed, _hands, _meter] + get_tree().get_nodes_in_group("hud_corner") + get_tree().get_nodes_in_group("hud_low"):
		if c.is_visible_in_tree() and c.size.y > 4.0:
			low.append(c.get_global_rect())
	var high: Array[Rect2] = [Rect2(28, 18, 330, 27)]
	# What the body asks for, at the right: over the keys, and over whatever reaches as far as that.
	var riding := game.player.truck != null or game.player.bike != null
	var middle := Rect2(room / 2.0 + Vector2(10, -6), Vector2(300, 126))      # where what is looked at is told
	for c: Control in get_tree().get_nodes_in_group("hud_marks"):
		if not c.is_visible_in_tree() or c.get_child_count() == 0:
			continue
		# In a small window they stand on top of each other at the edge, and not in the middle of the view.
		if c is BoxContainer:
			var across := -8.0
			for p: Control in c.get_children():
				across += p.get_combined_minimum_size().x + 8.0
			var tight := room.x - SIDE - across < middle.end.x and room.y < 640.0
			if tight != c.vertical:
				c.vertical = tight
				c.add_theme_constant_override("separation", 3 if tight else 8)
		var wants := c.get_combined_minimum_size()
		var from := room.x - SIDE - wants.x - 12.0
		var y := room.y - 66.0 - lift
		for r in low:
			if r.end.x > from and r.position.y < y + 4.0 and r.position.y > room.y / 2.0:
				y = r.position.y - 8.0
		c.offset_bottom = y - room.y
		c.offset_top = c.offset_bottom
		low.append(Rect2(from + 12.0, y - wants.y, wants.x, wants.y))
	# As many of the messages as there is room for, the newest first.
	var wide := maxf(_strip.size.x, 320.0)
	var left := _slot(room.x / 2.0 + _strip.position.x - wide / 2.0, wide, low, []).end.y - _strip.position.y
	left = minf(left, room.y * 0.45 - 22.0)
	for i in range(_toasts.get_child_count() - 1, -1, -1):
		var p := _toasts.get_child(i) as Control
		left -= p.get_combined_minimum_size().y + 6.0
		p.visible = left >= 0.0 or i == _toasts.get_child_count() - 1
	for c: Control in [_job, _coach, _toasts]:
		if c.visible and c.size.y > 4.0:
			high.append(c.get_global_rect())
	# Never so wide that it comes to the middle, where what is looked at is told.
	var most := clampf(room.x / 2.0 - 130.0, 300.0, 544.0)
	var best := _slot(18.0, most, low, high)
	if best.size.y < game.air.tall(best.size.x) + 60.0:
		var x := maxf(corner.end.x, _job.get_rect().end.x if _job.visible else 0.0) + 16.0
		if room.x - x - SIDE > 300.0:
			var other := _slot(x, minf(544.0, room.x - x - SIDE), low if riding else low + ([middle] as Array[Rect2]), high)
			if other.size.y > best.size.y:
				best = other
	game.air.stand(Vector2(best.position.x, best.end.y), best.size.x)
	var said := Rect2(best.position.x, best.end.y - game.air.tall(best.size.x), best.size.x, game.air.tall(best.size.x))
	best.size.y -= said.size.y
	game.together.stand(Vector2(best.position.x + 6.0, best.end.y), minf(best.size.x - 6.0, 460.0), best.size.y)
	if map.wanted:
		var written := game.together._box.get_combined_minimum_size()
		if written.y > 4.0:
			said = said.expand(best.end - Vector2(0, written.y)).expand(best.end)
		_place_map(low, middle, said)


## The small map: at the right, over all that stands along the bottom there, below the walk-through, and beside what is said.
func _place_map(low: Array[Rect2], middle: Rect2, said: Rect2) -> void:
	var room := _root.size
	var from := room.x - SIDE - map.size.x - 12.0
	var y := room.y - 66.0 - lift
	for r in low:
		if r.end.x > from and r.position.y < y + 4.0 and r.position.y > room.y / 2.0:
			y = r.position.y - 8.0
	var others: Array[Rect2] = []
	for c: Control in [_job, _coach] + _toasts.get_children() + get_tree().get_nodes_in_group("hud_over"):
		if c.is_visible_in_tree() and c.size.y > 4.0:
			others.append(c.get_global_rect().grow(6.0))
	if game.player.truck == null and game.player.bike == null:
		others.append(middle)
	if said.size.y > 4.0:
		others.append(said.grow(4.0))
	others.append_array(low)
	map.stand(Vector2(room.x - SIDE, y), 18.0, others)


## The free part of a column of the view, between what hangs from the top and what stands along the bottom.
func _slot(x: float, wide: float, low: Array[Rect2], high: Array[Rect2]) -> Rect2:
	var top := 18.0
	var end := _root.size.y - 22.0
	for r in low:
		if r.position.x < x + wide and r.end.x > x:
			end = minf(end, r.position.y - 10.0)
	for r in high:
		if r.position.x < x + wide and r.end.x > x:
			top = maxf(top, r.end.y + 8.0)
	return Rect2(x, top, wide, maxf(0.0, end - top))


func _say(row: HBoxContainer, key: String, text: String) -> void:
	(row.get_child(0).get_child(0) as Label).text = key
	(row.get_child(1) as Label).text = text


func _process(delta: float) -> void:
	var pl := game.player
	visible = not game.windows.busy()
	_place_toasts()
	_toasts.visible = game.windows.open_ != "title"
	if _thin:
		_line_up()
	if not visible:
		return
	var free_mouse := pl.close_up != null
	var at := _root.get_local_mouse_position() if free_mouse else _root.size / 2.0
	var riding := pl.truck != null or pl.bike != null
	_dot.visible = not free_mouse and not riding
	if _dot.visible and _on_it != (pl.target != null):
		_on_it = pl.target != null
		_dot.queue_redraw()
	var u := pl.target
	var show_u := u != null and not pl.frozen
	_prompt.visible = show_u or pl.target_far != null
	var spot := (at + Vector2(22, 14)).min(_root.size - Vector2(360, 120))
	if _prompt.visible:
		spot.y = _clear(spot)
	_prompt.position = spot
	if show_u:
		var hint := Usable.say(u.hint)
		var second := Usable.say(u.second_hint)
		var label := Usable.say(u.label)
		_name.text = label if GameState.help >= 1 or label.length() < 1 else ""
		_name.visible = _name.text != ""
		_act.visible = u.act.is_valid() and hint != "" and GameState.help >= 1
		_say(_act, Keys.fill("{click}") if free_mouse else Keys.title("use"), hint)
		_second.visible = u.second.is_valid() and second != "" and GameState.help >= 1
		_say(_second, Keys.title("work"), second if GameState.press_once else second + "  (hold)")
		_ring.visible = pl.held > 0.0
		_ring.value = pl.held / maxf(u.hold, 0.01)
	elif pl.target_far:
		_name.visible = GameState.help >= 1
		_name.text = Usable.say(pl.target_far.label)
		_act.visible = false
		_second.visible = false
		_ring.visible = false
	_meter.visible = Kit.tool in ["meter", "light"] and not riding
	_volts.text = pl.reading if pl.reading != "" else ("-- fc" if Kit.tool == "light" else (game.crew.idle_reading if game.crew else "-- V"))
	var names := [Keys.title("hands") + "  " + str(game.crew.tools[0]), Keys.title("keys") + "  " + str(game.crew.tools[1]), Keys.title("meter") + "  " + str(game.crew.tools[2])] if game.crew else [Keys.title("hands") + "  Hands", Keys.title("keys") + "  " + Kit.KEYS[Kit.key], Keys.title("meter") + "  Meter"]
	if game.crew and game.crew.tools.size() > 3:
		names.append(Keys.title("gauge") + "  " + str(game.crew.tools[3]))
	# Their looks are laid out anew when set, so only when something is different.
	var tools_now := [names, Kit.tool, riding, game.crew == null]
	for i in (_tools.size() if tools_now != _tools_were else 0):
		if i >= names.size():
			_tools[i].visible = false
			continue
		var on: bool = Kit.tool == (Kit.TOOLS[i] if i < 3 else "light")
		_tools[i].add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.ACCENT if on else UI.DARK.SURFACE, 0.95 if on else 0.8), 6, 8))
		_tool_names[i].text = names[i]
		_tool_names[i].add_theme_color_override("font_color", UI.DARK.ON_ACCENT if on else UI.DARK.TEXT)
		_tools[i].visible = not riding and (game.crew == null or str(game.crew.tools[i]) != "")
	_tools_were = tools_now
	var bag := ""
	for i in Kit.carried.size():
		bag += ("> " if i == Kit.chosen else "   ") + Kit.title(Kit.carried[i]) + "\n"
	_bag.text = bag.trim_suffix("\n")
	_bag.visible = bag != "" and not riding
	_speed.visible = riding
	if pl.truck:
		_speed.text = "%d mph" % roundi(absf(pl.truck.speed) * 2.237)
		_speed.visible = not pl.truck.dials_seen()      # the dash says it
	elif pl.bike:
		_speed.text = "%d mph" % roundi(absf(pl.bike.speed) * 2.237)
	elif pl.perch.has("metro"):
		_speed.text = game.metro.dial()
		_speed.visible = _speed.text != ""
	var w: Variant = game.first.where() if game.first.leads() else game.helper.where()
	_move_mark(w if w != null else Vector3.INF, delta)
	_mark.queue_redraw()
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_slow()
		_show_coach()


static func _tick(row: HBoxContainer, text: String, done: bool) -> void:
	var i := row.get_child(0) as TextureRect
	i.texture = UI.icon("check" if done else "ring", 19)
	i.modulate = UI.DARK.GREEN if done else UI.DARK.MUTED
	var l := row.get_child(1) as Label
	l.text = text
	l.add_theme_color_override("font_color", UI.DARK.GREEN if done else UI.DARK.TEXT)


func _slow() -> void:
	var pl := game.player
	_clock.text = "%s%s   %s" % ["" if game.work.practice else game.desk.weekday().left(3) + "  ", clock(game.signals.clock), "FREE ROAM" if game.roaming else "PRACTICE" if game.work.practice else "$%s" % money(game.work.money)]
	var j: Dictionary = game.work.active
	_job.visible = not j.is_empty() and pl.close_up == null
	if not j.is_empty():
		_job_title.text = j.title
		var spot := game.spot(j)
		_job_place.text = spot.name
		var to: Vector3 = spot.at - pl.cam.global_position
		var far := Vector2(to.x, to.z).length()
		var f := -pl.cam.global_basis.z
		var turn := rad_to_deg(Vector2(f.x, f.z).angle_to(Vector2(to.x, to.z)))
		_job_way.visible = far > 45.0
		_job_way.text = "%s   %s" % [distance(far), "ahead" if absf(turn) < 25 else ("behind you" if absf(turn) > 140 else ("to the right" if turn > 0 else "to the left"))]
		_job_time.text = "%d min on the job, target %d" % [int(game.work.minutes), j.limit]
		var more: String = game.crew.card_line(j) if game.crew else ""
		if more != "":
			_job_time.text += "\n" + more
		var list: Array = game.work.checks()
		for i in 7:
			_checks[i].visible = GameState.help >= 1 and far < 120.0 and i < list.size()
			if i >= list.size():
				continue
			_tick(_checks[i], list[i][0], list[i][1])
		if game.work.ready_to_close():
			_job_way.visible = true
			_job_way.text = Keys.fill("Ready. {tablet} to file the report.")
	elif not game.storms.active.is_empty() and pl.close_up == null:
		_storm_card(pl)
	var s := []
	if GameState.help >= 1:
		if pl.truck:
			s = [[Keys.both("forward", "back"), "drive, brake"], [Keys.title("jump"), "hard brake"], [Keys.title("handbrake"), "handbrake"], [Keys.title("use"), "get out"], [Keys.title("tablet"), game.devices.at_hand()]]
			if pl.truck is EngineTruck or pl.truck is PoliceCar:
				s = pl.truck.hints()
		elif pl.bike:
			s = [[Keys.both("forward", "back"), "pedal, brake"], [Keys.title("run"), "pedal hard"], [Keys.title("work"), "bell"], [Keys.title("use"), "get off"], [Keys.title("phone"), "phone"]]
		elif pl.close_up:
			s = [[Keys.fill("{step_back}"), "step back"]] + ([["Keyboard", "digits, arrows, Enter and Backspace work the keys"]] if not Pad.on and pl.close_up.info.get("keys", false) else [])
		elif game.crew and not game.crew.hints().is_empty():
			s = game.crew.hints()
		elif pl.perch.has("metro"):
			s = game.main.metro.hints()
		elif not pl.perch.is_empty():
			s = [[Keys.title("down"), "come down"], [Keys.fill("{move}"), "move the bucket"], [Keys.both("jump", "crouch"), "up, down"], ["%s %s %s" % [Keys.title("hands"), Keys.title("keys"), Keys.title("meter")], "tools"], [Keys.fill("{wheel}"), "choose a part"]]
		else:
			s = [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("next_key"), "next key"], [Keys.title("torch"), "light"], [Keys.title("crouch"), "crouch"], [Keys.fill("{zoom}"), "look closely"]]
			if game.crew:
				s.remove_at(1)
		if not j.is_empty() and not game.helper.on:
			s.push_front([Keys.title("coach"), "walk me through it"])
	if game.wreck.may_go_on():
		s = s.duplicate()
		s.push_front([Keys.title("go_on"), "carry on"])
	if s != _hints:
		_hints = s
		for c in _keys.get_children():
			_keys.remove_child(c)
			c.queue_free()
		for q: Array in s:
			_keys.add_child(cap(q[0], q[1]))
	game.first.tick(0.2)
	map.tick(0.2)
	_arrange()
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
			_tick(_checks[i], todo[i][0], todo[i][1])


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
