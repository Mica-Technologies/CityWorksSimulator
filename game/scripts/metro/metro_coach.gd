class_name MetroCoach
extends CrewCoach
## Walks a new operator through a run: the checks, the handle notch by notch, the doors, the clock, and what to do when something breaks.
## What it says is worked out from the train itself, so it is right wherever the train is.

const LESSONS := {
	"metro_first": ["Your first train", "Check a train in the yard, take it out and run four stations to Canal Landing.", "first"],
	"metro_stops": ["Stops, doors and time", "Take over a train downtown and bring it to the end of the line on time.", "relief"],
	"metro_door": ["A door that won't close", "Find the door, lock it out of use and get going again.", "door"],
	"metro_red": ["A signal stuck at red", "Wait, call control and pass it the safe way.", "held"],
}


func _init() -> void:
	lessons = LESSONS
	tells = {
		"door": "the DOOR OPEN light stayed on, and one door kept its amber light.",
		"held": "the signal stayed red with no train ahead, and control saw an empty block.",
		"alarm": "the alarm showed the car, and the rider was in it.",
		"brake": "the train felt heavy, and one gauge stayed at 38 psi.",
		"power": "POWER went to OFF in the cab while the signals stayed on.",
	}


func how() -> String:
	if step.is_empty():
		return ""
	match step.act[0]:
		"notch": return "{forward}  more power    {back}  more brake"
		"doors": return "Hold %s" % ("{left}" if step.act[1] == "left" else "{right}")
		"walk": return "{forward} {left} {back} {right}  walk"
		"ride": return "{forward} {left} {back} {right}  walk through the train"
		"stand": return "{down}  stand up"
		"wait": return ""
	return super.how()


func _cab(what: String, e := 0) -> Variant:
	var t: MetroTrain = crew.train()
	var m: Metro = crew.metro
	return m.shown[t].cabs[e].use[what] if t != null and m.shown.has(t) else null


## A step that is one of the cab's own switches.
func _switch(id: String, done: bool, what: String, do: String, why := "", know := "", e := 0) -> void:
	_add(id, done, ["use", what], do, why, know, _cab(what, e))


func _seat(e := 0) -> void:
	var c := crew as MetroTrade
	_add("walk_%d" % e, c.aboard() and (c.metro.ride.seat == e or c.metro.at_cab(e)), ["ride", e], "Walk through to the %s cab." % ("front" if e == 0 else "other"), "", "", _cab("seat", e))
	_switch("sit_%d" % e, c.metro.ride.get("seat", -1) == e, "seat", "Sit down in the operator's seat.", "", "", e)


func _make() -> void:
	var c := crew as MetroTrade
	var t := c.train()
	var j := c.active
	if j.has("yard"):
		_yard(c, t, j)
	else:
		_relief(c, t, j)
	if t == null or t.ai:
		return
	_troubles(c, t, j)
	if c.finished_run() or c.did("signed") > 0:
		_end(c, t, j)
		return
	if c.turning():
		_turn(c)
		return
	_seat()
	if not c.cab.key:
		_switch("key", false, "key", "Put your key in and set it to forward.")
	if t.state == "stop":
		_platform(c, t)
	else:
		_drive_on(c, t)


func _yard(c: MetroTrade, t: MetroTrain, j: Dictionary) -> void:
	if t != null and t.state != "yard":
		return
	if not c.aboard():
		_drive(90.0)
	_add("sheet", c.did("sheet") > 0, ["use", "sheet"], "Sign on: take the run sheet from the desk.", "It says which train is yours.", "Signed on", c._paper if is_instance_valid(c._paper) else null)
	if t == null:
		return
	var b: Dictionary = c.depot().board[int(j.yard)]
	var to := c.to_train() if not c.aboard() else MetroNet.v3(b.p)
	if c.game.player.global_position.distance_to(MetroNet.v3(b.p)) < 1.2:
		_seen.there = true
	_add("track", c.aboard() or c.game.player.global_position.distance_to(MetroNet.v3(b.p)) < (5.0 if _seen.has("there") else 1.2), ["walk", to], "Walk to track %d. Go out the door and cross on the walkway." % (int(j.yard) + 1), "Look both ways: trains come in here too.", "", to)
	_add("board", c.aboard(), ["board"], "Step aboard through the open door.", "", "", (c.metro.shown[t].leaves[0][0][0] if c.metro.shown.has(t) else null))
	_add("cars", j.seen.size() >= MetroTrain.CARS, ["ride", 1], "Walk through all five cars.", "Look for anything broken or left behind.", "All five cars look fine", _cab("seat", 1))
	_seat()
	_switch("key", c.cab.key, "key", "Put your key in and set it to forward.", "The cab is dead without it.", "The cab is live")
	_switch("lights", c.cab.lights, "lights", "Turn the headlights on.")
	_switch("test", c.cab.tested, "test", "Press the brake test.", "The handle has to be at Brake 4, where it is now.", "Brakes tested")
	for i in 2:
		_add("shut_%d" % i, not t.open[i], ["doors", ["left", "right"][i]], "Close the %s doors." % ["left", "right"][i], "DOORS CLOSED has to light up, or there is no power.", "", _cab(["left", "right"][i]))
	_add("shut", t.shut(), ["wait"], "Wait for DOORS CLOSED.")
	_switch("control", false, "radio", "Call control on the radio.", "They set the way out of the yard and give you a time.")


func _relief(c: MetroTrade, t: MetroTrain, j: Dictionary) -> void:
	var near: bool = c.game.player.global_position.distance_to(j.at) < 60.0 or c.aboard() or t != null
	_add("drive", near, ["drive"], "Get to %s." % j.spot, "{map} shows the way. \"Skip the drive\" on the job page takes you there.", "", j.at)
	_add("wait", t != null and (not t.ai or t.trip.get("hold", false)), ["wait"], "Wait for your train near the front of the platform.", "The operator hands it over to you when it stops.", "", j.at)
	if t == null or not t.ai:
		return
	_add("board", c.aboard(), ["board"], "Get in at the front car.", "", "", (c.metro.shown[t].leaves[0][0 if not t.open[1] else 6][0] if c.metro.shown.has(t) else null))
	_seat()
	_switch("key", false, "key", "Put your key in and set it to forward.", "From here on it's your train.")


## Stopped at a platform with the doors to see to.
func _platform(c: MetroTrade, t: MetroTrain) -> void:
	var s: Dictionary = t.path.stops[t.trip.i]
	var side := "right" if s.side > 0 else "left"
	var i := 1 if s.side > 0 else 0
	var left := c.to_go(t)
	var name_: String = c.metro.net.stations[s.id].name
	if t.open[1 - i]:
		_add("wrong", false, ["doors", "left" if side == "right" else "right"], "Close the doors on the %s now!" % ("left" if side == "right" else "right"), "There's no platform on that side.", "", _cab("left" if side == "right" else "right"))
	if t.open[i]:
		_add("dwell", left < 9.0 and c.metro.sim.time > c.active.busy_until, ["wait"], "Let people on and off.", "You leave %s at %s." % [name_, MetroTrade._exact(c.metro.sim.due(t, t.trip.i))])
		_switch("look", c.active.looked, "monitor", "Check the platform cameras.", "Nobody in the doors? Then you can close them.")
		_add("close", false, ["doors", side], "Close the %s doors." % side, "", "", _cab(side))
	_add("shut", t.shut(), ["wait"], "Wait for DOORS CLOSED.")
	_add("time", left < 1.0, ["wait"], "Wait for your time: %d seconds." % ceili(left), "Never leave early.")
	_add("clear", t.room > 40.0, ["wait"], "Wait for the signal.", "It's red: a train or a crossover ahead isn't clear yet.")
	_notch(t, 4, "Clear signal, doors closed, time to go.")


func _drive_on(c: MetroTrade, t: MetroTrain) -> void:
	var s: Dictionary = {}
	for q: Dictionary in t.path.stops:
		if not q.get("done", false):
			s = q
			break
	if t.tripped != "":
		_add("tripped", t.v == 0.0, ["wait"], "You passed a red signal. The train is stopping.")
		_switch("trip_call", false, "radio", "Call control.", "Only they can let you go on.")
	if t.emergency or t.penalty:
		_add("stopped", t.v == 0.0, ["wait"], "The brakes are on. Wait until the train stops.")
		_add("reset", not t.emergency and not t.penalty, ["notch", -4 if t.notch != -4 else -3], "Set the handle to Brake 4 to release them.", "", "", _cab("handle"))
	if not s.is_empty() and t.v == 0.0 and absf(t.x - s.x) < 3.2 and (absf(t.x - s.x) < 1.0 or t.x > s.x):
		var side := "right" if s.side > 0 else "left"
		_add("open", false, ["doors", side], "The platform is on the %s. Open the %s doors." % [side, side], "Check twice: the other side is the tracks.", "", _cab(side))
	if t.v == 0.0 and not s.is_empty() and t.x >= s.x + 3.2 and absf(t.x - s.x) < 14.0:
		_switch("overran", false, "radio", "You're past the mark. Call control.", "A train never backs up in a station.")
	if t.v < 0.1 and t.room < 30.0:
		_add("red", false, ["wait"], "Wait at the red signal.", "If it stays red, call control on the radio.")
	var n := t.advice()
	var d: float = float(s.x) - t.x if not s.is_empty() else 0.0
	_notch(t, n, "%s: %s to go. The limit is %d." % [c.metro.net.stations[s.id].name if not s.is_empty() else "", ("%d ft" % roundi(d * 3.281)) if d < 90.0 else Hud.distance(d), int(t.code)])


func _notch(t: MetroTrain, n: int, why: String) -> void:
	var word := "Coast" if n == 0 else ("Power %d" % n if n > 0 else "Brake %d" % -n)
	_add("notch", false, ["notch", n], ("Handle to %s." % word) if t.notch != n else "%s. Hold it there." % word, why)


func _turn(c: MetroTrade) -> void:
	if c.cab.key:
		_seat()
	_switch("key_out", not c.cab.key, "key", "Take your key out.", "You need it at the other end.")
	_add("up", c.metro.ride.get("seat", -1) != 0, ["stand"], "Stand up.")
	_add("through", c.metro.ride.get("c", 0) == MetroTrain.CARS - 1, ["ride", 1], "Walk through the train to the other cab.", "The back becomes the front.", "", _cab("seat", 1))
	_seat(1)
	_switch("key_in", false, "key", "Put your key in here.", "", "", 1)


func _end(c: MetroTrade, t: MetroTrain, j: Dictionary) -> void:
	if c.did("signed") == 0:
		_switch("key_out", not c.cab.key, "key", "Take your key out.", "The next operator brings their own.")
		if j.kind in MetroTrade.FAULTS and c.did("fixed") > 0:
			_switch("write", c.did("written") > 0, "sheet", "Write up what went wrong.", "The shop fixes what it's told about.", "Written up")
		_switch("sign", false, "sheet", "Sign the run sheet.")
	if t:
		_report("Good run.")


func _troubles(c: MetroTrade, t: MetroTrain, j: Dictionary) -> void:
	if c.did("fixed") > 0:
		if j.kind in MetroTrade.FAULTS and c.did("written") == 0 and t.v == 0.0 and t.state == "stop" and not c.finished_run():
			_seat()
			_switch("write", false, "sheet", "Write up what went wrong.", "Do it now, while you remember which car it was.", "Written up")
		return
	match j.kind:
		"door":
			if j.stage == 2:
				_add("stand", c.metro.ride.get("seat", -1) < 0, ["stand"], "A door won't close. Stand up and find it.", "It keeps its amber light on.")
				_add("door", false, ["hold"], "Push the door in car %d shut and lock it out of use." % (int(j.info.door[0]) + 1), "The rest of the doors work without it.", "", c._fix)
		"held":
			if j.stage == 2 and t.v == 0.0 and t.why == j.info.red.res and t.room < 60.0:
				_switch("held_call", false, "radio", "The signal stays red. Call control.", "Never pass a red on your own.")
			elif j.stage == 3 and t.v == 0.0:
				_add("held_wait", false, ["wait"], "Wait while control checks the block.")
		"power":
			if j.stage in [2, 3]:
				_add("power_stop", t.v < 0.1, ["notch", clampi(t.advice(), -4, 0)], "No power. Let it coast, and brake if you run out of line.", "If it will reach the next platform, let it.")
				if j.stage == 2:
					_switch("power_call", false, "radio", "Call control.", "They can see what tripped.")
				elif t.state != "stop" and (t.at_stop().is_empty() or t.at_stop().get("done", false)):
					_add("power_wait", false, ["wait"], "Wait for the power to come back.", "You can make an announcement while you wait.")
		"alarm":
			if j.stage == 2 and t.v == 0.0 and t.state == "stop":
				_add("stand", c.metro.ride.get("seat", -1) < 0, ["stand"], "Stand up and go help the rider.", "The alarm is in car %d." % (int(j.info.car) + 1))
				_add("rider", false, ["hold"], "Help the rider in car %d and reset the alarm." % (int(j.info.car) + 1), "", "", c._fix)
		"brake":
			if j.stage == 1 and t.v == 0.0 and t.state == "stop" and c.did("read") + int(t.trip.i) > 0 and not c._gauges_.is_empty() and t.path.stops[t.trip.i].id != j.from:
				_add("stand", c.metro.ride.get("seat", -1) < 0, ["stand"], "The train is dragging. Stand up and read the brake gauge in each car.", "One of them won't come down.")
				for i in MetroTrain.CARS:
					var read: bool = j.deeds.any(func(d: Array) -> bool: return d[0] == "read" and d[1] == i)
					_add("gauge_%d" % i, read, ["use", "gauge"], "Read the gauge in car %d." % (i + 1), "", "", c._gauges_[i])
					if read and i == t.weak:
						_add("cut", false, ["hold"], "Cut out the brakes on car %d." % (i + 1), "38 psi with the brakes off: this is the one.", "", c._gauges_[i])
