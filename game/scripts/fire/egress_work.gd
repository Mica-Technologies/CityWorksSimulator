class_name EgressWork
extends RefCounted
## What the technician does with emergency lights and exit signs, and the walk-through for it.

const PARTS := {"elight_battery": "battery", "charger_board": "board", "lamp_head": "lamps", "sign_strip": "strip", "sign_face": "face"}
## The rounds: every unit in the building, by the calendar.
const ROUNDS := {
	"el_month": ["Monthly round", "It's the first week of the month, so you're due. The exit signs and emergency lights, please.", 45, 260.0, ["none", "elight_battery", "el_charger", "el_lamp", "el_aim", "ex_dark", "ex_arrow"]],
	"el_year": ["Yearly test, emergency lights", "The fire inspector wants to see the ninety minute test, signed, with how every unit did.", 150, 540.0, ["none", "el_90", "el_90", "elight_battery", "el_lamp"]],
}


static func mark(t: FireTrade, u: Egress.Unit) -> void:
	if not t.active.is_empty():
		t.active.tried[u] = true


static func offer(t: FireTrade, u: Egress.Unit, e: Egress, us: Usable) -> void:
	us.label = FireKit.title(u.d).capitalize()
	us.act = Callable()
	us.hint = ""
	if Kit.tool == "light" or Kit.tool == "keys":
		us.hint = "The tester is for detectors" if Kit.tool == "keys" else "Point it at the floor under the light"
		return
	if Kit.tool == "meter":
		return
	if u.host:
		us.hint = "A remote head. It runs off the battery of the unit in %s" % FireKit.room(u.host.d.zone_label()) if u.host.usable() else "A remote head"
		return
	var part: String = Kit.carried[Kit.chosen].type if Kit.chosen < Kit.carried.size() and Kit.carried[Kit.chosen].new else ""
	if not PARTS.has(part) or not fits(u, part):
		part = ""
		for k: String in PARTS:
			if fits(u, k) and Kit.carried.any(func(q: Dictionary) -> bool: return q.type == k and q.new):
				part = k
				break
	if part != "":
		us.act = fit.bind(t, u, e, part)
		us.hint = "Put in the new %s" % Kit.low(part)
	elif u.test_t >= 0.0:
		us.hint = "On its battery, %d seconds of %d" % [int(u.test_t), int(Egress.TEST)]
	elif not e.mains(u):
		us.act = look.bind(t, u, e)
		us.hint = "On its battery" if u.lit else "Dark, and so is its charge lamp"
	else:
		us.act = press.bind(t, u, e)
		us.hint = ("It went dark in the test. Press TEST again" if u.died else "Press TEST: thirty seconds on its battery") if u.board else "Its charge lamp is dark. Press TEST"
	if u.sign:
		# What it says can only be seen from below.
		us.hint += "" if not u.faces.has(false) else ". It's not lit" if not u.two_sided() else ". One side isn't lit"
	us.second = open.bind(t, u, e)
	us.second_hint = "Aim the head back at the floor" if u.astray >= 0 else "Open it and check its wires"
	us.hold = 2.0


static func fits(u: Egress.Unit, part: String) -> bool:
	match part:
		"lamp_head": return u.heads > 0
		"sign_strip", "sign_face": return u.sign
	return true


static func press(t: FireTrade, u: Egress.Unit, e: Egress) -> void:
	mark(t, u)
	t.deed("pressed")
	e.press(u.d)


static func look(t: FireTrade, u: Egress.Unit, e: Egress) -> void:
	mark(t, u)
	GameState.toast.emit(("On its battery for %d minutes now." % int(u.ran)) if u.lit else ("Dark. It lasted %s." % ("%d minutes" % int(u.lasted) if u.lasted >= 1.0 else "a few seconds") if u.lasted >= 0.0 else "Dark, with nothing left in its battery."), "info")


static func fit(t: FireTrade, u: Egress.Unit, e: Egress, part: String) -> void:
	if Kit.draw(part).is_empty():
		return
	mark(t, u)
	var need := false
	match part:
		"elight_battery":
			need = u.cap < 90.0
			u.cap = Egress.GOOD
			u.left = Egress.GOOD * 0.85
			u.d.battery_low = false
			u.d.battery_failed_test = false
		"charger_board":
			need = not u.board
			u.board = true
			u.left = maxf(u.left, 3.0)
		"lamp_head":
			need = u.lamps != [true, true]
			u.lamps = [true, true]
		"sign_strip":
			need = u.faces != [true, true]
			u.faces = [true, true]
		"sign_face":
			need = u.arrow != u.arrow_should
			u.arrow = u.arrow_should
	Kit.take_out(part, {"worn": true} if need else {})
	t.deed("changed", need)
	u.died = false
	t.active.get("proved", {}).erase(u)
	GameState.toast.emit("New %s in. %s" % [Kit.low(part), "Press TEST." if part not in ["sign_strip", "sign_face"] else "Step back and look at it."], "good")


static func open(t: FireTrade, u: Egress.Unit, e: Egress) -> void:
	mark(t, u)
	t.deed("behind", u.id)
	if u.astray >= 0:
		u.astray = -1
		GameState.toast.emit("Both heads are aimed at the floor again. Measure the light.", "good")
	elif not u.hot:
		if e.mains(u) or e.breaker:
			GameState.toast.emit("Its black wire goes to the light switch, not to the always-on wire. Turn breaker 6 off before you touch it.", "warn")
			return
		u.hot = true
		GameState.toast.emit("It's on the always-on wire now, ahead of the switch. Turn breaker 6 on, and try it with the lights off.", "good")
	elif not u.board:
		GameState.toast.emit("120 volts goes in and nothing comes out of the charger board. There's a brown mark on it.", "warn")
	else:
		GameState.toast.emit("Wires tight, board clean. The battery's date is %s." % ("six years old" if u.cap < 90.0 else "last year"), "info")


## The light meter: foot-candles where it is pointed.
static func measure(t: FireTrade, e: Egress, p: Premises.Place, at: Vector3, normal: Vector3) -> String:
	var fc := e.level(at, normal)
	var lamps := e.level(at, normal, true)
	# The room's own lights drown what the lamps give: a measurement counts with them off.
	var drowned := e.lights and p.fire.power_on
	if not t.active.is_empty() and t.active.place == p and normal.y > 0.8 and not drowned:
		for u in e.units:
			if u.lit and Vector2(u.pos.x - at.x, u.pos.z - at.z).length() < 5.5:
				t.active.info["lux"] = true
				if lamps >= 0.1:
					t.active.proved["lux%s" % u.get_instance_id()] = true
		if not e.breaker or not p.fire.power_on:
			var ri := p.fire.sim.room_at(at + Vector3.UP)
			if ri >= 0 and e.units.any(func(u: Egress.Unit) -> bool: return u.lit and u.ran >= 89.0):
				t.active.get_or_add("rooms", {})[ri] = fc
	return ("%.2f fc" % fc if fc < 1.0 else "%.1f fc" % fc) + ("\nlights are on" if drowned else "")


## Seen from where a person would look at it: lit or not, and which way it points.
static func watch(t: FireTrade, e: Egress) -> void:
	var pl := t.game.player
	for u in e.units:
		if not u.usable() or t.active.tried.has(u) and t.active.proved.has("seen%s" % u.get_instance_id()):
			continue
		var mid := u.pos + u.normal * (0.22 if u.two_sided() else 0.1)
		var to := mid - pl.cam.global_position
		if to.length() > 9.0 or to.normalized().dot(-pl.cam.global_basis.z) < 0.9 or not u.two_sided() and to.dot(u.normal) > 0.0:
			continue
		if is_instance_valid(u.cover):
			continue
		var q := PhysicsRayQueryParameters3D.create(pl.cam.global_position, mid, 1)
		q.exclude = [u.d.get_rid()] if u.d is CollisionObject3D else []
		if pl.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			if u.faces == [true, true] and u.arrow == u.arrow_should and (e.mains(u) or u.lit):
				t.active.proved["seen%s" % u.get_instance_id()] = true
			if u.sign and t.active.kind == "el_month" or u.ran >= 89.0 or u.lasted >= 0.0 and not u.lit:
				t.active.tried[u] = true
				t.active.get_or_add("late", {})[u] = u.ran >= 89.0 or u.lasted >= 0.0


static func seen(t: FireTrade, u: Egress.Unit) -> bool:
	return t.active.proved.has("seen%s" % u.get_instance_id())


static func finished(t: FireTrade, u: Egress.Unit, good: bool) -> void:
	mark(t, u)
	t.active.get_or_add("tested", {})[u] = good
	if good:
		t.active.proved[u] = true


static func _row(text: String, list: Array, by: Callable) -> Array:
	var n := list.filter(by).size()
	return ["%s, %d of %d" % [text, n, list.size()], n >= list.size(), true]


## The rows of the job card: what proves the repair, or how far a round has come.
static func rows(t: FireTrade, e: Egress) -> Array:
	var j := t.active
	var own := t.share(e.own(), 10)
	var signs := t.share(e.signs(), 6)
	match j.kind:
		"el_month": return [
			_row("Thirty second tests", own, func(u: Egress.Unit) -> bool: return j.get("tested", {}).has(u)),
			_row("Exit signs checked", signs, func(u: Egress.Unit) -> bool: return j.tried.has(u))]
		"el_year": return [
			["Ninety minutes on the batteries", j.info.get("ninety", false), true],
			_row("Units checked afterward", own, func(u: Egress.Unit) -> bool: return j.get("late", {}).has(u)),
			["Light on the floor measured, %d of 3 rooms" % mini(3, j.get("rooms", {}).size()), j.get("rooms", {}).size() >= 3, true]]
	var u: Egress.Unit = j.fault.get("unit")
	match j.kind:
		"elight_battery", "el_charger", "el_lamp", "el_90", "ex_missing": return [["Thirty second test passed", j.proved.has(u)]]
		"el_aim": return [["Its light measured on the floor", j.proved.has("lux%s" % u.get_instance_id())]]
		"el_switched": return [["Stays on charge with the lights off", j.info.get("stays", false)]]
		"el_breaker": return [_row("Exit signs seen lit", signs, func(q: Egress.Unit) -> bool: return seen(t, q)).slice(0, 2)]
		"ex_dark", "ex_arrow", "ex_blocked": return [["Checked from the floor", seen(t, u)]]
	return []


static func step(t: FireTrade, e: Egress) -> void:
	watch(t, e)
	var j := t.active
	if j.fault.get("unit") and not e.lights and e.mains(j.fault.unit) and t.place().gap(t.game.player.global_position) < 5.0:
		j.info.stays = true
	if e.own().any(func(u: Egress.Unit) -> bool: return u.ran >= 89.0):
		j.info.ninety = true


# ---------------------------------------------------------------- the walk-through

const TELLS := {
	"el_charger": "Volts came in, but none got to the battery. A new battery would have been dead again in a week.",
	"el_lamp": "One head lit and the other didn't, in the same test. So the battery and the charger had to be good.",
	"el_aim": "Both lamps were lit but the floor was dark. The light meter and one look at the head gave it away.",
	"el_switched": "0 volts at the unit with the room's lights off, 120 with them on. So it ran down every night.",
	"el_90": "It passed thirty seconds but died long before ninety minutes. Only the long test shows that.",
	"el_breaker": "Every sign and every charge lamp went dark at once. That's never the units.",
	"ex_dark": "Power, charge lamp and battery were good, but one side was dark. That leaves the strip of lights.",
	"ex_arrow": "The arrow sent people away from the door.",
	"ex_missing": "Just two screws and a pair of capped wires over a door.",
	"ex_blocked": "Nothing was wrong with the sign. Nobody could see it.",
}


static func near(c: FireCoach, list: Array) -> Array:
	var me := c.game.player.global_position
	list.sort_custom(func(a: Egress.Unit, b: Egress.Unit) -> bool: return a.pos.distance_squared_to(me) < b.pos.distance_squared_to(me))
	return list


static func spot(u: Egress.Unit) -> String:
	return FireKit.spot(u.d) if u.usable() else "exit sign"


static func _test(c: FireCoach, u: Egress.Unit, why: String, know := "") -> void:
	c._add("try", c._proved(u) or u.test_t >= 0.0, ["use", "dev"], "Press TEST on the %s." % spot(u), why, know, u.d)
	if not c._proved(u):
		c._add("try_wait", false, ["wait"], "Watch it for thirty seconds.", "It has to stay as bright as it started.")


static func _look(c: FireCoach, u: Egress.Unit, why: String) -> void:
	c._add("look_%s" % u.get_instance_id(), seen(c.game.alarm, u), ["look", "dev"], "Step back and look at the %s." % spot(u), why, "", u.d)


static func coach(c: FireCoach, e: Egress, f: Dictionary) -> void:
	var t := c.game.alarm
	var j := t.active
	if f.is_empty() or not is_same(j, c._job):
		return
	var u: Egress.Unit = f.get("unit")
	var fixed := e.fixed(f)
	match j.kind:
		"elight_battery":
			if not fixed:
				c._add("press", u.died or u.test_t >= 0.0, ["use", "dev"], "Press TEST on the %s." % spot(u), "With the power on, you can't tell if a battery is worn out. TEST takes the power away.", "", u.d)
				if not u.died:
					c._add("press_wait", false, ["wait"], "Watch the lamps.")
				c._van("elight_battery")
			c._add("fit", fixed, ["use", "dev"], "Put in the new battery.", "", "It went dark in seconds: the battery", u.d)
			_test(c, u, "In a real power outage it has to last an hour and a half.")
		"el_charger":
			c._add("volts", c._seen.has("volts") or fixed, ["meter", "dev"], "Meter the %s with the dark charge lamp." % FireKit.title(u.d), "120 volts in and a dead battery means the charger. 0 volts in means a breaker or a wire.", "120 V in, but the battery is dead", u.d)
			if not fixed:
				c._van("charger_board", "A new battery on its own would be dead again in a week.")
			c._add("fit", fixed, ["use", "dev"], "Put in the new charger board.", "", "Charge lamp green", u.d)
			_test(c, u, "")
		"el_lamp":
			if not fixed:
				c._add("press", j.get("tested", {}).has(u) or u.test_t >= 0.0, ["use", "dev"], "Press TEST on the %s." % spot(u), "Look at both heads.", "", u.d)
				c._van("lamp_head", "One is bright and the other stays dark.")
			c._add("fit", fixed, ["use", "dev"], "Put in the new head.", "", "One of its lamps was dead", u.d)
			_test(c, u, "")
		"el_aim":
			c._add("turn", fixed, ["hold", "dev"], "Turn the head of the %s back to the floor." % spot(u), "Somebody's ladder or a ceiling tile knocked it. Now it lights the ceiling, and nobody walks up there.", "Both heads aimed at the floor", u.d)
			c._add("dark", not e.lights or c._proved("lux%s" % u.get_instance_id()), ["use", "lights"], "Turn the lights of the building off.", "They'd drown out what you're trying to measure. The switch is by the gray electrical panel.")
			c._add("press", c._proved("lux%s" % u.get_instance_id()) or u.lit, ["use", "dev"], "Press TEST.", "It lights for thirty seconds. Measure while it's on.", "", u.d)
			c._add("lux", c._proved("lux%s" % u.get_instance_id()), ["light", "spot"], "Hold the light meter to the floor in front of it.", "Along the exit path it should average 1 foot-candle, and never be under a tenth.", "Enough light on the floor", c.floor_by(u))
		"el_switched":
			if not fixed:
				c._add("dark", not e.lights or c._seen.has("ac0"), ["use", "lights"], "Turn off the lights of the building.", "They say it comes on every evening. So do what they do every evening.", "")
				c._add("volts", c._seen.has("volts"), ["meter", "dev"], "Meter the %s." % spot(u), "An emergency light needs power day and night, no matter what the switch does.", "0 V with the lights off: it's wired to the switch", u.d)
				c._add("off", not e.breaker, ["use", "breaker6"], "Turn breaker 6 off.", "You're about to put your fingers in there.", "Breaker 6 off")
			c._add("wire", fixed, ["hold", "dev"], "Open the unit and move its wire to the always-on one.", "", "On the wire ahead of the switch", u.d)
			c._add("on", e.breaker, ["use", "breaker6"], "Turn breaker 6 back on.")
			c._add("dark2", j.info.get("stays", false) or not e.lights, ["use", "lights"], "Turn the lights off once more.", "Its charge lamp has to stay green.", "It stays on charge")
			c._add("light", e.lights, ["use", "lights"], "Now turn the lights back on.")
		"el_90":
			if not fixed:
				c._van("elight_battery", "The inspector's list names it: the %s went dark after three quarters of an hour." % spot(u))
			c._add("fit", fixed, ["use", "dev"], "Put the new battery in the %s." % spot(u), "Thirty seconds doesn't prove it can do ninety minutes. It looks fine, but it's worn out.", "A new battery", u.d)
			_test(c, u, "")
		"el_breaker":
			c._add("on", e.breaker, ["use", "breaker6"], "Turn breaker 6, EXIT AND EMERGENCY LIGHTS, back on.", "Every unit in the building is dark at once. They share one breaker, in the gray electrical panel.", "Breaker 6 on")
			for q: Egress.Unit in near(c, t.share(e.signs(), 6)):
				if not seen(t, q):
					_look(c, q, "Every sign, not just the first.")
					break
		"ex_dark":
			if not fixed:
				c._van("sign_strip", "It has power and its battery is good. The strip of lights behind the letters has failed.")
			c._add("fit", fixed, ["use", "dev"], "Put the new strip in the %s." % spot(u), "", "A new strip", u.d)
			_look(c, u, "The letters have to be readable from 100 feet away.")
		"ex_arrow":
			if not fixed:
				c._van("sign_face", "In smoke, the sign is all people can see. They'll follow the arrow.")
			c._add("fit", fixed, ["use", "dev"], "Replace the face of the %s." % spot(u), "Its arrow points away from the nearest door out.", "The arrow points to the way out", u.d)
			_look(c, u, "Read it like a stranger would.")
		"ex_missing":
			if not fixed:
				c._van("exit_sign")
			c._add("fit", fixed, ["use", "base"], "Hang the new sign over the door.", "Two screws and two capped wires show where it was.", "The sign is back")
			if u.usable():
				_test(c, u, "New out of the box doesn't mean tested.")
		"ex_blocked":
			c._add("take", fixed, ["use", "cover"], "Take down what's hanging in front of the exit sign.", "Nothing can block an exit sign, or outshine it from beside it.", "The sign can be seen", u.pos)
			_look(c, u, "Look from where people sit.")
		"el_month": _month(c, e, f)
		"el_year": _year(c, e, f)
	c._add("back6", e.breaker, ["use", "breaker6"], "Turn breaker 6 back on.")
	c._add("lights", e.lights, ["use", "lights"], "Turn the lights back on.")
	c._finish(false)


static func _month(c: FireCoach, e: Egress, f: Dictionary) -> void:
	var j := c.game.alarm.active
	_flaw(c, e, f)
	var left := near(c, c.game.alarm.share(e.own(), 10).filter(func(u: Egress.Unit) -> bool: return not j.get("tested", {}).has(u) and u.test_t < 0.0))
	if not left.is_empty():
		c._add("m_%d" % left.size(), false, ["use", "dev"], "Press TEST on the %s." % spot(left[0]), "%d left. It runs for thirty seconds on its own, so move on to the next one and keep an eye on it." % left.size(), "", left[0].d)
		return
	if e.own().any(func(u: Egress.Unit) -> bool: return u.test_t >= 0.0):
		c._add("m_wait", false, ["wait"], "Wait for the last ones.")
		return
	var look := near(c, c.game.alarm.share(e.signs(), 6).filter(func(u: Egress.Unit) -> bool: return not j.tried.has(u)))
	if not look.is_empty():
		_look(c, look[0], "It should be lit, undamaged, and pointing the right way.")


static func _year(c: FireCoach, e: Egress, f: Dictionary) -> void:
	var j := c.game.alarm.active
	if not j.info.get("ninety", false):
		c._add("off", not e.breaker, ["use", "breaker6"], "Turn breaker 6 off.", "Every unit switches to its battery, just like in a power outage. Do it when the building can spare them.", "All on their batteries")
		c._add("wait90", false, ["hold", "breaker6"], "Wait ninety minutes.", "That's how long the code says people have to be able to see their way out.", "Ninety minutes are over")
		return
	if not e.breaker:
		var left := near(c, c.game.alarm.share(e.own(), 10).filter(func(u: Egress.Unit) -> bool: return not j.get("late", {}).has(u)))
		if not left.is_empty():
			c._add("y_%d" % left.size(), false, ["look", "dev"], "Look at the %s." % spot(left[0]), "%d left. Is it still lit after ninety minutes?" % left.size(), "", left[0].d)
			return
		var rooms: Dictionary = j.get("rooms", {})
		if rooms.size() < 3:
			c._add("dark", not e.lights, ["use", "lights"], "Turn the lights of the building off.", "With them on, you'd be measuring them and not the lamps.")
			var sim := c.game.alarm.place().fire.sim
			var go := near(c, e.units.filter(func(u: Egress.Unit) -> bool: return u.lit and u.heads > 0 and sim.room_at(c.floor_by(u) + Vector3.UP) >= 0 and not rooms.has(sim.room_at(c.floor_by(u) + Vector3.UP))))
			if not go.is_empty():
				c._add("l_%d" % rooms.size(), false, ["light", "spot"], "Measure the light on the floor by the %s." % spot(go[0]), "At the end of ninety minutes it can fade to 0.6 foot-candles on average, but no lower.", "", c.floor_by(go[0]))
				return
	c._add("on", e.breaker, ["use", "breaker6"], "Turn breaker 6 back on.", "They need a day to charge. Let the customer know.", "Back on charge")
	_flaw(c, e, f)


## What the round has shown, put right.
static func _flaw(c: FireCoach, e: Egress, f: Dictionary) -> void:
	if f.type == "none" or e.fixed(f):
		return
	var j := c.game.alarm.active
	var u: Egress.Unit = f.unit
	if j.kind == "el_month" and not (j.get("tested", {}).has(u) or f.type in ["ex_dark", "ex_arrow"] and j.tried.has(u)):
		return
	var need: String = {"elight_battery": "elight_battery", "el_90": "elight_battery", "el_charger": "charger_board", "el_lamp": "lamp_head", "ex_dark": "sign_strip", "ex_arrow": "sign_face"}.get(f.type, "")
	if need != "":
		c._van(need, "The %s: %s." % [spot(u), str(c.game.alarm.cause(f.type)).to_lower()])
		c._add("mend", false, ["use", "dev"], "Put it in the %s." % spot(u), "", "", u.d)
	else:
		c._add("mend", false, ["hold", "dev"], "Turn the head of the %s back to the floor." % spot(u), "It's lighting the ceiling, and nobody walks up there.", "", u.d)
