class_name RadioFace
extends Control
## Draws the faces of radio gear: the live screen with the printing round it, all in millimetres of the real
## thing. `RadioFace.on` puts one on a flat piece of a model. Call `show_data` when something changes; it is
## drawn again only then.

const BLUE := Color8(47, 85, 232)
const PALE := Color8(217, 224, 210)
const NAVY := Color8(12, 26, 60)
const INK := Color8(24, 30, 26)
const WHITE := Color(0.93, 0.95, 0.97)
const GREY := Color(0.60, 0.64, 0.68)
const GOOD := Color(0.36, 0.90, 0.48)
const LOOK := Color(1.0, 0.74, 0.20)
const BAD := Color(1.0, 0.33, 0.26)

var kind := ""
var data := {}
var k := 6.0                        # dots to a millimetre
var port: SubViewport


## A face `mm` big for a model: gives the control, whose `port` is already in `parent`'s tree.
static func on(parent: Node, kind_: String, mm: Vector2, dots := 6.0, see_through := false) -> RadioFace:
	var f := RadioFace.new()
	f.kind = kind_
	f.k = dots
	f.size = mm * dots
	f.port = SubViewport.new()
	f.port.size = Vector2i(mm * dots)
	f.port.transparent_bg = see_through
	f.port.disable_3d = true
	f.port.gui_disable_input = true
	f.port.render_target_update_mode = SubViewport.UPDATE_ONCE
	f.port.add_child(f)
	parent.add_child(f.port)
	return f


func show_data(d: Dictionary) -> void:
	if d.hash() == data.hash() and not data.is_empty():
		return
	data = d.duplicate(true)
	queue_redraw()
	if port and not _asleep:
		port.render_target_update_mode = SubViewport.UPDATE_ONCE


var _asleep := false

## Out of sight a face holds no picture: it is drawn again when somebody comes near.
func rest(on: bool) -> void:
	if on == _asleep or port == null:
		return
	_asleep = on
	port.size = Vector2i(2, 2) if on else Vector2i(size)
	port.render_target_update_mode = SubViewport.UPDATE_DISABLED if on else SubViewport.UPDATE_ONCE


## A flat piece facing -Z that shows part of a face (`area` in mm of the whole), glowing or printed.
func piece(parent: Node3D, area: Rect2, at: Vector3, glow := true, bright := 1.0) -> MeshInstance3D:
	var mm := size / k
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = area.size * 0.001
	mi.mesh = q
	mi.position = at
	mi.rotation.y = PI
	var m := StandardMaterial3D.new()
	m.albedo_texture = port.get_texture()
	m.uv1_scale = Vector3(area.size.x / mm.x, area.size.y / mm.y, 1.0)
	m.uv1_offset = Vector3(area.position.x / mm.x, area.position.y / mm.y, 0.0)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	if glow:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(bright, bright, bright)
	else:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.5
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- in millimetres

func _box(x: float, y: float, w: float, h: float, c: Color, round_ := 0.0) -> void:
	if round_ <= 0.0:
		draw_rect(Rect2(x * k, y * k, w * k, h * k), c)
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(int(round_ * k))
	draw_style_box(sb, Rect2(x * k, y * k, w * k, h * k))


func _edge(x: float, y: float, w: float, h: float, c: Color, t := 0.3) -> void:
	draw_rect(Rect2(x * k, y * k, w * k, h * k), c, false, t * k)


## Text with its capitals `h` mm tall, its baseline at y. `side` is -1 from x on, 0 about x, 1 up to x.
func _say(t: String, x: float, y: float, h: float, c: Color, side := -1, max_w := 0.0, font: Font = null) -> float:
	if font == null:
		font = UI.road_font()
	var px := maxi(6, roundi(h * k / 0.70))
	var w := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while max_w > 0.0 and w > max_w * k and px > 6:
		px -= 1
		w = font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x * k - w * (side + 1) / 2.0, y * k), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
	return w / k


func _line(a: Vector2, b: Vector2, c: Color, t := 0.3) -> void:
	draw_line(a * k, b * k, c, t * k, true)


func _dot(x: float, y: float, r: float, c: Color) -> void:
	draw_circle(Vector2(x, y) * k, r * k, c, true, -1.0, true)


func _bars(x: float, y: float, s: float, c: Color, off: Color, u := 1.0) -> void:
	var n := clampi(ceili(s * 5.0), 0, 5)
	for i in 5:
		var h := (1.0 + i * 0.75) * u
		_box(x + i * 1.15 * u, y - h, 0.8 * u, h, c if i < n else off)


func _battery(x: float, y: float, v: float, c: Color, u := 1.0) -> void:
	_edge(x, y - 3.4 * u, 6.0 * u, 3.4 * u, c, 0.3 * u)
	_box(x + 6.0 * u, y - 2.4 * u, 0.6 * u, 1.4 * u, c)
	_box(x + 0.6 * u, y - 2.8 * u, 4.8 * u * clampf(v, 0.05, 1.0), 2.2 * u, c)


func _draw() -> void:
	match kind:
		"TB-41": _tb41()
		"TB-38": _tb38()
		"QT-5": _qt5()
		"mobile": _mobile()
		"console": _console()
		"voter": _voter()
		"clock": _clock()
		"alarm": _alarm()
		"control": _control()
		"needle": _needle()
		"sweep", "distance": _trace()
		"monitor": _monitor()


## What every radio shows: {group, zone, place, s, battery, text, tx, rx, who, lamp}.
func _d(key: String, other: Variant) -> Variant:
	return data.get(key, other)


# ---------------------------------------------------------------- handhelds

func _colour_screen(x: float, y: float, w: float, h: float, ground: Color) -> void:
	_box(x, y, w, h, ground)
	if _d("off", false):
		_box(x, y, w, h, Color(0.03, 0.035, 0.045))
		return
	var tx: bool = _d("tx", false)
	_box(x, y, w, 5.2, ground.darkened(0.45))
	_bars(x + 1.2, y + 4.4, _d("s", 0.8), WHITE, Color(1, 1, 1, 0.22), 0.95)
	_say(_d("clock", "10:42"), x + w / 2.0, y + 4.0, 2.4, WHITE, 0)
	_battery(x + w - 7.8, y + 4.3, _d("battery", 0.8), WHITE)
	_say(_d("zone", "POLICE"), x + 1.6, y + 10.0, 2.5, Color(1, 1, 1, 0.72), -1, w * 0.6)
	_say("CH %d" % int(_d("place", 1)), x + w - 1.6, y + 10.0, 2.5, Color(1, 1, 1, 0.72), 1)
	_say(_d("group", "DISPATCH"), x + w / 2.0, y + 17.0, 4.4, WHITE, 0, w - 3.0)
	var strip := y + 19.6
	if tx or _d("rx", false):
		_box(x, strip, w, 5.4, Color(0.80, 0.16, 0.12) if tx else Color(0.13, 0.55, 0.24))
		_say("TALKING" if tx else String(_d("who", "")), x + w / 2.0, strip + 4.0, 2.7, WHITE, 0, w - 3.0)
	elif String(_d("text", "")) != "":
		_box(x, strip, w, 5.4, Color(0.92, 0.62, 0.10))
		_say(_d("text", ""), x + w / 2.0, strip + 4.0, 2.7, Color(0.08, 0.06, 0.02), 0, w - 3.0)
	else:
		_say("ID %s" % _d("id", "7100412"), x + w / 2.0, strip + 4.0, 2.3, Color(1, 1, 1, 0.6), 0)
	var foot := y + h - 5.0
	_box(x, foot, w, 5.0, ground.darkened(0.45))
	for i in 3:
		_say(["ZONE", "SCAN", "MENU"][i], x + w * (i + 0.5) / 3.0, foot + 3.6, 2.0, WHITE if i != 1 or _d("scan", true) else GREY, 0)


func _tb41() -> void:
	_colour_screen(9.5, 38.0, 41.0, 35.0, BLUE.darkened(0.15))
	var c := Color(0.80, 0.82, 0.84)
	_say("TARNBROOK", 30.0, 9.6, 2.0, c, 0)
	_say("TB-41", 50.0, 36.2, 1.7, c, 1)
	var keys := ["1", "2 ABC", "3 DEF", "4 GHI", "5 JKL", "6 MNO", "7 PQRS", "8 TUV", "9 WXYZ", "*", "0", "#"]
	for i in 12:
		_key(keys[i], 14.5 + (i % 3) * 15.5, 99.6 + (i / 3) * 8.1, c)
	_say("<", 23.2, 84.4, 2.6, c, 0)
	_say(">", 36.8, 84.4, 2.6, c, 0)


func _key(t: String, x: float, y: float, c: Color) -> void:
	var a := t.split(" ")
	if a.size() == 1:
		_say(a[0], x, y + 1.3, 2.9, c, 0)
	else:
		_say(a[0], x - 2.2, y + 1.3, 2.9, c, 0)
		_say(a[1], x + 0.2, y + 1.1, 1.5, c.darkened(0.2), -1)


func _tb38() -> void:
	_colour_screen(12.0, 22.0, 46.0, 35.0, NAVY.lightened(0.06))
	var c := Color(0.82, 0.84, 0.86)
	_say("TARNBROOK", 12.0, 18.6, 2.0, c, -1)
	_say("TB-38", 58.0, 18.6, 2.0, c, 1)
	for i in 3:
		_say(["o", "oo", "ooo"][i], 19.0 + i * 16.0, 65.0, 1.8, c, 0)


func _qt5() -> void:
	var g := PALE if not _d("off", false) else PALE.darkened(0.5)
	_box(12.0, 17.0, 41.0, 21.0, g)
	if not _d("off", false):
		_bars(13.4, 21.6, _d("s", 0.8), INK, Color(INK, 0.12), 0.85)
		_say(_d("code", "CT 100.0"), 32.5, 21.6, 2.0, INK, 0)
		_battery(44.6, 21.6, _d("battery", 0.8), INK, 0.9)
		_say(_d("mhz", "453.2125"), 14.0, 29.0, 4.0, INK, -1, 28.0, UI.meter_font())
		_say("%02d" % int(_d("place", 1)), 51.4, 29.0, 4.0, INK, 1, 0.0, UI.meter_font())
		_say("TX" if _d("tx", false) else "RX" if _d("rx", false) else _d("group", "WORKS"), 14.0, 36.0, 3.2, INK, -1, 30.0)
	var c := Color(0.86, 0.87, 0.88)
	_say("QUILLMERE", 14.0, 14.6, 1.9, c, -1)
	_say("QT-5", 51.0, 14.6, 1.9, c, 1)
	for i in 16:
		_say(["1", "2", "3", "MENU", "4", "5", "6", "UP", "7", "8", "9", "DOWN", "*", "0", "#", "EXIT"][i], 14.6 + (i % 4) * 12.0, 77.2 + (i / 4) * 8.6, 2.6 if i % 4 < 3 else 1.6, c if i % 4 < 3 else Color(0.55, 0.78, 1.0), 0)


# ---------------------------------------------------------------- the mobile and the desk

func _mobile() -> void:
	var w := 78.0
	_box(34, 8, w, 27, NAVY.lightened(0.05))
	_bars(36, 13.6, _d("s", 0.9), WHITE, Color(1, 1, 1, 0.2))
	_say(_d("zone", "PUBLIC WORKS"), 45, 13.4, 2.6, GREY)
	_say(_d("clock", "10:42"), 110, 13.4, 2.8, WHITE, 1)
	_say(_d("group", "PUBLIC WORKS"), 36, 23.0, 5.6, WHITE, -1, w - 5)
	var t: String = "TALKING" if _d("tx", false) else String(_d("who", "")) if _d("rx", false) else String(_d("text", ""))
	if t != "":
		_box(34, 25.2, w, 5.0, Color(0.80, 0.16, 0.12) if _d("tx", false) else Color(0.13, 0.55, 0.24) if _d("rx", false) else Color(0.85, 0.55, 0.08))
		_say(t, 36, 29.0, 2.7, WHITE, -1, w - 5)
	for i in 5:
		_say(["ZONE", "SCAN", "DIR", "PAGE", "MENU"][i], 41.5 + i * 15.8, 34.2, 1.9, GREY, 0)
	_say("TARNBROOK", 34, 5.8, 1.9, GREY)
	_say("TB-60", 112, 5.8, 1.9, GREY, 1)
	_say("VOL", 17, 55.5, 2.0, GREY, 0)
	_say("CH", 160, 55.5, 2.0, GREY, 0)


## A dispatcher's screen: a tile for each group, the sites along the foot, the last calls down the side.
func _console() -> void:
	var w := size.x / k
	var h := size.y / k
	_box(0, 0, w, h, Color(0.055, 0.070, 0.090))
	_box(0, 0, w, 15, Color(0.09, 0.12, 0.155))
	_say("Dovecote", 6, 10.6, 5.4, WHITE)
	_say(_d("mode", "WIDE AREA"), w / 2.0, 10.4, 4.6, GOOD if _d("mode", "WIDE AREA") == "WIDE AREA" else BAD, 0)
	_say(_d("clock", "10:42:07"), w - 6, 10.6, 5.4, WHITE, 1)
	var tiles: Array = _d("tiles", [])
	var tw := (w - 128.0) / 4.0
	for i in tiles.size():
		var t: Dictionary = tiles[i]
		var x := 5.0 + (i % 4) * tw
		var y := 20.0 + (i / 4) * 63.0
		var c := Color(0.12, 0.155, 0.20)
		var state: String = t.get("state", "")
		if state == "talk": c = Color(0.10, 0.36, 0.19)
		if state == "send": c = Color(0.55, 0.13, 0.10)
		if state == "urgent": c = Color(0.72, 0.14, 0.08)
		_box(x, y, tw - 4.0, 58, c, 2.0)
		_say(t.name, x + 5, y + 11.0, 5.0, WHITE, -1, tw - 14)
		_say(t.get("who", ""), x + 5, y + 21.5, 4.4, Color(0.72, 0.95, 0.78) if state == "talk" else WHITE, -1, tw - 14)
		_say({"talk": "Talking", "send": "Sending", "urgent": "EMERGENCY", "wait": "Waiting for a channel"}.get(state, "Quiet"), x + 5, y + 30.5, 3.5, GREY if state == "" else WHITE)
		for b in 3:
			_box(x + 4 + b * (tw - 12) / 3.0, y + 40, (tw - 12) / 3.0 - 2.0, 13, Color(1, 1, 1, 0.09), 1.4)
			_say(["Talk", "Volume", "Patch"][b], x + 3 + (b + 0.5) * (tw - 12) / 3.0, y + 48.6, 3.4, WHITE, 0)
	var x0 := w - 118.0
	_box(x0, 20, 113, h - 62, Color(0.085, 0.11, 0.14), 2.0)
	_say("Last calls", x0 + 5, 29, 4.2, GREY)
	var calls: Array = _d("calls", [])
	for i in mini(calls.size(), 13):
		var y := 39.0 + i * 11.4
		_say(calls[i][0], x0 + 5, y, 3.8, GREY)
		_say(calls[i][1], x0 + 27, y, 3.8, WHITE, -1, 42)
		_say(calls[i][2], x0 + 108, y, 3.8, Color(0.62, 0.80, 1.0), 1, 38)
	var sites: Array = _d("sites", [])
	var sw := (w - 10.0) / maxf(1.0, sites.size())
	for i in sites.size():
		var s: Dictionary = sites[i]
		var c: Color = {"wide": GOOD, "site": LOOK, "failsoft": BAD, "off": BAD}[s.mode]
		_box(5 + i * sw, h - 36, sw - 3.0, 31, Color(0.12, 0.155, 0.20), 2.0)
		_dot(13 + i * sw, h - 27.4, 3.0, c)
		_say(s.name, 19 + i * sw, h - 25.4, 4.4, WHITE)
		_say({"wide": "In wide area", "site": "Site trunking", "failsoft": "Failsoft", "off": "Off the air"}[s.mode], 9 + i * sw, h - 16.8, 3.7, c)
		_say(s.get("alarm", "No alarms"), 9 + i * sw, h - 9.4, 3.4, GREY if s.get("alarm", "") in ["", "No alarms"] else LOOK, -1, sw - 11)


## The voter: a row for each talker and a column for each site, the picked one boxed.
func _voter() -> void:
	var w := size.x / k
	var h := size.y / k
	_box(0, 0, w, h, Color(0.045, 0.06, 0.075))
	_say("Moothall V", 6, 11, 5.0, WHITE)
	_say("Which site hears best", w - 6, 11, 4.2, GREY, 1)
	var rows: Array = _d("rows", [])
	var names: Array = _d("names", [])
	var cw := (w - 92.0) / maxf(1.0, names.size())
	for i in names.size():
		_say(names[i], 88 + (i + 0.5) * cw, 23, 3.7, GREY, 0, cw - 2)
	for r in rows.size():
		var y := 28.0 + r * 22.0
		_box(4, y, w - 8, 19, Color(1, 1, 1, 0.04), 1.5)
		_say(rows[r].who, 8, y + 8, 4.2, WHITE, -1, 76)
		_say(rows[r].group, 8, y + 15.4, 3.4, GREY, -1, 76)
		for i in names.size():
			var v: float = rows[r].levels[i]
			var x := 88 + i * cw
			_box(x + 3, y + 3, cw - 6, 7, Color(1, 1, 1, 0.08))
			if v > -150.0:
				_box(x + 3, y + 3, (cw - 6) * RadioNet.level(v), 7, GOOD if v > -100 else LOOK if v > -108 else BAD)
			_say("%d" % roundi(v) if v > -150.0 else "off", x + cw / 2.0, y + 16.4, 3.6, WHITE, 0)
			if i == int(rows[r].pick):
				_edge(x + 1.4, y + 1.2, cw - 2.8, 16.8, GOOD, 0.8)


# ---------------------------------------------------------------- in the shelter

func _clock() -> void:
	var w := size.x / k
	_box(0, 0, w, size.y / k, Color(0.02, 0.09, 0.05))
	var g := Color(0.45, 1.0, 0.62)
	var sats: int = _d("sats", 8)
	_say("LOCK" if sats > 3 else "HOLDOVER", 3, 8, 4.4, g if sats > 3 else LOOK, -1, 0, UI.mono_font())
	_say(_d("time", "14:42:07"), w - 3, 8, 4.4, g, 1, 0, UI.mono_font())
	for i in 8:
		var h := (4.0 + (i * 7 % 5)) if i < sats else 0.6
		_box(4 + i * 6.0, 21 - h, 4, h, g if i < sats else Color(g, 0.3))
	_say("%d SAT" % sats, 55, 20.6, 3.8, g, -1, 0, UI.mono_font())
	_say("DELAY %+d us" % int(_d("delay", 0)), w - 3, 20.6, 3.8, g, 1, 0, UI.mono_font())


func _alarm() -> void:
	var w := size.x / k
	_box(0, 0, w, size.y / k, Color(0.03, 0.07, 0.10))
	var list: Array = _d("list", [])
	var c := Color(0.62, 0.88, 1.0)
	if list.is_empty():
		_say("SENTRY 32", 4, 9, 4.0, c, -1, 0, UI.mono_font())
		_say("ALL CLEAR", 4, 19, 4.6, GOOD, -1, 0, UI.mono_font())
	for i in mini(3, list.size()):
		_say(list[i], 4, 8 + i * 7.4, 3.9, BAD if i == 0 else LOOK, -1, w - 8, UI.mono_font())
	if list.size() > 3:
		_say("+%d" % (list.size() - 3), w - 3, 22.8, 3.6, LOOK, 1, 0, UI.mono_font())


func _control() -> void:
	var w := size.x / k
	_box(0, 0, w, size.y / k, Color(0.03, 0.05, 0.09))
	var on: bool = _d("on", true)
	if not on:
		return
	var c := Color(0.70, 0.85, 1.0)
	_say("SITE %d  %s" % [int(_d("number", 1)), _d("name", "")], 3, 8, 4.0, c, -1, w - 6, UI.mono_font())
	_say(_d("mode", "WIDE AREA"), 3, 16, 4.0, GOOD if _d("mode", "WIDE AREA") == "WIDE AREA" else LOOK, -1, 0, UI.mono_font())
	_say("CTRL CH %d   CALLS %d" % [int(_d("control", 1)), int(_d("calls", 0))], 3, 23, 3.4, c, -1, 0, UI.mono_font())


## A watt meter: the same needle reads what goes up and, with the slug turned, what comes back.
func _needle() -> void:
	var w := size.x / k
	var h := size.y / k
	_box(0, 0, w, h, Color(0.93, 0.92, 0.86))
	var mid := Vector2(w / 2.0, h * 1.08)
	var r := h * 0.86
	var full: float = _d("full", 50.0)
	for i in 51:
		var a := PI * (1.25 - 0.5 * i / 50.0) + PI
		var d := Vector2(-cos(a), sin(a))
		var v := Vector2(cos(PI * (0.75 - 0.5 * i / 50.0)), -sin(PI * (0.75 - 0.5 * i / 50.0)))
		d = v
		_line(mid + d * r, mid + d * (r - (4.0 if i % 10 == 0 else 2.0)), INK, 0.4 if i % 10 == 0 else 0.22)
		if i % 10 == 0:
			_say("%d" % (full * i / 50.0), (mid + d * (r - 7.5)).x, (mid + d * (r - 7.5)).y + 1.4, 3.2, INK, 0)
	var f := clampf(float(_d("value", 0.0)) / full, -0.02, 1.04)
	var dn := Vector2(cos(PI * (0.75 - 0.5 * f)), -sin(PI * (0.75 - 0.5 * f)))
	_line(mid + dn * r * 0.2, mid + dn * (r - 1.0), Color(0.75, 0.06, 0.04), 0.7)
	_say("WATTS", w / 2.0, h * 0.72, 3.4, INK, 0)
	_say(_d("way", "UP"), w / 2.0, h * 0.90, 3.0, Color(0.75, 0.06, 0.04), 0)


# ---------------------------------------------------------------- instruments

func _grid(x: float, y: float, w: float, h: float, nx: int, ny: int) -> void:
	_box(x, y, w, h, Color(0.03, 0.045, 0.06))
	for i in nx + 1:
		_line(Vector2(x + w * i / nx, y), Vector2(x + w * i / nx, y + h), Color(1, 1, 1, 0.13), 0.15)
	for i in ny + 1:
		_line(Vector2(x, y + h * i / ny), Vector2(x + w, y + h * i / ny), Color(1, 1, 1, 0.13), 0.15)


## The cable analyser: a sweep against frequency, or what comes back against metres.
func _trace() -> void:
	var w := size.x / k
	var h := size.y / k
	var far := kind == "distance"
	_box(0, 0, w, h, Color(0.07, 0.09, 0.115))
	_say("Distance to fault" if far else "Return loss", 5, 8.6, 4.2, WHITE)
	_say(_d("line", "Transmit line"), w - 5, 8.6, 3.7, GREY, 1)
	var x := 15.0
	var y := 13.0
	var gw := w - 21.0
	var gh := h - 37.0
	_grid(x, y, gw, gh, 8, 6)
	var xs: PackedFloat32Array = _d("x", PackedFloat32Array())
	var ys: PackedFloat32Array = _d("y", PackedFloat32Array())
	var top := 0.0
	var low := 60.0 if far else 36.0
	for i in 7:
		_say("%d" % -(top + (low - top) * i / 6.0), x - 1.5, y + gh * i / 6.0 + 1.3, 2.9, GREY, 1)
	if xs.is_empty():
		return
	for i in 5:
		_say("%.0f" % lerpf(xs[0], xs[-1], i / 4.0), x + gw * i / 4.0, y + gh + 5.0, 2.9, GREY, 0)
	_say("m" if far else "MHz", w - 5, y + gh + 9.6, 2.9, GREY, 1)
	var limit := 14.0
	var ly := y + gh * (limit - top) / (low - top)
	_line(Vector2(x, ly), Vector2(x + gw, ly), Color(BAD, 0.9), 0.35)
	var pts := PackedVector2Array()
	for i in xs.size():
		var v := -ys[i] if far else ys[i]
		pts.append(Vector2(x + gw * i / (xs.size() - 1), y + gh * clampf((v - top) / (low - top), 0.0, 1.0)) * k)
	draw_polyline(pts, Color(1.0, 0.86, 0.25), 0.45 * k, true)
	var good: bool = _d("pass", true)
	_box(5, h - 13.5, 24, 9.5, Color(0.10, 0.42, 0.20) if good else Color(0.62, 0.13, 0.10), 1.2)
	_say("PASS" if good else "FAIL", 17, h - 6.6, 4.4, WHITE, 0)
	_say(_d("note", ""), 34, h - 6.8, 4.0, WHITE, -1, w - 40)


## The service monitor: four readings large, and the band under them.
func _monitor() -> void:
	var w := size.x / k
	var h := size.y / k
	_box(0, 0, w, h, Color(0.045, 0.065, 0.10))
	_box(0, 0, w, 13, Color(0.10, 0.17, 0.28))
	_say(_d("title", "Base station 1"), 5, 9.0, 4.6, WHITE)
	_say("%.4f MHz" % float(_d("mhz", 851.0125)), w - 5, 9.0, 4.6, Color(0.62, 0.85, 1.0), 1)
	var cells: Array = _d("cells", [])
	var cw := (w - 10.0) / 3.0
	for i in cells.size():
		var x := 5.0 + (i % 3) * cw
		var y := 17.0 + (i / 3) * 23.0
		_box(x, y, cw - 2.5, 21, Color(1, 1, 1, 0.05), 1.0)
		_say(cells[i][0], x + 3, y + 6.0, 3.0, GREY)
		_say(cells[i][1], x + 3, y + 16.4, 6.0, GOOD if cells[i][2] else BAD, -1, cw - 8)
	var ys: PackedFloat32Array = _d("y", PackedFloat32Array())
	if ys.is_empty():
		return
	var y0 := 65.0
	var gh := h - y0 - 9.0
	_grid(16, y0, w - 21, gh, 8, 5)
	for i in 6:
		_say("%d" % (-70 - 12 * i), 14.5, y0 + gh * i / 5.0 + 1.2, 2.6, GREY, 1)
	var pts := PackedVector2Array()
	for i in ys.size():
		pts.append(Vector2(16 + (w - 21) * i / (ys.size() - 1), y0 + gh * clampf((-70.0 - ys[i]) / 60.0, 0.0, 1.0)) * k)
	draw_polyline(pts, Color(0.45, 1.0, 0.62), 0.35 * k, true)
	_say("%.1f" % float(_d("from", 805.5)), 16, h - 3.0, 2.7, GREY)
	_say("%.1f MHz" % float(_d("to", 809.5)), w - 5, h - 3.0, 2.7, GREY, 1)
