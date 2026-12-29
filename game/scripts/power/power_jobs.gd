class_name PowerJobs
extends RefCounted
## The jobs of the power company: where each can be, what is broken there, and the acts that mend it. What an
## act is, PowerTrade says.

const LIVE := [PowerTrade.SHOCK, "Touched a line that wasn't proven dead"]
const BARE := [20, "Worked on the high side without gloves and sleeves"]
const GEAR := {"id": "ppe", "on": "locker", "tool": "hands", "hint": "Put on the gear", "do": "Put on the hard hat, glasses, rubber gloves and sleeves, and arc suit from the gear locker.",
	"why": "It's the tall locker at the back corner of the truck. The gloves and sleeves are tested for 17,000 volts. Your arms aren't.", "skip": [12, "Worked without the protective gear"]}

var about := Vector3.INF             # find the next place near here, not near the player: for dispatch
var t: PowerTrade
var loops := PowerLoops.new()
var g: PowerGrid:
	get: return t.grid()


# ================================================================ finding a place

## Tries things at random and keeps the nearest of the first few that will do.
func _pick(n: int, ok: Callable, at: Callable) -> int:
	var best := -1
	var least := 1e12
	var found := 0
	var here := t.game.player.global_position if about == Vector3.INF else about
	var off := 500.0 if about == Vector3.INF else 0.0
	for i in 6000:
		var q := t._rng.randi() % n
		if not ok.call(q):
			continue
		var p: Vector3 = at.call(q)
		var d := absf(Vector2(p.x - here.x, p.z - here.z).length() - off)
		if absf(p.x) > g.half - 260.0 or absf(p.z) > g.half - 260.0:
			continue
		if d < least:
			least = d
			best = q
		found += 1
		if found > 9:
			break
	return best


func _light(ok: Callable) -> int:
	return _pick(g.n_lights, func(i: int) -> bool: return g.fault[i] == PowerGrid.OK and g.head(i) < 6 and not g.is_out(g.light_tx(i)) and not t.moved.has(i) and ok.call(i) and can_light(i), g.light_at)


## A light that a bucket truck can work on.
func can_light(i: int) -> bool:
	var e := int(g.lights[i * PowerGrid.LIGHT + 8])
	return _calm(e) and _curb(g.light_at(i), e)


## A street to stop in: not a highway.
func _calm(e: int) -> bool:
	return e >= 0 and g.street(e) != "" and t.game.main.world.net.edges[e].get("cls", "") not in ["freeway", "ramp", "highway"]


func _pole(ok: Callable) -> int:
	return _pick(g.n_poles, func(i: int) -> bool: return _calm(int(g.poles[i * PowerGrid.POLE + 5])) and ok.call(i) and _pole_curb(i), g.pole_at)


## The truck can stand near enough for its bucket: beside the outer lane, and not in an intersection.
func _curb(p: Vector3, e: int) -> bool:
	var tr: Traffic = t.game.main.traffic
	for side in 2:
		for id: int in tr._of_edge.get(e * 2 + side, []):
			if tr.net.lanes[id].turn:
				continue
			var l := tr.lane(id)
			if l.right >= 0 or l.length < 40.0:
				continue
			var s := 14.0
			while s < l.length - 14.0:
				var q: Vector3 = Traffic.along(l.pts, l.cum, s)[0]
				if Vector2(q.x - p.x, q.z - p.z).length() < 9.5:
					return true
				s += 3.0
	return false


func _pole_curb(i: int) -> bool:
	return _curb(g.pole_at(i), int(g.poles[i * PowerGrid.POLE + 5]))


func _roles(i: int) -> int:
	return g.role(i) & ~PowerGrid.R_HIGH


func place(j: Dictionary) -> void:
	if PowerLoops.KINDS.has(j.kind):
		loops.place(j)
		return
	if HighLine.KINDS.has(j.kind):
		HighLine.place(self, j)
		return
	if StreetLed.KINDS.has(j.kind):
		StreetLed.place(self, j)
		return
	var i := -1
	match j.kind:
		"light_lamp", "light_day", "light_cycle", "light_ballast": i = _light(func(q: int) -> bool: return g.amber(q) and g.mount(q) < 2)
		"light_led": i = _light(func(q: int) -> bool: return g.amber(q))
		"light_driver", "light_violet": i = _light(func(q: int) -> bool: return not g.amber(q) and g.mount(q) < 2)
		"light_fuse": i = _light(func(q: int) -> bool: return g.mount(q) == 1)
		"light_down": i = _light(func(q: int) -> bool: return g.mount(q) == 1)
		"light_move": i = _light(func(q: int) -> bool: return g.mount(q) == 0 and _pole_of(q) >= 0 and _beside(_pole_of(q)) >= 0 and _pole_curb(_beside(_pole_of(q))))
		"light_block": i = _light(func(q: int) -> bool: return g.mount(q) == 1 and _row(q).size() >= 4)
	if j.kind.begins_with("light"):
		if i < 0:
			return
		j.light = i
		j.at = g.light_foot(i)
		j.spot = "%s, %s" % [g.light_name(i), g.street(int(g.lights[i * PowerGrid.LIGHT + 8]))]
		return
	match j.kind:
		"squirrel", "tx_dead", "tx_over":
			i = _pole(func(q: int) -> bool: return _roles(q) == PowerGrid.R_TX and g.customers(g.tx_of_pole(q)) in range(4, 16) and g.tx_kva(g.tx_of_pole(q)) <= 60.0)
		"neutral": i = _pick(g.drops.size() / 4, func(d: int) -> bool: return _calm(int(g.poles[int(g.drops[d * 4]) * PowerGrid.POLE + 5])) and g.pole_at(int(g.drops[d * 4])).distance_to(Vector3(g.drops[d * 4 + 1], g.pole_at(int(g.drops[d * 4])).y, g.drops[d * 4 + 3])) < 26.0 and _pole_curb(int(g.drops[d * 4])), func(d: int) -> Vector3: return g.pole_at(int(g.drops[d * 4])))
		"tree", "wire_down", "balloon", "pole_fire": i = _tap_pole(j.kind == "pole_fire")
		"recloser", "pole_hit": i = _recloser_pole(j.kind == "pole_hit")
		"cable": i = _pads()
		"vault": i = _pick(g.n_tx, func(q: int) -> bool: return g.tx_kind(q) == 2, g.tx_at)
		"station_fan": i = t._rng.randi() % g.subs.size()
		"tie": i = _tie()
	if i < 0:
		return
	match j.kind:
		"neutral":
			j.drop = i
			j.pole = int(g.drops[i * 4])
			j.at = g.pole_at(j.pole)
			j.spot = "%d %s" % [11 + i % 140 * 2, g.street(int(g.poles[j.pole * PowerGrid.POLE + 5]))]
		"cable", "vault":
			j.tx = i
			j.at = g.tx_at(i)
			j.spot = ("Vault %d, %s" if j.kind == "vault" else "Cabinet %d, %s") % [400 + i % 500, _street_of_tx(i)]
		"station_fan":
			j.sub = i
			var s: Dictionary = g.subs[i]
			j.at = _yard(i) * Vector3(0, 0, -30)
			j.spot = s.name
		"tie":
			j.tie = i
			j.pole = int(g.ties[i].pole)
			j.at = g.pole_at(j.pole)
			j.spot = "%s, %s" % [g.pole_name(j.pole), g.street(int(g.poles[j.pole * PowerGrid.POLE + 5]))]
		_:
			j.pole = i
			j.at = g.pole_at(i)
			j.spot = "%s, %s" % [g.pole_name(i), g.street(int(g.poles[i * PowerGrid.POLE + 5]))]


func _street_of_tx(i: int) -> String:
	var e := int(g.tx[i * PowerGrid.TX + 9])
	return g.street(e) if e >= 0 else "off the street"


func _pole_of(i: int) -> int:
	var f := g.light_foot(i)
	for q: int in g._poles_in.get(g.key(f), PackedInt32Array()):
		if g.pole_at(q).distance_to(f) < 0.7:
			return q
	return -1


## The next pole along that has no light, whichever way.
func _beside(p: int) -> int:
	var n := int(g.poles[p * PowerGrid.POLE + 9])
	if n >= 0 and g.role(n) in [0, PowerGrid.R_TX] and g.pole_at(n).distance_to(g.pole_at(p)) < 70.0 and g.pole_front(n).dot(g.pole_front(p)) > 0.8 and not t.moved.values().has(n):
		return n
	return -1


## The steel poles of a street close to one light.
func _row(i: int) -> Array:
	var e := g.lights[i * PowerGrid.LIGHT + 8]
	var out := []
	for k: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		for q: int in g._lights_in.get(g.key(g.light_at(i)) + k, PackedInt32Array()):
			if g.lights[q * PowerGrid.LIGHT + 8] == e and g.mount(q) == 1:
				out.append(q)
	return out


## Where a street leaves the main line through a fuse, with at least two spans of its own after it.
func _tap_pole(whole := false) -> int:
	var fine := []
	for s: int in g.secs.size():
		var q: Dictionary = g.secs[s]
		if q.kind == "tap" and int(q.pole) >= 0 and int(q.n) in range(12, 90) and g.role(int(q.pole)) & PowerGrid.R_FUSE and _calm(int(g.poles[int(q.pole) * PowerGrid.POLE + 5])):
			fine.append(s)
	return _near(fine, func(s: int) -> bool: return _pole_curb(int(g.secs[s].pole)) and not _span_of(s).is_empty() and not (whole and _tall(int(g.secs[s].pole))))


## The first pole of one of these parts of the line, where `good` says so. That takes longer to find out than all
## the rest, so it is asked of no more of them than it has to be: the nearest of eight, or the nearest to `about`.
func _near(list: Array, good: Callable) -> int:
	if about != Vector3.INF:
		list.sort_custom(func(a: int, b: int) -> bool: return g.pole_at(int(g.secs[a].pole)).distance_squared_to(about) < g.pole_at(int(g.secs[b].pole)).distance_squared_to(about))
		for s: int in list:
			if good.call(s):
				return int(g.secs[s].pole)
		return -1
	var here := t.game.player.global_position
	var best := -1
	var found := 0
	while found < 8 and not list.is_empty():
		var s: int = list.pop_at(t._rng.randi() % list.size())
		if good.call(s):
			found += 1
			var pole := int(g.secs[s].pole)
			if best < 0 or g.pole_at(pole).distance_squared_to(here) < g.pole_at(best).distance_squared_to(here):
				best = pole
	return best


## The part of a feeder that begins at a pole.
func sec_at(pole: int) -> int:
	for s: int in g.secs.size():
		if int(g.secs[s].pole) == pole:
			return s
	return g.pole_sec(pole)


## A span of a part of the line to break: [pole, next pole], away from its first pole. The first one holds its wires in the
## plain way, on an arm or on its top, which is what the work on them is made for.
func _span_of(s: int) -> Array:
	var from := g.pole_at(int(g.secs[s].pole))
	var list := []
	for x in range(-2, 3):
		for z in range(-2, 3):
			for i: int in g._poles_in.get(g.key(from) + Vector2i(x, z), PackedInt32Array()):
				var n := int(g.poles[i * PowerGrid.POLE + 9])
				if g.held(i) in ["arm", "single"] and g.pole_sec(i) == s and n >= 0 and g.pole_sec(n) == s and g.role(i) == 0 and g.pole_at(i).distance_to(from) > 50.0 and g.pole_at(i).distance_to(g.pole_at(n)) > 24.0 and _pole_curb(i) and _curb(g.pole_at(i).lerp(g.pole_at(n), 0.18), int(g.poles[i * PowerGrid.POLE + 5])):
					list.append([i, n])
	list.sort_custom(func(a: Array, b: Array) -> bool: return g.pole_at(a[0]).distance_to(from) < g.pole_at(b[0]).distance_to(from))
	return list[0] if not list.is_empty() else []


func _recloser_pole(hit: bool) -> int:
	var fine := []
	for s: int in g.secs.size():
		var q: Dictionary = g.secs[s]
		if q.kind == "recloser" and int(q.pole) >= 0 and _calm(int(g.poles[int(q.pole) * PowerGrid.POLE + 5])):
			fine.append(s)
	return _near(fine, func(s: int) -> bool: return _pole_curb(int(g.secs[s].pole)) and (not hit or (not _span_of(s).is_empty() and not _tall(int(g.secs[s].pole)))))


## A pole that carries the high line as well is never the one that comes down: that takes another crew.
func _tall(i: int) -> bool:
	return g.role(i) & PowerGrid.R_HIGH != 0


## A green cabinet with two more of the same line not far away.
func _pads() -> int:
	return _pick(g.n_tx, func(q: int) -> bool: return g.tx_kind(q) == 1 and g.customers(q) > 0 and _ring(q).size() == 3 and not g.in_loop(q), g.tx_at)


func _ring(i: int) -> Array:
	var from := g.tx_at(i)
	var near := []
	for q in range(maxi(0, i - 60), mini(g.n_tx, i + 60)):
		if g.tx_kind(q) == 1 and g.tx_sec(q) == g.tx_sec(i) and g.tx_at(q).distance_to(from) < 100.0:
			near.append(q)
	near.sort_custom(func(a: int, b: int) -> bool: return g.tx_at(a).distance_to(from) < g.tx_at(b).distance_to(from))
	if near.size() < 3 or g.tx_at(near[1]).distance_to(from) < 14.0:
		return []
	return near.slice(0, 3)


func _tie() -> int:
	var fine := []
	for i in g.ties.size():
		if _source(i) >= 0 and _pole_curb(int(g.secs[_source(i)].pole)):
			fine.append(i)
	return fine[t._rng.randi() % fine.size()] if not fine.is_empty() else -1


## The recloser that feeds one side of a tie: that side is what moves over.
func _source(i: int) -> int:
	for side: String in ["sa", "sb"]:
		var s := int(g.ties[i][side])
		while s >= 0:
			if g.secs[s].kind == "recloser" and int(g.secs[s].pole) >= 0:
				return s
			s = int(g.secs[s].up)
	return -1


# ================================================================ frames

func _at_pole(i: int) -> Transform3D:
	return Transform3D(Basis.looking_at(g.pole_front(i), Vector3.UP), g.pole_at(i))


func _at_light(i: int) -> Transform3D:
	return Transform3D(Basis.looking_at(g.light_front(i), Vector3.UP), g.light_at(i))


func _at_tx(i: int) -> Transform3D:
	return Transform3D(Basis.looking_at(g.tx_front(i), Vector3.UP), g.tx_at(i))


func _yard(i: int) -> Transform3D:
	var s: Dictionary = g.subs[i]
	return Transform3D(Basis.looking_at(Vector3(s.f[0], 0, s.f[1]), Vector3.UP), Vector3(s.p[0], s.p[1], s.p[2]))


static func _by(f: Transform3D, p: Vector3) -> Transform3D:
	return f * Transform3D(Basis.IDENTITY, p)


## An act, in one line.
static func _a(id: String, on: String, tool_: String, hint: String, do: String, more := {}) -> Dictionary:
	return {"id": id, "on": on, "tool": tool_, "hint": hint, "do": do}.merged(more)


func _out(j: Dictionary, parts: Array, cans: Array) -> void:
	g.set_out("job", parts, cans)
	var n := 0
	for i in g.n_tx:
		if g.is_out(i):
			n += maxi(1, g.customers(i))
	j.dark = n


func _back() -> void:
	g.set_out("job")
	t.active.info.back = true


func _call(id: String, hint: String, do: String, say: String, more := {}) -> Dictionary:
	return _a(id, "phone", "call", hint, do, {"say": say}.merged(more))


# ================================================================ the jobs

func begin(j: Dictionary) -> void:
	if not j.has("spot"):
		return                       # there is no place for it here
	if j.has("light"):
		_begin_light(j)
		return
	if j.has("loop"):
		loops.begin(j)
		return
	if DesertFaults.KINDS.has(j.kind):
		DesertFaults.begin(self, j)
		return
	if j.has("high"):
		HighLine.begin(self, j)
		return
	if StreetLed.KINDS.has(j.kind):
		StreetLed.begin(self, j)
		return
	call("_begin_" + str(j.kind), j)


func build(j: Dictionary) -> void:
	if not j.has("spot"):
		return
	if j.has("light"):
		_build_light(j)
		return
	if j.has("loop"):
		loops.build(j)
		return
	if DesertFaults.KINDS.has(j.kind):
		DesertFaults.build(self, j)
		return
	if j.has("high"):
		HighLine.build(self, j)
		return
	if StreetLed.KINDS.has(j.kind):
		StreetLed.build(self, j)
		return
	call("_build_" + str(j.kind), j)


# ---------------------------------------------------------------- street lights

func _open() -> Array:
	return [
		_a("open", "door", "hands", "Open its door", "Open the door under the light.", {"why": "There's one latch. The door hangs on its hinge while you look inside.", "fx": func() -> void: t.piece("door", PowerModels.open_head.bind(g.amber(t.active.light)), _at_light(t.active.light))}),
		_a("supply", "wires", "meter", "Measure the supply", "Measure where the wires come in.", {"needs": ["open"], "safe": ["ppe"], "harm": [12, "Reached into a live light without gloves"], "why": "If there's no voltage here, the light isn't the problem.", "read": "121 V at the terminals. The supply is good", "know": "121 volts come in", "skip": [6, "Never measured the supply"]})]


## By day the photocell keeps the light off, and there is nothing inside to measure until it is covered.
func _cover() -> Array:
	if GameState.night > 0.5:
		return []
	return [_a("cover", "cell", "hands", "Cover it with your glove", "Put your glove over the photocell, so the light thinks it's night.", {"why": "In daylight the photocell holds the light off, and you'd measure nothing at all. Covered, it lets the power through.", "fx": func() -> void:
		var i: int = t.active.light
		t.piece("glove", PowerModels.glove, _by(_at_light(i), _eye_at(i)))
		if g.fault[i] == PowerGrid.CYCLING:
			g.set_fault(i, PowerGrid.DAY)})]


## Takes the photocell off first: it is the switch, so the light is dead while hands are inside.
func _dead_cell(needs: Array) -> Dictionary:
	return _a("cell_off", "cell", "hands", "Twist the photocell off", "Twist the photocell off the top.", {"needs": needs, "why": "It's also the switch. With it off, nothing inside the light is live.", "fx": func() -> void:
		t.gone("glove")
		t.gone("cell")
		g.set_fault(t.active.light, PowerGrid.DEAD)})


func _prove(needs: Array, do := "Cover the photocell with your glove and watch it light.") -> Array:
	return [_a("prove", "cell", "hands", "Cover it with your glove", do, {"needs": needs, "why": "The cell thinks it's night. An old amber lamp takes minutes to reach full brightness; a white one is instant.", "check": "It lights when its photocell is covered",
		"fx": func() -> void:
			var i: int = t.active.light
			t.piece("glove", PowerModels.glove, _by(_at_light(i), _eye_at(i)))
			g.set_fault(i, PowerGrid.DAY)
			t.later(3.0, func() -> void:
				t.gone("glove")
				g.set_fault(i, PowerGrid.OK))}),
		_call("tell", "Call operations: the light works", "Tell operations the light is back.", "Operations: thank you. The ticket on that light is closed.", {"needs": ["prove"], "skip": [3, "Never told operations"]})]


func _shut(needs: Array) -> Array:
	return [
		_a("shut", "door", "hands", "Close its door", "Close the door.", {"needs": needs, "check": "Light closed up", "fx": func() -> void: t.gone("door")}),
		_a("cell_on", "cell", "hands", "Twist the photocell on", "Put the photocell back.", {"needs": needs, "fx": func() -> void: _cell_piece()})]


func _cell_piece() -> void:
	var i: int = t.active.light
	t.piece("cell", PowerModels.eye, _by(_at_light(i), _eye_at(i)))


func _eye_at(i: int) -> Vector3:
	return [Vector3(0, 0.17, -0.2), Vector3(0, 0.1, -0.3), Vector3(0, 0.055, -0.17), Vector3(0, 0.045, -0.44), Vector3(0, 0.80, 0), Vector3(0, 0.80, 0), Vector3(0, 0.05, -0.05), Vector3(0, 0.05, -0.2)][g.head(i)]


func _mend(id: String, on: String, hint: String, do: String, part: String, why: String, check: String) -> Dictionary:
	return _a(id, on, "hold", hint, do, {"needs": ["open", "supply"], "safe": ["cell_off"], "harm": [15, "Worked inside the light with its power on"], "part": part, "why": why, "check": check})


func _begin_light(j: Dictionary) -> void:
	var i: int = j.light
	var head := g.light_at(i)
	j.where = {"door": head, "cell": head, "wires": head, "insides": head, "head": head}
	var fault := {"light_day": PowerGrid.DAY, "light_cycle": PowerGrid.CYCLING, "light_violet": PowerGrid.VIOLET, "light_led": PowerGrid.OK, "light_move": PowerGrid.OK}
	g.set_fault(i, fault.get(j.kind, PowerGrid.DEAD))
	t.undo(func() -> void: g.set_fault(i, PowerGrid.OK))
	var cover := _cover()
	var lit := ["open"] + cover.map(func(a: Dictionary) -> String: return a.id)
	match j.kind:
		"light_lamp":
			j.acts = [GEAR] + cover + _open() + [
				_a("pulses", "insides", "meter", "Measure the ballast", "Measure what the ballast sends to the lamp.", {"needs": lit, "why": "It should put out 195 volts and a sharp pulse every half cycle, to start an arc.", "read": "195 V and starter pulses of 2,500 V. The ballast is trying", "know": "The ballast is good, so the lamp is bad"}),
				_dead_cell(["pulses"]), _mend("fix", "insides", "Change the lamp", "Unscrew the old lamp and put in a new one.", "lamp_hps", "The old one is black at the ends: worn out after 24,000 hours of nights.", "New lamp in")] + _shut(["fix"]) + _prove(["cell_on", "shut"])
		"light_cycle":
			j.acts = [GEAR] + cover + _open() + [
				_a("volts", "insides", "meter", "Measure across the lamp", "Measure across the lamp while it burns.", {"needs": lit, "why": "A lamp needs more voltage every year. When it needs more than the ballast can give, it goes out, cools down, and tries again.", "read": "148 V across the lamp. A new one runs at 100", "know": "The lamp needs more than the ballast can give"}),
				_dead_cell(["volts"]), _mend("fix", "insides", "Change the lamp", "Unscrew the old lamp and put in a new one.", "lamp_hps", "", "New lamp in")] + _shut(["fix"]) + _prove(["cell_on", "shut"])
		"light_ballast":
			j.acts = [GEAR] + cover + _open() + [
				_a("pulses", "insides", "meter", "Measure the ballast", "Measure what the ballast sends to the lamp.", {"needs": lit, "why": "It should offer 195 volts and a sharp pulse every half cycle.", "read": "0 V, and no pulses. Nothing comes out of the ballast", "know": "121 volts in and nothing out: the ballast"}),
				_dead_cell(["pulses"]), _mend("fix", "insides", "Change the ballast", "Take out the ballast and its starter and put in new ones.", "ballast", "It smells of burned varnish.", "New ballast in")] + _shut(["fix"]) + _prove(["cell_on", "shut"])
		"light_driver":
			j.acts = [GEAR] + cover + _open() + [
				_a("pulses", "insides", "meter", "Measure the driver", "Measure what the driver gives the LEDs.", {"needs": lit, "why": "A driver turns 120 volts from the line into a steady current for the LEDs. It wears out long before they do.", "read": "0 V DC to the LEDs. The driver is dead", "know": "121 volts in and nothing out: the driver"}),
				_dead_cell(["pulses"]), _mend("fix", "insides", "Change the driver", "Unplug the driver and plug in a new one.", "led_driver", "Two plugs and two screws.", "New driver in")] + _shut(["fix"]) + _prove(["cell_on", "shut"])
		"light_day":
			j.acts = [GEAR,
				_a("see", "head", "look", "Look at the light", "Look at the light from the ground.", {"why": "It's broad daylight, and it's on. A dead photocell leaves the light on, so no street goes dark because of one.", "know": "On in the daytime: the photocell", "say": "It's on in broad daylight."}),
				_a("cell_off", "cell", "hands", "Twist the old photocell off", "Twist the old photocell off the top of the light.", {"needs": ["see"], "safe": ["ppe"], "harm": [12, "Reached into a live light without gloves"], "fx": func() -> void:
					t.gone("cell")
					g.set_fault(i, PowerGrid.DEAD)}),
				_a("fix", "cell", "hands", "Twist a new photocell on", "Twist a new photocell on, with its eye facing north.", {"needs": ["cell_off"], "part": "photocell", "why": "Facing north, it never looks into the sun.", "check": "New photocell on, and the light went off", "fx": func() -> void:
					_cell_piece()
					g.set_fault(i, PowerGrid.OK)})] + _prove(["fix"])
		"light_violet", "light_led":
			var post := g.mount(i) == 2
			var part := "globe_led" if post else "head_led"
			j.acts = [GEAR, _a("see", "head", "look", "Look at the light", "Look at the light from the ground.", {"why": "White LEDs are blue ones under a yellow coating. When the coating comes off, the blue shows." if j.kind == "light_violet" else "%s, %d watts. The new one gives the same light for %d." % [PowerGrid.HEADS[g.head(i)][0], PowerGrid.HEADS[g.head(i)][2], 42 if post else 70], "bring": part}),
				_dead_cell(["see"]),
				_a("dead", "wires", "meter", "Test that it's dead", "Test the wires before you touch them.", {"needs": ["cell_off"], "read": "0 V at the load. 121 V still on the line side", "skip": [6, "Didn't test the wires before touching them"], "why": "The line side of the photocell's socket is live, and stays live until the last connector is off."}),
				_a("off", "head", "hold", "Unwire it and take it down", "Unwire the old light and take it down.", {"needs": ["cell_off"], "safe": ["dead"], "harm": [10, "Pulled wires apart untested"], "part": "", "fx": func() -> void: g.set_fault(i, PowerGrid.GONE)}),
				_a("fix", "arm", "hold", "Hang the new light", "Hang the new light on the arm, wire it and level it.", {"needs": ["off"], "part": part, "why": "Black to black, white to white, green to the ground screw. Then two bolts, and get the bubble in the middle.", "check": "New light up", "fx": func() -> void:
					g.set_head(i, 5 if post else 2)
					g.set_fault(i, PowerGrid.OK)
					t.swapped[i] = g.head(i)}),
				_a("cell_on", "cell", "hands", "Twist the photocell on", "Put a photocell on it.", {"needs": ["fix"], "fx": func() -> void: _cell_piece()})] + _prove(["cell_on"])
			j.where.arm = head
		"light_fuse":
			var foot := g.light_foot(i)
			for k: String in ["hole", "fuse", "nest"]:
				j.where[k] = foot
			j.acts = [GEAR,
				_a("open", "hole", "hands", "Take the cover off", "Take the cover off the hole at the foot of the pole.", {"why": "A steel pole has its fuse down here. Check here before you go up.", "fx": func() -> void: t.piece("hole", PowerModels.handhole.bind(true), Transform3D(_at_light(i).basis, foot))}),
				_a("line", "hole", "meter", "Measure the line side", "Measure on the line side of the fuse.", {"needs": ["open"], "safe": ["ppe"], "harm": [12, "Reached into a live pole without gloves"], "read": "120 V on the line side of the fuse", "why": "From the street, before the fuse."}),
				_a("load", "fuse", "meter", "Measure the load side", "Now the other side of the fuse.", {"needs": ["open"], "read": "0 V on the load side. The fuse is blown", "know": "120 volts before the fuse and none after it", "why": "A fuse doesn't blow for no reason. Don't just put in another one."}),
				_a("out", "fuse", "hands", "Pull the fuse", "Pull the fuse holder apart.", {"needs": ["load"], "why": "Now everything above it is dead."}),
				_a("wire", "nest", "hold", "Clear the nest and fix the wire", "Clear out the mouse nest and fix the wire they chewed.", {"needs": ["open"], "safe": ["out"], "harm": [20, "Worked on the wire with the fuse in"], "part": "splice_kit", "why": "Bare copper against a steel pole: that's what blew it.", "check": "The chewed wire is fixed", "fx": func() -> void:
					t.piece("hole", PowerModels.handhole.bind(false), Transform3D(_at_light(i).basis, foot))
					t.piece("splice", PowerModels.splice, Transform3D(_at_light(i).basis, foot))}),
				_a("fix", "fuse", "hands", "Put in a new fuse", "Put in a new 10 amp fuse.", {"needs": ["wire", "out"], "part": "light_fuse", "check": "New fuse in", "fx": func() -> void: g.set_fault(i, PowerGrid.OK)}),
				_a("after", "fuse", "meter", "Measure again", "Measure on the load side again.", {"needs": ["fix"], "read": "120 V on both sides, 0.7 A. It holds", "why": "", "check": "Voltage after the fuse"}),
				_a("shut", "hole", "hands", "Put the cover back", "Put the cover back on.", {"needs": ["after"], "check": "Cover back on", "why": "Without it, there's a live wire right at a child's height.", "fx": func() -> void:
					t.gone("hole")
					t.gone("splice")}),
				_call("tell", "Call operations: the light works", "Tell operations the light is back.", "Operations: thank you. The ticket on that light is closed.", {"needs": ["shut"], "skip": [3, "Never told operations"]})]
		"light_block":
			j.row = _row(i)
			for q: int in j.row:
				g.set_fault(q, PowerGrid.DEAD)
			var row: Array = j.row
			t.undo(func() -> void:
				for q: int in row:
					g.set_fault(q, PowerGrid.OK))
			for k: String in ["cabinet", "contactor", "switch"]:
				j.where[k] = _cabinet_at(i).origin
			var burn := func(what: int) -> void:
				for q: int in row:
					g.set_fault(q, what)
			j.acts = [GEAR,
				_a("open", "cabinet", "hands", "Open the lighting cabinet", "Open the lighting cabinet at the end of the row.", {"why": "One light out is the light. A whole row out is whatever feeds the row.", "fx": func() -> void: t.piece("cabinet", PowerModels.light_cabinet.bind(true), _cabinet_at(i))}),
				_a("coil", "contactor", "meter", "Measure the contactor", "Measure the contactor: the coil, then in, then out.", {"needs": ["open"], "safe": ["ppe"], "harm": [12, "Reached into a live cabinet without gloves"], "read": "Coil 120 V. Line side 240 V. Load side 0 V: it's told to close but doesn't", "know": "The contactor is told to close but doesn't", "why": "A small coil pulls three big contacts shut when the photocell says it's dark."}),
				_a("breaker", "switch", "hands", "Open the breaker", "Open the main breaker of the cabinet and hang your tag.", {"needs": ["coil"], "fx": func() -> void: t.piece("tag", PowerModels.tag, _by(_cabinet_at(i), Vector3(0.12, 0.62, 0.05)))}),
				_a("fix", "contactor", "hold", "Change the contactor", "Take out the contactor and put in a new one.", {"needs": ["coil"], "safe": ["breaker"], "harm": [30, "Took hold of a live contactor"], "part": "contactor_coil", "check": "New contactor in"}),
				_a("on", "switch", "hands", "Close the breaker", "Take the tag off and close the breaker.", {"needs": ["fix"], "fx": func() -> void: t.gone("tag")}),
				_a("hand", "contactor", "hands", "Turn it to HAND", "Turn the selector to HAND and look down the row.", {"needs": ["on"], "why": "HAND closes it no matter what the photocell thinks.", "check": "The whole row lit up", "say": "Every light in the row comes on.", "fx": burn.bind(PowerGrid.DAY)}),
				_a("auto", "contactor", "hands", "Turn it back to AUTO", "Turn it back to AUTO.", {"needs": ["hand"], "check": "Selector on AUTO", "why": "Left on HAND, the row stays on day and night until somebody complains.", "fx": burn.bind(PowerGrid.OK)}),
				_a("shut", "cabinet", "hands", "Close the cabinet", "Close and lock the cabinet.", {"needs": ["auto"], "check": "Cabinet locked", "fx": func() -> void: t.piece("cabinet", PowerModels.light_cabinet.bind(false), _cabinet_at(i))}),
				_call("tell", "Call operations: the row is back", "Tell operations the row is back.", "Operations: good. That was nine tickets.", {"needs": ["shut"], "skip": [3, "Never told operations"]})]
		"light_move":
			var from := _pole_of(i)
			var to := _beside(from)
			j.pole = from
			j.to = to
			var there := g.on_pole(to, Vector3(0, 8.6, -0.8))
			j.where.merge({"new_arm": there, "new_wires": there, "old_arm": g.on_pole(from, Vector3(0, 8.6, -0.6))})
			j.acts = [GEAR, _dead_cell([]),
				_a("dead", "wires", "meter", "Test that it's dead", "Test the wires at the light before you touch them.", {"needs": ["cell_off"], "read": "0 V at the load", "skip": [6, "Didn't test the wires before touching them"]}),
				_a("off", "head", "hold", "Unwire it and take it down", "Unwire the light and take it down.", {"needs": ["cell_off"], "safe": ["dead"], "harm": [10, "Pulled wires apart untested"], "fx": func() -> void: g.set_fault(i, PowerGrid.GONE)}),
				_a("arm_off", "old_arm", "hold", "Unbolt the arm", "Cut its wires loose at the pole, cap them, and unbolt the arm.", {"needs": ["off"], "safe": ["ppe"], "harm": [25, "Cut live house wires without gloves"], "check": "Old pole cleared", "why": "The wires on the pole are live: 120 volts, and nobody shuts them off for a street light.", "fx": func() -> void:
					t.game.main.world.set_shown("line_arm", g.pole_at(from), false)
					t.undo(func() -> void:
						if not t.moved.has(i):
							t.game.main.world.set_shown("line_arm", g.pole_at(from), true))}),
				_a("arm_on", "new_arm", "hold", "Bolt the arm on", "Bolt the arm to the new pole, at the same height.", {"needs": ["arm_off"], "place": g.pole_name(to), "why": "Twenty-eight feet up to the light, and square to the street.", "fx": func() -> void: t.piece("arm", _arm, _at_pole(to))}),
				_a("fix", "new_arm", "hold", "Hang the light", "Hang the light on it.", {"needs": ["arm_on"], "check": "Light up on the new pole", "place": g.pole_name(to), "fx": func() -> void:
					t.gone("arm")
					t.move_light(i, to)
					t.moved[i] = to
					j.at = g.light_foot(i)}),
				_a("tap", "new_wires", "hold", "Connect it to the house wires", "Connect it to the live house wires, the white first.", {"needs": ["fix"], "part": "connector", "safe": ["ppe"], "harm": [25, "Worked on live house wires without gloves"], "place": g.pole_name(to), "check": "It is connected", "why": "White first, so the current has somewhere to go when the black goes on."}),
				_a("cell_on", "new_cell", "hands", "Twist the photocell on", "Put the photocell back.", {"needs": ["tap"], "place": g.pole_name(to), "fx": func() -> void:
					g.set_fault(i, PowerGrid.OK)
					_cell_piece()}),
				_a("prove", "new_cell", "hands", "Cover it with your glove", "Cover the photocell with your glove and watch it light.", {"needs": ["cell_on"], "check": "It lights when its photocell is covered", "place": g.pole_name(to), "fx": func() -> void:
					g.set_fault(i, PowerGrid.DAY)
					t.later(3.0, func() -> void: g.set_fault(i, PowerGrid.OK))}),
				_call("tell", "Call operations: the light is moved", "Tell operations which pole it's on now.", "Operations: noted. The map is changed.", {"needs": ["prove"], "check": "Operations has the new pole number"})]
			j.where.new_cell = g.on_pole(to, Vector3(0, 8.95, -2.6))
		"light_down":
			var foot := g.light_foot(i)
			var box := _box_at(i)
			for k: String in ["wreck", "stubs", "base", "tape"]:
				j.where[k] = foot
			j.where.box = box.origin
			g.set_fault(i, PowerGrid.GONE)
			j.acts = [GEAR,
				_a("tape", "tape", "hands", "Tape it off", "Set up the barrier around it first.", {"why": "Otherwise people will push strollers right through it.", "check": "The area is taped off", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, _tape_at(i))}),
				_a("live", "stubs", "meter", "Test the wires", "Test the bare wires in the base.", {"needs": ["tape"], "safe": ["ppe"], "harm": [12, "Tested bare wires without gloves"], "read": "118 V to ground on the black wire. LIVE", "know": "The bare wires are live", "why": "The pole went over and the wires tore. The fuse in the pole went with it, so nothing has shut them off."}),
				_a("lid", "box", "hands", "Lift the lid", "Lift the lid of the box in the sidewalk.", {"needs": ["live"], "fx": func() -> void: t.piece("box", PowerModels.hand_box.bind(true), box)}),
				_a("pull", "box", "hands", "Pull the fuse and tag it", "Pull the fuse there and hang your tag.", {"needs": ["lid"], "safe": ["ppe"], "harm": [15, "Pulled a live fuse without gloves"], "fx": func() -> void: t.piece("tag", PowerModels.tag, _by(box, Vector3(0.1, 0.16, -0.1)))}),
				_a("dead", "stubs", "meter", "Test them again", "Go back and test the wires again.", {"needs": ["pull"], "read": "0 V. Dead", "why": "The fuse you pulled may belong to another light.", "check": "The wires tested dead"}),
				_a("clear", "wreck", "hold", "Cut it up and drag it off", "Cut the pole up and get it off the sidewalk.", {"needs": ["tape"], "safe": ["dead"], "harm": [PowerTrade.SHOCK, "Took hold of a pole that lay on live wires"], "fx": func() -> void: t.gone("wreck")}),
				_call("crane", "Call operations: send a pole", "Ask operations for the crane truck with a new pole.", "Operations: the crane was right around the corner. It sets the pole on its bolts and heads out.", {"needs": ["clear"]}),
				_a("bolt", "base", "hold", "Bolt the pole down", "Level the new pole and bolt it down.", {"needs": ["crane"], "check": "New pole up", "why": "Four nuts under the plate to level it, four on top to hold it.", "fx": func() -> void:
					t.gone("stubs")
					t.game.main.world.set_shown("light_cobra", foot, true)
					g.set_fault(i, PowerGrid.DEAD)}),
				_a("splice", "base", "hold", "Join the wires", "Join the wires in the foot of the pole.", {"needs": ["bolt"], "safe": ["dead"], "harm": LIVE, "part": "splice_kit"}),
				_a("fuse", "box", "hands", "Tag off, new fuse in", "Take your tag off and put a new fuse in.", {"needs": ["splice"], "part": "light_fuse", "check": "The light has power", "fx": func() -> void:
					t.gone("tag")
					t.piece("box", PowerModels.hand_box.bind(false), box)
					g.set_fault(i, PowerGrid.DAY)
					t.later(4.0, func() -> void: g.set_fault(i, PowerGrid.OK))}),
				_a("untape", "tape", "hands", "Take the barrier in", "Take the barrier in.", {"needs": ["fuse"], "fx": func() -> void: t.gone("barrier"), "check": "The sidewalk is open again"})]


static func _arm(k: Dictionary) -> void:
	Hardware.tube(k, "galv", [Vector3(0, 8.2, -0.1), Vector3(0, 8.65, -0.96), Vector3(0, 8.82, -1.92), Vector3(0, 8.82, -2.4)], [0.035, 0.032, 0.03, 0.03], 8)


func _cabinet_at(i: int) -> Transform3D:
	var f := _at_light(i).basis
	return Transform3D(f * Basis(Vector3.UP, PI), t.ground(g.light_foot(i) + f * Vector3(1.6, 0.3, 0.15)))


func _box_at(i: int) -> Transform3D:
	var f := _at_light(i).basis
	return Transform3D(f, t.ground(g.light_foot(i) + f * Vector3(-2.6, 0.3, 0.3)))


func _tape_at(i: int) -> Transform3D:
	return Transform3D(_at_light(i).basis, t.ground(g.light_foot(i) + Vector3(0, 0.3, 0)))


func _build_light(j: Dictionary) -> void:
	var i: int = j.light
	var f := _at_light(i)
	var post := g.mount(i) == 2
	var name_ := "%s, %s" % [g.light_name(i), PowerGrid.HEADS[g.head(i)][0]]
	var foot := Transform3D(f.basis, g.light_foot(i))
	if j.kind != "light_down":
		t.thing("cell", "Photocell", _by(f, _eye_at(i) + Vector3(0, 0.05, 0)), Vector3(0.13, 0.13, 0.13), true, {"over": true})
		t.thing("head", name_, _by(f, Vector3(0, 0.35, 0) if post else Vector3(0, 0.06, -0.42)), Vector3(0.46, 0.6, 0.46) if post else Vector3(0.32, 0.13, 0.5), true)
	match j.kind:
		"light_lamp", "light_cycle", "light_ballast", "light_driver":
			t.thing("door", "Door of the light", _by(f, Vector3(0, -0.1, -0.60)), Vector3(0.3, 0.2, 0.12), true, {"under": 0.85})
			t.thing("insides", {"light_driver": "Driver"}.get(j.kind, "Lamp and ballast"), _by(f, Vector3(0.11, -0.08, -0.46)), Vector3(0.2, 0.16, 0.24), true, {"under": 0.85})
			t.thing("wires", "Terminals", _by(f, Vector3(-0.11, -0.08, -0.46)), Vector3(0.2, 0.16, 0.24), true, {"under": 0.85})
		"light_violet", "light_led":
			t.thing("wires", "Terminals", _by(f, Vector3(0, -0.12, -0.13) if post else Vector3(-0.25, 0.03, -0.42)), Vector3(0.15, 0.16, 0.24), true)
			t.thing("arm", "Top of the pole" if post else "End of the arm", _by(f, Vector3(0, 0.1, -0.05)), Vector3(0.2, 0.2, 0.3), true)
			(t.things.arm as Usable).collision_layer = 0
			j.acts.filter(func(a: Dictionary) -> bool: return a.id == "off")[0].fx = func() -> void:
				g.set_fault(i, PowerGrid.GONE)
				t.things.arm.collision_layer = Usable.LAYER
				t.things.head.collision_layer = 0
		"light_fuse":
			t.thing("hole", "Hole in the pole", _by(foot, Vector3(0, 0.98, -0.16)), Vector3(0.16, 0.10, 0.2))
			t.thing("fuse", "Fuse holder", _by(foot, Vector3(-0.045, 0.84, -0.16)), Vector3(0.09, 0.15, 0.2))
			t.thing("nest", "Wire", _by(foot, Vector3(0.055, 0.84, -0.16)), Vector3(0.09, 0.15, 0.2))
		"light_block":
			var c := _cabinet_at(i)
			t.piece("cabinet", PowerModels.light_cabinet.bind(false), c)
			t.thing("cabinet", "Lighting cabinet", _by(c, Vector3(0, 0.30, -0.19)), Vector3(0.6, 0.35, 0.08))
			t.thing("contactor", "Lighting contactor", _by(c, Vector3(-0.12, 0.95, -0.02)), Vector3(0.22, 0.28, 0.16))
			t.thing("switch", "Main breaker", _by(c, Vector3(0.14, 0.72, -0.02)), Vector3(0.2, 0.18, 0.16))
		"light_move":
			var a := _at_pole(j.pole)
			var b := _at_pole(j.to)
			t.thing("wires", "Terminals", _by(f, Vector3(-0.25, 0.03, -0.42)), Vector3(0.15, 0.16, 0.24), true)
			t.thing("old_arm", "Arm of the light", _by(a, Vector3(0, 8.45, -0.5)), Vector3(0.2, 0.5, 0.6), true)
			t.thing("new_arm", "Pole %d" % (10021 + int(j.to) * 3), _by(b, Vector3(0, 8.2, -0.3)), Vector3(0.3, 0.5, 0.35), true)
			t.thing("new_wires", "House wires", _by(b, Vector3(0, 8.72, -0.22)), Vector3(0.5, 0.2, 0.2), true)
			t.thing("new_cell", "Photocell", _by(b, Vector3(0, 8.87, -2.4) + _eye_at(i)), Vector3(0.14, 0.14, 0.14), true)
		"light_down":
			t.hide_("light_cobra", foot.origin)
			var lie := Transform3D(Basis(Vector3.UP, 0.12) * f.basis, _tape_at(i).origin)
			t.piece("wreck", PowerModels.fallen_light.bind(false), lie)
			t.piece("stubs", PowerModels.bare_wires, foot)
			t.piece("box", PowerModels.hand_box.bind(false), _box_at(i))
			t.thing("wreck", "Fallen light pole", _by(lie, Vector3(2.6, 0.12, 0)), Vector3(3.6, 0.3, 0.4), false, {"arm": 4.0})
			t.thing("stubs", "Bare wires", _by(foot, Vector3(0.0, 0.3, 0.0)), Vector3(0.62, 0.6, 0.62))
			t.thing("base", "Foot of the pole", _by(foot, Vector3(0, 0.6, 0)), Vector3(0.62, 1.0, 0.62))
			t.thing("box", "Box in the sidewalk", _by(_box_at(i), Vector3(0, 0.05, 0)), Vector3(0.6, 0.14, 0.42))
			t.thing("tape", "Barrier", _by(_tape_at(i), Vector3(-1.6, 0.6, 0)), Vector3(0.2, 1.1, 1.2), false, {"arm": 3.2})


# ---------------------------------------------------------------- a transformer on a pole

const CUT := Vector3(-0.34, 10.5, -0.12)
const TAPCUT := Vector3(0.55, 10.3, -0.12)


func _can_at() -> Vector3:
	return Vector3(0.445, 9.1, 0)


## The transformer of a pole made of pieces, so that its fuse can hang open and the can can go.
func _loose(j: Dictionary, swollen: bool, shut: bool) -> void:
	var f := _at_pole(j.pole)
	t.hide_(g.can_prefab(g.tx_of_pole(j.pole)), f.origin)
	_can_up(j.pole, swollen, 25.0)
	_tube(j.pole, CUT, shut)


func _can_up(pole: int, swollen: bool, kva: float) -> void:
	var f := _at_pole(pole)
	t.piece("can", func(k: Dictionary) -> void:
		var r := 0.225 if kva < 30.0 else 0.27
		PowerModels.can(k, r, 0.9 if kva < 30.0 else 1.02, swollen)
		var o := -_can_at()
		Hardware.box(k, "galv", Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.16, 0)), Vector3(0.08, 0.04, 0.05))
		Hardware.box(k, "galv", Transform3D(Basis.IDENTITY, Vector3(-0.27, 0.74, 0)), Vector3(0.08, 0.04, 0.05))
		Hardware.tube(k, "copper", [CUT + o + Vector3(0, -0.2, 0), Vector3(-0.5, 1.05, -0.2), Vector3(0, 1.21, 0)], [0.006, 0.006, 0.006], 5)
		Hardware.tube(k, "copper", [CUT + o + Vector3(0, 0.18, 0), Vector3(-0.85, 1.8, -0.1), Vector3(-0.895, 1.9, -0.07)], [0.006, 0.006, 0.006], 5)
		for z: float in [-0.09, 0.0, 0.09]:
			Hardware.tube(k, "black", [Vector3(r + 0.08, 0.74, z), Vector3(r * 0.9, -0.12, z * 1.5 - 0.1), Vector3(-0.32, -0.34, -0.14)], [0.009, 0.009, 0.009], 6), _by(f, _can_at()))


func _tube(pole: int, at: Vector3, shut: bool, bare := false) -> void:
	t.piece("cutout", PowerModels.cutout.bind(shut, bare), _by(_at_pole(pole), at))


func _pole_things(pole: int, at := CUT) -> void:
	var f := _at_pole(pole)
	t.thing("cutout", "Cutout, %s" % g.pole_name(pole), _by(f, at + Vector3(0, -0.1, -0.05)), Vector3(0.2, 0.75, 0.3), true)
	if at == CUT:
		t.thing("can", "Transformer", _by(f, _can_at() + Vector3(0, 0.5, 0)), Vector3(0.5, 0.75, 0.5), true)
		t.thing("house", "House side", _by(f, _can_at() + Vector3(-0.02, -0.2, -0.2)), Vector3(0.6, 0.24, 0.24), true)
		t.thing("bushing", "High side", _by(f, _can_at() + Vector3(0, 1.1, 0)), Vector3(0.24, 0.35, 0.24), true)


func _pole_where(j: Dictionary, names: Array) -> void:
	for n: String in names:
		j.where[n] = g.pole_at(j.pole)


func _begin_squirrel(j: Dictionary) -> void:
	var tx := g.tx_of_pole(j.pole)
	_out(j, [], [tx])
	_pole_where(j, ["cutout", "can", "house", "bushing", "animal"])
	j.acts = [GEAR,
		_a("see", "cutout", "look", "Look at the fuse", "Look up at the fuse on the pole.", {"why": "The tube is hanging down: the link in it blew and let it drop, the way it's designed to.", "say": "The fuse tube hangs open.", "know": "The transformer's fuse is open", "bring": "link_10"}),
		_a("animal", "animal", "look", "Look at it", "Look at what's lying at the foot of the pole.", {"why": "It ran along the can and touched the top of it. That's the most common cause of an outage there is.", "say": "A squirrel. It never felt a thing.", "know": "A squirrel bridged the bushing", "skip": [5, "Never looked for what blew the fuse"]}),
		_a("take", "cutout", "stick", "Take the tube out and tag it", "Lift the fuse tube out with the hot stick, and hang your tag in its place.", {"needs": ["see"], "safe": ["ppe"], "harm": [20, "Worked on a cutout without gloves or suit"], "why": "The top of the cutout is still live: %s volts. The stick keeps you six feet from it, and the tag keeps anyone from closing it on you." % PowerLoops.volts(), "bring": "guard", "check": "Fuse out and tagged", "fx": func() -> void: _tagged(j.pole)}),
		_tester(),
		_a("test", "bushing", "meter", "Test that it's dead", "Now test the high side of the can. Is it dead?", {"needs": ["take", "tester"], "safe": ["ppe"], "harm": BARE, "read": "0 V on the can, and the tester still finds the line. It's dead", "why": "The house wires are still on it. If somebody down there starts a generator, its 240 volts come out up here as %s." % PowerLoops.volts(), "check": "It tested dead"}),
		_a("windings", "bushing", "meter", "Test the windings", "Test the transformer before you power it back up.", {"needs": ["test"], "safe": ["ppe"], "harm": BARE, "read": "41 ohms high side, no path to the case. The transformer is good", "why": "If it's what blew the fuse, a new link will blow too, right in your face.", "skip": [8, "Closed in on a transformer that was never tested"]}),
		_ground_can(j, ["test"], "You'll have both hands on it next. If anything makes it live now, the current goes to ground and not through you."),
		_a("guard", "bushing", "hold", "Put on an animal guard", "Put a guard over the top of the can.", {"needs": ["see"], "safe": ["take", "test", "ground", "ppe"], "harm": LIVE, "bare": BARE, "part": "guard", "why": "Or you'll be back here in a month.", "check": "Animal guard on top of the can", "fx": func() -> void: t.piece("guard", PowerModels.guard, _by(_at_pole(j.pole), _can_at() + Vector3(0, 1.08, 0)))}),
		_a("unground", "bushing", "stick", "Take the ground off", "Take the ground off: the high side first, the neutral last.", {"needs": ["guard", "ground"], "safe": ["ppe"], "harm": BARE, "check": "The ground is off", "why": "Close the fuse with the ground still on, and the new link blows right away.", "fx": func() -> void: t.gone("ground")}),
		_a("link", "cutout", "hands", "Tag off, new link in", "Take your tag off, put a new 10 amp link in the tube and hang it in the hinge.", {"needs": ["take", "unground"], "safe": ["ppe"], "harm": BARE, "part": "link_10", "why": "Ten amps for a %d kVA can: the pole tag says so." % roundi(g.tx_kva(tx)), "check": "Tag off and new 10 amp link in", "fx": func() -> void:
			t.gone("tag")
			_tube(j.pole, CUT, false)}),
		_a("shut", "cutout", "stick", "Close it", "Close the cutout with the stick, in one swing. Look away.", {"needs": ["link", "guard"], "safe": ["ppe"], "harm": [20, "Closed a cutout without gloves or suit"], "why": "If it's half closed, it arcs.", "check": "The houses have power", "say": "It snaps shut. Lights come on along the street.", "fx": func() -> void:
			_tube(j.pole, CUT, true)
			_back()}),
		_a("volts", "house", "meter", "Measure the house side", "Measure what the houses are getting.", {"needs": ["shut"], "safe": ["ppe"], "harm": [12, "Measured live wires without gloves"], "read": "122 V and 122 V, 244 V across. Good", "why": "You're not done until this is right.", "skip": [6, "Never measured what the houses were getting"]}),
		_call("tell", "Call operations: power is back", "Tell operations they're back on.", "Operations: %d customers restored. Thank you." % g.customers(tx), {"needs": ["shut"], "skip": [4, "Never told operations"]})]


func _build_squirrel(j: Dictionary) -> void:
	_loose(j, false, false)
	_pole_things(j.pole)
	var f := _at_pole(j.pole)
	var at := Transform3D(f.basis * Basis(Vector3.UP, 0.6), t.ground(f * Vector3(0.7, 0.3, 0.25)))
	t.piece("animal", PowerModels.squirrel, at)
	t.thing("animal", "Something on the ground", _by(at, Vector3(0, 0.08, 0)), Vector3(0.5, 0.18, 0.25), false, {"far": true})


## The tester is tried on something live before it is believed.
func _tester() -> Dictionary:
	return _a("tester", "cutout", "meter", "Try the tester on the live side", "Try your tester on the top of the cutout, which is still live.", {"needs": ["take"], "safe": ["ppe"], "harm": BARE, "read": "%s V on the line side. The tester works" % PowerLoops.volts(-10), "why": "A tester with a dead battery calls everything dead. See it find voltage before you trust it when it finds none."})


func _ground_can(j: Dictionary, needs: Array, why: String) -> Dictionary:
	return _a("ground", "bushing", "stick", "Ground it", "Put the ground on: the clamp to the neutral first, then the high side.", {"needs": needs, "safe": ["ppe"], "harm": BARE, "why": why, "check": "It was grounded", "fx": func() -> void: t.piece("ground", PowerModels.clamp_.bind(Vector3(-0.55, -0.85, -0.2)), _by(_at_pole(j.pole), _can_at() + Vector3(0, 1.25, 0)))})


## Changing a can: the same for one that is dead and one that is too small. `more` is measured once it is dead.
func _change(j: Dictionary, part: String, needs: Array, open: bool, more: Array = []) -> Array:
	var fuse := []
	if open:
		fuse = [_a("take", "cutout", "stick", "Take the tube out and tag it", "The fuse has blown. Lift the tube out with the stick, and hang your tag in its place.", {"needs": needs, "safe": ["ppe"], "harm": [20, "Worked on a cutout without gloves or suit"], "why": "It hangs open. With it off the hinge and your tag in place, nobody can close it on you.", "bring": part, "fx": func() -> void: _tagged(j.pole)})]
	else:
		fuse = [_a("take", "cutout", "stick", "Open it, take the tube and tag it", "Open the cutout with the stick, lift the tube out, and hang your tag.", {"needs": needs, "safe": ["ppe"], "harm": [20, "Opened a cutout without gloves or suit"], "why": "One pull, all the way. The houses are dark from now on, so be quick.", "bring": part, "fx": func() -> void:
			_tagged(j.pole)
			_out(j, [], [g.tx_of_pole(j.pole)])})]
	return fuse + [
		_tester(),
		_a("apart", "house", "hold", "Take the house wires off", "Take the house wires off the can and cap them.", {"needs": ["take"], "safe": ["ppe"], "harm": [25, "Handled house wires without gloves"], "why": "Somebody on this street has a generator. Through this can, its 240 volts come out at the top as %s." % PowerLoops.volts()}),
		_a("test", "bushing", "meter", "Test that it's dead", "Now test the high side of the can. Is it dead?", {"needs": ["take", "tester"], "safe": ["ppe"], "harm": BARE, "read": "0 V on the can, and the tester still finds the line. It's dead", "why": "The live side first, then here, then the live side once more. Now you know it's the can that's dead, and not the tester.", "check": "It tested dead"})] + more + [
		_ground_can(j, ["test"], "If anything makes it live now, the current goes to ground and not through you."),
		_a("down", "can", "hold", "Unbolt it and lower it", "Unbolt the old can, take the ground off it and lower it on the winch.", {"needs": ["take"], "safe": ["apart", "test", "ground", "ppe"], "harm": LIVE, "bare": BARE, "why": "It's over three hundred pounds of steel and oil.", "fx": func() -> void:
			t.gone("can")
			t.gone("ground")}),
		_a("up", "can", "hold", "Hang the new can", "Hang the new one, bolt it and connect it: ground, house wires, then the high side.", {"needs": ["down"], "safe": ["ppe"], "harm": BARE, "part": part, "check": "New transformer up", "fx": func() -> void: _can_up(j.pole, false, 50.0 if part == "can_50" else 25.0)}),
		_a("link", "cutout", "hands", "Tag off, new link in", "Take your tag off, and put a new link in the tube.", {"needs": ["up"], "safe": ["ppe"], "harm": BARE, "part": "link_10", "check": "Tag off and new link in", "fx": func() -> void:
			t.gone("tag")
			_tube(j.pole, CUT, false)}),
		_a("shut", "cutout", "stick", "Close it", "Close the cutout with the stick, in one swing.", {"needs": ["link"], "safe": ["ppe"], "harm": [20, "Closed a cutout without gloves or suit"], "check": "The houses have power", "say": "A hum, and the lights come on along the street.", "fx": func() -> void:
			_tube(j.pole, CUT, true)
			_back()}),
		_a("volts", "house", "meter", "Measure the house side", "Measure what the houses are getting.", {"needs": ["shut"], "safe": ["ppe"], "harm": [12, "Measured live wires without gloves"], "read": "121 V and 121 V, 242 V across. Good", "check": "House voltage measured", "why": "A can has taps inside. On the wrong one, everybody's bulbs burn out by Friday."}),
		_call("tell", "Call operations: power is back", "Tell operations they're back on, and what's up there now.", "Operations: customers restored. The new can is on the map.", {"needs": ["shut"], "skip": [4, "Never told operations"]})]


func _tagged(pole: int) -> void:
	_tube(pole, CUT, false, true)
	t.piece("tag", PowerModels.tag, _by(_at_pole(pole), CUT + Vector3(0, -0.12, -0.1)))


func _begin_tx_dead(j: Dictionary) -> void:
	_out(j, [], [g.tx_of_pole(j.pole)])
	_pole_where(j, ["cutout", "can", "house", "bushing"])
	j.acts = [GEAR,
		_a("see", "can", "look", "Look at the transformer", "Look up at the transformer.", {"why": "The sides are pushed out and oil has run down them. Something burned inside.", "say": "The can is swollen, and oil has run down its side.", "know": "The can is swollen and has lost oil"})] + _change(j, "can_25", ["see"], true, [
		_a("ohms", "bushing", "meter", "Test the windings", "It's dead and cut loose at both ends. Now test the windings.", {"needs": ["apart", "test"], "safe": ["ppe"], "harm": BARE, "read": "0.3 ohms, where there should be 40. The winding is burned through", "know": "The winding is shorted: 0.3 ohms", "why": "If it were just the fuse, a new link would fix it. This would blow every one you put in.", "skip": [6, "Changed the can without testing it"]})])


func _build_tx_dead(j: Dictionary) -> void:
	_loose(j, true, false)
	_pole_things(j.pole)


func _begin_tx_over(j: Dictionary) -> void:
	_pole_where(j, ["cutout", "can", "house", "bushing"])
	j.acts = [GEAR,
		_a("volts0", "house", "meter", "Measure the house side", "Go up and measure what the houses get.", {"read": "105 V and 106 V, 211 V across, 145 A. The can is rated for 104 A", "know": "105 volts at 145 amps on a can rated for 104", "safe": ["ppe"], "harm": [12, "Measured live wires without gloves"], "why": "Both legs are low, so the neutral isn't the problem. Then check the amps: is it overloaded?"})] + _change(j, "can_50", ["volts0"], false)


func _build_tx_over(j: Dictionary) -> void:
	_loose(j, false, true)
	_pole_things(j.pole)


# ---------------------------------------------------------------- one house

func _begin_neutral(j: Dictionary) -> void:
	var o := Vector3(g.drops[j.drop * 4 + 1], g.pole_at(j.pole).y, g.drops[j.drop * 4 + 3])
	j.where = {"meter": o, "socket": o, "joint": g.pole_at(j.pole)}
	j.acts = [GEAR,
		_a("legs", "meter", "meter", "Measure the two legs", "Measure at the house's meter: each leg to the neutral, then across.", {"read": "88 V and 152 V, and 240 V across. The neutral is gone", "know": "88 and 152 volts: the neutral is loose", "why": "Together they still add up to 240. With no neutral, the two halves of the house split it between them, and the small loads get the most."}),
		_a("pull", "meter", "hands", "Pull the meter", "Pull the meter: 152 volts is killing everything they own.", {"needs": ["legs"], "safe": ["ppe"], "harm": [20, "Pulled a meter without gloves"], "why": "Straight out, with the big breaker off. Now the house is dark, and safe.", "check": "House cut off while the neutral was loose", "fx": func() -> void: t.piece("meter", PowerModels.house_meter.bind(false), j.wall)}),
		_a("see", "joint", "look", "Look at the joint", "Follow the wire back to the pole, and look at its joints.", {"needs": ["legs"], "why": "Three wires go to a house, and three joints hold them here. One is green and black.", "say": "One of the three joints is burned.", "know": "A joint at the pole is burned"}),
		_a("fix", "joint", "hold", "Redo the joints", "Cut the old joints out and press new ones on, the neutral first.", {"needs": ["see"], "safe": ["ppe"], "harm": [25, "Worked on live house wires without gloves"], "part": "connector", "why": "Neutral on first, off last. Always.", "check": "New joints at the pole", "fx": func() -> void: t.piece("joint", PowerModels.connector.bind(true), _by(_at_pole(j.pole), Vector3(0.12, 8.66, -0.24)))}),
		_a("socket", "socket", "meter", "Measure at the socket", "Before the meter goes back, measure in its socket.", {"needs": ["fix", "pull"], "read": "121 V and 121 V, 242 V across. Good", "check": "The house gets 121 volts on both legs"}),
		_a("back", "meter", "hands", "Put the meter back", "Put the meter back and close its ring.", {"needs": ["socket"], "check": "Meter back in", "fx": func() -> void: t.piece("meter", PowerModels.house_meter.bind(true), j.wall)}),
		_call("tell", "Call operations: the house is back", "Tell operations, and that they should call about the TV.", "Operations: noted. Claims will call them.", {"needs": ["back"], "skip": [4, "Never told operations"]})]


func _build_neutral(j: Dictionary) -> void:
	# The wall under the place where the wire meets the house.
	var o := Vector3(g.drops[j.drop * 4 + 1], g.drops[j.drop * 4 + 2], g.drops[j.drop * 4 + 3])
	var from := g.pole_at(j.pole) + Vector3(0, 1.0, 0)
	var to := Vector3(o.x, from.y, o.z)
	var dir := (to - from).normalized()
	var space: PhysicsDirectSpaceState3D = t.game.main.world.get_world_3d().direct_space_state
	var wall := Transform3D(Basis.looking_at(-dir, Vector3.UP), Vector3(o.x, g.pole_at(j.pole).y, o.z))
	for y: float in [4.0, 3.0, 2.2, 1.6]:
		var a := Vector3(o.x, g.pole_at(j.pole).y + y, o.z) - dir * 5.0
		var q := PhysicsRayQueryParameters3D.create(a, a + dir * 9.0, 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and absf(hit.normal.y) < 0.3:
			var n := Vector3(hit.normal.x, 0, hit.normal.z).normalized()
			wall = Transform3D(Basis.looking_at(n, Vector3.UP), hit.position + n * 0.06)
			break
	wall.origin = t.ground(wall.origin + wall.basis * Vector3(0, 0, -0.5)) + wall.basis * Vector3(0, 0, 0.5)
	j.wall = wall
	j.where.meter = wall.origin
	j.where.socket = wall.origin
	t.piece("meter", PowerModels.house_meter.bind(true), wall)
	t.piece("joint", PowerModels.connector.bind(false), _by(_at_pole(j.pole), Vector3(0.12, 8.66, -0.24)))
	t.thing("meter", "Electric meter", _by(wall, Vector3(0, 1.53, -0.12)), Vector3(0.22, 0.24, 0.16))
	t.thing("socket", "Meter socket", _by(wall, Vector3(0, 1.32, -0.09)), Vector3(0.24, 0.16, 0.12))
	t.thing("joint", "Joints of the house wire", _by(_at_pole(j.pole), Vector3(0.14, 8.64, -0.26)), Vector3(0.36, 0.24, 0.2), true)


# ---------------------------------------------------------------- a street

func _fuse_pole(pole: int, open: bool) -> void:
	t.hide_("line_fuse", g.pole_at(pole))
	t.piece("bracket", func(k: Dictionary) -> void: Hardware.box(k, "galv", Transform3D(Basis.IDENTITY, Vector3(0.285, 10.29, 0.135)), Vector3(0.335, 0.04, 0.035)), _at_pole(pole))
	_tube(pole, TAPCUT, not open)


func _tap_tag(pole: int) -> void:
	_tube(pole, TAPCUT, false, true)
	t.piece("tag", PowerModels.tag, _by(_at_pole(pole), TAPCUT + Vector3(0, -0.12, -0.1)))


## The way from one pole to the next, seen from the street: looking at the span from its side.
func _span_frame(a: int, b: int, share: float, y: float) -> Transform3D:
	var p := g.pole_at(a).lerp(g.pole_at(b), share)
	return Transform3D(Basis.looking_at(g.pole_front(a), Vector3.UP), p + Vector3(0, y, 0))


func _begin_tree(j: Dictionary) -> void:
	j.sec = sec_at(j.pole)
	j.span = _span_of(j.sec)
	_out(j, [j.sec], [])
	# The wire is tested at the pole and the limb lies 4.6 m along: the truck stands for both.
	var there := g.on_pole(j.span[0], Vector3(0, 9.0, -0.13)) + (g.pole_at(j.span[1]) - g.pole_at(j.span[0])).normalized() * 2.3
	j.where = {"cutout": g.pole_at(j.pole), "limb": there, "wire": there}
	var by := g.pole_name(j.span[0])
	j.acts = [GEAR,
		_a("see", "cutout", "look", "Look at the fuse", "Look up at the fuse where this street branches off the main line.", {"say": "The fuse tube hangs open.", "know": "The street's own fuse is open", "why": "The main street is lit and this one is dark, so the problem is past this fuse."}),
		_a("take", "cutout", "stick", "Take the tube out and tag it", "Lift the tube out with the stick and hang your tag there.", {"needs": ["see"], "safe": ["ppe"], "harm": [20, "Worked on a cutout without gloves or suit"], "why": "You're about to be out of sight of it. The tag says nobody closes this but you.", "check": "Fuse out and tagged", "fx": func() -> void: _tap_tag(j.pole)}),
		_a("limb", "limb", "look", "Look at the wires", "Follow the line down the street until you see why.", {"needs": ["see"], "place": by, "say": "There's a limb across the wires.", "know": "There's a limb across the wires", "why": "Drive slowly and look up."}),
		_a("test", "wire", "meter", "Test that the line is dead", "From the bucket: test the line.", {"needs": ["take", "limb"], "safe": ["ppe"], "harm": BARE, "place": by, "read": "Tester works. On the line: no voltage", "why": "The fuse is out, but it could still be live: somebody's generator, or another line you don't know about.", "check": "The line tested dead"}),
		_a("ground", "wire", "stick", "Ground the line", "Ground it: the neutral end first, then the line.", {"needs": ["test"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The line was grounded", "fx": func() -> void: t.piece("ground", PowerModels.clamp_.bind(Vector3(0, -2.4, 0)), _by(_span_frame(j.span[0], j.span[1], 0.0, 0.0), Vector3(0.5, 11.95, -0.13)))}),
		_a("cut", "limb", "hold", "Saw it and drop it", "Cut the limb into pieces and let it down.", {"needs": ["limb"], "safe": ["take", "test", "ground", "ppe"], "harm": [PowerTrade.SHOCK, "Took hold of a limb that lay on a live line"], "bare": BARE, "place": by, "why": "Green wood carries current.", "check": "Limb off the wires", "fx": func() -> void: t.gone("limb")}),
		_a("unground", "wire", "stick", "Take the ground off", "Take the ground off: the line first, the neutral last.", {"needs": ["cut", "ground"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The ground is off", "why": "If you close it with the ground still on, the main line goes dark too.", "fx": func() -> void: t.gone("ground")}),
		_a("link", "cutout", "hands", "Tag off, new link in", "Back to the fuse. Take your tag off and put a new 40 amp link in.", {"needs": ["unground", "take"], "safe": ["ppe"], "harm": BARE, "part": "link_40", "check": "New 40 amp link in", "place": g.pole_name(j.pole), "fx": func() -> void:
			t.gone("tag")
			_tube(j.pole, TAPCUT, false)}),
		_a("shut", "cutout", "stick", "Close it", "Close it with the stick, in one swing.", {"needs": ["link"], "safe": ["ppe"], "harm": [20, "Closed a cutout without gloves or suit"], "check": "The street has power", "say": "The street comes on, house by house.", "place": g.pole_name(j.pole), "fx": func() -> void:
			_tube(j.pole, TAPCUT, true)
			_back()}),
		_call("tell", "Call operations: the street is back", "Tell operations the street is back.", "Operations: all the meters down there are answering again.", {"needs": ["shut"], "skip": [4, "Never told operations"]})]


func _build_tree(j: Dictionary) -> void:
	_fuse_pole(j.pole, true)
	_pole_things(j.pole, TAPCUT)
	var way := (g.pole_at(j.span[1]) - g.pole_at(j.span[0])).normalized()
	var at := _span_frame(j.span[0], j.span[1], 0.0, 0.0)
	at.origin += way * 4.6 + Vector3(0, 11.45, 0)
	t.piece("limb", PowerModels.limb, Transform3D(at.basis * Basis(Vector3.UP, 0.9), at.origin))
	t.thing("limb", "Limb in the wires", at, Vector3(2.6, 1.1, 1.6), true, {"arm": 3.4})
	t.thing("wire", "High wire, %s" % g.pole_name(j.span[0]), Transform3D(at.basis, g.on_pole(j.span[0], Vector3(0, 11.9, -0.13))), Vector3(1.6, 0.35, 0.3), true)


func _begin_wire_down(j: Dictionary) -> void:
	j.sec = sec_at(j.pole)
	j.span = _span_of(j.sec)
	var a: int = j.span[0]
	var b: int = j.span[1]
	var by := g.pole_name(a)
	var key := "%d-%d" % [a, b]
	var top := g.on_pole(a, Vector3(0, 11.9, -0.13))
	j.where = {"cutout": g.pole_at(j.pole), "wire": top, "end": g.pole_at(a), "people": g.pole_at(a), "down": g.pole_at(a)}
	j.at = g.pole_at(a)
	j.spot = "%s, %s" % [by, g.street(int(g.poles[a * PowerGrid.POLE + 5]))]
	g.set_cut(key, "0")
	t.game.main.world.relight(g.key(g.pole_at(a)), true)
	t.undo(func() -> void:
		g.set_cut(key, "")
		t.game.main.world.relight(g.key(g.pole_at(a)), true))
	var down_wire := func() -> void:
		t.gone("fallen")
		g.set_cut(key, "")
		t.game.main.world.relight(g.key(g.pole_at(a)), true)
	j.acts = [GEAR,
		_a("see", "down", "look", "Look, and keep away", "Look at the wire from here. Don't go near it.", {"why": "The houses still have lights, so this line never tripped. The wire on the road is live, %s volts, and so is the ground around it." % PowerLoops.volts(), "say": "The wire hums on the asphalt. It's LIVE.", "know": "The wire is live: the houses still have light"}),
		_a("people", "people", "hands", "Set up the barrier", "Get the people back and set up the barrier.", {"needs": ["see"], "why": "Thirty feet. Shuffle, don't stride: there may be a thousand volts between your feet.", "check": "People kept back", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, j.barrier)}),
		_call("ask", "Call operations: I'm opening the fuse", "Tell operations what's down and what you're going to open.", "Operations: understood. Nobody closes anything on that feeder until you call. The clearance is yours.", {"needs": ["see"], "check": "Operations gave you the clearance"}),
		_a("take", "cutout", "stick", "Open it, take the tube and tag it", "Go to the fuse of this street. Open it with the stick, take the tube out and tag it.", {"needs": ["ask"], "safe": ["ppe"], "harm": [20, "Opened a cutout without gloves or suit"], "place": g.pole_name(j.pole), "why": "Dry asphalt barely conducts, so there wasn't enough current to blow it. That's why a wire on a road can lie there live for an hour.", "check": "Fuse open and tagged", "fx": func() -> void:
			_tap_tag(j.pole)
			_out(j, [j.sec], [])}),
		_a("test", "wire", "meter", "Test that the line is dead", "Back at the wire: go up and test the line on the pole.", {"needs": ["take"], "safe": ["ppe"], "harm": BARE, "place": by, "read": "Tester works. On the line: no voltage", "check": "The line tested dead", "why": "You opened a fuse two streets away. Was it the right one?"}),
		_a("ground", "wire", "stick", "Ground the line", "Ground it: the neutral end first, then the line.", {"needs": ["test"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The line was grounded", "fx": func() -> void: t.piece("ground", PowerModels.clamp_.bind(Vector3(0, -2.4, 0)), Transform3D(_at_pole(a).basis, g.on_pole(a, Vector3(-0.5, 11.95, -0.13))))}),
		_a("burn", "end", "hands", "Pick up the end", "Now you can pick up the end. Look at it.", {"needs": ["see"], "safe": ["take", "test", "ground", "ppe"], "bare": BARE, "harm": [PowerTrade.SHOCK, "Went up to a live wire on the ground"], "place": by, "say": "The end is melted. Half a splice is still hanging on it.", "know": "A splice in the line let go", "why": "A clean break means a car or a tree. Melted means a bad splice."}),
		_a("splice", "wire", "hold", "Splice it and pull it up", "Splice a new piece in, pull the wire up and tie it to its insulator.", {"needs": ["burn"], "safe": ["test", "ground", "ppe"], "harm": LIVE, "bare": BARE, "part": "line_splice", "place": by, "why": "The harder the wire pulls, the harder the splice grips. Brush the wire first: nobody did last time.", "check": "Wire back up", "fx": down_wire}),
		_a("unground", "wire", "stick", "Take the ground off", "Take the ground off: the line first, the neutral last.", {"needs": ["splice", "ground"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The ground is off", "fx": func() -> void: t.gone("ground")}),
		_a("link", "cutout", "hands", "Tag off, new link in", "Back to the fuse. Take your tag off and put a new link in the tube.", {"needs": ["unground"], "safe": ["ppe"], "harm": BARE, "part": "link_40", "place": g.pole_name(j.pole), "check": "New 40 amp link in", "fx": func() -> void:
			t.gone("tag")
			_tube(j.pole, TAPCUT, false)}),
		_a("shut", "cutout", "stick", "Close it", "Close it with the stick, in one swing.", {"needs": ["link"], "safe": ["ppe"], "harm": [20, "Closed a cutout without gloves or suit"], "place": g.pole_name(j.pole), "check": "The street has power", "fx": func() -> void:
			_tube(j.pole, TAPCUT, true)
			_back()}),
		_call("tell", "Call operations: clearance back", "Give the clearance back to operations.", "Operations: clearance returned. All meters answer.", {"needs": ["shut"], "check": "Clearance given back"})]


func _build_wire_down(j: Dictionary) -> void:
	var a: int = j.span[0]
	var b: int = j.span[1]
	_fuse_pole(j.pole, false)
	_pole_things(j.pole, TAPCUT)
	var f := _at_pole(a)
	var way := g.pole_at(b) - g.pole_at(a)
	var out := g.pole_front(a)
	var end := t.ground(g.pole_at(a) + way * 0.30 + out * 3.4 + Vector3(0, 0.4, 0))
	var end2 := t.ground(g.pole_at(a) + way * 0.55 + out * 1.0 + Vector3(0, 0.4, 0))
	t.piece("fallen", func(k: Dictionary) -> void:
		for q: Array in [[g.on_pole(a, Vector3(0, 11.98, -0.13)), end, 0.16], [g.hooks(b, false)[0], end2, 0.3]]:
			var pts := []
			var r := []
			var p: Vector3 = q[0]
			var e: Vector3 = q[1]
			var mid := t.ground(p.lerp(e, 0.62) + Vector3(0, -p.y + g.pole_at(a).y + 0.5, 0)) + Vector3(0, 0.02, 0)
			for n in 13:
				var u := float(n) / 12.0
				var x := p.lerp(mid, u)
				x.y = lerpf(p.y, mid.y, 1.0 - pow(1.0 - u, 1.7))
				pts.append(x)
				r.append(0.02)
			for n in range(1, 7):
				var u := float(n) / 6.0
				var x := mid.lerp(e, u) + out * sin(u * 7.0) * 0.35
				pts.append(t.ground(x + Vector3(0, 0.3, 0)) + Vector3(0, 0.016, 0))
				r.append(0.02)
			Hardware.tube(k, "bare", pts, r, 6), Transform3D.IDENTITY)
	j.barrier = Transform3D(Basis.looking_at(way.normalized(), Vector3.UP), t.ground(g.pole_at(a) - way.normalized() * 6.0 - out * 0.4 + Vector3(0, 0.4, 0)))
	t.thing("down", "Wire on the road", Transform3D(f.basis, end + Vector3(0, 0.15, 0)), Vector3(3.0, 0.5, 1.6), false, {"far": true})
	t.thing("end", "End of the wire", Transform3D(f.basis, end + Vector3(0, 0.42, 0)), Vector3(0.7, 0.35, 0.5))
	t.thing("people", "Sidewalk", _by(j.barrier, Vector3(0, 0.7, 0)), Vector3(1.0, 1.2, 0.8), false, {"arm": 3.2})
	t.thing("wire", "High wire, %s" % g.pole_name(a), Transform3D(f.basis, g.on_pole(a, Vector3(0, 11.9, -0.13))), Vector3(1.6, 0.35, 0.3), true)


# ---------------------------------------------------------------- reclosers

const PANEL := Vector3(0, 3.1, -0.42)


func _panel_things(pole: int) -> void:
	var f := _at_pole(pole)
	t.piece("panel", PowerModels.recloser_panel, _by(f, PANEL))
	t.thing("panel", "Recloser panel, %s" % g.pole_name(pole), _by(f, PANEL + Vector3(0, 0.12, -0.03)), Vector3(0.44, 0.44, 0.08), true)
	t.thing("battery", "Battery", _by(f, PANEL + Vector3(0, -0.24, -0.06)), Vector3(0.34, 0.22, 0.14), true)
	t.thing("handle", "Yellow handle", _by(f, Vector3(0, 9.08, -0.58)), Vector3(0.26, 0.22, 0.2), true)


func _begin_recloser(j: Dictionary) -> void:
	j.sec = sec_at(j.pole)
	_out(j, [j.sec], [])
	_pole_where(j, ["panel", "battery", "handle"])
	j.acts = [GEAR,
		_a("read", "panel", "hands", "Read the panel", "Go up to the recloser's panel and read it.", {"why": "It keeps a record of what it saw and how often it tried.", "say": "LOCKOUT. 4 trips, 610 A on C. BATTERY LOW.", "know": "Locked out after four trips, 610 amps, and its battery is low"}),
		_a("volts", "battery", "meter", "Measure the battery", "Measure its battery.", {"needs": ["read"], "read": "9.1 V on a 24 V battery. It can't close with that", "know": "9.1 volts on a 24 volt battery", "why": "It closes with a magnet, and the magnet runs off this battery."}),
		_call("ask", "Call operations: is the line clear?", "Ask operations: has the line been walked?", "Operations: two crews walked it. One scorched insulator, nothing on the wires. You can close when it's ready.", {"needs": ["read"], "check": "The line beyond it was walked before closing", "why": "It opened for something. Lightning is gone in a blink. A wire on a school fence isn't."}),
		_a("fix", "battery", "hold", "Change the battery", "Take out the old battery and put in a new one.", {"needs": ["volts"], "part": "battery_24", "check": "New battery in"}),
		_a("volts2", "battery", "meter", "Measure the new one", "Measure the new one with the charger on.", {"needs": ["fix"], "read": "27.2 V, and charging", "skip": [5, "Never measured the new battery"]}),
		_a("shut", "panel", "hands", "Press CLOSE", "Press CLOSE.", {"needs": ["fix", "ask"], "say": "A bang overhead. The panel shows CLOSED.", "check": "Recloser closed", "fx": func() -> void: _back()}),
		_a("amps", "panel", "meter", "Read the amps", "Watch the amps for a minute.", {"needs": ["shut"], "read": "A 214, B 208, C 219 A, and falling. Good", "skip": [6, "Walked off without watching the load"], "why": "Everybody's refrigerators start at once after an outage. It should come back down."}),
		_call("tell", "Call operations: it's closed", "Tell operations it's closed, with AUTO on.", "Operations: we see it. Thank you.", {"needs": ["shut"], "skip": [4, "Never told operations"]})]


func _build_recloser(j: Dictionary) -> void:
	_panel_things(j.pole)


func _begin_pole_hit(j: Dictionary) -> void:
	j.sec = sec_at(j.pole)
	j.span = _span_of(j.sec)
	j.recloser = j.pole
	j.pole = j.span[0]
	_out(j, [j.sec], [])
	j.at = g.pole_at(j.pole)
	j.spot = "%s, %s" % [g.pole_name(j.pole), g.street(int(g.poles[j.pole * PowerGrid.POLE + 5]))]
	var by := g.pole_name(j.pole)
	var there := g.pole_name(j.recloser)
	var r := g.pole_at(j.recloser)
	j.where = {"panel": r, "handle": r, "battery": r, "car": j.at, "people": j.at, "stump": j.at, "line": j.at, "top": j.at}
	j.acts = [GEAR,
		_a("see", "car", "look", "Look, and keep away", "Look at the car from here. Don't go near it.", {"why": "The top of the pole is hanging in its own wires, over the car. Shout to the driver: stay inside, hands in your lap.", "say": "The driver waves. The wires are on the roof.", "know": "The driver is OK, and has to stay in the car"}),
		_a("people", "people", "hands", "Set up the barrier", "Set up the barrier, and keep the firefighters behind it too.", {"needs": ["see"], "check": "People kept back", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, j.barrier)}),
		_call("ask", "Call operations: what opened?", "Ask operations what has opened, and for the clearance.", "Operations: the recloser at %s, lockout, 2,300 amps, B to ground. Nobody touches it but you. The clearance is yours." % there, {"needs": ["see"], "check": "Operations gave you the clearance"}),
		_a("pull", "handle", "stick", "Pull the yellow handle down", "Go to the recloser. Pull its yellow handle down with the stick.", {"needs": ["ask"], "safe": ["ppe"], "harm": [20, "Worked on a recloser without gloves or suit"], "place": there, "why": "With it down, it can't close: not by itself, not by radio."}),
		_a("tag", "panel", "hands", "AUTO off, and hang the tag", "On its panel: AUTO off, HOT LINE TAG on, and your own tag on the door.", {"needs": ["ask"], "place": there, "check": "Recloser held open and tagged", "fx": func() -> void: t.piece("tag", PowerModels.tag, _by(_at_pole(j.recloser), PANEL + Vector3(0.12, -0.02, -0.05)))}),
		_a("test", "line", "meter", "Test all three wires", "Back at the pole: test the three wires.", {"needs": ["pull", "tag"], "safe": ["ppe"], "harm": BARE, "place": by, "read": "Tester works. A, B and C: no voltage", "check": "The wires tested dead"}),
		_a("ground", "line", "stick", "Ground all three", "Ground them: the neutral end first, then each wire.", {"needs": ["test"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The wires were grounded", "fx": func() -> void: t.piece("ground", PowerModels.clamp_.bind(Vector3(0.2, -2.0, 0)), j.hang)}),
		_call("free", "Tell the firefighters: it's dead", "Tell the firefighters they can get the driver out.", Maps.yours("Engine") + ": thank you. She is out, and walking.", {"needs": ["see"], "safe": ["pull", "test", "ground"], "harm": [PowerTrade.SHOCK, "Sent firefighters under wires that weren't proven dead"], "who": Maps.yours("Engine") + ", on the scene", "check": "The driver is out", "fx": func() -> void: t.gone("car")}),
		_a("clear", "stump", "hold", "Cut the old pole down", "Hold the wires on the boom, and cut the old pole away.", {"needs": ["free"], "place": by, "fx": func() -> void: t.gone("broken")}),
		_call("crane", "Call operations: send a pole", "Ask operations for the crane truck with a new pole.", "Operations: here it is. A 45-foot pole, set six and a half feet deep, dressed and ready.", {"needs": ["clear"]}),
		_a("set", "stump", "hold", "Tamp the pole in", "Fill in around the new pole and tamp it hard.", {"needs": ["crane"], "place": by, "check": "New pole up", "why": "A tenth of its length plus two feet goes into the ground.", "fx": func() -> void: _stand(j, true)}),
		_a("tie", "top", "hold", "Tie the wires in", "Lift the wires onto their insulators and tie them in.", {"needs": ["set"], "safe": ["ground", "ppe"], "harm": LIVE, "bare": BARE, "place": by, "part": "line_splice", "check": "Wires back on their insulators", "why": "The one that broke gets a splice.", "fx": func() -> void: _rehang(j)}),
		_a("unground", "top", "stick", "Take the grounds off", "Take the grounds off: the wires first, the neutral last.", {"needs": ["tie"], "safe": ["ppe"], "harm": BARE, "place": by, "check": "The grounds are off", "fx": func() -> void: t.gone("ground")}),
		_a("push", "handle", "stick", "Push the handle up", "Back to the recloser. Push its handle up.", {"needs": ["unground"], "place": there}),
		_a("shut", "panel", "hands", "Tag off, and CLOSE", "Take your tag off, turn AUTO on, and press CLOSE.", {"needs": ["push"], "place": there, "say": "A bang overhead. Half the town lights up.", "check": "Everybody has power", "fx": func() -> void:
			t.gone("tag")
			_back()}),
		_a("amps", "panel", "meter", "Read the amps", "Watch the amps for a minute.", {"needs": ["shut"], "place": there, "read": "A 312, B 305, C 309 A, and falling. Good", "skip": [6, "Walked off without watching the load"]}),
		_call("tell", "Call operations: clearance back", "Give the clearance back to operations.", "Operations: clearance returned. Good work.", {"needs": ["shut"], "check": "Clearance given back"})]


func _spans_at(pole: int) -> Array:
	var out := []
	for i in g.n_poles:
		var n := int(g.poles[i * PowerGrid.POLE + 9])
		if n >= 0 and (i == pole or n == pole):
			out.append("%d-%d" % [i, n])
	return out


func _stand(j: Dictionary, on: bool) -> void:
	for q: String in g.pole_parts(j.pole):
		t.game.main.world.set_shown(q, g.pole_at(j.pole), on)


func _rehang(j: Dictionary) -> void:
	for q: String in _spans_at(j.pole):
		g.set_cut(q, "")
	var w: World = t.game.main.world
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		w.relight(g.key(g.pole_at(j.pole)) + d, true)
	t.gone("slack")


func _build_pole_hit(j: Dictionary) -> void:
	_panel_things(j.recloser)
	var f := _at_pole(j.pole)
	_stand(j, false)
	t.undo(func() -> void:
		_stand(j, true)
		_rehang(j))
	for q: String in _spans_at(j.pole):
		g.set_cut(q, "all")
	var w: World = t.game.main.world
	for d: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		w.relight(g.key(f.origin) + d, true)
	t.piece("broken", PowerModels.broken_pole, f)
	# The wires, from the poles on both sides to the top that hangs in them.
	var lean := Basis(Vector3(0, 0, 1), -0.42) * Basis(Vector3(1, 0, 0), -0.12)
	var foot := Vector3(0.45, 0.55, -0.1)
	j.hang = _by(f, foot + lean * Vector3(-0.17, 9.7, -0.45))
	t.piece("slack", func(k: Dictionary) -> void:
		for q: String in _spans_at(j.pole):
			var ends := q.split("-")
			var o := int(ends[0]) if int(ends[1]) == j.pole else int(ends[1])
			var far := g.hooks(o, g.three(o))
			var near := [-1.1, -0.45, 1.1].map(func(z: float) -> Vector3: return f * (foot + lean * Vector3(-0.17, 10.05, z)))
			if g.pole_front(o).dot(g.pole_front(j.pole)) < -0.3:
				far.reverse()
			for n in far.size():
				_slack(k, far[n], near[n], 0.05)
			for y: float in [9.45, 8.7, 7.2]:
				_slack(k, g.pole_at(o) + g.pole_front(o) * 0.2 + Vector3(0, y, 0), f * (foot + lean * Vector3(0, y - 0.8, -0.2)), 0.05), Transform3D.IDENTITY)
	var park := Transform3D(f.basis * Basis(Vector3.UP, 1.25), t.ground(f * Vector3(-1.9, 0.6, -0.9)))
	var car := MeshInstance3D.new()
	car.mesh = Vehicles.mesh("sedan")
	t.root.add_child(car)
	car.global_transform = park
	t.pieces.car = car
	var side := f.basis.x
	j.barrier = Transform3D(Basis.looking_at(side, Vector3.UP), t.ground(f.origin + side * 7.0 + Vector3(0, 0.5, 0)))
	t.thing("car", "Car under the wires", _by(park, Vector3(0, 0.8, 0)), Vector3(1.9, 1.5, 4.4), false, {"far": true})
	t.thing("people", "Sidewalk", _by(j.barrier, Vector3(0, 0.7, 0)), Vector3(1.0, 1.2, 0.8), false, {"arm": 3.2})
	t.thing("line", "Wires", j.hang, Vector3(1.8, 0.7, 0.6), true, {"arm": 3.8})
	t.thing("stump", "Foot of the pole", _by(f, Vector3(0, 0.75, 0)), Vector3(0.45, 1.3, 0.45))
	t.thing("top", "Crossarm", _by(f, Vector3(-0.1, 10.9, 0)), Vector3(0.3, 0.5, 2.4), true)
	(t.things.top as Usable).collision_layer = 0
	t.act_of("set").fx = func() -> void:
		_stand(j, true)
		t.things.top.collision_layer = Usable.LAYER
		t.things.line.collision_layer = 0


static func _slack(k: Dictionary, a: Vector3, b: Vector3, sag: float) -> void:
	var pts := []
	var r := []
	for n in 11:
		var u := n / 10.0
		pts.append(a.lerp(b, u) - Vector3(0, 4.0 * sag * a.distance_to(b) * u * (1.0 - u), 0))
		r.append(0.012)
	Hardware.tube(k, "black", pts, r, 5)


# ---------------------------------------------------------------- moving load

func _begin_tie(j: Dictionary) -> void:
	var tie: Dictionary = g.ties[j.tie]
	j.sec = _source(j.tie)
	j.recloser = int(g.secs[j.sec].pole)
	var from := g.feeder_of(j.sec)
	var to: String = g.feeders[int(tie.b)].id if g.feeders[int(tie.a)].id == from else g.feeders[int(tie.a)].id
	var a := g.pole_at(j.pole)
	var r := g.pole_at(j.recloser)
	var there := g.pole_name(j.recloser)
	j.where = {"lock": a, "handle_bar": a, "amps": a, "panel": r, "battery": r, "handle": r}
	j.acts = [GEAR,
		_call("load", "Call operations: how much load?", "Ask operations what both feeders are carrying now.", "Operations: %s carries 226 amps, and the section you're moving takes 118. Together 344 of 400. Go ahead: the clearance is yours." % to, {"check": "The amps were added up first", "why": "A feeder is good for 400 amps. Over that, the breaker at the station opens and you've moved the outage instead of the load."}),
		_a("volts", "amps", "meter", "Compare the two sides", "At the tie switch: compare the two sides.", {"needs": ["load"], "read": "%s V and %s V, in step. OK to join them" % [PowerLoops.volts(-10), PowerLoops.volts(-30)], "why": "Both sides are live. They have to be the same phase on the same wire, or the switch explodes.", "check": "Both sides were compared"}),
		_a("lock", "lock", "hands", "Take the padlock off", "Take the padlock off the switch handle.", {"needs": ["volts"], "fx": func() -> void: t.gone("padlock")}),
		_a("close", "handle_bar", "hold", "Swing the switch closed", "Swing the switch closed, hard.", {"needs": ["lock"], "safe": ["ppe", "volts"], "harm": [30, "Closed a switch between two feeders without suit or test"], "why": "Close first, then open. For a minute both feed it, and nobody's clock blinks.", "check": "Tie closed", "say": "It slams shut. Both feeders are carrying the section now."}),
		_a("relock", "lock", "hands", "Lock it closed", "Lock it closed.", {"needs": ["close"], "check": "Switch locked", "fx": func() -> void: t.piece("padlock", PowerModels.padlock, _by(_at_pole(j.pole), Vector3(0.13, 1.06, -0.34)))}),
		_a("open", "panel", "hands", "Press OPEN", "Go to the recloser that fed it until now, and press OPEN.", {"needs": ["relock"], "place": there, "safe": ["close"], "harm": [30, "Opened the old way before the new one was closed, and put a neighborhood in the dark"], "why": "Don't leave both on for long: a fault now would take down two feeders.", "check": "The old feed is open", "say": "The panel shows OPEN. Every light stays on."}),
		_a("tag", "panel", "hands", "AUTO off, and hang the tag", "AUTO off, and hang the tag: NORMALLY CLOSED, NOW OPEN.", {"needs": ["open"], "place": there, "check": "It is tagged", "fx": func() -> void: t.piece("tag", PowerModels.tag, _by(_at_pole(j.recloser), PANEL + Vector3(0.12, -0.02, -0.05)))}),
		_a("zero", "panel", "meter", "Read the amps", "Read its amps. They should be zero.", {"needs": ["open"], "place": there, "read": "0 A on all three. The other feeder has it", "skip": [6, "Never checked that the load had moved"]}),
		_call("tell", "Call operations: the load is moved", "Tell operations it's done, and what's open now.", "Operations: %s at 344 amps. The station crew can start in the morning." % to, {"needs": ["tag"], "check": "Operations knows what's open and closed"})]


func _build_tie(j: Dictionary) -> void:
	_panel_things(j.recloser)
	var f := _at_pole(j.pole)
	t.piece("padlock", PowerModels.padlock, _by(f, Vector3(0.13, 1.06, -0.34)))
	t.thing("lock", "Padlock", _by(f, Vector3(0.12, 1.03, -0.34)), Vector3(0.14, 0.16, 0.1))
	t.thing("handle_bar", "Switch handle", _by(f, Vector3(0.42, 1.22, -0.30)), Vector3(0.42, 0.18, 0.16))
	t.thing("amps", "Tie switch", _by(f, Vector3(0, 10.45, -0.47)), Vector3(2.4, 0.5, 0.5), true)


# ---------------------------------------------------------------- the substation

func _begin_station_fan(j: Dictionary) -> void:
	var f := _yard(j.sub)
	for q: Array in [["gauge", Vector3(11.15, 1.4, 6)], ["fan", Vector3(9, 1.5, 4.0)], ["fan_breaker", Vector3(11.15, 1.4, 6)]]:
		j.where[q[0]] = f * q[1]
	j.acts = [GEAR,
		_call("gate", "Call operations: I'm in the yard", "Tell operations you're going in.", "Operations: logged in at the station. Arms down, and nothing long over your head.", {"why": "The bus over you is bare and carries %s volts. It can jump three feet." % PowerLoops.bus(), "check": "Operations knows you're in the yard"}),
		_a("temp", "gauge", "hands", "Read the gauges", "Read the gauges on the side of transformer 2.", {"say": "Winding 226 °F, oil 196. It trips at 240.", "know": "The winding is at 226 °F; it trips at 240", "why": "Two needles: the oil and the winding. The red ones mark the highest reading."}),
		_a("look", "fan", "look", "Look at the fans", "Look at the fans under the fins.", {"needs": ["temp"], "say": "One fan isn't turning. Its blades are brown.", "know": "One fan isn't turning", "why": "They come on at 175 °F. All of them should turn now."}),
		_a("amps", "fan_breaker", "meter", "Measure the fan circuits", "Measure the fan circuits in the box.", {"needs": ["look"], "read": "Circuit 1: 6.1 A. Circuit 2: 0 A, and 240 V waiting. The motor is open", "know": "240 volts reach the motor but no current flows"}),
		_a("off", "fan_breaker", "hands", "Open the breaker and lock it", "Open that fan's breaker and put your padlock and tag on it.", {"needs": ["amps"], "check": "The fan was locked out", "why": "They start on their own when it gets warm, and it's warm.", "fx": func() -> void: t.piece("tag", PowerModels.tag, _by(f, Vector3(11.2, 1.45, 6.28)) * Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))}),
		_a("fix", "fan", "hold", "Change the fan", "Unbolt the fan and bolt on the new one.", {"needs": ["look"], "safe": ["off"], "harm": [30, "Put hands in a fan that could start by itself"], "part": "fan", "check": "New fan in", "fx": func() -> void: t.piece("fan", PowerModels.fan.bind(true), _by(f, Vector3(9, 1.5, 4.03)))}),
		_a("on", "fan_breaker", "hands", "Lock off, breaker on", "Take your lock off and close the breaker.", {"needs": ["fix"], "check": "The lock is off", "fx": func() -> void: t.gone("tag"), "say": "The fan starts right away."}),
		_a("cool", "gauge", "hands", "Read the gauges again", "Wait, and read the gauges again.", {"needs": ["on"], "say": "Winding 205 °F, and going down.", "check": "The temperature is going down"}),
		_call("tell", "Call operations: it's cooling", "Tell operations it's cooling, and that you're leaving the yard.", "Operations: we see it. Close the gate behind you.", {"needs": ["cool"], "check": "Operations knows you left"})]


func _build_station_fan(j: Dictionary) -> void:
	var f := _yard(j.sub)
	t.piece("fan", PowerModels.fan.bind(false), _by(f, Vector3(9, 1.5, 4.03)))
	t.piece("gauge", PowerModels.gauge_panel, _by(f, Vector3(11.10, 1.45, 6)))
	var side := Transform3D(f.basis * Basis(Vector3.UP, -PI / 2.0), f * Vector3(11.24, 1.5, 6))
	t.thing("gauge", "Transformer 2, temperature", _by(side, Vector3(-0.2, 0.06, 0)), Vector3(0.36, 0.8, 0.14))
	t.thing("fan_breaker", "Fan breakers", _by(side, Vector3(0.22, 0.06, 0)), Vector3(0.36, 0.8, 0.14))
	t.thing("fan", "Cooling fan", _by(f, Vector3(9, 1.5, 3.96)), Vector3(0.8, 0.8, 0.2), false, {"far": true, "arm": 3.0})


# ---------------------------------------------------------------- buried cable

func _begin_cable(j: Dictionary) -> void:
	j.ring = _ring(j.tx)
	var r: Array = j.ring
	GearCloseup.ready([_pad_kind(r[0]), _pad_kind(r[1])], false, false)
	_out(j, [], [r[0], r[1], r[2]])
	var nm := r.map(func(q: int) -> String: return "cabinet %d" % (400 + q % 500))
	j.names = nm
	var p: Array = r.map(func(q: int) -> Vector3: return g.tx_at(q))
	j.where = {"a_door": p[0], "a_flag": p[0], "a_elbow": p[0], "a_thump": p[0], "b_door": p[1], "b_flag": p[1], "b_elbow": p[1], "c_door": p[2], "c_switch": p[2]}
	j.spots = [0.25, 0.5, 0.75].map(func(u: float) -> Vector3: return p[0].lerp(p[1], u))
	for n in 3:
		j.where["spot%d" % n] = j.spots[n]
	var hear := ["A dull knock, 38", "A hard thump underfoot, 94: it's here", "A dull knock, 41"]
	j.acts = [GEAR,
		_a("a_open", "a_door", "hands", "Unlock the cabinet", "Unlock %s and open its doors." % nm[0], {"why": "A five-sided bolt and a padlock. Inside, everything on the right is %s volts and everything on the left 120." % PowerLoops.volts(), "fx": func() -> void: _open_pad(j, 0)}),
		_a("a_flag", "a_flag", "hands", "Look at the fault indicator", "Look at the little window on the cable that leaves it.", {"needs": ["a_open"], "say": "RED. The fault current went through here.", "know": "The fault went past the first cabinet", "why": "It turns red when more than 450 amps have passed."}),
		_a("b_open", "b_door", "hands", "Unlock the cabinet", "Now %s, the next one along." % nm[1], {"needs": ["a_flag"], "place": nm[1], "fx": func() -> void: _open_pad(j, 1)}),
		_a("b_flag", "b_flag", "hands", "Look at the fault indicator", "Now check its window.", {"needs": ["b_open"], "place": nm[1], "say": "White. Nothing went through here.", "know": "It didn't reach the second, so it's between them", "why": "Red here and white there: the bad piece is in between."}),
		_call("ask", "Call operations: the cable between the two", "Tell operations which piece is bad, and ask for the clearance.", "Operations: agreed. The clearance is yours. The far end can be fed from the open point at %s." % nm[2], {"needs": ["b_flag"], "check": "Operations gave you the clearance"}),
		_a("b_pull", "b_elbow", "stick", "Pull the elbow and park it", "Pull the cable's elbow off here with the stick, park it, and tag it.", {"needs": ["ask"], "safe": ["ppe"], "harm": [25, "Pulled an elbow without gloves or suit"], "place": nm[1], "why": "An elbow is a plug for %s volts. Straight out, fast. Then onto the parking stand." % PowerLoops.volts(), "fx": func() -> void: _elbow(j, 1, false)}),
		_a("a_pull", "a_elbow", "stick", "Pull the elbow and park it", "Do the same at the other end, %s." % nm[0], {"needs": ["ask"], "safe": ["ppe"], "harm": [25, "Pulled an elbow without gloves or suit"], "place": nm[0], "check": "The bad cable is off at both ends and tagged", "fx": func() -> void: _elbow(j, 0, false)}),
		_a("switch", "c_switch", "stick", "Close the open point", "Go to %s and close the open point." % nm[2], {"needs": ["ask"], "safe": ["a_pull", "b_pull", "ppe"], "harm": [30, "Closed in on the bad cable"], "bare": BARE, "place": nm[2], "why": "The loop stays open here all year for a day like this. Now everybody is fed from the other side.", "check": "Everybody has power from the other side", "say": "The buildings light up. You can dig in peace.", "fx": func() -> void: _back()}),
		_a("test", "a_elbow", "meter", "Test that the cable is dead", "Back at %s: test the cable you took off." % nm[0], {"needs": ["a_pull", "b_pull"], "safe": ["ppe"], "harm": BARE, "place": nm[0], "read": "Tester works. On the cable: no voltage, and 0.05 megohm to ground", "check": "The cable was tested dead", "know": "The cable has 0.05 megohm to ground: it's failed"}),
		_a("thump", "a_thump", "hold", "Hook up the thumper", "Hook the thumper to the cable and start it.", {"needs": ["ask"], "safe": ["test", "ppe"], "harm": LIVE, "bare": BARE, "place": nm[0], "why": "Every six seconds it sends 12,000 volts down the cable. It bangs where the hole is.", "fx": func() -> void: t.piece("thumper", PowerModels.thumper, j.cart)})]
	for n in 3:
		j.acts.append(_a("hear%d" % n, "spot%d" % n, "meter", "Listen", ["Walk along the cable with the listener.", "Farther along.", "A little farther, to be sure."][n], {"needs": ["thump"], "read": hear[n] + "", "why": ["Put it on the ground and wait for the knock.", "Louder means closer.", "It has to get quieter again, or you haven't found the loudest spot."][n]}))
	j.acts += [
		_a("mark", "spot1", "hands", "Paint a cross", "Paint a cross where it was loudest.", {"needs": ["hear0", "hear1", "hear2"], "check": "Dig spot marked", "why": "Red paint is for electric lines, in every town in the country.", "fx": func() -> void: t.piece("paint", PowerModels.paint, Transform3D(Basis.IDENTITY, t.ground(j.spots[1] + Vector3(0, 0.5, 0))))}),
		_a("stop", "a_thump", "hands", "Stop it and ground the cable", "Stop the thumper, and ground the cable for the dig crew.", {"needs": ["mark"], "place": nm[0], "check": "Cable grounded for the dig crew", "why": "It stores a charge like a battery.", "fx": func() -> void: t.gone("thumper")}),
		_a("a_shut", "a_door", "hands", "Close and lock it", "Close and lock this cabinet.", {"needs": ["stop"], "place": nm[0], "fx": func() -> void: _shut_pad(j, 0)}),
		_a("b_shut", "b_door", "hands", "Close and lock it", "Now the other one.", {"needs": ["b_pull", "a_shut"], "place": nm[1], "check": "Cabinets locked", "why": "An open one can kill a child.", "fx": func() -> void: _shut_pad(j, 1)}),
		_call("tell", "Call operations: send the dig crew", "Tell operations where to dig, and what is open.", "Operations: the dig crew comes tomorrow. Everybody has power, so there's no rush.", {"needs": ["mark", "b_shut"], "check": "Dig crew ordered"})]


func _pad_kind(i: int) -> bool:
	return g.tx_kva(i) > 160.0


func _pad_front(i: int) -> Dictionary:
	var big := _pad_kind(i)
	return {"z": -0.80 if big else -0.40, "w": 0.88 if big else 0.44, "h": 1.2 if big else 0.72}


func _open_pad(j: Dictionary, n: int) -> void:
	var i: int = j.ring[n]
	t.piece("pad%d" % n, PowerModels.pad_open.bind(_pad_kind(i)), _at_tx(i))
	stand_in(i, true)
	_elbow(j, n, true)
	var q := _pad_front(i)
	t.piece("flag%d" % n, PowerModels.flag.bind(n == 0), _by(_at_tx(i), Vector3(-q.w * 0.2, 0.1 + q.h * 0.72, q.z - 0.02)))


## The open cabinet takes the place of the shut one in the street, or gives it back.
func stand_in(i: int, open: bool) -> void:
	var kind := "pad_three" if _pad_kind(i) else "pad_one"
	if open:
		t.hide_(kind, g.tx_at(i))
	else:
		t.game.main.world.set_shown(kind, g.tx_at(i), true)


func _shut_pad(j: Dictionary, n: int) -> void:
	stand_in(j.ring[n], false)
	for q: String in ["pad%d", "flag%d", "elbow%d", "other%d", "tag%d"]:
		t.gone(q % n)


func _elbow(j: Dictionary, n: int, on: bool) -> void:
	var i: int = j.ring[n]
	var q := _pad_front(i)
	var f := _at_tx(i)
	t.piece("elbow%d" % n, PowerModels.elbow.bind(on, q.h * 0.42), _by(f, Vector3(-q.w * (0.40 if on else 0.22), 0.1 + q.h * 0.52, q.z)))
	t.piece("other%d" % n, PowerModels.elbow.bind(true, q.h * 0.42), _by(f, Vector3(-q.w * 0.72, 0.1 + q.h * 0.52, q.z)))
	if not on:
		t.piece("tag%d" % n, PowerModels.tag, _by(f, Vector3(-q.w * 0.40, 0.1 + q.h * 0.55, q.z - 0.06)))


func _build_cable(j: Dictionary) -> void:
	for n in 3:
		var i: int = j.ring[n]
		var q := _pad_front(i)
		var f := _at_tx(i)
		var c: String = "abc"[n]
		t.thing(c + "_door", "Cabinet %d" % (400 + i % 500), _by(f, Vector3(0, 0.1 + q.h * 0.18, q.z - 0.03)), Vector3(q.w * 1.6, q.h * 0.28, 0.1))
		if n < 2:
			t.thing(c + "_flag", "Fault indicator", _by(f, Vector3(-q.w * 0.2, 0.1 + q.h * 0.78, q.z - 0.05)), Vector3(q.w * 0.3, q.h * 0.26, 0.12))
			t.thing(c + "_elbow", "Elbow of the cable", _by(f, Vector3(-q.w * 0.42, 0.1 + q.h * 0.48, q.z - 0.09)), Vector3(q.w * 0.42, q.h * 0.28, 0.2))
	var i2: int = j.ring[2]
	var q2 := _pad_front(i2)
	t.thing("c_switch", "Open point", _by(_at_tx(i2), Vector3(-q2.w * 0.3, 0.1 + q2.h * 0.6, q2.z - 0.03)), Vector3(q2.w * 0.6, q2.h * 0.4, 0.1))
	var fa := _at_tx(j.ring[0])
	var qa := _pad_front(j.ring[0])
	var cart := _open_ground(fa * Vector3(-float(qa.w) - 1.3, 0.0, qa.z - 0.5), fa.basis.z)
	j.cart = Transform3D(fa.basis, cart)
	t.thing("a_thump", "Thumper", Transform3D(fa.basis, cart + Vector3(0, 0.6, 0)), Vector3(0.8, 0.9, 0.6), false, {"arm": 3.2})
	for n in 3:
		var s := _open_ground(j.spots[n], (g.tx_at(j.ring[1]) - g.tx_at(j.ring[0])).normalized().cross(Vector3.UP))
		j.spots[n] = s
		t.thing("spot%d" % n, "Over the cable", Transform3D(Basis.IDENTITY, s + Vector3(0, 0.12, 0)), Vector3(1.1, 0.3, 1.1), false, {"arm": 3.0})


## The nearest place to one side or the other with nothing standing on it: cables go round buildings.
func _open_ground(p: Vector3, side: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = t.game.main.world.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var b := SphereShape3D.new()
	b.radius = 0.7
	q.shape = b
	q.collision_mask = 3
	for n in 41:
		var at := p + side * (ceilf(n / 2.0) * (1.0 if n % 2 else -1.0) * 1.0)
		var y: float = t.game.main.world.ground(at, -999.0, p.y + 30.0)
		if absf(y - p.y) > 1.6:
			continue
		at.y = y
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.3, 0))
		if space.intersect_shape(q, 1).is_empty():
			return at
	return t.ground(p + Vector3(0, 0.8, 0))


# ---------------------------------------------------------------- under the sidewalk

const DEEP := 4.2


func _begin_vault(j: Dictionary) -> void:
	GearCloseup.ready([], false, false, [DigCloseup.vault])
	var p := g.tx_at(j.tx)
	for q: String in ["grate", "air", "fan_", "tape", "ladder", "prot", "relay"]:
		j.where[q] = p
	j.acts = [GEAR,
		_a("tape", "tape", "hands", "Set up the barrier", "Set up the barrier around the grate.", {"check": "The hole is blocked off", "why": "It's an open hole in a sidewalk.", "fx": func() -> void: t.piece("barrier", PowerModels.barrier, j.top)}),
		_a("air", "air", "meter", "Test the air", "Lower the gas tester through the grate, before you open anything.", {"needs": ["tape"], "read": "Oxygen 20.8 %. Gas 0 % of its limit. Carbon monoxide 2 ppm. Good", "why": "Oxygen first, then gas that burns, then gas that poisons. Two breaths of bad air and you don't climb back out.", "check": "The air was tested first"}),
		_a("blower", "fan_", "hands", "Start the blower", "Set up the blower with its hose down the hole.", {"needs": ["tape"], "why": "The air was good a minute ago.", "check": "The blower ran", "fx": func() -> void: t.piece("blower", PowerModels.blower, _by(j.top, Vector3(1.9, 0, -0.2)))}),
		_call("ask", "Call operations: going down", "Tell operations you're going down, and who's staying up top.", "Operations: understood. Your partner has the radio and the rope. We won't switch anything on this feeder until you're out.", {"needs": ["tape"], "check": "Somebody stays at the top"}),
		_a("down", "grate", "hands", "Climb down", "Open the grate and climb down.", {"needs": ["tape"], "safe": ["air", "blower", "ask"], "harm": [30, "Went into a vault without testing the air, a blower, or anyone at the top"], "fx": func() -> void: _into(j)}),
		_a("read", "prot", "look", "Look at the protector", "Read the network protector's window.", {"needs": ["down"], "say": "OPEN. It's a big breaker with a mind of its own.", "why": "It opens when power runs backwards, from the street's network into a dead feeder. It closes when the feeder comes back. This one didn't."}),
		_a("volts", "relay", "meter", "Measure across it", "Measure across it, and what its relay says.", {"needs": ["read"], "safe": ["ppe"], "harm": [20, "Reached into a live protector without suit"], "read": "3.1 V across, feeder ahead: it should close. The relay gives no order", "know": "It should close, but its relay says nothing"}),
		_a("rack", "prot", "hands", "Turn it to OFF and rack it out", "Turn its handle to OFF, and crank it out from the bus.", {"needs": ["volts"], "why": "The network on top of it is always live: 216 volts, and enough amps behind them to melt a wrench.", "check": "The protector was racked out before you worked in it"}),
		_a("fix", "relay", "hold", "Change the relay", "Unplug the relay and plug a new one in.", {"needs": ["volts"], "safe": ["rack"], "harm": [30, "Worked in the protector with the network behind it"], "part": "relay_np", "check": "New relay in"}),
		_a("in", "prot", "hands", "Rack it in and turn it to AUTO", "Crank it back in and turn its handle to AUTO.", {"needs": ["fix"], "say": "It thinks for two seconds, then closes with a bang.", "check": "It closed on its own"}),
		_a("amps", "relay", "meter", "Read the amps", "Read what it's carrying.", {"needs": ["in"], "read": "CLOSED. 640 A on each phase", "skip": [6, "Never checked if it was carrying load"]}),
		_a("up", "ladder", "hands", "Climb up", "Climb out.", {"needs": ["in"], "fx": func() -> void: t._up_top(), "check": "You're back out"}),
		_a("shut", "grate", "hands", "Close the grate", "Close the grate.", {"needs": ["up"], "check": "Grate closed", "fx": func() -> void: t.gone("blower")}),
		_a("untape", "tape", "hands", "Take the barrier in", "Take the barrier in.", {"needs": ["shut"], "check": "The sidewalk is open again", "fx": func() -> void: t.gone("barrier")}),
		_call("tell", "Call operations: I'm out, and it's closed", "Tell operations you're out.", "Operations: we see 640 amps. Your clearance is closed.", {"needs": ["up"], "check": "Operations knows you're out"})]


func _into(j: Dictionary) -> void:
	var v: Transform3D = j.room
	t.down_to(v * Vector3(-1.7, 0.06, -0.6), v.basis * Vector3(1.4, 0, 1.3))


func _build_vault(j: Dictionary) -> void:
	var f := _at_tx(j.tx)
	f.origin = t.ground(f.origin + Vector3(0, 0.6, 0))
	j.top = f
	var v := Transform3D(f.basis, f.origin - Vector3(0, DEEP, 0))
	j.room = v
	t.piece("room", PowerModels.vault, v)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	t.root.add_child(body)
	body.global_transform = v
	for q: Array in [[Vector3(0, -0.15, 0), Vector3(6.4, 0.3, 3.4)], [Vector3(0, 1.5, 1.7), Vector3(6.4, 3.4, 0.2)], [Vector3(0, 1.5, -1.7), Vector3(6.4, 3.4, 0.2)], [Vector3(3.2, 1.5, 0), Vector3(0.2, 3.4, 3.4)], [Vector3(-3.2, 1.5, 0), Vector3(0.2, 3.4, 3.4)], [Vector3(1.05, 1.0, 1.1), Vector3(3.3, 2.0, 1.08)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		body.add_child(cs)
	for x: float in [-1.6, 1.4]:
		var l := OmniLight3D.new()
		l.omni_range = 6.0
		l.light_energy = 1.6
		l.light_color = Color(1.0, 0.86, 0.66)
		l.shadow_enabled = x < 0.0
		t.root.add_child(l)
		l.global_position = v * Vector3(x, 2.7, -0.5)
	t.thing("grate", "Vault grate", _by(f, Vector3(0.72, 0.06, 0)), Vector3(1.2, 0.14, 0.9))
	t.thing("air", "Grate, for the tester", _by(f, Vector3(-0.72, 0.06, 0)), Vector3(1.2, 0.14, 0.9))
	t.thing("fan_", "Place for the blower", _by(f, Vector3(1.9, 0.3, -0.2)), Vector3(0.6, 0.6, 0.6), false, {"arm": 3.0})
	t.thing("tape", "Barrier", _by(f, Vector3(-1.6, 0.6, 0)), Vector3(0.2, 1.1, 1.4), false, {"arm": 3.2})
	t.thing("ladder", "Ladder", _by(v, Vector3(-2.55, 1.4, -1.34)), Vector3(0.6, 2.4, 0.16))
	t.thing("prot", "Network protector", _by(v, Vector3(-0.15, 1.42, 0.48)), Vector3(0.8, 0.36, 0.14))
	t.thing("relay", "Protector relay", _by(v, Vector3(-0.15, 0.95, 0.48)), Vector3(0.7, 0.4, 0.14))
