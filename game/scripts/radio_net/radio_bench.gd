class_name RadioBench
extends PanelContainer
## The radio shop's laptop: a page for whatever its cable or its instruments are on. With a radio on the cable
## it reads the settings, shows what differs from what they ought to be, changes them and writes them back.
## At a site it shows the wattmeter, the sweep, the distance to a fault, the service monitor and the band.
##
##     var b := RadioBench.for_radio(net, 7100461)      # or RadioBench.for_site(net, "southwest", "sweep")
##     window.add_child(b)

## A write has ended, or been broken off: the radio is dead after that.
signal written(number: int, whole: bool)
signal closed()
## A page has been opened: for whoever wants to know what the technician has looked at.
signal looked(page: String)

const WRITE := 12.0
const RECOVER := 20.0
const PAGES := ["Radio", "System", "Conventional", "Talkgroups", "Keys", "Buttons"]
const TOOLS := {"watts": "Wattmeter", "sweep": "Antenna sweep", "distance": "Distance to fault", "monitor": "Service monitor", "spectrum": "Receive band"}
const NAMES := {
	"alias": "Name on the air", "id": "Radio number", "time_out": "Cut off after, seconds", "system": "System", "nac": "Access code", "controls": "Control channels, MHz",
	"keys": "Key in slot 1", "emergency": "Top orange button", "light": "Light", "scan": "Scan key", "receive": "Receive, MHz", "send": "Transmit, MHz", "code": "Tone or code", "width": "Width, kHz", "power": "Power, W",
}

var net: RadioNet
var number := 0
var site := ""
var page := "Radio"
var copy := {}                      # what was read, with the changes made since
var busy := ""                      # write or recover while the bar runs
var done := 0.0
var line := "tx"
var load_on := false
var channel := 1
var speed := 0.88
var repeater := false               # the monitor is on the plain repeater
var note := ""
var air := false                    # the service monitor on the radio, and not its settings

var _list := VBoxContainer.new()
var _body := VBoxContainer.new()
var _bar := ProgressBar.new()
var _note := Label.new()
var _title := Label.new()
var _keys := HBoxContainer.new()
var _face: RadioFace
var _t := 0.0


static func for_radio(net_: RadioNet, number_: int) -> RadioBench:
	var b := RadioBench.new()
	b.net = net_
	b.number = number_
	return b


static func for_site(net_: RadioNet, site_: String, page_ := "watts") -> RadioBench:
	var b := RadioBench.new()
	b.net = net_
	b.site = site_
	b.page = page_
	return b


func _ready() -> void:
	theme = UI.theme()
	var room := get_viewport().get_visible_rect().size
	custom_minimum_size = Vector2(minf(1080, room.x - 40.0), minf(700, room.y - 40.0))
	add_theme_stylebox_override("panel", UI.box(UI.SURFACE, 10, 20, UI.LINE, 1))
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 14)
	add_child(all)
	var head := HBoxContainer.new()
	_title.add_theme_font_override("font", UI.display_font())
	_title.add_theme_font_size_override("font_size", 28)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	var shut := Button.new()
	shut.text = "Close"
	shut.pressed.connect(func() -> void:
		unplug()
		closed.emit())
	head.add_child(shut)
	all.add_child(head)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 20)
	mid.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(mid)
	_list.custom_minimum_size.x = 190
	_list.add_theme_constant_override("separation", 6)
	mid.add_child(_list)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mid.add_child(scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	scroll.add_child(_body)
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	all.add_child(_bar)
	var foot := HBoxContainer.new()
	_note.size_flags_horizontal = SIZE_EXPAND_FILL
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_note)
	_keys.add_theme_constant_override("separation", 10)
	foot.add_child(_keys)
	all.add_child(foot)
	show_page(page)


# ---------------------------------------------------------------- doing the work

func read_radio() -> bool:
	if net.radios[number].dead:
		note = "Nothing answers. Start the radio in recovery and load the whole file."
		show_page(page)
		return false
	copy = net.radios[number].plug.duplicate(true)
	var n := wrong().size()
	note = "Read. It matches the standard file." if n == 0 else "Read. %d %s from the standard file." % [n, "setting differs" if n == 1 else "settings differ"]
	show_page(page)
	return true


## What still differs from the file this radio ought to have.
func wrong() -> Array[Dictionary]:
	if copy.is_empty():
		return []
	var r: Dictionary = net.radios[number]
	return RadioNet.compare(copy, RadioNet.template(r.use, r.id, r.alias))


## Changes one setting in what was read: "plain.0.code", "groups.2.id", "nac".
func change(field: String, value: Variant) -> void:
	var at: Variant = copy
	var k := field.split(".")
	for i in k.size() - 1:
		at = at[int(k[i])] if at is Array else at[k[i]]
	if at is Array:
		at[int(k[-1])] = value
	else:
		at[k[-1]] = value


func write_radio() -> void:
	if copy.is_empty() or busy != "":
		return
	busy = "write"
	done = 0.0
	note = "Writing. Do not pull the cable."
	show_page(page)


func recover() -> void:
	if net.radios[number].dead and busy == "":
		busy = "recover"
		done = 0.0
		note = "Loading the whole file in recovery."
		show_page(page)


## The cable comes out. In the middle of a write that is the end of the radio.
func unplug() -> void:
	if busy == "write":
		net.radios[number].dead = true
		note = "The cable came out during the write. The radio is dead."
		written.emit(number, false)
	busy = ""


func _exit_tree() -> void:
	unplug()


func work_on(delta: float) -> void:
	if busy == "":
		return
	done += delta
	if done < (WRITE if busy == "write" else RECOVER):
		return
	var r: Dictionary = net.radios[number]
	if busy == "recover":
		copy = RadioNet.template(r.use, r.id, r.alias)
		r.dead = false
	r.plug = copy.duplicate(true)
	r.known = int(r.plug.id) == int(r.id)
	busy = ""
	note = "Written. Try it on the air before it goes back." if wrong().is_empty() else "Written, but it still differs from the standard file."
	written.emit(number, true)
	if is_inside_tree():
		show_page(page)


func _process(delta: float) -> void:
	_bar.modulate.a = 1.0 if busy != "" else 0.0
	if busy != "":
		work_on(delta)
		_bar.value = done / (WRITE if busy == "write" else RECOVER)
	_t += delta
	if site != "" and _t > 0.2:
		_t = 0.0
		_measure()


# ---------------------------------------------------------------- the page

func show_page(name_: String) -> void:
	page = name_
	looked.emit(page)
	for c: Node in _list.get_children() + _body.get_children() + _keys.get_children():
		c.free()
	_face = null
	_note.text = note
	if site != "":
		_site_page()
		return
	var r: Dictionary = net.radios[number]
	_title.text = "%s   %d" % [r.alias, r.id]
	if air:
		_face = RadioFace.new()
		_face.kind = "monitor"
		_face.k = 4.2
		_face.size = Vector2(190, 122) * _face.k
		_face.custom_minimum_size = _face.size
		_body.add_child(_face)
		_face.show_data(air_data(net, number))
		return
	var bad := wrong()
	for p: String in PAGES:
		var n := bad.filter(func(d: Dictionary) -> bool: return d.page == p).size()
		_tab(p, p + ("   (%d)" % n if n else ""))
	if copy.is_empty():
		_body.add_child(_words("The cable is in. Read the radio to see its settings."))
	else:
		_fields(bad)
	_key("Read", read_radio, copy.is_empty())
	if r.dead:
		_key("Recover", recover, true)
	elif not copy.is_empty():
		_key("Write", write_radio, true)
	for b: Button in _keys.get_children():
		b.disabled = busy != ""


func _tab(id: String, text: String) -> void:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 40
	if id == page:
		UI.lead(b)
	b.pressed.connect(show_page.bind(id), CONNECT_DEFERRED)
	_list.add_child(b)


func _key(text: String, what: Callable, first := false) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(120, 42)
	if first:
		UI.lead(b)
	b.pressed.connect(what, CONNECT_DEFERRED)
	_keys.add_child(b)


func _words(t: String) -> Label:
	var l := UI.label(t, 18, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _fields(bad: Array[Dictionary]) -> void:
	match page:
		"Radio":
			for f: String in ["alias", "id", "time_out"]:
				_row(NAMES[f], f, copy[f], bad)
		"System":
			_row(NAMES.system, "system", copy.system, bad)
			_row(NAMES.nac, "nac", copy.nac, bad)
			_row(NAMES.controls, "controls", copy.controls, bad)
		"Conventional":
			for i in copy.plain.size():
				_body.add_child(UI.label("%d.  %s" % [i + 1, copy.plain[i].name], 20, UI.TEXT, true))
				for f: String in ["receive", "send", "code", "power"]:
					_row(NAMES[f], "plain.%d.%s" % [i, f], copy.plain[i][f], bad)
			if copy.plain.is_empty():
				_body.add_child(_words("This radio has no plain channels."))
		"Talkgroups":
			for i in copy.groups.size():
				var g: Dictionary = copy.groups[i]
				_row("%d.  %s" % [i + 1, g.name], "groups.%d.id" % i, g.id, bad, "groups.%d.scan" % i)
			if bad.any(func(d: Dictionary) -> bool: return d.page == "Talkgroups"):
				var b := Button.new()
				b.text = "Load the standard list"
				b.size_flags_horizontal = SIZE_SHRINK_BEGIN
				b.pressed.connect(func() -> void:
					var r: Dictionary = net.radios[number]
					copy.groups = RadioNet.template(r.use, r.id, r.alias).groups
					show_page(page), CONNECT_DEFERRED)
				_body.add_child(b)
		"Keys":
			_row(NAMES.keys, "keys", copy.keys, bad)
			_body.add_child(_words("Only the key's name is shown. The key itself never leaves the loader."))
		"Buttons":
			_row(NAMES.emergency, "emergency", copy.emergency, bad)
			_row(NAMES.light, "light", copy.light, bad)
			_row(NAMES.scan, "scan", copy.scan, bad)


## One setting: its name, a field to change it in, and what it ought to be when it is something else.
func _row(name_: String, field: String, value: Variant, bad: Array[Dictionary], also := "") -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := UI.label(name_, 18)
	l.custom_minimum_size.x = 230
	h.add_child(l)
	var set_ := func(v: Variant) -> void:
		change(field, v)
		show_page(page)
	if value is bool:
		var c := CheckBox.new()
		c.text = "EMERGENCY" if field == "emergency" else "On"
		c.button_pressed = value
		c.custom_minimum_size.x = 250
		c.toggled.connect(set_, CONNECT_DEFERRED)
		h.add_child(c)
	elif field.ends_with(".code") or field == "keys":
		var o := OptionButton.new()
		var all: Array = (RadioNet.TONES + RadioNet.CODES) if field != "keys" else ["", "ALPHA", "BRAVO"]
		var now: String = value if field != "keys" else value.get("1", "")
		for i in all.size():
			o.add_item("Nothing" if all[i] == "" else all[i] if String(all[i]).unicode_at(0) > 64 else all[i] + " Hz")
			if all[i] == now:
				o.select(i)
		o.custom_minimum_size.x = 250
		o.item_selected.connect(func(i: int) -> void: set_.call(all[i] if field != "keys" else ({"1": all[i]} if all[i] != "" else {})), CONNECT_DEFERRED)
		h.add_child(o)
	else:
		var e := LineEdit.new()
		e.text = _shown(value)
		e.custom_minimum_size.x = 250
		e.add_theme_font_override("font", UI.mono_font())
		e.text_submitted.connect(func(t: String) -> void: set_.call(_typed(t, value)), CONNECT_DEFERRED)
		e.focus_exited.connect(func() -> void:
			if is_instance_valid(e) and e.text != _shown(value):
				change(field, _typed(e.text, value)))
		h.add_child(e)
	if also != "":
		var i := int(field.split(".")[1])
		var c := CheckBox.new()
		c.text = "Scan"
		c.button_pressed = copy.groups[i].scan
		c.toggled.connect(func(v: bool) -> void:
			change(also, v)
			show_page(page), CONNECT_DEFERRED)
		h.add_child(c)
	for d in bad:
		if d.field == field or d.field == also:
			var w: String = {true: "on", false: "off"}[d.wants] if d.wants is bool else _shown(d.wants)
			var t := UI.label("Should be " + (w if w != "" else "nothing"), 17, UI.AMBER)
			h.add_child(t)
			break
	_body.add_child(h)


static func _shown(v: Variant) -> String:
	if v is Array:
		return ", ".join((v as Array).map(func(x: Variant) -> String: return "%.4f" % float(x)))
	if v is Dictionary:
		return ", ".join((v as Dictionary).values())
	return ("%.4f" % v if v > 100.0 else "%.1f" % v) if v is float else str(v)


static func _typed(t: String, like: Variant) -> Variant:
	if like is Array:
		var out := []
		for p in t.split(",", false):
			out.append(float(p))
		return out
	if like is int:
		return int(t)
	if like is float:
		return float(t)
	return t.strip_edges().to_upper()


# ---------------------------------------------------------------- at a site

func _site_page() -> void:
	var s := net.site(site)
	_title.text = "%s site" % s.title
	for k: String in TOOLS:
		_tab(k, TOOLS[k])
	var kind: String = {"watts": "needle", "sweep": "sweep", "distance": "distance", "monitor": "monitor", "spectrum": "monitor"}[page]
	_face = RadioFace.new()
	_face.kind = kind
	_face.k = 4.2
	_face.size = Vector2(190, 122) * _face.k
	_face.custom_minimum_size = _face.size
	_body.add_child(_face)
	if page in ["watts", "monitor"]:
		_choice("Channel", range(1, 7).map(func(c: int) -> String: return str(c)), channel - 1, func(i: int) -> void: channel = i + 1)
	if page in ["sweep", "distance"]:
		_choice("Line", ["Transmit", "Receive"], 0 if line == "tx" else 1, func(i: int) -> void: line = ["tx", "rx"][i])
		_choice("At the top", ["Antenna", "50 ohm load"], 1 if load_on else 0, func(i: int) -> void: load_on = i == 1)
	if page == "distance":
		var names := RadioTools.SPEED.keys()
		_choice("Cable", names, 0 if speed > 0.8 else 2, func(i: int) -> void: speed = RadioTools.SPEED[names[i]])
	if page == "monitor" and plain_of(net, site) != "":
		var c := CheckBox.new()
		c.text = "The plain repeater"
		c.button_pressed = repeater
		c.toggled.connect(func(v: bool) -> void:
			repeater = v
			_measure())
		_keys.add_child(c)
	_measure()


## The plain repeater that lives at a site, or "".
static func plain_of(n: RadioNet, at: String) -> String:
	for k: String in n.repeaters:
		if n.repeaters[k].at == at:
			return k
	return ""


func _choice(name_: String, list: Array, now: int, what: Callable) -> void:
	var l := UI.label(name_, 17, UI.MUTED)
	_keys.add_child(l)
	var o := OptionButton.new()
	for t: String in list:
		o.add_item(t)
	o.select(now)
	o.item_selected.connect(func(i: int) -> void:
		what.call(i)
		_measure())
	_keys.add_child(o)


## What the instrument that is open shows now.
func _measure() -> void:
	if _face == null:
		return
	var s := net.site(site)
	var name_: String = "Transmit line" if line == "tx" else "Receive line"
	match page:
		"watts":
			var w := RadioTools.wattmeter(s, channel)
			_face.show_data({"value": w.forward, "way": "UP"})
			_note.text = "Channel %d: %.1f W up, %.1f W back. VSWR %.2f." % [channel, w.forward, w.back, w.vswr]
		"sweep":
			var d := RadioTools.sweep(s, line, load_on)
			_face.show_data({"x": d.freq, "y": d.db, "line": name_, "pass": d["pass"], "note": "Worst in the band: %.1f dB" % d.worst})
		"distance":
			var d := RadioTools.distance(s, line, speed, load_on)
			_face.show_data({"x": d.m, "y": d.db, "line": name_, "pass": d.peak_db < -RadioTools.WARN, "note": "Largest: %.0f dB at %.1f m" % [d.peak_db, d.peak_m]})
		"monitor":
			_face.show_data(repeater_data(net, plain_of(net, site)) if repeater else monitor_data(s, channel))
		"spectrum":
			var d := RadioTools.spectrum(net, s)
			_face.show_data({"title": "Receive band", "mhz": 807.5, "y": d.dbm, "from": 805.5, "to": 809.5, "cells": [
				["Noise floor", "%.0f dBm" % d.floor, d.floor < -116.0], ["Weakest heard", "%.0f dBm" % RadioTools.sensitivity(s, "antenna", net.hour), RadioTools.sensitivity(s, "antenna", net.hour) < -112.0], ["Calls up", str(net.calls.size()), true]]})


## What the service monitor shows of a radio that sends into it.
static func air_data(net: RadioNet, n: int) -> Dictionary:
	var r: Dictionary = net.radios[n]
	var plain: bool = r.use == "works" and not r.plug.plain.is_empty()
	var m := RadioTools.radio(r, 0 if plain else -1)
	var up: float = m.watts if not (r.has("car") and not r.car.fuse) else 0.0
	var mhz: float = m.mhz if m.mhz > 0.0 else 806.0125
	var y := PackedFloat32Array()
	for i in 161:
		var x := absf(i - 80) / 80.0 * 50.0
		var v := -118.0 + 1.6 * sin(i * 12.99) * sin(i * 4.1)
		if up > 0.0:
			v = maxf(v, -40.0 - pow(maxf(0.0, x - 4.4), 1.5) * 5.0 + 1.1 * sin(i * 5.7))
		y.append(v)
	var cells := [["Power", "%.1f W" % up, up > 2.0], ["Off frequency", "%.0f Hz" % m.error_hz, absf(m.error_hz) < 400.0]]
	if plain:
		var q: Dictionary = net.repeaters.works
		cells += [["Tone it sends", str(m.code) + " Hz", m.code == q.listens], ["The repeater wants", str(q.listens) + " Hz", true]]
	else:
		cells += [["Access code", str(m.nac), m.nac == RadioNet.NAC], ["Number it sends", str(m.get("id", "")), int(m.get("id", 0)) == n]]
	return {"title": r.alias, "mhz": mhz, "y": y, "from": mhz - 0.05, "to": mhz + 0.05, "cells": cells}


## And of a plain repeater: its power, and how well it hears with its own transmitter quiet and sending.
static func repeater_data(net: RadioNet, id: String) -> Dictionary:
	var q: Dictionary = net.repeaters[id]
	var up := 50.0 * float(q.amp) if q.on and net.site(q.at).powered() else 0.0
	var y := PackedFloat32Array()
	for i in 161:
		var x := absf(i - 80) / 80.0 * 50.0
		var v := -118.0 + 1.6 * sin(i * 12.99) * sin(i * 4.1)
		if up > 0.0:
			v = maxf(v, -76.0 - pow(maxf(0.0, x - 4.4), 1.5) * 5.0)
		y.append(v)
	var a := RadioTools.repeater_sensitivity(net, id, false)
	var b := RadioTools.repeater_sensitivity(net, id, true)
	return {"title": "%s repeater" % q.name, "mhz": float(q.out), "y": y, "from": float(q.out) - 0.05, "to": float(q.out) + 0.05, "cells": [
		["Power", "%.0f W" % up, up > 40.0], ["Hears, quiet", "%.0f dBm" % a, a < -112.0], ["Hears, sending", "%.0f dBm" % b, b < -112.0], ["Tone it wants", str(q.listens) + " Hz", true]]}


static func monitor_data(s: RadioSite, c: int) -> Dictionary:
	var m := RadioTools.station(s, c)
	var y := PackedFloat32Array()
	for i in 161:
		var x := absf(i - 80) / 80.0 * 50.0
		var v := -118.0 + 1.6 * sin(i * 12.99) * sin(i * 4.1)
		if m.watts > 0.0:
			v = maxf(v, -76.0 + 10.0 * log(m.watts / 100.0) / log(10.0) - pow(maxf(0.0, x - 4.4), 1.5) * (5.0 if m.mod < 5.0 else 2.4) + 1.1 * sin(i * 5.7))
		y.append(v)
	return {"title": "Base station %d" % c, "mhz": m.mhz, "y": y, "from": m.mhz - 0.05, "to": m.mhz + 0.05, "cells": [
		["Power", "%.0f W" % m.watts, m.watts >= 90.0], ["Off frequency", "%.0f Hz" % m.error_hz, absf(m.error_hz) < 100.0], ["Modulation error", "%.1f %%" % m.mod, m.mod < 5.0],
		["Bits wrong", "%.1f %%" % (m.bits * 100.0), m.bits < 0.01], ["Access code", m.nac, true], ["System", RadioNet.SYSTEM, true]]}
