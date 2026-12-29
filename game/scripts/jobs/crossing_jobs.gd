class_name CrossingJobs
extends RefCounted
## Trouble with the flashing lights of a crossing in the middle of a block (CrossingEnds.End), for the signal technician. The posts are the
## kit that school beacons have, with a push button, a bar of lights and a radio between them. A crossing is only right when all of its
## posts answer each other, so every call ends with a press on the button and a look at each of them.

## As Jobs.KINDS: [title, what the caller says, minutes allowed, invoice, level]
const KINDS := {
	"rb_battery": ["Crossing light is dark", ["I pushed the button at the crosswalk, and only the lights across the street came on.", "One side of the flashing crosswalk doesn't work anymore. Cars from that side don't stop."], 40, 320, 0],
	"rb_panel": ["Crossing light is dark", ["A branch came down on the solar panel at the crosswalk. The lights on that post are dead.", "The crosswalk lights on our side quit. The panel on top looks smashed."], 50, 520, 1],
	"rb_button": ["Crossing button does nothing", ["The button at the crosswalk does nothing. If I walk over and push the other one, it works.", "You can push that crosswalk button all day. Nothing flashes."], 35, 300, 0],
	"rb_stuck": ["Crossing lights never stop", ["The crosswalk lights flash day and night, with nobody there. Drivers don't even look anymore.", "Those crosswalk lights have been going since this morning, on both sides."], 40, 300, 1],
	"rb_link": ["Crossing posts don't work together", ["When I push the button here, only this side flashes. From the other side it's the same.", "Each side of the crosswalk has to be pushed by itself. You can't do that from across the street!"], 45, 320, 2],
	"rb_half": ["Crossing light is half out", ["Only half of the crosswalk light flashes.", "One of the two lights under the crosswalk sign is dead."], 45, 480, 1],
	"rb_on": ["Crossing light never stops", ["One of the crosswalk lights never stops flashing. The one across the street is fine.", "The light at the crosswalk flashes all night, right into my bedroom."], 30, 240, 0],
}
const CAUSES := {
	"rb_battery": "The battery was worn out", "rb_panel": "The solar panel was broken", "rb_button": "The push button had failed",
	"rb_stuck": "The push button was stuck down", "rb_link": "One post was on the wrong radio channel", "rb_half": "Half of the light bar had failed",
	"rb_on": "The switch had been left on ALWAYS ON",
}
const TELLS := {
	"rb_battery": "The battery was low although nothing was wrong with the panel. A good battery fills up from a panel like that.",
	"rb_panel": "The battery was low, and there was a star of cracks in the panel. A cracked panel gives next to nothing.",
	"rb_button": "The post flashed when somebody pressed the button across the street, but not for its own. So the lights and the radio were good.",
	"rb_stuck": "All the posts were flashing, and one controller said its button was down with nobody at it.",
	"rb_link": "Each post worked by itself. They just didn't hear each other, and one was on another channel than the work order says.",
	"rb_half": "The wire to the dark half had power on it while the other half flashed. So the bar itself was bad.",
	"rb_on": "Only one post was flashing. A stuck button would have set off all of them.",
}


static func _all() -> CrossingEnds:
	return Party.game.main.crossings.ends


static func suits(kind: String, _e: CrossingEnds.End) -> bool:
	return KINDS.has(kind)


# ---------------------------------------------------------------- what Roadside asks

const PLACE := "sz"                  # the box is the same, and so are most of the steps: see SchoolJobs
const COLOR := Color(1.0, 0.66, 0.12)


static func places() -> Node:
	return _all()


static func owns(place: Variant) -> bool:
	return place is CrossingEnds.End


static func group(place: CrossingEnds.End) -> Array:
	var out := []
	out.append_array(place.ends())
	return out


static func ready(place: CrossingEnds.End) -> bool:
	return mended(place)


static func truth(j: Dictionary) -> String:
	return j.kind


static func inject(j: Dictionary, rng: RandomNumberGenerator) -> void:
	inject_into(_all(), j, rng)


static func inject_into(all: CrossingEnds, j: Dictionary, rng: RandomNumberGenerator) -> void:
	var e: CrossingEnds.End = j.site
	var bad := func(what: String) -> Dictionary: return {"in": true, "bad": {what: true}}
	match j.kind:
		"rb_battery": all.put(e, {"battery": bad.call("worn")})
		"rb_panel": all.put(e, {"panel": bad.call("cracked"), "battery": bad.call("flat")})
		"rb_button": all.put(e, {"button": bad.call("dead")})
		"rb_stuck": all.put(e, {"button": bad.call("stuck")})
		"rb_half": all.put(e, {"bar": bad.call("half")})
		"rb_on": all.put(e, {"mode": "ON"})
		"rb_link":
			var free := range(1, CrossingEnds.CHANNELS + 1).filter(func(c: int) -> bool: return c != e.home())
			all.put(e, {"link": free[rng.randi() % free.size()]})


static func heal(e: CrossingEnds.End) -> void:
	for q in e.ends():
		_all().put(q, {})


static func mended(e: CrossingEnds.End) -> bool:
	return e.ends().all(func(q: CrossingEnds.End) -> bool: return q.fine())


static func watch(j: Dictionary, _ok: float, _delta: float) -> float:
	look(j)
	return 0.0


## What the player has seen since the repair: a press, and every post that answers it.
static func look(j: Dictionary) -> void:
	var e: CrossingEnds.End = j.site
	var w := e.walk
	if not mended(e):
		j.info.erase("seen")
		j.info.presses = w.presses        # those before the repair say nothing
		return
	var pl := GameState.player
	if pl and w.left > 0.0 and w.presses > int(j.info.get("presses", 0)) and pl.global_position.distance_to(w.at) < 40.0 and e.ends().all(func(q: CrossingEnds.End) -> bool: return q.shows()):
		j.info.seen = true


static func checks(j: Dictionary, _ok := 0.0) -> Array:
	return [["Fault fixed", mended(j.site)], ["Every post seen flashing after a press", j.info.get("seen", false)],
		["Solar boxes locked", j.site.ends().all(func(e: CrossingEnds.End) -> bool: return not e.state.get("door", false))]]


## Four causes to choose from, with the true one among them.
static func choices(j: Dictionary, rng: RandomNumberGenerator) -> Array:
	var rest := CAUSES.keys()
	rest.erase(j.kind)
	var out: Array = [j.kind]
	while out.size() < 4:
		out.append(rest.pop_at(rng.randi() % rest.size()))
	out.sort()
	return out


static func point(j: Dictionary, name_: String) -> Variant:
	var e := end_of(j)
	return e.post.box.point(name_) if e.post and e.post.box else e.at + Vector3(0, 1.4, 0)


static func box(place: CrossingEnds.End) -> Vector3:
	return place.at


static func note(place: CrossingEnds.End) -> String:
	return " (%s)" % sheet(place)


static func about(place: CrossingEnds.End) -> String:
	return "Crossing with flashing lights. %s" % sheet(place)


## What goes with the call.
static func sheet(e: CrossingEnds.End) -> String:
	return "The %s posts here talk by radio on channel %d. After a press they flash for %d seconds." % ["two" if e.others.size() == 1 else "three", e.home(), int(e.walk.d.lasts)]


# ---------------------------------------------------------------- the walk-through

## The post that has something left to do: the one of the call first.
static func end_of(j: Dictionary) -> CrossingEnds.End:
	var pl := GameState.player
	for e: CrossingEnds.End in j.site.ends():
		if not e.fine() or e.state.get("door", false) or (pl and e.post and pl.perch.get("post") == e.post):
			return e
	return j.site


## What there is to see before the box is opened: [what to do, why, what one knows then].
const SEE := {
	"rb_battery": ["Look at the lights on this post.", "Press the button if you like: the post across the street flashes, and this one stays dark. No wire comes to it. The panel on top charges a battery by day, and the lights run from that.", "The other post works, so the fault is on this one."],
	"rb_panel": ["Look at the lights on this post.", "Press the button if you like: the post across the street flashes, and this one stays dark. No wire comes to it. The panel on top charges a battery by day, and the lights run from that.", "The other post works, so the fault is on this one."],
	"rb_button": ["Look at the post, and try its button.", "Nothing happens. The button across the street makes both posts flash, this one too. So its battery, its lights and its radio are good, and that leaves the button.", "Everything on this post works but its own button."],
	"rb_stuck": ["Look at the posts. All of them are flashing.", "One button sets off every post by radio. When all of them flash and nobody is there, one of the buttons may be stuck.", "Something keeps setting off the whole crossing."],
	"rb_link": ["Look at the post, and try its button.", "This post flashes, and the one across the street stays dark. From over there it's the other way round. So each post is good by itself, but they don't hear each other. They talk by radio.", "Both posts work, but they don't talk to each other."],
	"rb_half": ["Look at the light bar under the sign.", "It has two halves that take turns. One of them stays dark.", "Half of the bar is dark."],
	"rb_on": ["Look at the posts. Only this one is flashing.", "A stuck button would set off all of them by radio. This post flashes by itself, so somebody told it to.", "Only this post flashes, so it isn't the button."],
}


static func steps(c: Coach) -> void:
	var j: Dictionary = c._job
	var e := end_of(j)
	var pl := c.game.player
	c._here = Vector2(e.at.x - pl.global_position.x, e.at.z - pl.global_position.z).length() <= 38.0 * (1.1 if c._here else 1.0)
	if not c._here:
		c._add("go", false, ["go", "sz:door"], "Go to %s." % e.d.name, "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		return
	_all().at_hand(e)
	var p := e.post
	if e.fine():
		_check(c, j, e)
		return
	if e == j.site:
		var q: Array = SEE.get(j.kind, SEE.rb_battery)
		c._read("see", "sz:near", q[0], q[1], q[2])
	if not p.good("panel") or not p.good("battery") or p.state.has("dirt") or p.state.has("turned"):
		_charge(c, p)
	elif not p.good("unit"):
		SchoolJobs._unit(c, p)
	elif not p.good("button"):
		_button(c, p)
	elif not p.good("bar"):
		_bar(c, p)
	elif p.state.has("link"):
		SchoolJobs._open(c, p)
		SchoolJobs._look(c, p, "RADIO LINK", "Press PAGE until you see RADIO LINK.", "The work order says that the posts here are on channel %d. The right post stays as it is, and only the wrong one is changed." % e.home(), "This post is on the wrong channel, so it hears nobody.")
		c._add("set_link", false, ["key", "sz:key1"], "Press SET until it says CHANNEL %d." % e.home(), "The screen tells you as soon as it hears another post.")
	else:
		SchoolJobs._open(c, p)
		SchoolJobs._look(c, p, "SWITCH", "Press PAGE until you see SWITCH.", "This one goes over everything else. Somebody used it for a test and forgot it.", "The switch is set to flash all the time.")
		c._add("set_mode", false, ["key", "sz:key1"], "Press SET until it runs BY THE BUTTON.")


static func _charge(c: Coach, p: SolarPost) -> void:
	if p.good("panel") and (p.state.has("dirt") or p.state.has("turned")):
		SchoolJobs._charge(c, p)
		return
	if not p.good("battery"):
		SchoolJobs._open(c, p)
		c._add("volts", c._seen.has("v:sz:battery"), ["meter", "sz:battery"], "Meter the battery.", "A full one has a little over 12.5 volts. Under 11.5 the controller shuts everything off to protect it.", "The battery is low.")
	if not p.good("panel"):
		c._read("why", "sz:panel", "Now look up at the panel.", "Don't just change the battery. If the panel doesn't charge it, the new one will be empty next week. This glass has a star of cracks in it.", "The panel is broken.")
		c._fetch("solar_panel", false)
		SchoolJobs._climb(c, p)
		c._add("panel_off", not p.item("panel").in, ["hold", "sz:panel"], "Take the broken panel off.")
		c._add("panel_on", false, ["hold", "sz:panel"], "Put the new panel on.", "It goes on the same bracket, so it faces south already.")
		return
	if c._job.kind == "rb_battery":
		c._read("why", "sz:panel", "Now look up at the panel.", "It's clean, it isn't cracked, and it faces south. So the battery gets a charge every day and can't hold it.", "The panel is fine, so the battery itself is worn out.")
	SchoolJobs._down(c, p)
	c._fetch("solar_battery", false, "The old one goes back to the shop. A battery that is only empty takes days of sun to fill.")
	c._add("cell_out", not p.item("battery").in, ["hold", "sz:battery"], "Take the old battery out.", "The black wire comes off first and goes back on last.")
	c._add("cell_in", false, ["hold", "sz:battery"], "Put the charged battery in.")


static func _button(c: Coach, p: SolarPost) -> void:
	if p.item("button").in:
		SchoolJobs._open(c, p)
		if p.item("button").bad.has("stuck"):
			SchoolJobs._look(c, p, "BUTTON", "Press PAGE until you see BUTTON.", "The controller only knows what the wire from the button tells it. DOWN means that somebody is pressing. Is there anybody?", "The controller thinks somebody is pressing all the time.")
		else:
			SchoolJobs._look(c, p, "BUTTON", "Press PAGE until you see BUTTON.", "You can press the button as often as you like. The controller never hears of it, although it has power and its lights are good.", "The button's press never gets to the controller.")
	c._fetch("push_button", false)
	c._add("button_out", not p.item("button").in, ["hold", "sz:button"], "Take the old button off.", "Two bolts and two wires. It can be done from the sidewalk.")
	c._add("button_in", false, ["hold", "sz:button"], "Put the new button on.", "The arrow has to point along the crosswalk.")


static func _bar(c: Coach, p: SolarPost) -> void:
	if p.item("bar").in:
		SchoolJobs._open(c, p)
		c._add("test", p.testing() or c._seen.has("v:sz:out1"), ["key", "sz:key2"], "Press TEST on the controller.", "This post flashes for %d seconds. Watch both halves of the bar." % int(SolarPost.TEST), "In a test you can see which half is bad.")
		c._add("out", c._seen.has("v:sz:out1"), ["meter", "sz:out1"], "While it flashes, meter the wire to the dark half.", "If the test has run out, press TEST again.", "There's power on the wire, so the bar itself is bad.")
	c._fetch("rapid_bar", false, "The two halves are sealed into one housing, so it's changed as a whole.")
	SchoolJobs._climb(c, p)
	c._add("bar_out", not p.item("bar").in, ["hold", "sz:bar"], "Take the old light bar off.")
	c._add("bar_in", false, ["hold", "sz:bar"], "Put the new one on.")


static func _check(c: Coach, j: Dictionary, e: CrossingEnds.End) -> void:
	c.known = []
	var p := e.post
	SchoolJobs._down(c, p)
	c._add("shut%d" % e.k, not p.state.get("door", false), ["use", "sz:door"], "Close and lock the box.")
	c._add("press", j.info.get("seen", false), ["use", "sz:button"], "Press the button, and look at every post.", "All of them should flash, on both sides of the street. Whoever crosses can't see the back of the light over their own head, so they count on you for this.")
	c._add("report", false, ["report"], "File the report on the tablet.", "What gave it away: " + TELLS[j.kind])
