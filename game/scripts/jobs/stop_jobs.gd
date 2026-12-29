class_name StopJobs
extends RefCounted
## Trouble with a STOP sign that has a light of its own (StopLights.Light), for the signal technician. It is the kit that school
## beacons have, on a slim post with its box up by the panel, so nearly all of it is done from the ladder. It has no schedule: it
## flashes day and night. Traffic looks at the sign, whatever its light does.

## As Jobs.KINDS: [title, what the caller says, minutes allowed, invoice, level]
const KINDS := {
	"st_battery": ["Flashing STOP sign is dark", ["The stop sign with the flashing light doesn't flash anymore.", "That blinking stop sign is dark. I nearly missed it last night."], 40, 320, 0],
	"st_panel": ["Flashing STOP sign is dark", ["Something hit the little solar panel on the stop sign, and now it doesn't blink.", "The flashing stop sign went dark after the hail."], 50, 420, 1],
	"st_unit": ["Flashing STOP sign is dark", ["The blinking stop sign quit, and it's been sunny all week.", "The light at the stop sign has been off since the lightning."], 50, 700, 2],
	"st_lamp": ["Bad light on a STOP sign", ["The light on the flashing stop sign isn't right. You can hardly see it.", "The stop sign that blinks is only half lit, if at all."], 45, 340, 1],
	"st_stuck": ["Light on a STOP sign stays on", ["The red light on the stop sign doesn't blink anymore. It just stays on.", "That flashing stop sign isn't flashing. It's on all the time."], 45, 660, 2],
	"st_twist": ["STOP sign got knocked round", ["Somebody bumped the flashing stop sign. It looks at the houses now.", "The stop sign with the light is turned sideways. You can't read it from the road."], 30, 240, 0],
}
const CAUSES := {
	"st_battery": "The battery was worn out", "st_panel": "The solar panel was broken", "st_unit": "The flasher in the box had failed",
	"st_lamp": "The light itself had failed", "st_stuck": "The flasher was stuck on", "st_twist": "The post had been knocked round",
}
const TELLS := {
	"st_battery": "The battery was low although nothing was wrong with the panel. A good battery fills up from a panel like that.",
	"st_panel": "The battery was low, and there was a star of cracks in the panel. A cracked panel gives next to nothing.",
	"st_unit": "The battery had plenty of power, and the screen stayed dark.",
	"st_lamp": "The wire to the light had power on it, on and off, as it should. So the light itself was bad.",
	"st_stuck": "The wire to the light had power on it all the time. Turning it on and off is the flasher's job.",
	"st_twist": "The light flashed as it should. It just didn't face the drivers.",
}
const WATCH := 8.0                  # seconds it is to be seen flashing before the call is done


static func _all() -> StopLights:
	return Party.game.main.stop_lights


static func suits(kind: String, l: StopLights.Light) -> bool:
	return KINDS.has(kind) and (kind != "st_twist" or l.turns)


# ---------------------------------------------------------------- what Roadside asks

const PLACE := "st"
const COLOR := Color(0.90, 0.20, 0.16)


static func places() -> Node:
	return _all()


static func owns(place: Variant) -> bool:
	return place is StopLights.Light


static func group(place: StopLights.Light) -> Array:
	return [place]


static func ready(place: StopLights.Light) -> bool:
	return place.fine()


static func truth(j: Dictionary) -> String:
	return j.kind


static func choices(_j: Dictionary, _rng: RandomNumberGenerator) -> Array:
	return CAUSES.keys()


static func inject(j: Dictionary, rng: RandomNumberGenerator) -> void:
	var l: StopLights.Light = j.site
	match j.kind:
		"st_battery": _all().put(l, {"battery": {"in": true, "bad": {"worn": true}}})
		"st_panel": _all().put(l, {"panel": {"in": true, "bad": {"cracked": true}}, "battery": {"in": true, "bad": {"flat": true}}})
		"st_unit": _all().put(l, {"unit": {"in": true, "bad": {"dead": true}}})
		"st_stuck": _all().put(l, {"unit": {"in": true, "bad": {"stuck": true}}})
		"st_lamp": _all().put(l, {"lamps": {0: "few" if rng.randf() < 0.5 else "dead"}})
		"st_twist": _all().put(l, {"twist": rng.randf_range(0.8, 1.5) * (1.0 if rng.randf() < 0.5 else -1.0)})


static func heal(l: StopLights.Light) -> void:
	_all().put(l, {})


static func watch(j: Dictionary, ok: float, delta: float) -> float:
	var l: StopLights.Light = j.site
	if not l.fine():
		return 0.0
	var pl := GameState.player
	return ok + delta if l.post and l.post.flashing and pl and pl.global_position.distance_to(l.at) < 40.0 else ok


static func checks(j: Dictionary, ok: float) -> Array:
	var l: StopLights.Light = j.site
	return [["Fault fixed", l.fine()], ["Seen flashing", l.fine() and ok >= WATCH], ["Solar box locked", not l.state.get("door", false)]]


static func point(j: Dictionary, name_: String) -> Variant:
	var l: StopLights.Light = j.site
	return l.post.box.point(name_) if l.post and l.post.box else l.at + Vector3(0, 1.6, 0)


static func box(place: StopLights.Light) -> Vector3:
	return place.at


static func note(_place: StopLights.Light) -> String:
	return ""


static func about(_place: StopLights.Light) -> String:
	return "STOP sign with a light"


# ---------------------------------------------------------------- the walk-through

static func steps(c: Coach) -> void:
	var j: Dictionary = c._job
	var l: StopLights.Light = j.site
	var pl := c.game.player
	c._here = Vector2(l.at.x - pl.global_position.x, l.at.z - pl.global_position.z).length() <= 38.0 * (1.1 if c._here else 1.0)
	if not c._here:
		c._add("go", false, ["go", "st:near"], "Go to %s." % l.d.name, "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		return
	_all().at_hand(l)
	var p := l.post
	if l.fine():
		c.known = []
		if p.state.get("door", false):
			_climb(c, p, "back")
			c._add("shut", false, ["use", "st:door"], "Close and lock the box.")
		_down(c, p, false)
		var left := ceili(WATCH - c.game.jobs._ok_t)
		c._add("watch", left <= 0, ["wait", "st:near"], "Watch it flash.", "Once a second or so, day and night. A power outage doesn't touch it.")
		c._add("report", false, ["report"], "File the report on the tablet.", "What gave it away: " + TELLS[j.kind])
		return
	if p.state.has("twist"):
		c._read("see", "st:near", "Look which way the sign faces.", "The light still flashes, but only the houses see it. Drivers have to stop here all the same, so this comes before anything else on your list.", "The post has been knocked round.")
		_down(c, p, false)
		c._add("twist", false, ["hold", "st:ladder"], "Turn the post back and tighten the bolts.", "Point at the foot of the post. The sign should face the drivers who come up to it.")
		return
	c._read("see", "st:near", "Look at the sign.", "No wire comes to it. The small panel on top charges a battery by day, and a flasher in the box runs the light from that. The STOP sign counts with or without it.", "It makes its own power, so the fault is on the post.")
	if not p.good("panel") or not p.good("battery"):
		_open(c, p)
		c._add("volts", c._seen.has("v:sz:battery"), ["meter", "st:battery"], "Meter the battery.", "A full one has a little over 12.5 volts. Under 11.5 the flasher shuts off to protect it.", "The battery is low.")
		if not p.good("panel"):
			c._read("why", "st:panel", "Now look at the panel.", "Don't just change the battery. This glass has a star of cracks in it, so the new one would be empty next week.", "The panel is broken.")
			_swap(c, p, "solar_panel", "panel", "panel", p.item("panel").in)
		else:
			if j.kind == "st_battery":
				c._read("why", "st:panel", "Now look at the panel.", "It's clean and it isn't cracked. So the battery gets a charge every day and can't hold it.", "The panel is fine, so the battery itself is worn out.")
			_swap(c, p, "solar_battery", "battery", "battery", p.item("battery").in)
	elif not p.good("unit"):
		_open(c, p)
		if p.item("unit").bad.has("stuck"):
			c._add("out", c._seen.has("v:sz:out0"), ["meter", "st:out0"], "Meter the wire to the light.", "It should come and go with every flash.", "There's power on the wire all the time, so the flasher is stuck.")
		else:
			c._add("volts", c._seen.has("v:sz:battery"), ["meter", "st:battery"], "Meter the battery.", "On a dark light, start where the power is kept. You want to see at least 12.5 volts.", "The battery is full.")
			c._read("dark", "st:unit", "The screen is dark.", "The battery has power and nothing comes of it, so it's the flasher.", "Power goes into the flasher and nothing comes out.")
		_swap(c, p, "solar_unit", "unit", "flasher", p.item("unit").in)
	elif p.state.has("lamps"):
		_open(c, p)
		c._add("out", c._seen.has("v:sz:out0"), ["meter", "st:out0"], "Meter the wire to the light.", "It should come and go with every flash.", "The wire has power on and off, so the light itself is bad.")
		if p.spec.has("edge"):
			_down(c, p, Kit.has("sign_led"))
			c._fetch("sign_led", false, "The LEDs are sealed into the sign, so it's changed as a whole.")
			_climb(c, p, "again")
			c._add("sign", false, ["hold", "st:lamp0"], "Change the sign.", "The new one goes up as the old one comes off. The street is never without its STOP sign.")
		else:
			_swap(c, p, "led_stop", "lamp0", "light", p.lamp(0) != "out")
	else:
		_open(c, p)
		SchoolJobs._look(c, p, "SWITCH", "Press PAGE until you see SWITCH.", "", "Somebody changed the switch.")
		c._add("set_mode", false, ["key", "sz:key1"], "Press SET until it runs DAY AND NIGHT.")


static func _climb(c: Coach, p: SolarPost, id: String) -> void:
	c._add(id, p.box.up(), ["use", "st:ladder"], "Set up the ladder and climb.", "The box is up by the panel. You're off the road here, so you don't need the bucket truck or cones. Point at the foot of the post.")


static func _down(c: Coach, p: SolarPost, done: bool) -> void:
	c._add("down", done or not p.box.up(), ["lower"], "Climb down.")


static func _open(c: Coach, p: SolarPost) -> void:
	var open: bool = p.state.get("door", false)
	c._add("climb", open or p.box.up(), ["use", "st:ladder"], "Set up the ladder and climb.", "The box is up by the panel. You're off the road here, so you don't need the bucket truck or cones. Point at the foot of the post.")
	c._add("open", open, ["use", "st:door"], "Open the box.", "It takes the %s. If you're holding a different key, press {next_key} to switch." % Kit.KEYS[SolarBox.KEY].to_lower())


static func _swap(c: Coach, p: SolarPost, type: String, at: String, name_: String, there: bool) -> void:
	var have := Kit.has(type)
	_down(c, p, have)
	c._fetch(type, false)
	_climb(c, p, "again")
	c._add(at + "_out", not there, ["hold", "st:" + at], "Take the old %s out." % name_)
	c._add(at + "_in", false, ["hold", "st:" + at], "Put the new %s in." % name_)
