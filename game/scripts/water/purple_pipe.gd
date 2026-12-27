class_name PurplePipe
## Reclaimed water, where a map has it (`water: { reclaimed: [...] }`): cleaned waste water in purple pipe for the plants
## along the street. It may never meet the drinking water, and every four years somebody has to prove that it doesn't:
## one of the two is shut off, let down and left for an hour while the other is on, and then the other way round.
## `info.gates` holds how far the valves of the strip are open, `info.step` what was done.

const KINDS := {
	"cross_check": ["Reclaimed water check", ["The four-year check is due on this strip. Prove that the purple pipe and the drinking water don't meet.", "The gardeners changed some pipes here last week. The county wants the drinking water checked before the fountain goes back on."], 200, 640, 1, "Routine check of reclaimed and drinking water"],
}
const PARTS := {"pipe_caps": ["Pair of pipe caps", 22, 4]}
const GUIDE := ["Purple pipe", "Read the lids by their color. Blue is drinking water. Purple is reclaimed water. A plain gray lid says nothing, so look under it when something is wrong.\nReclaimed water is waste water, cleaned well enough for plants, but not for people. It has its own mains, its own valve boxes and signs that say not to drink it, and it's never joined to the drinking water.\nTo prove that, shut the purple side off, let its pressure down and leave it for an hour with the drinking water on. If pressure comes back, water is getting across. Then do it the other way round: drinking water off and drained, purple on, and see if anything comes out of the fountain.\nIf the two are joined, cut the connection out and cap both ends. Flush the drinking side with chlorine, and do both halves of the test again."]
const PURPLE := 48.0                 # psi: kept lower than the drinking water, so that a leak goes the harmless way
const NONE := 4.0                    # psi: less than this is what an air pocket lets go
const TURNS := 8


static func here() -> bool:
	return not Maps.here().get("water", {}).get("reclaimed", []).is_empty()


static func fit(w: WaterTrade) -> void:
	w.parts = w.parts.merged(PARTS)
	w.guide.append(GUIDE)


static func find(w: WaterTrade, j: Dictionary) -> void:
	var net := w.net
	var from := w.game.player.global_position if w.game.started else w.base().at(40, 0, 40)
	var all := range(net.strips.size()).filter(func(k: int) -> bool:
		var at := _at(net, k)
		return net.static_psi(int(net.strips[k].pipe), at.y) >= WaterNet.MIN_PSI and not w.open.any(func(o: Dictionary) -> bool: return o.at.distance_to(at) < 120.0))
	var near := all.filter(func(k: int) -> bool:
		var d := _at(net, k).distance_to(from)
		return d >= 60.0 and d <= 3200.0)
	if not near.is_empty():
		all = near
	if all.is_empty():
		return
	var k: int = all[w._rng.randi() % all.size()]
	var q: Dictionary = net.strips[k]
	j.at = _at(net, k)
	j.spot = net.street(int(q.pipe))
	j.info.merge({"pipe": int(q.pipe), "s": float(q.s), "hyd": [], "shut": [], "strip": k, "crossed": w._rng.randf() < 0.5})


static func _at(net: WaterNet, k: int) -> Vector3:
	return Vector3(net.strips[k].p[0], net.strips[k].p[1], net.strips[k].p[2])


static func scene(w: WaterTrade) -> void:
	w.active.info.gates = {"purple": 1.0, "blue": 1.0}


static func _joined(w: WaterTrade) -> bool:
	return w.active.info.crossed and not w.active.info.step.has("cut")


## What a gauge reads on one side: its own water; or, once it was let down and left, the other's, if that gets across.
static func psi(w: WaterTrade, side: String) -> float:
	var i: Dictionary = w.active.info
	var own := {"purple": PURPLE, "blue": w.net.psi(w._pipe(), i.at.y)}
	if i.gates[side] > 0.0:
		return own[side]
	if not i.step.has("down_" + side):
		return own[side]
	var other := "blue" if side == "purple" else "purple"
	return own[other] * 0.9 if _joined(w) and i.gates[other] > 0.0 and i.step.has("hour_" + side) else 0.0


static func build(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	var q: Dictionary = w.net.strips[i.strip]
	var f := Vector3(q.f[0], 0, q.f[1])
	var r := Vector3(-f.z, 0, f.x)
	var at := _at(w.net, i.strip)
	i.at = at
	for t: Array in [["purple", -1.5, "Purple lid: shutoff of the reclaimed water"], ["blue", 0.95, "Blue lid: shutoff of the drinking water"]]:
		var k: String = t[0]
		var u := w._use("gate_" + k, at + r * float(t[1]) + Vector3(0, 0.12, 0), Vector3(0.42, 0.3, 0.42), t[2],
			func() -> void: w.dir["q" + k] = -float(w.dir.get("q" + k, -1.0 if i.gates[k] > 0.5 else 1.0)), func() -> String: return "Turn the other way" if Kit.tool == "keys" else "",
			func() -> void: pass, func() -> String: return w._turn_hint("q" + k, i.gates[k], TURNS), 9999.0)
		u.info.turn = "q" + k
	w._use("tap_purple", at - r * 0.75 + Vector3(0, 0.12, 0), Vector3(0.42, 0.3, 0.42), func() -> String: return _label(w, "purple"), func() -> void: _tap(w, "purple"), func() -> String: return _hint(w, "purple"))
	w._use("tap_blue", at + r * 1.6 + Vector3(0, 0.88, 0), Vector3(0.4, 0.3, 0.4), func() -> String: return _label(w, "blue"), func() -> void: _tap(w, "blue"), func() -> String: return _hint(w, "blue"), func() -> void: _flush(w), func() -> String: return _flush_hint(w), 2.5)
	w._use("sign", at - r * 0.2 - f * 0.35 + Vector3(0, 1.25, 0), Vector3(0.4, 0.5, 0.2), "Reclaimed water. Do not drink", func() -> void: _wait(w), func() -> String: return "Leave it for an hour" if Kit.tool == "hands" and _side(w) != "" else "")
	w._use("link", at + r * 0.35 + Vector3(0, 0.12, 0), Vector3(0.42, 0.3, 0.42), func() -> String: return _link_label(w), Callable(), "", func() -> void: _cut(w), func() -> String: return _cut_hint(w), 2.5)


## The side that is off and let down now, with the other one on; "" when nothing would come of waiting.
static func _side(w: WaterTrade) -> String:
	var i: Dictionary = w.active.info
	for q: Array in [["purple", "blue"], ["blue", "purple"]]:
		if i.gates[q[0]] <= 0.0 and i.step.has("down_" + q[0]) and i.gates[q[1]] >= 1.0 and not i.step.has("hour_" + q[0]):
			return q[0]
	return ""


static func _label(w: WaterTrade, side: String) -> String:
	var name_ := "Sprinkler valve" if side == "purple" else "Drinking fountain"
	if Kit.tool == "meter":
		return "%s: %d psi" % [name_, roundi(psi(w, side))]
	return name_ + (", off and let down" if w.active.info.step.has("down_" + side) else "")


static func _hint(w: WaterTrade, side: String) -> String:
	match Kit.tool:
		"meter": return "Write it down"
		"hands":
			if not w.active.info.step.has("down_" + side):
				return "Let the pressure down" if side == "purple" else "Drain it"
	return ""


static func _tap(w: WaterTrade, side: String) -> void:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	if Kit.tool == "meter":
		var p := psi(w, side)
		w.deed("strip", [side, p])
		if i.gates[side] > 0.0 or not s.has("hour_" + side):
			w.game.hud.toast("%d psi" % roundi(p), "info")
			if i.gates[side] >= 1.0 and side == "blue" and p > 25.0:
				s.on = true
			return
		if p > NONE:
			s.found = true
			GameState.toast.emit("%d psi, with the valve shut. Water is getting across from the other pipe." % roundi(p), "warn")
		else:
			s["clear_" + side] = true
			GameState.toast.emit("Still nothing after an hour. Nothing gets across this way.", "good")
	elif Kit.tool == "hands" and not s.has("down_" + side):
		if i.gates[side] > 0.0:
			GameState.toast.emit("It just keeps running. Shut it off first.", "warn")
			return
		s["down_" + side] = true
		w._noise(i.at, "rattle")
		GameState.toast.emit("It runs, drips and stops.", "good")


static func _wait(w: WaterTrade) -> void:
	var side := _side(w)
	if Kit.tool != "hands" or side == "":
		return
	w.active.info.step["hour_" + side] = true
	w.game.pass_time(60.0)
	GameState.toast.emit("An hour later.", "info")


static func turned(w: WaterTrade, key: String, to: float) -> void:
	var i: Dictionary = w.active.info
	var k := key.substr(1)
	i.gates[k] = to
	if to > 0.0:
		i.step.erase("down_" + k)
		i.step.erase("hour_" + k)
	if to < 1.0:
		# With both off, or this one down, the hour of the other side proves nothing.
		i.step.erase("hour_" + ("blue" if k == "purple" else "purple"))
		i.step.erase("on")
	if to <= 0.0 or to >= 1.0:
		w.game.hud.toast("%s, %d turns." % ["Closed" if to <= 0.0 else "Open", TURNS], "info")


static func _link_label(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if s.has("cut"):
		return "Two capped ends, a purple one and a blue one"
	return "A length of white pipe between the two" if s.has("found") else "Plain gray lid, not marked"


static func _cut_hint(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if s.has("cut") or not s.has("found") or Kit.tool != "hands":
		return ""
	return "Cut the pipe out and cap both ends" if Kit.has("pipe_caps") else "Needs a pair of pipe caps from the truck"


static func _cut(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	if i.step.has("cut") or not i.step.has("found") or Kit.tool != "hands":
		return
	if i.gates.purple > 0.0 or i.gates.blue > 0.0:
		w.blame(8, "You cut into a pipe with the water on")
		return
	if Kit.draw("pipe_caps").is_empty():
		return
	i.step.cut = true
	for k: String in ["clear_purple", "clear_blue", "hour_purple", "hour_blue"]:
		i.step.erase(k)
	w._noise(i.at, "rattle")
	GameState.toast.emit("The two are apart. Now it has to be proved, both ways.", "good")


static func _flush_hint(w: WaterTrade) -> String:
	var s: Dictionary = w.active.info.step
	if Kit.tool != "hands" or not s.has("cut") or s.has("flushed"):
		return ""
	return "Flush it with chlorine" if Kit.has("chlorine") else "Needs chlorine from the truck"


## Reclaimed water has been in the drinking side: it is flushed once the two are apart.
static func _flush(w: WaterTrade) -> void:
	var i: Dictionary = w.active.info
	if _flush_hint(w) == "":
		return
	if i.gates.blue < 1.0:
		GameState.toast.emit("There's nothing to flush it with. Open the drinking water first.", "warn")
		return
	if Kit.draw("chlorine").is_empty():
		return
	i.step.flushed = true
	w._noise(i.at, "rattle")


static func _apart(w: WaterTrade) -> bool:
	var s: Dictionary = w.active.info.step
	return s.has("clear_purple") and s.has("clear_blue")


static func checks(w: WaterTrade) -> Array:
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	var l := [["Reclaimed water off for an hour, and nothing got in", s.has("clear_purple")], ["Drinking water off for an hour, and nothing got in", s.has("clear_blue")]]
	if s.has("found"):
		l.push_front(["The two pipes cut apart", s.has("cut")])
		l.append(["Drinking side flushed", s.has("flushed")])
	return l + [["Both back on", _apart(w) and i.gates.purple >= 1.0 and i.gates.blue >= 1.0], ["Pressure at the fountain", _apart(w) and s.has("on")]]


static func steps(c: WaterCoach) -> void:
	var w := c.t
	var i: Dictionary = w.active.info
	var s: Dictionary = i.step
	var at := func(k: String) -> Vector3: return (w.things[k] as Node3D).global_position
	var side := func(k: String, again: bool) -> void:
		var o := "blue" if k == "purple" else "purple"
		var done: bool = s.has("clear_" + k) or s.has("found") and not s.has("cut")
		var what := "reclaimed" if k == "purple" else "drinking"
		c._add("on_" + o + k, done or i.gates[o] >= 1.0, ["turn"], "Open the %s." % ("drinking water, the blue lid" if k == "purple" else "reclaimed water, the purple lid"), "One is off and one is on. That's how you see if water gets across.", "", at.call("gate_" + o))
		c._add("off_" + k, done or i.gates[k] <= 0.0, ["turn"], "Shut off the %s water%s, at the %s lid." % [what, " again" if again else "", k], "", "", at.call("gate_" + k))
		c._add("down_" + k, done or s.has("down_" + k), ["hands"], "Let the pressure down at the sprinkler valve." if k == "purple" else "Drain the fountain.", "", "", at.call("tap_" + k))
		c._add("hour_" + k, done or s.has("hour_" + k), ["hands"], "Leave it for an hour.", "A small opening takes its time.", "", at.call("sign"))
		c._add("read_" + k, done, ["gauge"], "See if any pressure came back.", "", "", at.call("tap_" + k))
	if s.has("found"):
		for k: String in ["purple", "blue"]:
			c._add("shut_" + k, s.has("cut") or i.gates[k] <= 0.0, ["turn"], "Shut off the %s water, at the %s lid." % ["reclaimed" if k == "purple" else "drinking", k], "Both have to be off before you cut the pipe between them.", "", at.call("gate_" + k))
		c._fetch("pipe_caps", s.has("cut"))
		c._add("cut", s.has("cut"), ["hold"], "Cut out the pipe under the plain gray lid, and cap both ends.", "Somebody ran short of pressure for the plants and helped himself to the drinking water.", "", at.call("link"))
	side.call("purple", s.has("cut"))
	side.call("blue", s.has("cut"))
	c._add("on_blue", i.gates.blue >= 1.0, ["turn"], "Open the drinking water again, at the blue lid.", "", "", at.call("gate_blue"))
	c._add("on_purple", i.gates.purple >= 1.0, ["turn"], "Open the reclaimed water again, at the purple lid.", "", "", at.call("gate_purple"))
	if s.has("found"):
		c._fetch("chlorine", s.has("flushed"))
		c._add("flush", s.has("flushed"), ["hold"], "Flush the fountain with chlorine.", "The other water has been in there.", "", at.call("tap_blue"))
	c._add("on", s.has("on"), ["gauge"], "Read the pressure at the fountain.", "", "", at.call("tap_blue"))
