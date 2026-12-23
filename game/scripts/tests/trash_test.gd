extends Node
## Tests of the sanitation trucks and their rounds, without a window:
##   godot --headless --path game res://scenes/trash_test.tscn -- --test [--map=merrimack]
## The packers cycle in their time and at their pressure, the interlocks hold, everything can be crushed and pushed
## out again, faults show and are cured, and rounds of real houses can be laid out from the yard.

const STEP := 1.0 / 60.0

class Ground:
	extends Node3D
	var net: Dictionary
	var info: Dictionary

	func key_at(p: Vector3) -> Vector2i:
		return Vector2i(floori((p.x + 5000.0) / 200.0), floori((p.z + 5000.0) / 200.0))


var fails := 0
var checks := 0
var map_id := "merrimack"
var heard: Array[String] = []


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.trim_prefix("--map=")
	_cycles()
	_locks()
	_crushing()
	_piles()
	_pieces()
	_filling()
	_faults()
	_tables()
	_rounds()
	await _litter()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A bag that fell out must not fall through the world when the street under it is put away.
func _litter() -> void:
	var r := TrashRoute.new()
	add_child(r)
	var s := {"at": Vector3.ZERO, "up": true, "elems": []}
	var bag := TrashItem.make("bag", 1)
	var other := TrashItem.make("bag", 2)
	bag.stop = s
	other.stop = {"at": Vector3.ZERO, "up": true, "elems": []}
	for b: TrashItem in [bag, other]:
		r.add_child(b)
		b.global_position = Vector3(1, 0.5, 0)
	r._lower(s)
	for i in 20:
		await get_tree().physics_frame
	check(is_equal_approx(bag.global_position.y, 0.5), "with no ground under it, it stays where it was: %.2f" % bag.global_position.y)
	check(other.global_position.y < 0.4, "another stop's is left alone")
	r._hold(s, false)
	for i in 20:
		await get_tree().physics_frame
	check(bag.global_position.y < 0.4, "and it is loose again when somebody comes back")
	r.queue_free()


func machine(kind: String) -> Packer:
	var k := Packer.new(kind, 3)
	heard = []
	k.said.connect(func(what: String, _i: Variant) -> void: heard.append(what))
	return k


func spin(k: Packer, seconds: float, until := Callable()) -> float:
	var t := 0.0
	while t < seconds:
		k.tick(STEP)
		t += STEP
		if until.is_valid() and until.call():
			break
	return t


func put(k: Packer, kind: String, x := NAN) -> void:
	var d: Dictionary = TrashItem.KINDS[kind]
	k.add(kind, (float(d.kg[0]) + float(d.kg[1])) / 2.0, d.size, null, x)


func _cycles() -> void:
	for kind: String in TrashModels.KINDS:
		var k := machine(kind)
		k.press("pto")
		k.press("throttle")
		spin(k, 2.0)
		check(k.press("pack") == "", "%s: packs" % kind)
		var t := spin(k, 60.0, func() -> bool: return k.cycle == "")
		check(absf(t - float(k.spec.cycle)) < float(k.spec.cycle) * 0.25, "%s: an empty cycle takes %.1f s, not %.1f" % [kind, k.spec.cycle, t])
		check(k.slide + k.sweep + k.ram < 0.001, "%s: and ends where it began" % kind)
		for q in ["bag", "bag", "bag", "carton", "wood"]:
			put(k, q)
		k.press("pack")
		var most := 0.0
		var t2 := 0.0
		while k.cycle != "" and t2 < 90.0:
			k.tick(STEP)
			t2 += STEP
			most = maxf(most, k.psi)
		check(t2 > t, "%s: a load slows it, %.1f to %.1f s" % [kind, t, t2])
		check(most > 900.0 and most <= float(k.spec.psi) + 1.0, "%s: %d psi at the most of %d" % [kind, most, k.spec.psi])


func _locks() -> void:
	var k := machine("rearhog")
	check(k.press("pack") != "", "no packing with the pump off")
	k.press("pto")
	check(k.hold("gate", 1.0) != "", "no tailgate without its key")
	k.press("key")
	check(k.hold("gate", 1.0) == "", "with the key it goes")
	spin(k, 22.0)
	check(k.gate >= 1.0 and not k.locked, "right up and unlocked")
	check(k.press("pack") != "", "no packing with the tailgate up")
	k.speed = 3.0
	k.held.clear()
	check(k.hold("gate", -1.0) != "", "nor is it moved on the road")
	k.speed = 0.0
	check(k.warnings().any(func(w: Array) -> bool: return w[0] == "TAILGATE UP"), "the dash says so")
	k.hold("gate", -1.0)
	spin(k, 22.0)
	k.hold("gate", 0.0)
	spin(k, 0.1)
	check(k.gate == 0.0 and k.locked and "locked" in heard, "down, and the hooks drop in")
	check(k.hold("eject", 1.0) != "", "the blade stays in behind a shut tailgate")
	k.press("pack")
	spin(k, 3.0)
	var was := k.sweep
	k.press("stop")
	spin(k, 2.0)
	check(k.sweep == was and k.cycle == "", "the red button stops everything where it is")
	check(k.press("pack") != "", "and keeps it so")
	k.press("release")
	check(k.press("reverse") == "", "until it is pulled out")
	k.pto = false
	k.speed = 9.0
	check(k.press("pto") != "", "the pump does not engage at speed")
	var a := machine("sidekick")
	a.press("pto")
	a.hold("out", 1.0)
	spin(a, 1.0)
	check(a.warnings().any(func(w: Array) -> bool: return w[0] == "ARM OUT"), "arm out: the truck is held to a crawl")


func _crushing() -> void:
	for kind: String in TrashModels.KINDS:
		for q: String in TrashItem.KINDS:
			var k := machine(kind)
			k.press("pto")
			k.press("throttle")
			put(k, q, 0.0)
			var kg := k.load_kg()
			var n := 0
			while not k.hopper.is_empty() and n < 4:
				n += 1
				k.press("pack")
				spin(k, 90.0, func() -> bool: return k.cycle == "")
			check(k.hopper.is_empty(), "%s takes a %s" % [kind, q])
			check(absf(k.kg - kg) < 0.01, "%s: and no weight is lost" % kind)
			check("break" in heard, "%s: it breaks" % q)
			check(n <= int(TrashItem.KINDS[q].get("need", 1)), "%s: in %d cycles" % [q, n])
			check(k.m3 < float(TrashItem.KINDS[q].size.x * TrashItem.KINDS[q].size.y * TrashItem.KINDS[q].size.z) * 0.9 + 0.03, "%s: smaller than it was" % q)


## A rig with its crushing shown, and a packer that tells it what happens.
func shown(kind: String) -> TrashRig:
	var k := machine(kind)
	var r := TrashRig.make(kind, k)
	add_child(r)
	r.crush.always = true
	k.said.connect(func(what: String, i: Variant) -> void:
		if what in ["break", "absorb", "bounce"]:
			r.crush.call({"break": "burst"}.get(what, what), i))
	k.press("pto")
	k.press("throttle")
	return r


## Runs one cycle with the crushing shown. Returns the most pieces there were, and [microseconds, steps, the worst].
func pack_shown(r: TrashRig, cost := [0, 0, 0]) -> int:
	var k := r.packer
	var most := 0
	r.crush.step(STEP)
	TrashBreak.settle()
	k.press("pack")
	for n in 60 * 90:
		if k.cycle == "":
			break
		k.tick(STEP)
		r.pose()
		r.crush.step(STEP)
		most = maxi(most, r.crush.pieces.size())
		cost[0] += r.crush.took
		cost[1] += 1
		cost[2] = maxi(cost[2], r.crush.took)
	return most


## Trash lies on trash: nothing sits inside another, however much comes at once, and it all comes to rest.
func _piles() -> void:
	var was := GameState.quality
	GameState.quality = 2
	var mix := ["bag", "bag_white", "carton", "bag", "bag_leaf", "bag_white", "bottles", "bag", "chair", "bag_white", "flats", "cans", "bookcase", "wood", "mattress"]
	for kind: String in TrashModels.KINDS:
		for part: float in [0.25, 0.5, 0.95]:
			for at_once: bool in [false, true]:
				var r := shown(kind)
				var n := 0
				var cost := 0
				var steps := 0
				var far := 0.0
				var who := ""
				while r.packer.hopper_full() < part and n < 45:
					put(r.packer, mix[n % mix.size()])
					n += 1
					if at_once and n % 20:
						continue
					for q in (90 if at_once else 30):
						r.crush.step(STEP)
						if q > 14:
							for b in r.crush.pile.bodies:
								var o := r.crush.pile.outside(b)
								if o > far:
									far = o
									who = b.kind
						cost += r.crush.took
						steps += 1
				for q in 500:
					r.crush.step(STEP)
					if q > 14:
						for b in r.crush.pile.bodies:
							var o := r.crush.pile.outside(b)
							if o > far:
								far = o
								who = b.kind
				check(far < 0.03, "%s %d%%: nothing sticks out of the hopper: a %s by %.3f m" % [kind, part * 100, who, far])
				var inside := r.crush.pile.worst()
				check(inside < 0.05, "%s %d%% %s: %d things, %.3f m inside each other" % [kind, part * 100, "at once" if at_once else "one by one", n, inside])
				check(not r.crush.pile.awake, "%s: they lie still" % kind)
				for b in r.crush.pile.bodies:
					check(b.p.y - b.reach(Vector3.UP) > r.crush.pile.low(b.p.z) - 0.12 and absf(b.p.x) < 1.2, "%s: a %s lies in the hopper: %s" % [kind, b.kind, b.p])
				print("  %s %d%% %s: %d things, %.3f m, top %.2f m, %.3f ms a step while they fall" % [kind, part * 100, "at once" if at_once else "one by one", n, inside, r.crush.pile.top() - float(r.p.floor), cost / 1000.0 / maxi(1, steps)])
				r.free()
	GameState.quality = was


## What is seen of the crushing: it comes apart as it should, there is never too much of it, and it changes nothing.
func _pieces() -> void:
	var was := GameState.quality
	GameState.quality = 2
	for kind: String in ["rearhog", "sidekick"]:
		for q: String in TrashItem.KINDS:
			var r := shown(kind)
			var plain := machine(kind)
			plain.press("pto")
			plain.press("throttle")
			put(r.packer, q, 0.0)
			put(plain, q, 0.0)
			var most := 0
			for n in 4:
				if r.packer.hopper.is_empty():
					break
				most = maxi(most, pack_shown(r))
				plain.press("pack")
				spin(plain, 90.0, func() -> bool: return plain.cycle == "")
			check(r.packer.hopper.is_empty() and plain.hopper.is_empty(), "%s: a %s goes in" % [kind, q])
			check(is_equal_approx(r.packer.kg, plain.kg) and is_equal_approx(r.packer.m3, plain.m3) and is_equal_approx(r.packer.last_cycle, plain.last_cycle), "%s: a %s packs the same whether it is seen or not" % [kind, q])
			if q in TrashBreak.MADE:
				check(most >= 2, "%s: a %s comes apart: %d pieces" % [kind, q, most])
			for x in r.crush.pieces:
				check(x.p.is_finite() and absf(x.p.x) < 1.6 and x.p.y > 0.2 and x.p.y < 4.5, "%s: the pieces of a %s stay in the truck: %s" % [kind, q, x.p])
			r.free()
	for kind: String in ["rearhog", "sidekick"]:
		for level in 4:
			GameState.quality = level
			var r := shown(kind)
			var cost := [0, 0, 0]
			var most := 0
			for n in 3:
				for q: String in ["dresser", "sofa", "bag", "bag_white", "carton", "bottles", "chair", "bin", "table"]:
					put(r.packer, q)
				most = maxi(most, pack_shown(r, cost))
			check(most <= TrashCrush.CAP[level] and most > 8, "%s: at preset %d never more than %d pieces: %d" % [kind, level, TrashCrush.CAP[level], most])
			print("  %s, preset %d: %d pieces at most, %.3f ms a step, %.3f at worst, %d nodes under it, 0 bodies" % [kind, level, most, cost[0] / 1000.0 / cost[1], cost[2] / 1000.0, r.crush.get_child_count()])
			# Then it rests, and costs nothing.
			for n in 600:
				r.crush.step(STEP)
			check(not r.crush.awake, "%s: it goes to sleep" % kind)
			var idle := 0
			for n in 200:
				r.pose()
				r.crush.step(STEP)
				idle += r.crush.took
			check(idle / 200.0 < 40.0, "%s: idle it takes %.1f microseconds" % [kind, idle / 200.0])
			r.crush.clear()
			check(r.crush.pieces.is_empty(), "%s: and they are put away" % kind)
			r.free()
	# Nobody near: nothing is made.
	var far := shown("rearhog")
	far.crush.always = false
	put(far.packer, "dresser")
	check(pack_shown(far) == 0, "no pieces when nobody is there")
	far.free()
	GameState.quality = was


func _filling() -> void:
	for kind: String in TrashModels.KINDS:
		var k := machine(kind)
		k.press("pto")
		k.press("throttle")
		var n := 0
		while not "full" in heard and n < 900:
			n += 1
			for i in 8:
				put(k, ["bag", "bag_white", "bag", "carton"][i % 4])
			k.press("pack")
			spin(k, 90.0, func() -> bool: return k.cycle == "")
		check(k.full() > 0.95 and n < 900, "%s: is full after %d cycles" % [kind, n])
		check(k.kg > float(k.spec.payload) * 0.7, "%s: with %.0f kg of the %.0f it may carry" % [kind, k.kg, k.spec.payload])
		var had := k.load_kg()
		var out := [0.0]
		k.said.connect(func(what: String, i: Variant) -> void:
			if what == "dump":
				out[0] += float(i))
		k.press("key")
		k.hold("gate", 1.0)
		spin(k, 16.0)
		k.held.clear()
		check(k.hold("eject", 1.0) == "", "%s: the blade goes out" % kind)
		var t := spin(k, 60.0, func() -> bool: return k.eject >= 1.0)
		check(k.load_kg() == 0.0 and absf(out[0] - had) < 6.0, "%s: all %.0f kg comes out in %.0f s" % [kind, out[0], t])


func _faults() -> void:
	var k := machine("rearhog")
	k.faults.jam = "tight"
	k.press("pto")
	put(k, "dresser", 0.0)
	k.press("pack")
	spin(k, 40.0, func() -> bool: return k.cycle == "")
	check("jam" in heard and not k.hopper.is_empty(), "a wedged plate stops with the needle up")
	k.press("reverse")
	spin(k, 40.0, func() -> bool: return k.cycle == "")
	check(k.faults.jam == "free", "reverse lets go of it")
	k = machine("rearhog")
	k.faults.slow = true
	k.press("pto")
	k.press("throttle")
	spin(k, 2.0)
	k.press("pack")
	var t := spin(k, 90.0, func() -> bool: return k.cycle == "")
	check(t > 25.0, "a blocked filter: %.0f s for a cycle" % t)
	k = machine("rearhog")
	k.faults.hose = true
	k.press("pto")
	spin(k, 60.0)
	check(k.oil < 0.1 and k.press("pack") != "", "a burst hose empties the tank and nothing moves")
	k = machine("rearhog")
	k.faults.air = true
	spin(k, 120.0)
	check(k.air < 60.0 and k.warnings().any(func(w: Array) -> bool: return w[1] == 0.0), "no air: the brakes hold it")
	k.faults.clear()
	spin(k, 40.0)
	check(k.air > 100.0, "and it comes back")
	k = machine("rearhog")
	k.heat = 0.03
	spin(k, 30.0)
	var h := k.heat
	var k2 := machine("rearhog")
	k2.press("pto")
	k2.heat = 0.03
	for i in 2:
		k2.press("pack")
		spin(k2, 15.0)
	check(k2.heat > h and "smoke" in heard, "packing fans a fire: %.2f against %.2f" % [k2.heat, h])


func _tables() -> void:
	for kind: String in Sanitation.KINDS:
		var q: Array = Sanitation.KINDS[kind]
		check(q.size() == 6 and q[1].size() > 0 and q[2] > 5 and q[3] > 100, "%s: a whole row" % kind)
		check(kind in Sanitation.REPAIRS or Sanitation.SHAPE.has(kind), "%s: a repair or a round" % kind)
		check(Sanitation.YARD.any(func(t: String) -> bool: return int(Sanitation.FROM[t]) <= int(q[4]) and (not Sanitation.FIT.has(kind) or TrashModels.SPEC[t].type in Sanitation.FIT[kind])), "%s: somebody who is given it has a truck for it" % kind)
	for l: Array in SanitationCoach.LESSONS.values():
		check(Sanitation.KINDS.has(l[2]), "a lesson for %s" % l[2])
	for k: String in Sanitation.REPAIRS:
		check(SanitationCoach.TELLS.has(k), "what gave %s away" % k)
	for t: String in ["hose", "oil", "oil_filter", "absorbent", "air_fitting"]:
		check(Sanitation.PARTS.has(t) and not Kit.PARTS.has(t), "%s is a part of its own" % t)


func _rounds() -> void:
	var path := "res://maps/%s/world.json" % map_id
	if not FileAccess.file_exists(path):
		print("no map, no rounds")
		return
	var w := Ground.new()
	w.net = JSON.parse_string(FileAccess.get_file_as_string(path))
	w.info = {"dir": "res://maps/%s" % map_id, "id": map_id}
	var home := Vector3.ZERO
	for p: Dictionary in w.net.premises:
		if p.id == "dpw":
			home = Vector3(p.origin[0], 0, p.origin[2])
	check(home != Vector3.ZERO, "there is a works yard")
	var lot := TransferStation.lot(map_id)
	check(not lot.is_empty() and lot.edge < w.net.edges.size() and w.net.edges[lot.edge].name == lot.street, "the transfer station has its lot on %s" % lot.get("street", "?"))
	var seen := {}
	for kind: String in Sanitation.ROUNDS:
		for n in 8:
			var r := TrashRoute.new()
			var type: String = {"recycling": "side", "dumpsters": "front"}.get(kind, "rear")
			var want: int = Sanitation.SHAPE[kind][1]
			check(r.plan(w, home, kind, want, n * 77 + 5, type), "%s %d: a round" % [kind, n])
			check(r.stops.size() >= want - 3, "%s %d: %d stops of %d" % [kind, n, r.stops.size(), want])
			for s in r.stops:
				check(not s.elems.is_empty() and s.elems.any(func(e: Dictionary) -> bool: return e.want != "leave"), "%s: something to do at %s" % [kind, s.address])
				var far := absf(TrashRoute.beside(w.net.edges[s.edge], Vector2(s.at.x, s.at.z))[1])
				check(far > TrashRoute.KERB and far < TrashRoute.KERB + 1.2, "%s: %.1f m from the middle of the street" % [s.address, far])
				check((s.house - s.at).dot(s.r) > 2.0, "%s: on the side of its house" % s.address)
				for e: Dictionary in s.elems:
					seen["%s %s" % [e.what, e.want]] = true
			var again := TrashRoute.new()
			again.plan(w, home, kind, want, n * 77 + 5, type)
			check(again.stops.size() == r.stops.size() and again.start.at == r.start.at and str(again.stops[-1].elems) == str(r.stops[-1].elems), "%s %d: the same seed, the same round" % [kind, n])
			again.free()
			r.free()
	for q: String in ["cart take", "cart tag", "cart leave", "bag take", "sofa take", "fridge tag", "dumpster take"]:
		check(seen.has(q), "in all those rounds there is a %s" % q)
	w.free()
