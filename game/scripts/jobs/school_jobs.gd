class_name SchoolJobs
extends RefCounted
## Trouble with the beacons of a school zone, for the signal technician. The place of such a call is one end of a zone
## (SchoolZones.Way). Jobs has the calls and the marks, as it has for signals, and asks here for all that is about a beacon.
## A schedule is only right when both ends have it right, so those calls end with a look at each of them.

## As Jobs.KINDS: [title, what the caller says, minutes allowed, invoice, level]
const KINDS := {
	"sz_battery": ["School beacon is dark", ["The school zone lights on our side never came on this morning. Everybody drove right through.", "One of the school beacons is dead. The one at the other end works."], 40, 320, 0],
	"sz_clock": ["School beacons flash at the wrong hour", ["The school lights come on an hour off, and the kids are long inside by then.", "Ever since the time change, the school zone flashes at the wrong time."], 50, 340, 0],
	"sz_dirty": ["School beacon is dark", ["The school beacon got weaker every day, and today it's dark.", "The lights on the school zone sign quit. It hasn't rained in weeks, if that matters."], 50, 340, 1],
	"sz_step": ["School beacons don't agree", ["One end of the school zone flashes and the other one doesn't yet. Which is it?", "The lights at the two ends of the school zone come on at different times."], 50, 340, 1],
	"sz_lamp": ["Light out on a school beacon", ["One of the yellow lights over the school sign isn't right.", "The school beacon has a light that doesn't look like the others anymore."], 45, 330, 1],
	"sz_always": ["School beacon never stops flashing", ["The school beacon flashes all night long. People don't take it seriously anymore.", "It's Sunday night and the school lights are flashing."], 35, 280, 1],
	"sz_plan": ["School beacons never flash", ["School has been back for days, and the beacons still don't come on.", "The school zone lights stayed off all week. The crossing guard asked me to call."], 50, 340, 1],
	"sz_calendar": ["School beacons had the wrong day", ["There was no school that day, and the beacons flashed all the same.", "They let the kids out early, and the lights didn't come on until hours later."], 50, 360, 2],
	"sz_aim": ["School beacon is dark", ["After the storm the school beacon quit. The thing on top looks crooked.", "The school beacon is dark. The solar panel used to face the other way, I think."], 50, 340, 2],
	"sz_panel": ["School beacon is dark", ["Somebody threw a rock at the school beacon's solar panel. Now the lights are out.", "That hail did something to the panel on the school beacon."], 60, 520, 2],
	"sz_unit": ["School beacon is dark", ["The school beacon is dark, and it's been sunny all week.", "One of the school zone lights hasn't come on since the lightning."], 60, 760, 2],
	"sz_round": ["Check the beacons before school starts", ["Before the first day we want every beacon of this zone looked at: the clock, the charge and the lights, at both ends."], 60, 380, 1],
}
const CAUSES := {
	"sz_battery": "The battery was worn out", "sz_clock": "The clocks were an hour off", "sz_dirty": "Dirt on the solar panel kept the battery from charging",
	"sz_step": "The clock at one end was off", "sz_lamp": "A beacon's light had failed", "sz_always": "The switch had been left on ALWAYS ON",
	"sz_plan": "The summer plan was still running", "sz_calendar": "This year's special days weren't in the controllers", "sz_aim": "The solar panel had turned away from the sun",
	"sz_panel": "The solar panel was broken", "sz_unit": "The beacon controller had failed",
}
const TELLS := {
	"sz_battery": "The battery was low although the panel was clean, faced south and wasn't broken. A good battery fills up from a panel like that.",
	"sz_clock": "The plan was right and both clocks were an hour off. Nobody had changed them when the time changed.",
	"sz_dirty": "The battery was low, and the panel was brown. A battery only holds what the panel gives it.",
	"sz_step": "Both ends had the same plan, but their clocks didn't agree. You only see that when you look at both.",
	"sz_lamp": "The wire to the light had power on it whenever it should have been lit. So the module itself was bad.",
	"sz_always": "The clock and the plan were right. The controller just wasn't listening to them.",
	"sz_plan": "The clock was right, but the controller was on its summer plan, and that one never flashes.",
	"sz_calendar": "On a normal day the beacons were right. They only missed the days that are different, and those are on the list.",
	"sz_aim": "The battery was low, and the panel was clean but looked the wrong way. The sun is in the south.",
	"sz_panel": "The battery was low, and there was a star of cracks in the panel. A cracked panel gives next to nothing.",
	"sz_unit": "The battery had plenty of power, and the screen stayed dark. Everything after the battery goes through the controller.",
}
## Those where the schedule was touched: both ends are to be seen with the right time before it is over.
const BOTH := ["sz_clock", "sz_step", "sz_plan", "sz_calendar", "sz_unit", "sz_round"]
const FLAWS := ["sz_dirty", "sz_step", "sz_lamp", "sz_calendar"]     # what a round may come upon


static func _all() -> SchoolZones:
	return Party.game.main.school_zones


static func suits(kind: String, w: SchoolZones.Way) -> bool:
	return KINDS.has(kind) and (kind not in ["sz_step"] or not w.others.is_empty())


# ---------------------------------------------------------------- what Roadside asks

const PLACE := "sz"
const COLOR := Color(0.62, 0.80, 0.08)


static func places() -> Node:
	return _all()


static func owns(place: Variant) -> bool:
	return place is SchoolZones.Way


static func group(place: SchoolZones.Way) -> Array:
	var out := []
	out.append_array(place.ends())
	return out


static func ready(place: SchoolZones.Way) -> bool:
	return mended(place)


static func watch(j: Dictionary, _ok: float, _delta: float) -> float:
	look(j)
	return 0.0


static func point(j: Dictionary, name_: String) -> Variant:
	var e := _end(j)
	return e.post.box.point(name_) if e.post.box else e.at + Vector3(0, 1.4, 0)


static func box(place: SchoolZones.Way) -> Vector3:
	return place.at


static func note(place: SchoolZones.Way) -> String:
	return " (%s)" % sheet(place)


static func about(place: SchoolZones.Way) -> String:
	return "School zone beacon. %s" % sheet(place)


## What goes with the call: when school begins and ends there.
static func sheet(w: SchoolZones.Way) -> String:
	var b := SchoolDays.bells(w.zone.id)
	return "School starts at %s and lets out at %s, or at %s on early days. The beacons flash from %d minutes before the first bell and again when school lets out." % [SchoolDays.said(b.start), SchoolDays.said(b.out), SchoolDays.said(b.early), SchoolDays.LEAD]


## What is really wrong: for a round, the small thing that is there to be found.
static func truth(j: Dictionary) -> String:
	return j.info.get("flaw", j.kind)


static func inject(j: Dictionary, rng: RandomNumberGenerator) -> void:
	inject_into(_all(), j, rng)


static func inject_into(all: SchoolZones, j: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: SchoolZones.Way = j.site
	if j.kind == "sz_round" and not j.info.has("flaw"):
		j.info.flaw = FLAWS[rng.randi() % FLAWS.size()]
	var flat := {"in": true, "bad": {"flat": true}}
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	match truth(j):
		"sz_battery": all.put(w, {"battery": {"in": true, "bad": {"worn": true}}})
		"sz_dirty":
			var dirt := {"dirt": 0.93}
			if j.kind != "sz_round":
				dirt["battery"] = flat
			all.put(w, dirt)
		"sz_aim": all.put(w, {"turned": side * rng.randf_range(1.5, 2.4), "battery": flat})
		"sz_panel": all.put(w, {"panel": {"in": true, "bad": {"cracked": true}}, "battery": flat})
		"sz_lamp": all.put(w, {"lamps": {rng.randi() % w.post.spec.heads.size(): "few" if rng.randf() < 0.4 else "dead"}})
		"sz_unit": all.put(w, {"unit": {"in": true, "bad": {"dead": true}}})
		"sz_always": all.put(w, {"mode": "ON"})
		"sz_step": all.put(w, {"clock": int(side) * rng.randi_range(12, 19)})
		"sz_clock":
			for e in w.ends():
				all.put(e, {"clock": int(side) * 60})
		"sz_plan":
			for e in w.ends():
				all.put(e, {"plan": "SUMMER"})
		"sz_calendar":
			for e in w.ends():
				all.put(e, {"year": "LAST"})


static func heal(w: SchoolZones.Way) -> void:
	for e in w.ends():
		_all().put(e, {})


static func mended(w: SchoolZones.Way) -> bool:
	return w.ends().all(func(e: SchoolZones.Way) -> bool: return e.fine())


## Which ends have to be looked at.
static func _due(j: Dictionary) -> Array:
	return j.site.ends() if j.kind in BOTH else [j.site]


## What the player has seen since, for the list of what is left. Called while the call is open.
static func look(j: Dictionary) -> void:
	var pl := GameState.player
	var seen: Dictionary = j.info.get_or_add("seen", {})
	for e: SchoolZones.Way in _due(j):
		var k := "test%d" % e.dir
		if not e.fine():
			# Whatever was seen before the repair says nothing about it.
			seen.erase(k)
			seen.erase("clock%d" % e.dir)
			continue
		var box := e.post.box
		if box == null or pl == null:
			continue
		if e.post.testing() and e.post.flashing and pl.global_position.distance_to(e.at) < 30.0:
			seen[k] = true
		if pl.close_up and pl.close_up == box.uses.get("unit"):
			match box.shows():
				"CLOCK": seen["clock%d" % e.dir] = true
				"POWER": seen["power%d" % e.dir] = true


## As Jobs.checks.
static func checks(j: Dictionary, _ok := 0.0) -> Array:
	var due := _due(j)
	var seen: Dictionary = j.info.get("seen", {})
	var n := func(k: String) -> int: return due.filter(func(e: SchoolZones.Way) -> bool: return seen.has("%s%d" % [k, e.dir])).size()
	var of := func(says: String, k: String) -> Array: return ["%s, %d of %d" % [says, n.call(k), due.size()] if due.size() > 1 else says, n.call(k) == due.size()]
	var out := [["Fault fixed" if j.kind != "sz_round" else "Nothing wrong at either end", mended(j.site)]]
	if j.kind in BOTH:
		out.append(of.call("Clocks checked", "clock"))
	if j.kind == "sz_round":
		out.append(of.call("Charge checked", "power"))
	out.append(of.call("Test flash seen", "test"))
	out.append(["Solar box%s locked" % ("es" if due.size() > 1 else ""), j.site.ends().all(func(e: SchoolZones.Way) -> bool: return not e.post.state.get("door", false))])
	return out


## Four causes to choose from, with the true one among them.
static func choices(j: Dictionary, rng: RandomNumberGenerator) -> Array:
	var right := truth(j)
	var alike := ["sz_battery", "sz_dirty", "sz_aim", "sz_panel", "sz_unit"] if right in ["sz_battery", "sz_dirty", "sz_aim", "sz_panel", "sz_unit"] else ["sz_clock", "sz_step", "sz_plan", "sz_calendar", "sz_always", "sz_lamp"]
	alike.erase(right)
	var out := [right]
	while out.size() < 4:
		out.append(alike.pop_at(rng.randi() % alike.size()))
	out.sort()
	return out


# ---------------------------------------------------------------- the walk-through

## The end that has something left to do: the one of the call first.
static func _end(j: Dictionary) -> SchoolZones.Way:
	var seen: Dictionary = j.info.get("seen", {})
	var pl := GameState.player
	for e: SchoolZones.Way in j.site.ends():
		if not e.fine() or e.post.state.get("door", false) or (pl and pl.perch.get("post") == e.post):
			return e
		if e in _due(j) and (not seen.has("test%d" % e.dir) or (j.kind in BOTH and not seen.has("clock%d" % e.dir)) or (j.kind == "sz_round" and not seen.has("power%d" % e.dir))):
			return e
	return j.site


static func steps(c: Coach) -> void:
	var j: Dictionary = c._job
	var w: SchoolZones.Way = j.site
	var e := _end(j)
	var pl := c.game.player
	c._here = Vector2(e.at.x - pl.global_position.x, e.at.z - pl.global_position.z).length() <= 38.0 * (1.1 if c._here else 1.0)
	if not c._here:
		if e == w:
			c._add("go", false, ["go", "sz:door"], "Go to %s." % e.d.name, "The box at the top left shows how far and which way. You can skip the drive from the tablet ({tablet}).")
		else:
			c._add("go%d" % e.dir, false, ["go", "sz:door"], "Go to the other end, on the %s side." % e.side, "The zone has a beacon at each end, and each has a clock and a plan of its own. If they don't agree, drivers coming from one side slow down and the others don't.")
		return
	_all().at_hand(e)
	var p := e.post
	if e.fine():
		_check(c, j, e)
		return
	_see(c, j, e)
	if not p.good("panel") or p.state.has("dirt") or p.state.has("turned") or not p.good("battery"):
		_charge(c, p)
	elif not p.good("unit"):
		_unit(c, p)
	elif p.state.has("lamps"):
		_lamp(c, p)
	else:
		_schedule(c, e)


static func _see(c: Coach, j: Dictionary, e: SchoolZones.Way) -> void:
	var id := "see%d" % e.dir
	if e != j.site:
		return
	if j.kind == "sz_round":
		c._read(id, "sz:near", "Look the beacon over.", "Twice a school day it tells drivers to slow down for children. The rest of the time it's dark, so nobody notices a bad one until it matters. That's what this round is for.")
	elif truth(j) in ["sz_battery", "sz_dirty", "sz_aim", "sz_panel", "sz_unit"]:
		c._read(id, "sz:near", "Look at the beacon.", "No wire comes to it. The panel on top charges a battery by day, and the controller in the box lights the lamps from that. So a dark beacon has nothing to do with the power company. Something on this post is wrong.", "The beacon makes its own power, so the fault is on the post.")
	elif truth(j) == "sz_lamp":
		c._read(id, "sz:near", "Look at the beacon.", "It should show %s. Outside school hours it's dark, and that's normal. To see it work now, you have it flash from the box." % ("two lights, one after the other" if e.post.spec.heads.size() > 1 else "one bright light, on and off"))
	else:
		c._read(id, "sz:near", "Look at the beacon.", sheet(e) + " Keep that in mind when you read the controller.", "The work order says when it should flash.")


static func _open(c: Coach, p: SolarPost) -> void:
	c._add("open", p.state.get("door", false), ["use", "sz:door"], "Open the box on the post.", "It takes the %s. If you're holding a different key, press {next_key} to switch." % Kit.KEYS[SolarBox.KEY].to_lower())


static func _climb(c: Coach, p: SolarPost) -> void:
	c._add("climb", c.game.player.perch.get("post") == p, ["use", "sz:ladder"], "Set up the ladder and climb.", "It's low enough for a ladder, and you're off the road, so you don't need the bucket truck or cones. Point at the foot of the post.")


static func _charge(c: Coach, p: SolarPost) -> void:
	if not p.good("battery"):
		_open(c, p)
		c._add("volts", c._seen.has("v:sz:battery"), ["meter", "sz:battery"], "Meter the battery.", "A full one has a little over 12.5 volts. Under 11.5 the controller shuts everything off to protect it.", "The battery is low.")
	if p.state.has("dirt") and p.good("panel"):
		c._read("why", "sz:panel", "Now look up at the panel.", "Don't just change the battery. If the panel doesn't charge it, the new one will be empty next week. This panel is brown with dirt.", "The panel is too dirty to charge the battery.")
		_climb(c, p)
		c._add("wash", false, ["hold", "sz:panel"], "Wash the panel.", "Water and a soft brush. Anything rougher scratches the glass.")
	elif p.state.has("turned") and p.good("panel"):
		c._read("why", "sz:panel", "Now look up at the panel.", "Don't just change the battery. If the panel doesn't charge it, the new one will be empty next week. Point at it to see which way it faces. It should be south, where the sun is at noon.", "The panel looks away from the sun.")
		_climb(c, p)
		c._add("aim", false, ["hold", "sz:panel"], "Turn the panel to the south and tighten it.")
	elif not p.good("panel"):
		c._read("why", "sz:panel", "Now look up at the panel.", "Don't just change the battery. If the panel doesn't charge it, the new one will be empty next week. This glass has a star of cracks in it, and water gets in there.", "The panel is broken.")
		c._fetch("solar_panel", false)
		_climb(c, p)
		c._add("panel_off", not p.item("panel").in, ["hold", "sz:panel"], "Take the broken panel off.")
		c._add("panel_on", false, ["hold", "sz:panel"], "Put the new panel on.", "It goes on the same bracket, so it faces south already.")
	else:
		if c._job.kind == "sz_battery":
			c._read("why", "sz:panel", "Now look up at the panel.", "It's clean, it isn't cracked, and it faces south. So the battery gets a charge every day and can't hold it. They last about four years.", "The panel is fine, so the battery itself is worn out.")
		_down(c, p)
		c._fetch("solar_battery", false, "The old one goes back to the shop. A battery that is only empty takes days of sun to fill, and school won't wait.")
		c._add("cell_out", not p.item("battery").in, ["hold", "sz:battery"], "Take the old battery out.", "The black wire comes off first and goes back on last.")
		c._add("cell_in", false, ["hold", "sz:battery"], "Put the charged battery in.")


static func _down(c: Coach, p: SolarPost) -> void:
	c._add("down", c.game.player.perch.get("post") != p, ["lower"], "Climb down.")


static func _unit(c: Coach, p: SolarPost) -> void:
	_open(c, p)
	c._add("volts", c._seen.has("v:sz:battery"), ["meter", "sz:battery"], "Meter the battery.", "On a dark beacon, start where the power is kept. You want to see at least 12.5 volts.", "The battery is full.")
	c._read("dark", "sz:unit", "The controller's screen is dark.", "The battery has power and the controller does nothing with it. There's no fuse between them on this one, so it's the controller.", "Power goes into the controller and nothing comes out.")
	c._fetch("solar_unit", false)
	c._add("unit_out", not p.item("unit").in, ["hold", "sz:unit"], "Take the old controller out.")
	c._add("unit_in", false, ["hold", "sz:unit"], "Put the new one in.", "It comes empty: no time, no plan and no list of days. You'll give it those next.")


static func _look(c: Coach, p: SolarPost, page: String, do: String, why: String, know := "") -> void:
	var pl := c.game.player
	var close: bool = pl.close_up != null and p.box != null and pl.close_up == p.box.uses.get("unit")
	c._add("close", close, ["look", "sz:unit"], "Look closely at the controller.")
	c._add("page_" + page, close and p.box.shows() == page, ["key", "sz:key0"], do, why, know)


static func _lamp(c: Coach, p: SolarPost) -> void:
	var i: int = p.state.lamps.keys()[0]
	if p.lamp(i) != "out":
		_open(c, p)
		c._add("test", p.testing() or c._seen.has("v:sz:out%d" % i), ["key", "sz:key2"], "Press TEST on the controller.", "It flashes for %d seconds, whatever the clock says. Watch the lights while it does." % int(SolarPost.TEST), "In a test you can see which light is bad.")
		c._add("out", c._seen.has("v:sz:out%d" % i), ["meter", "sz:out%d" % i], "While it flashes, meter the wire to the bad light.", "If the test has run out, press TEST again.", "There's power on the wire whenever the light should be lit.")
		c._read("so", "sz:lamp%d" % i, "The power gets there, so the light itself is bad.", "The LEDs sit on one plate behind the lens, and that plate is changed as a whole. It takes one for 12 volts. The ones for traffic signals don't work here.", "The module is bad.")
	c._fetch("led_beacon", false)
	_climb(c, p)
	c._add("lamp_out", p.lamp(i) == "out", ["hold", "sz:lamp%d" % i], "Take the bad module out.")
	c._add("lamp_in", false, ["hold", "sz:lamp%d" % i], "Fit the new one.")


static func _schedule(c: Coach, e: SchoolZones.Way) -> void:
	var p := e.post
	var s := p.state
	_open(c, p)
	if s.has("clock"):
		_look(c, p, "CLOCK", "Press PAGE until you see CLOCK.", "Compare it with the time on your phone. Point at SET to see it.", "Its clock is wrong.")
		c._add("set_clock", false, ["key", "sz:key1"], "Press SET to copy the right time.", "Everything it does goes by this clock.")
	elif s.has("plan"):
		_look(c, p, "DAY PLAN", "Press PAGE until you see DAY PLAN.", "The clock is one thing. What to do at that time is another.", "It's on a plan that never flashes.")
		c._add("set_plan", false, ["key", "sz:key1"], "Press SET to change to the school plan.", sheet(e))
	elif s.has("year"):
		_look(c, p, "SPECIAL DAYS", "Press PAGE until you see SPECIAL DAYS.", "Holidays, teachers' days and early days are on a list of their own. The district sends a new one every year.", "The list is last year's.")
		c._add("set_year", false, ["key", "sz:key1"], "Press SET to load this year's list.")
	else:
		_look(c, p, "SWITCH", "Press PAGE until you see SWITCH.", "This one goes over everything else. Somebody used it for a test and forgot it.", "The switch is set to flash all the time.")
		c._add("set_mode", false, ["key", "sz:key1"], "Press SET until it runs BY THE CLOCK.")


## An end with nothing wrong anymore: what is still to be seen there.
static func _check(c: Coach, j: Dictionary, e: SchoolZones.Way) -> void:
	c.known = []
	var p := e.post
	var seen: Dictionary = j.info.get("seen", {})
	_down(c, p)
	if e in _due(j):
		var clock: bool = j.kind not in BOTH or seen.has("clock%d" % e.dir)
		var power: bool = j.kind != "sz_round" or seen.has("power%d" % e.dir)
		var test: bool = seen.has("test%d" % e.dir)
		if not (clock and power and test):
			_open(c, p)
		if not clock:
			_look(c, p, "CLOCK", "Check that the clock is right.", "Press PAGE until you see it, and compare it with your phone.")
		elif not power:
			_look(c, p, "POWER", "Check yesterday's charge.", "Press PAGE until you see POWER. On a sunny day it should be around 25 amp hours.")
		c._add("flash%d" % e.dir, test, ["key", "sz:key2"], "Press TEST and watch it flash.", "It's the only way to see it work outside school hours. Drivers slow down for it too, so don't leave it on.")
	c._add("shut%d" % e.dir, not p.state.get("door", false), ["use", "sz:door"], "Close and lock the box.")
	c._add("report", false, ["report"], "File the report on the tablet.", "What gave it away: " + TELLS[truth(j)])
