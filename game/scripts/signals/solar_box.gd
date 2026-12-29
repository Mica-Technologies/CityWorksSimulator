class_name SolarBox
extends Node3D
## What a technician can touch at a post of the solar kit: the door of its box and what is in it, the controller's screen and three
## keys, the ladder, the panel and the lamps. It is there only while somebody is near.

const KEY := 2                    # which of Kit.KEYS opens it
const SWING := 118.0              # degrees
const KEYS := ["PAGE", "SET", "TEST"]
const OUTSIDE := ["door", "ladder", "panel", "bar", "button"]      # and the lamps: what is there with the door shut
const COMPASS := ["south", "southeast", "east", "northeast", "north", "northwest", "west", "southwest"]

var p: SolarPost
var uses := {}                    # by name: Usable
var page := 0
var _in := Transform3D.IDENTITY   # where its inside is: see SolarKit.box_frame
var _room := Node3D.new()
var _door := Node3D.new()
var _parts := {}                  # "battery" and "unit": what is drawn of them
var _open := false
var _text: Label3D
var _ladder: MeshInstance3D
var _speaker := AudioStreamPlayer3D.new()
var _t := 0.0


func _init(post: SolarPost) -> void:
	p = post
	_in = SolarKit.box_frame(post.spec)


func _ready() -> void:
	_door.position = SolarKit.HINGE
	_door.visible = false
	_room.transform = _in
	add_child(_room)
	_room.add_child(_door)
	var paint := SolarKit.coat(p.spec)
	SolarKit.show_(_door, SolarKit.shared("door " + paint, func(kit: Dictionary) -> void: SolarKit._door(kit, Vector3.ZERO, paint)))
	_speaker.position = _in * SolarKit.MIDDLE
	_speaker.unit_size = 2.0
	_speaker.max_distance = 20.0
	add_child(_speaker)
	_inside("door", _shut_at(), Vector3(0.38, 0.54, 0.03), "Solar box", _try_door, func() -> String:
		if _open:
			return "Close the door"
		return "Unlock with %s" % Kit.KEYS[KEY] if GameState.help >= 1 else "Unlock")
	var u := _use("ladder", Vector3(0, 0.62, 0), Vector3(0.34, 0.95, 0.34), func() -> String: return "Beacon post, knocked round" if p.state.has("twist") else "Beacon post", climb, "Set up the ladder and climb")
	u.hold = 2.5
	u.second_hint = func() -> String: return "Turn it back and tighten the bolts" if p.state.has("twist") else ""
	u.second = _straighten
	u = _use("panel", SolarKit.panel_at(p.spec, 0.0).origin, Vector3(0.7, 0.5, 0.7), _panel_says)
	u.reach = 12.0
	u.hold = 2.5
	u.second_hint = _panel_hint
	u.second = _panel_work
	if p.spec.has("bar"):
		# The end of it that is seen past the post from the ladder.
		u = _use("bar", Vector3(0.19 * _side(), p.spec.bar, -0.05), Vector3(0.24, 0.15, 0.20), func() -> String:
			return "Light bar" + ("" if p.item("bar").in else ", taken off") + (", half of it stays dark" if p.item("bar").bad.has("half") else ""))
		u.reach = 12.0
		u.hold = 1.5
		u.part = SolarPost.NAMES.bar
		u.second_hint = func() -> String: return _part_hint("bar") if up() else ""
		u.second = func() -> void:
			if up():
				_swap("bar")
	for i in p.lamps():
		if p.spec.has("edge"):
			# The side of the sign that is seen past the box from the ladder.
			u = _use("lamp0", Vector3(0.24 * _side(), float(p.spec.edge.up) + 0.08, -float(p.spec.edge.ahead) * 0.5), Vector3(0.26, 0.50, 0.05), _lamp_says.bind(0))
		else:
			var at: Vector2 = p.spec.heads[i]
			u = _use("lamp%d" % i, Vector3(-at.x, at.y, 0.0 if absf(at.x) > 0.01 else -0.18), Vector3(0.36, 0.36, 0.40), _lamp_says.bind(i))
		u.reach = 12.0
		u.hold = 1.5
		u.second_hint = _lamp_hint.bind(i)
		u.second = _swap_lamp.bind(i)
	follow()


static func _shut_at() -> Vector3:
	return SolarKit.MIDDLE + Vector3(0, 0, SolarKit.BOX.z + 0.012)


func _use(id: String, at: Vector3, size: Vector3, name_: Variant, act := Callable(), hint: Variant = "") -> Usable:
	var u := Usable.make(self, at, size, name_, act, hint)
	uses[id] = u
	return u


## The same for something in the box, by where it is in a large one.
func _inside(id: String, at: Vector3, size: Vector3, name_: Variant, act := Callable(), hint: Variant = "") -> Usable:
	var u := _use(id, _in * at, size * _size(), name_, act, hint)
	u.basis = _in.basis.orthonormalized()
	return u


## How large the box is, of the large one.
func _size() -> float:
	return _in.basis.get_scale().x


## On which side of the post the ladder stands: the one from which the glass of the panel can be seen.
func _side() -> float:
	return 1.0 if (p.spec.south as Vector3).x >= 0.0 else -1.0


func _exit_tree() -> void:
	if up():
		come_down()


func play(what: String) -> void:
	_speaker.stream = Sounds.small(what)
	_speaker.play()


## Whether whoever is here looks after it.
static func mine() -> bool:
	return GameState.player != null and not GameState.player.life


static func toast(says: String, how := "warn") -> void:
	GameState.toast.emit(says, how)


# ---------------------------------------------------------------- the door

func _try_door() -> void:
	if not _open:
		if GameState.player and GameState.player.life:
			toast("This box is the signal crew's. You don't have the key.")
			play("rattle")
			return
		if GameState.help >= 2:
			Kit.key = KEY
		if Kit.key != KEY:
			toast("The %s doesn't fit this lock. Press %s for the next key." % [Kit.KEYS[Kit.key], Keys.title("next_key")])
			play("rattle")
			return
	p.change("door", null if _open else true)
	p.done.emit("door_open" if _open else "door_closed", null)


## Shows it as the post's state has it.
func follow() -> void:
	if not is_node_ready() and _parts.is_empty() and uses.is_empty():
		return
	var wide: bool = p.state.get("door", false)
	if wide != _open:
		_open = wide
		play("door")
		_door.visible = _open              # the shut one is part of the box
		_door.rotation.y = 0.0
		var u: Usable = uses.door
		if _open:
			create_tween().tween_property(_door, "rotation:y", deg_to_rad(SWING), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var turn := Basis(Vector3.UP, deg_to_rad(SWING))
			u.transform = Transform3D(_in.basis.orthonormalized() * turn, _in * (SolarKit.HINGE + turn * Vector3(-SolarKit.BOX.x - 0.01, 0, 0.006)))
			_fill()
		else:
			u.transform = Transform3D(_in.basis.orthonormalized(), _in * _shut_at())
			_clear()
	for k: String in _parts:
		_parts[k].visible = p.item(k).in
	for i in 3:
		if uses.has("key%d" % i):
			(uses["key%d" % i] as Usable).collision_layer = Usable.LAYER if p.item("unit").in else 0
	_write()


func _clear() -> void:
	var pl := GameState.player
	if pl and pl.close_up and uses.get("unit") == pl.close_up:
		pl.step_back()
	for k: String in uses.keys():
		if k not in OUTSIDE and not k.begins_with("lamp"):
			uses[k].retire()
			uses.erase(k)
	for k: String in _parts:
		_parts[k].queue_free()
	_parts.clear()
	_text = null


## What is behind the door.
func _fill() -> void:
	if not _parts.is_empty():
		return
	var mid := SolarKit.MIDDLE
	for k: String in ["battery", "unit"]:
		var n := SolarKit.show_(_room, SolarKit.shared(k, SolarKit._battery if k == "battery" else SolarKit._unit))
		n.position = mid + (SolarKit.CELL if k == "battery" else SolarKit.UNIT)
		_parts[k] = n
	_text = _words(_parts.unit, "", Vector3(-0.106, 0.083, SolarKit.FACE + 0.0025), 0.00029, Color(0.55, 1.0, 0.62))
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	for i in 3:
		_words(_parts.unit, KEYS[i], SolarKit.button_at(i) + Vector3(0, 0, 0.0045), 0.0003, Color(0.95, 0.95, 0.95)).shaded = true
	_words(_parts.battery, "12 VOLTS\nSEALED BATTERY", Vector3(0, -0.005, 0.0718), 0.0004, Color(0.08, 0.08, 0.08)).shaded = true
	var u := _part("battery", mid + SolarKit.CELL, Vector3(0.26, 0.17, 0.15), "Battery")
	u.info.point = "sz:battery"
	u.info.reading = func() -> String: return "%.1f volts DC" % p.volts()
	u = _part("unit", mid + SolarKit.UNIT, Vector3(0.26, 0.21, 0.092), "Beacon controller")
	u.hint = func() -> String: return "Look closely" if p.item("unit").in else ""
	u.act = _look
	u.view = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.36 * _size()))
	for i in 3:
		u = _inside("key%d" % i, mid + SolarKit.UNIT + SolarKit.button_at(i), Vector3(0.054, 0.032, 0.018), KEYS[i], _press.bind(i), _key_hint.bind(i))
	u = _inside("sun", mid + Vector3(0, SolarKit.STRIP, -0.07), Vector3(0.062, 0.03, 0.016), "Wires from the solar panel")
	u.info.point = "sz:sun"
	u.info.reading = _sun_reads
	var n := p.wires()
	for i in n:
		u = _inside("out%d" % i, mid + Vector3(0.085 + 0.034 * i, SolarKit.STRIP, -0.07), Vector3(0.030, 0.03, 0.016), ("Wire to the light bar, %s half" % ["left", "right"][i]) if p.spec.has("bar") else "Wire to the beacon" + ("" if n == 1 else ", light %d" % (i + 1)))
		u.info.point = "sz:out%d" % i
		u.info.reading = func() -> String: return "%.1f volts DC, %s" % [p.volts() - 0.2, "all the time" if p.stuck() else "on and off"] if p.stuck() or p.asked() else "0.0 volts DC"
	for k: String in uses:
		if k not in OUTSIDE and not k.begins_with("lamp"):
			uses[k].reach = 2.0 if _size() > 0.99 else 2.6


func _words(on: Node3D, says: String, at: Vector3, size: float, ink: Color) -> Label3D:
	var l := Label3D.new()
	l.text = says
	l.font = UI.mono_font()
	l.font_size = 40
	l.pixel_size = size
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.position = at
	l.visibility_range_end = 12.0
	on.add_child(l)
	return l


func _look() -> void:
	if p.item("unit").in and GameState.player:
		GameState.player.look_closer(uses.unit)
		p.done.emit("looked", "solar_unit")


func _sun_reads() -> String:
	var sun := SolarPost.sun(p.clock)
	var it := p.item("panel")
	if not it.in:
		return "0.0 volts DC, nothing connected"
	if it.bad.has("cracked"):
		return "%.1f volts DC, 0.0 amps" % (2.1 * sun)
	if sun < 0.05:
		return "%.1f volts DC, it's dark out" % (sun * 30.0)
	return "%.1f volts DC, %.1f amps" % [16.5 + 2.4 * sun, 4.6 * sun * p.gain()]


func _part(k: String, at: Vector3, size: Vector3, name_: String) -> Usable:
	var type: String = SolarPost.NAMES[k]
	var u := _inside(k, at, size, func() -> String: return name_ if p.item(k).in else name_ + ", taken out")
	u.hold = 1.0
	u.part = type
	u.second_hint = _part_hint.bind(k)
	u.second = _swap.bind(k)
	return u


func _part_hint(k: String) -> String:
	if p.item(k).in:
		return "Take it out" if k not in ["bar", "button"] else "Take it off"
	var type: String = SolarPost.NAMES[k]
	return ("Put the new one in" if k not in ["bar", "button"] else "Put the new one on") if Kit.has(type) else "Needs %s from the truck" % Kit.a(type)


func _swap(k: String) -> void:
	var type: String = SolarPost.NAMES[k]
	var name_: String = Kit.PARTS[type][0]
	var it := p.item(k)
	if it.in:
		if not Kit.take_out(type, it.bad.duplicate()):
			toast("Your hands are full. Put something back in the truck first.")
			return
		var pl := GameState.player
		if k == "unit" and pl and pl.close_up == uses.unit:
			pl.step_back()
		p.done.emit("pulled", [type, name_, it.bad.duplicate()])
		p.change(k, {"in": false, "bad": {}})
	else:
		var got := Kit.draw(type)
		if got.is_empty():
			toast("You need %s. Get one from the truck." % Kit.a(type))
			return
		p.done.emit("fitted", [type, name_, got])
		p.change(k, {"in": true, "bad": got.bad.duplicate()})
		if k == "unit" and got.new:
			# It knows nothing of where it is, or of the time. That is for the owner to say.
			p.done.emit("new_unit", null)
	play("clunk")


# ---------------------------------------------------------------- the controller's screen

func _pages() -> Array:
	return p.pages + [
		["POWER", _power_page, Callable(), ""],
		["SWITCH", func() -> Array: return ["RUNS: " + {"AUTO": p.spec.get("auto", "BY THE CLOCK"), "ON": "ALWAYS ON", "OFF": "ALWAYS OFF"}[p.state.get("mode", "AUTO")]], _switch, "Change it"]]


func _now() -> Array:
	return _pages()[page % _pages().size()]


## The page it shows now, by name. Empty while its screen is dark.
func shows() -> String:
	return _now()[0] if p.alive() else ""


func _power_page() -> Array:
	return ["BATTERY  %.1f VOLTS" % p.volts(), "CHARGED YESTERDAY:", "%.1f AMP HOURS" % (28.0 * p.gain()), "A GOOD DAY IS 25"]


func _switch() -> void:
	var list := ["AUTO", "ON", "OFF"]
	p.change("mode", list[(list.find(p.state.get("mode", "AUTO")) + 1) % 3])


func _key_hint(i: int) -> String:
	if not p.alive():
		return ""
	match i:
		0: return "Next page"
		1:
			var q := _now()
			return Usable.say(q[3]) if (q[2] as Callable).is_valid() else ""
	return "Flash for %d seconds" % int(SolarPost.TEST)


func _press(i: int) -> void:
	play("beep" if p.alive() else "click")
	if not p.alive():
		return
	match i:
		0: page = (page + 1) % _pages().size()
		1:
			var q := _now()
			if (q[2] as Callable).is_valid():
				(q[2] as Callable).call()
				p.done.emit("set", q[0])
		2:
			p.press_test()
			p.done.emit("test", null)
	_write()


func _write() -> void:
	if _text == null:
		return
	var says := ""
	if p.alive():
		var q := _now()
		says = "\n".join(["%d/%d  %s%s" % [page % _pages().size() + 1, _pages().size(), q[0], "  TEST" if p.testing() else ""]] + (q[1] as Callable).call())
	if _text.text != says:
		_text.text = says


func _process(delta: float) -> void:
	_t += delta
	if _t > 0.25 and _text:
		_t = 0.0
		_write()


# ---------------------------------------------------------------- up the ladder

func up() -> bool:
	return GameState.player != null and GameState.player.perch.get("post") == p


func climb() -> void:
	var pl := GameState.player
	if pl == null or not pl.perch.is_empty():
		return
	if pl.life:
		toast("The signal crew looks after this one.")
		return
	# Behind the post, on the side from which the glass of the panel can be seen, with it and the lamps within arm's reach.
	var x := _side()
	var panel := SolarKit.panel_at(p.spec, 0.0).origin
	var stand := panel + Vector3(0.62 * x, 0.42, 0.62)
	if p.spec.get("slim", false):
		# There the box is up here too, and it is what one works at.
		panel = _in * SolarKit.MIDDLE
		stand = panel + Vector3(0.35 * x, 0.55, 0.80)
	var eye := p.global_transform * stand
	lean(x, panel + Vector3(0, 0.35, 0) if p.spec.get("slim", false) else panel)
	pl.perch = {"at": eye - Vector3(0, Player.EYE, 0), "site": null, "post": p, "lower": come_down}
	pl.global_position = pl.perch.at
	pl.velocity = Vector3.ZERO
	var look := p.global_transform * panel - eye
	pl.face(atan2(-look.x, -look.z), clampf(atan2(look.y, Vector2(look.x, look.z).length()), -1.2, 1.2))
	play("clunk")
	p.done.emit("climbed", null)


## The ladder against the post, under the panel, on the side of its glass.
func lean(x: float, panel: Vector3) -> void:
	var kit := {}
	SolarKit.ladder(kit, panel.y - 0.35)
	_ladder = SolarKit.show_(self, Hardware.commit(kit), 120.0)
	var foot := Vector3(0.85 * x, 0.0, 0.85)
	var top := Vector3(0.05 * x, panel.y - 0.55, 0.05)
	var side := Vector3(1, 0, -x).normalized()
	if p.spec.has("bar"):
		# The signs there are as wide as the ladder: it leans on the back of them instead of going through.
		foot = Vector3(0.25 * x, 0.0, 1.25)
		top = Vector3(0.25 * x, panel.y - 0.55, 0.20)
		side = Vector3.RIGHT
	var up_ := (top - foot).normalized()
	_ladder.transform = Transform3D(Basis(side, up_, side.cross(up_)), foot)


func come_down() -> void:
	var pl := GameState.player
	if _ladder:
		_ladder.queue_free()
		_ladder = null
	if pl and pl.perch.get("post") == p:
		pl.perch = {}
		pl.global_position = p.global_transform * Vector3(0.0, 0.1, 1.25)
		pl.velocity = Vector3.ZERO


## Which way the panel faces, by a compass.
func faces() -> String:
	var to := (p.global_basis * SolarKit.panel_at(p.spec, p.state.get("turned", 0.0)).basis.y).slide(Vector3.UP)
	return COMPASS[posmod(roundi(atan2(to.x, to.z) / (PI / 4.0)), 8)]


func _panel_says() -> String:
	if not p.item("panel").in:
		return "Empty panel bracket"
	return "Solar panel, faces %s%s%s" % [faces(), ", covered in dirt" if p.state.has("dirt") else "", ", cracked" if p.item("panel").bad.has("cracked") else ""]


func _panel_hint() -> String:
	if not up():
		return ""
	if not p.item("panel").in:
		return "Put the new panel on" if Kit.has("solar_panel") else "Needs a solar panel from the truck"
	if p.good("panel") and p.state.has("dirt"):
		return "Wash it"
	return "Turn it to the south" if p.good("panel") and p.state.has("turned") else "Take it off"


func _panel_work() -> void:
	if not up():
		return
	if p.good("panel") and p.state.has("dirt"):
		p.change("dirt", null)
		p.done.emit("washed", null)
		toast("Clean. The cells are dark blue again.", "good")
	elif p.good("panel") and p.state.has("turned"):
		p.change("turned", null)
		p.done.emit("aimed", null)
		play("wrench")
		toast("It faces south again, and it's tight.", "good")
	else:
		_swap("panel")


func _straighten() -> void:
	if not p.state.has("twist"):
		return
	p.change("twist", null)
	p.done.emit("straightened", null)
	play("wrench")
	toast("It faces the drivers again, and the bolts are tight.", "good")


func _lamp_says(i: int) -> String:
	return p.spec.get("lamp", "Amber beacon") + {"few": ", part of it stays dark", "out": ", empty"}.get(p.lamp(i), "")


func _lamp_hint(i: int) -> String:
	if not up():
		return ""
	var type := p.lamp_part()
	var needs := "Needs %s from the truck" % Kit.a(type)
	if p.spec.has("edge"):
		return "Change the sign" if Kit.has(type) else needs
	if p.lamp(i) != "out":
		return "Take the module out"
	return "Fit the new module" if Kit.has(type) else needs


func _swap_lamp(i: int) -> void:
	if not up():
		return
	var all: Dictionary = p.state.get("lamps", {}).duplicate()
	var bad := p.lamp(i)
	var type := p.lamp_part()
	var name_: String = Kit.PARTS[type][0]
	if p.spec.has("edge") and not Kit.has(type):
		# The LEDs are sealed into the sign. The street is never without it: the old one comes off when the new one is there.
		toast("You need %s. Get one from the truck." % Kit.a(type))
		return
	if bad != "out":
		var gone := {"lamp": bad} if bad != "" else {}
		if not Kit.take_out(type, gone):
			toast("Your hands are full. Put something back in the truck first.")
			return
		all[i] = "out"
		p.done.emit("pulled", [type, name_, gone])
	if bad == "out" or p.spec.has("edge"):
		var got := Kit.draw(type)
		if got.is_empty():
			toast("You need %s. Get one from the truck." % Kit.a(type))
			return
		all.erase(i)
		if got.bad.has("lamp"):
			all[i] = got.bad.lamp
		p.done.emit("fitted", [type, name_, got])
	p.change("lamps", all)
	play("click")


## Somewhere at it, for the walk-through: a name from `uses`, or "near" for the lamps.
func point(id: String) -> Variant:
	if id == "near":
		return p.global_transform * Vector3(0, float(p.spec.bar) if p.spec.has("bar") else float(p.spec.edge.up) if p.spec.has("edge") else p.spec.heads[0].y, 0)
	return uses[id].global_position if uses.has(id) else null
