class_name StreetLed
## A whole street from sodium to LED: four to eight lights in a row, one after the other, with the truck and its cones moved
## along. The first goes in full steps, the rest shorter. It can be left half done: what hangs stays, and the next work order
## for it goes on where this one stopped. `row` has the numbers of the lights in the grid, in the order of the street.

const KINDS := {
	"light_street": ["Change a street to LED", ["Work order: this street still has its old sodium lights. Change them to LED, one after the other."], 90, 900, 1, "Planned work"],
}
const PARTS := {"head_street": ["LED light for the street", 0, 8]}
const TELLS := {"light_street": "a work order for a street of old sodium lights."}
const GUIDE := ["A street from amber to white", "Some work orders are for a whole street. Do the first light, then drive on to the next and work along the row. Your cones move with you: once they've been out, they go out again wherever you stop at the next light.\n\nIf you run out of time, finish the light you're on and call operations. You're paid for each light that's done, and the rest of the street comes back later as another work order.\n\nWhen the row is done, operations can switch it on for a moment, day or night. The old lamps have mercury in them, so they go in the recycling box and never in the trash."]
const LEAST := 4
const MOST := 8
const GAP := 95.0                    # meters from one to the next, at most
const EACH := 130.0                  # pay for a light, and
const START := 160.0                 # for coming out at all


# ---------------------------------------------------------------- finding a street

static func _old(p: PowerJobs, i: int) -> bool:
	return p.g.amber(i) and p.g.mount(i) < 2 and p.g.head(i) != 6


static func street_of(g: PowerGrid, i: int) -> String:
	var e := int(g.lights[i * PowerGrid.LIGHT + 8])
	return g.street(e) if e >= 0 else ""


## The old lights of a street round one of them, each no farther than GAP from another, in the order they stand.
static func row_of(p: PowerJobs, i: int) -> Array:
	var name_ := street_of(p.g, i)
	var out := [i]
	var k := 0
	while k < out.size() and out.size() < MOST * 3:
		var at := p.g.light_foot(out[k])
		for q: int in p.g.lights_near(at, GAP):
			if q not in out and _old(p, q) and p.g.fault[q] == PowerGrid.OK and not p.t.moved.has(q) and street_of(p.g, q) == name_ and p.can_light(q):
				out.append(q)
		k += 1
	# Along the line between the two that are farthest from each other, from the end nearer to the player.
	var from := p.g.light_foot(i)
	for turn in 2:
		var far := from
		for q: int in out:
			if p.g.light_foot(q).distance_to(from) > far.distance_to(from):
				far = p.g.light_foot(q)
		from = far
	var to := from
	for q: int in out:
		if p.g.light_foot(q).distance_to(from) > to.distance_to(from):
			to = p.g.light_foot(q)
	var here: Vector3 = p.t.game.player.global_position
	if to.distance_to(here) < from.distance_to(here):
		var was := from
		from = to
		to = was
	var on := (to - from).normalized()
	out.sort_custom(func(a: int, b: int) -> bool: return (p.g.light_foot(a) - from).dot(on) < (p.g.light_foot(b) - from).dot(on))
	return out.slice(0, MOST)


static func place(p: PowerJobs, j: Dictionary) -> void:
	var i := _begun(p)
	if i < 0:
		i = p._light(func(q: int) -> bool: return _old(p, q) and row_of(p, q).size() >= LEAST)
	if i < 0:
		return
	j.row = row_of(p, i)
	j.at = p.g.light_foot(j.row[0])
	j.spot = "%s, %d lights" % [street_of(p.g, i), j.row.size()]
	j.pay = START + EACH * j.row.size()
	j.limit = 20 + 11 * j.row.size()


## An old light with another one near it, in a street where some have been changed already: that street comes first.
static func _begun(p: PowerJobs) -> int:
	var streets := {}
	for i: int in p.t.swapped:
		if i < p.g.n_lights:
			streets[street_of(p.g, i)] = true
	streets.erase("")
	if streets.is_empty():
		return -1
	var best := -1
	var least := 1e12
	for i in p.g.n_lights:
		var far := p.g.light_at(i).distance_to(p.t.game.player.global_position)
		if far < least and streets.has(street_of(p.g, i)) and _old(p, i) and p.g.fault[i] == PowerGrid.OK and not p.t.moved.has(i) and p.can_light(i) and row_of(p, i).size() > 1:
			least = far
			best = i
	return best


## Whether a job that came over the wire has lights to work on.
static func sound(g: PowerGrid, j: Dictionary) -> bool:
	return j.get("row") is Array and j.row.size() in range(2, MOST + 1) and j.row.all(func(i: Variant) -> bool: return i is int and i >= 0 and i < g.n_lights)


# ---------------------------------------------------------------- the work

static func done(t: PowerTrade) -> int:
	return range(t.active.row.size()).filter(func(k: int) -> bool: return t.did_act("fix%d" % k)).size()


## Nothing hangs half off its arm.
static func _tidy(t: PowerTrade) -> bool:
	return range(t.active.row.size()).all(func(k: int) -> bool: return t.did_act("fix%d" % k) or not t.did_act("cell_off%d" % k))


static func _stopped(t: PowerTrade) -> bool:
	return t.active.info.get("stop", false)


static func _over(t: PowerTrade) -> bool:
	return _stopped(t) or done(t) == t.active.row.size()


static func begin(p: PowerJobs, j: Dictionary) -> void:
	var a := PowerJobs._a
	var t := p.t
	var g := p.g
	var n: int = j.row.size()
	Kit.stock.head_street = maxi(int(Kit.stock.get("head_street", 0)), n)
	j.acts = [PowerJobs.GEAR]
	for k in n:
		var i: int = j.row[k]
		var at := g.light_at(i)
		for q: String in ["cell", "wires", "head", "arm"]:
			j.where[q + str(k)] = at
		g.set_fault(i, PowerGrid.OK)
		t.undo(func() -> void: g.set_fault(i, PowerGrid.OK))
		var by := {"place": "%s, %s" % [g.light_name(i).to_lower(), street_of(g, i)]}
		var first := k == 0
		if not first:
			by.maybe = func() -> bool: return _stopped(t) and not t.did_act("cell_off%d" % k)
		else:
			j.acts.append(a.call("see", "head0", "look", "Look at the light", "Look at the first light from the ground.", {"why": "%s, %d watts. The new one gives the same light on the street for %d." % [PowerGrid.HEADS[g.head(i)][0], PowerGrid.HEADS[g.head(i)][2], PowerGrid.HEADS[_new(g, i)][2]], "bring": "head_street"}.merged(by)))
		j.acts.append(a.call("cell_off%d" % k, "cell%d" % k, "hands", "Twist the photocell off", "Twist the photocell off the top.", {"needs": ["see"] if first else ["ppe"], "bring": "head_street", "why": "It's also the switch. With it off, nothing inside the light is live.", "fx": func() -> void: g.set_fault(i, PowerGrid.DEAD)}.merged(by)))
		if first:
			j.acts.append(a.call("dead", "wires0", "meter", "Test that it's dead", "Test the wires before you touch them.", {"needs": ["cell_off0"], "read": "0 V at the load. 121 V still on the line side", "skip": [6, "Didn't test the wires before touching them"], "why": "The line side of the photocell's socket is live, and stays live until the last connector is off."}.merged(by)))
		j.acts.append(a.call("off%d" % k, "head%d" % k, "hold", "Unwire it and take it down", "Unwire the old light and take it down.", {"needs": ["cell_off%d" % k], "safe": ["dead"] if first else ["ppe"], "harm": [10, "Pulled wires apart untested"], "fx": func() -> void: g.set_fault(i, PowerGrid.GONE)}.merged(by)))
		j.acts.append(a.call("fix%d" % k, "arm%d" % k, "hold", "Hang the new light", "Hang the new light, wire it, level it and put its photocell on.", {"needs": ["off%d" % k], "part": "head_street", "check": "%s is LED" % g.light_name(i), "why": "Black to black, white to white, green to the ground screw. Then two bolts, and get the bubble in the middle." if first else "The same as the last one.", "fx": func() -> void:
			g.set_head(i, _new(g, i))
			g.set_fault(i, PowerGrid.OK)
			t.swapped[i] = g.head(i)
			t.active.at = g.light_foot(i)
			t.active.pay = START + EACH * done(t)
			t.piece("cell%d" % k, PowerModels.eye, PowerJobs._by(p._at_light(i), p._eye_at(i)))
			GameState.toast.emit("%s is done and on the sheet: %d of %d on %s." % [g.light_name(i), done(t), n, street_of(g, i)], "good")}.merged(by)))
	j.acts.append(p._call("stop", "Call operations: that's all for today", "Tell operations you're stopping here.", "Operations: that's fine. The rest of the street goes back on the list.", {"needs": ["fix0"], "maybe": true, "only": func() -> bool: return not _over(t) and _tidy(t), "fx": func() -> void: t.active.info.stop = true}))
	j.acts.append(p._call("prove", "Call operations: switch the row on", "Ask operations to switch the row on, and look down the street.", "Operations: here they come.", {"needs": ["fix0"], "only": func() -> bool: return _over(t), "check": "The new lights came on together", "why": "They come on by themselves at dusk. This way you know it now.", "fx": func() -> void:
		for i: int in j.row:
			if t.swapped.has(i):
				g.set_fault(i, PowerGrid.DAY)
		t.later(10.0, func() -> void:
			for i: int in j.row:
				g.set_fault(i, PowerGrid.OK))}))
	j.acts.append(a.call("box", "locker", "hands", "Put the old lamps in the recycling box", "Put the old lamps in the recycling box at the truck.", {"needs": ["prove"], "skip": [5, "Left old lamps loose in the truck"], "check": "Old lamps boxed for recycling", "why": "There's mercury in every one of them. They go back to the shop in one piece."}))


## The kind of head a street gets: the same one all along it.
static func _new(g: PowerGrid, i: int) -> int:
	return 2 + street_of(g, i).length() % 2


static func build(p: PowerJobs, j: Dictionary) -> void:
	for k in j.row.size():
		var i: int = j.row[k]
		var f := p._at_light(i)
		p.t.thing("cell%d" % k, "Photocell", PowerJobs._by(f, p._eye_at(i) + Vector3(0, 0.05, 0)), Vector3(0.13, 0.13, 0.13), true, {"over": true})
		p.t.thing("head%d" % k, "%s, %s" % [p.g.light_name(i), PowerGrid.HEADS[p.g.head(i)][0]], PowerJobs._by(f, Vector3(0, 0.06, -0.42)), Vector3(0.32, 0.13, 0.5), true)
		p.t.thing("arm%d" % k, "End of the arm", PowerJobs._by(f, Vector3(0, 0.1, -0.05)), Vector3(0.2, 0.2, 0.3), true)
	p.t.thing("wires0", "Terminals", PowerJobs._by(p._at_light(j.row[0]), Vector3(-0.25, 0.03, -0.42)), Vector3(0.15, 0.16, 0.24), true)


## The cones go along: once they were out, they are set out again where the truck stops at the next light.
static func along(t: PowerTrade) -> void:
	var truck := t.game.truck
	if truck.cones:
		t.active.info.coned = true
		return
	if not t.active.info.get("coned", false) or truck.driver != null or t.game._moving or truck.raised or _over(t) or truck.kind == "crew":
		return
	var a := t.next()
	if a.is_empty() or not t.things.has(a.on) or not t.things[a.on].info.high or not truck.can_reach(t.things[a.on].global_position):
		return
	truck.set_cones(true)


static func line(t: PowerTrade) -> String:
	return "%d of %d lights changed" % [done(t), t.active.row.size()]
