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
		var half: float = info.get("half", 5000.0)
		return Vector2i(floori((p.x + half) / 200.0), floori((p.z + half) / 200.0))


var fails := 0
var checks := 0
var map_id := GameState.map_id
var heard: Array[String] = []


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _ready() -> void:
	map_id = GameState.args.get("map", map_id)
	for a in OS.get_cmdline_user_args():
		if a in ["--only=tips", "--only=full", "--only=rounds", "--only=faults", "--only=piles"]:
			if a == "--only=rounds":
				_rounds()
			elif a == "--only=faults":
				_faults()
			elif a == "--only=piles":
				_piles()
			elif a == "--only=tips":
				await _tips()
			else:
				await _brimful()
				await _sweeps()
			print("%d checks, %d failed" % [checks, fails])
			get_tree().quit(1 if fails > 0 else 0)
			return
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
	await _brimful()
	await _sweeps()
	await _tips()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A round begun before places were picked with the round goes on from its save, and what nobody touched is moved clear.
func _old_rounds(w: Node3D, home: Vector3) -> void:
	var t := TrashTruck.make("rearhog", 1)
	for n in 12:
		var a := TrashRoute.new()
		a.planned = 1
		check(a.plan(w, home, "trash", 9, n * 31 + 2, "rear"), "old round %d: planned" % n)
		a.stops[0].done = true
		a.stops[0].elems[0].got = "take"
		var d := a.kept()
		d.erase("way")
		var b := TrashRoute.new()
		b.planned = 1
		b.truck = t
		b.plan(w, home, "trash", 9, n * 31 + 2, "rear")
		check(b.keep(d) and b.stops[0].done and b.next().n == 2 and b.stops.size() == a.stops.size(), "old round %d: goes on at its second house" % n)
		var left := b.stops.filter(func(s: Dictionary) -> bool: return not s.done and b.in_the_way(s, "rear") != "").size()
		check(left == 0, "old round %d: %d stops still have something in the way" % [n, left])
		var c := TrashRoute.new()
		c.plan(w, home, "trash", 9, n * 31 + 2, "rear")
		check(not c.keep(d), "old round %d: is not taken for a new one" % n)
		for r: TrashRoute in [a, b, c]:
			r.free()
	t.free()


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


## With the levers and nothing else: a hopper that is full takes no more until the packer has run, the driver is told
## so, and what lies in it never stands above the edge.
func _brimful() -> void:
	var was := GameState.quality
	GameState.quality = 2
	var loads := {"front": ["armchair", "bag", "bookcase", "table", "chair", "dresser", "bag", "washer", "chair", "bag_white"], "side": ["bag", "bag_leaf", "bin", "bag", "chair", "bag_white"], "rear": ["bag", "bag_leaf", "bin", "bag", "chair", "bag_white"]}
	for kind: String in TrashModels.KINDS:
		if GameState.args.get("truck", kind) != kind:
			continue
		var t := TrashTruck.make(kind, 1)
		add_child(t)
		t.set_physics_process(false)
		t.set_process(false)
		await get_tree().process_frame
		var k := t.packer
		var pile := t.rig.crush.pile
		t.rig.crush.always = true
		k.pto = true
		k.throttle = true
		k.auto_pack = false
		var refused := 0
		var parts := 0
		var tipped := 0
		var high := 0.0
		var over := -INF
		var tall := ""
		var other := int(GameState.args.get("seed", 3))      # the same loads every time; in this one a bag once lay above the edge
		for n in int(GameState.args.get("loads", 12)):
			Dice.again((n + other * 12) * 7 + 1)
			# A dumpster of furniture now and then, and what is in them on a round.
			var odd: bool = k.type == "front" and n % 4 == 1
			var list: Array = (["bag", "bag_white", "carton", "bag", "bag_leaf", "bag", "bag_white", "flats", "bag", "wood"] if k.type == "front" and not odd else loads[k.type]).map(func(w: String) -> Array: return [w, 12.0])
			var box: Node3D
			if k.type == "front":
				k.forks = 0.0
				k.arms = 0.0
				t.rig.pose()
				var d := TrashDumpster.make(6, list, n)
				add_child(d)
				d.global_transform = t.rig.forks.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.69, -float(TrashDumpster.YARDS[6][1]) / 2.0 - 0.25))
				t.dumpster = d
				d.taken(t)
				k.on_forks = d.weight()
				box = d
			else:
				var d := TrashCart.make("96", "trash", list, n)
				add_child(d)
				k.up = 0.0
				k.out = 0.1
				k.grip = 1.0
				t.hook(d)
				box = d
			var told := false
			for go in 5:
				var no := ""
				if k.type == "rear":
					no = k.press("tip")
				elif k.type == "side":
					no = k.hold("up", 1.0)
				else:
					no = k.hold("arms", 1.0)
					for q in 600:
						t._physics_process(STEP)
					k.held.clear()
					no = k.hold("forks", 1.0)
				var before := k.hopper.size()
				for q in 420:
					t._physics_process(STEP)
				k.held.clear()
				if box.things.is_empty():
					break
				if k.type == "front":
					for q in 1500:
						t._physics_process(STEP)
						if q > 60 and not pile.awake and t._falling.is_empty():
							break
					check(not pile.awake and t._falling.is_empty(), "%s: load %d comes to rest" % [kind, n])
					high = maxf(high, t.heaped())
					var on_top := _highest(pile)
					if on_top[0] > over:
						over = on_top[0]
						tall = "load %d: %s" % [n, on_top[1]]
					parts += 1
					if GameState.args.has("list"):
						print("    load %d, a part of it: %d things, %d left in the dumpster, %.2f of the way up, asleep %s" % [n, pile.bodies.size(), box.things.size(), t.heaped(), not pile.awake])
				if box.things.is_empty():
					break                # it had only waited for the heap to settle
				check(k.no_room(k.coming) and (k.hopper.size() == before or k.type == "front"), "%s: only a full hopper keeps it hanging there" % kind)
				if not told:
					refused += 1
				told = true
				no = k.hold("forks" if k.type == "front" else "up", 1.0) if k.type != "rear" else k.press("tip")
				check(no == Packer.HOPPER_FULL, "%s: the driver is told why: %s" % [kind, no])
				k.held.clear()
				no = k.press("pack")
				check(no == "", "%s: and can pack with it up there: %s" % [kind, no])
				for q in 2400:
					t._physics_process(STEP)
					if k.cycle == "":
						break
			check(box.things.is_empty(), "%s: after packing load %d goes in" % [kind, n])
			tipped += 1
			for q in 1500:
				t._physics_process(STEP)
				if q > 300 and not pile.awake:
					break
			if k.type != "rear":
				check(not pile.awake, "%s: load %d comes to rest" % [kind, n])
				high = maxf(high, t.heaped())
				var on_top := _highest(pile)
				if on_top[0] > over:
					over = on_top[0]
					tall = "load %d: %s" % [n, on_top[1]]
				if GameState.args.has("list"):
					print("    load %d of %.1f cubic metres: %d things in there, %.2f of the way up" % [n, k.coming, pile.bodies.size(), t.heaped()], pile.bodies.filter(func(b: TrashPile.Body) -> bool: return b.p.y + b.reach(Vector3.UP) > pile.lip).map(func(b: TrashPile.Body) -> String: return "%s %s asleep %s" % [b.kind, b.p, not pile.awake]))
			t.cart = null
			t.dumpster = null
			k.tipping = false
			k.tip = 0.0
			box.queue_free()
			await get_tree().process_frame
		check(refused > 0, "%s: it was full at least once" % kind)
		check(k.type != "front" or parts > 0, "%s: a dumpster of furniture goes in by parts" % kind)
		# A heap has a round top, and a chair may stand on it. But its middle is not much above the edge.
		check(over < 0.10 and high < 1.30, "%s: nothing lies above the edge: %.2f m, the heap %.2f of the way up, %s" % [kind, over, high, tall])
		print("  %s: %d loads, %d times full, the heap %.2f of the way up at most, %.2f of the body; %s" % [kind, tipped, refused, high, k.full(), tall])
		t.queue_free()
		await get_tree().process_frame
	GameState.quality = was


## How far the middle of the highest thing is above the edge, and which one that is.
func _highest(pile: TrashPile) -> Array:
	var best: TrashPile.Body = null
	for b in pile.bodies:
		if best == null or b.p.y > best.p.y:
			best = b
	return [-INF, "nothing"] if best == null else [best.p.y - pile.lip, "a %s at %s turned %s, on its way in %s" % [best.kind, best.p, best.b.get_euler(), best.entering or best.from != null]]


## The side loader sweeps by itself once a cart is empty, so that nothing waits in the hopper for the next one.
func _sweeps() -> void:
	var t := TrashTruck.make("sidekick", 1)
	add_child(t)
	t.set_physics_process(false)
	t.set_process(false)
	await get_tree().process_frame
	var k := t.packer
	t.rig.crush.always = true
	k.pto = true
	for n in 5:
		var d := TrashCart.make("96", "trash", ["bag", "bag_leaf", "carton", "bag"].map(func(w: String) -> Array: return [w, 9.0]), n)
		add_child(d)
		k.up = 0.0
		k.out = 0.1
		k.grip = 1.0
		t.hook(d)
		var no := k.hold("up", 1.0)
		check(no == "", "side loader, cart %d: the arm goes up: %s" % [n, no])
		var ran := false
		for q in 60 * 24:
			t._physics_process(STEP)
			ran = ran or k.cycle == "pack"
			if ran and k.cycle == "":
				break
		k.held.clear()
		check(d.things.is_empty() and ran and k.cycle == "" and k.hopper.is_empty(), "side loader, cart %d: swept in without a word: %d things left" % [n, k.hopper.size()])
		t.cart = null
		d.queue_free()
		await get_tree().process_frame
	t.queue_free()
	await get_tree().process_frame


## Carts and dumpsters emptied into every truck, many times over: nothing leaves the cart but by its mouth, nothing
## comes in but over the edge, and nothing sticks out through the steel, in the air, at rest or under the plates.
func _tips() -> void:
	var was := GameState.quality
	GameState.quality = 2
	var small := ["bag", "bag_white", "carton", "bag", "bag_leaf", "bottles", "flats", "chair", "cans", "bin", "bag_white", "pumpkin", "wood"]
	var large := ["bag", "bag_white", "carton", "bag", "flats", "bookcase", "bag", "pallet", "chair", "table", "wood", "bag_white", "bin", "mattress", "armchair"]
	for kind: String in TrashModels.KINDS:
		var t := TrashTruck.make(kind, 1)
		add_child(t)
		t.set_physics_process(false)
		t.set_process(false)
		await get_tree().process_frame
		var c := t.rig.crush
		var k := t.packer
		c.always = true
		k.pto = true
		k.throttle = true
		k.auto_pack = false
		var far := 0.0
		var who := ""
		var cart_far := 0.0
		var inside := 0.0
		var cost := 0
		var steps := 0
		var worst := 0
		var things := 0
		var overs := 0
		var other := int(GameState.args.get("seed", 0))
		for n in 24:
			var r := RandomNumberGenerator.new()
			r.seed = (n + other) * 13 + 5
			Dice.again((n + other) * 7 + 1)
			if n % 3 == 0 or k.hopper_full() > 1.0 or (k.type == "front" and k.no_room(2.5)):
				for i in k.hopper:
					if is_instance_valid(i.node):
						i.node.queue_free()
				k.hopper.clear()
				c.clear()
			var list := []
			for i in (r.randi_range(8, 18) if k.type == "front" else r.randi_range(3, 7)):
				list.append([large[r.randi() % large.size()] if k.type == "front" else small[r.randi() % small.size()], 8.0])
			things += list.size()
			var box: Node3D
			if k.type == "front":
				var d := TrashDumpster.make([4, 6, 8][n % 3], list, n)
				add_child(d)
				d.global_transform = t.rig.forks.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.69, -float(TrashDumpster.YARDS[d.yards][1]) / 2.0 - 0.25))
				t.dumpster = d
				d.taken(t)
				k.hold("arms", 1.0)
				box = d
			else:
				var d := TrashCart.make(["96", "64"][n % 2], "trash", list, n)
				add_child(d)
				t.hook(d)
				for i in 10:
					d._process(STEP)
				box = d
				if k.type == "rear":
					k.press("tip")
			var packed := false
			# Sometimes the plate stands half way, with a heap before it.
			if k.type != "rear" and n % 4 == 1:
				k.ram = 0.6
			for q in 1500:
				if k.type == "side":
					k.out = 0.4
					k.grip = 1.0
					k.up = clampf(minf(q / 90.0, (420.0 - q) / 90.0), 0.0, 1.0)
				elif k.type == "front":
					k.arms = clampf(minf(q / 240.0, (720.0 - q) / 120.0), 0.0, 1.0)
					k.forks = clampf(minf((q - 180) / 80.0, (680.0 - q) / 80.0), 0.0, 1.0)
					if q > 600:
						k.held.erase("arms")
				t._physics_process(STEP)
				cost += c.took
				worst = maxi(worst, c.took)
				steps += 1
				if q == 800 and n % 3 == 2:
					k.press("pack")
					packed = true
				for b in c.pile.bodies:
					if b.from:
						var at := b.from.global_transform.affine_inverse() * (t.rig.global_transform * b.p)
						var y := b.from.global_basis.x.normalized()
						var wide: float = TrashCart.KINDS[box.kind].w if box is TrashCart else 0.915
						var out := absf(at.x) + b.reach(t.rig.global_basis.inverse() * y) * (0.9 if b.soft else 1.0) - wide
						if out > maxf(cart_far, 0.03):
							print("    %s tip %d: a %s of %.2f, %.3f through the side" % [kind, n, b.kind, b.size, out])
						cart_far = maxf(cart_far, out)
						continue
					if q < 10 and k.type != "rear" and n % 4 == 1:
						continue             # the plate was only just put there
					var o := maxf(_through(c.pile, b), _beside(t, b))
					if o > 0.05 and overs < 6 and n != int(c.get_meta("told", -1)):
						c.set_meta("told", n)
						overs += 1
						print("    %s tip %d step %d: a %s at %s, %.3f, entering %s, squashed %.2f" % [kind, n, q, b.kind, b.p, o, b.entering, b.k])
					if o > far:
						far = o
						who = b.kind
				if q > 760 and (packed or n % 3 != 2) and (k.cycle == "" if packed else not c.pile.awake):
					break
			if n % 3 != 2:
				check(c.pile.hanging() == "", "%s tip %d: nothing hangs in the air: %s" % [kind, n, c.pile.hanging()])
				inside = maxf(inside, c.pile.worst())
				if c.pile.worst() > 0.05:
					print("    %s tip %d: %.3f, %s" % [kind, n, c.pile.worst(), c.pile.pair])
			check(t._falling.is_empty() and c.pile.bodies.all(func(b: TrashPile.Body) -> bool: return b.from == null and not b.entering), "%s tip %d: all of it has come in" % [kind, n])
			t.cart = null
			t.dumpster = null
			box.queue_free()
			await get_tree().process_frame
		check(far < 0.05, "%s: over 24 tips nothing leaves the hopper: a %s by %.3f m" % [kind, who, far])
		check(cart_far < 0.05, "%s: nothing goes through the side of what it slides out of: %.3f m" % [kind, cart_far])
		check(inside < 0.06, "%s: nothing lies inside another after a tip: %.3f m" % [kind, inside])
		print("  %s: 24 tips, %d things, %.3f m outside at most, %.3f through the cart, %.3f inside each other, %.3f ms a step, %.3f at worst" % [kind, things, far, cart_far, inside, cost / 1000.0 / steps, worst / 1000.0])
		t.queue_free()
		await get_tree().process_frame
	GameState.quality = was


## How far any corner of a thing is out through the steel: past the walls or the back below the edge. The face of the
## packed waste is no steel: what the plate presses goes up to 0.10 m into it,
## and what is crushed already goes in altogether.
func _through(l: TrashPile, b: TrashPile.Body) -> float:
	var most := 0.0
	var give := 0.90 if b.soft else 1.0
	for i in (6 if b.soft else 8):
		var at := b.p
		if b.soft:
			var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN][i]
			at += n * b.reach(n) * give
		elif b.tube:
			var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD][i & 3]
			at += b.b.y * b.h.y * (1 if i & 4 else -1) + (n - b.b.y * n.dot(b.b.y)).normalized() * b.h.x
		else:
			at += b.b * (b.h * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1))
		if at.y > l.lip - 0.03:
			continue
		most = maxf(most, maxf(absf(at.x) - l.side, maxf(at.z - minf(l.edge(at.y), l.far + (0.10 if b.k < 0.3 else 0.30)), maxf(l.z0, l.back) - at.z)))
	return most


## How far the middle of a thing in the air is beside the hopper of a truck that is filled from above, or over its body.
func _beside(t: TrashTruck, b: TrashPile.Body) -> float:
	if t.packer.type == "rear" or b.p.y < float(t.p.top):
		return 0.0
	# The mouth of a dumpster hangs a little behind the hopper, high over the roof: from there it still comes forward,
	# as long as no end of it goes into the roof.
	var high := b.entering and b.p.y - b.reach(Vector3.UP) * (0.90 if b.soft else 1.0) > float(t.p.top) - 0.05
	return maxf(absf(b.p.x) - t.rig.crush.pile.side, b.p.z - float(t.p.body[0])) - (0.55 if high else 0.05)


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
				while r.packer.hopper_full() < part and n < 60:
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
				check(far < 0.04, "%s %d%%: nothing sticks out of the hopper: a %s by %.3f m" % [kind, part * 100, who, far])
				var inside := r.crush.pile.worst()
				check(inside < 0.05, "%s %d%% %s: %d things, %.3f m inside each other" % [kind, part * 100, "at once" if at_once else "one by one", n, inside])
				check(not r.crush.pile.awake, "%s: they lie still" % kind)
				check(r.crush.pile.hanging() == "", "%s %d%%: nothing hangs in the air: %s" % [kind, part * 100, r.crush.pile.hanging()])
				for b in r.crush.pile.bodies:
					check(b.p.y - b.reach(Vector3.UP) > r.crush.pile.low(b.p.z) - 0.12 and absf(b.p.x) < 1.2, "%s: a %s lies in the hopper: %s" % [kind, b.kind, b.p])
				if inside > 0.05:
					print("    ", r.crush.pile.pair)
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
			# The least of ten goes: what other programs take of the machine is not its cost.
			var idle := INF
			for go in 10:
				var sum := 0
				for n in 20:
					r.pose()
					r.crush.step(STEP)
					sum += r.crush.took
				idle = minf(idle, sum / 20.0)
			check(idle < 40.0, "%s: idle it takes %.1f microseconds" % [kind, idle])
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
	for kind: String in TrashModels.KINDS:
		var w := machine(kind)
		w.faults.jam = "tight"
		w.press("pto")
		put(w, "dresser", 0.0)
		w.press("pack")
		spin(w, 40.0, func() -> bool: return w.cycle == "")
		check("jam" in heard and not w.hopper.is_empty(), "%s: a wedged plate stops with the needle up" % kind)
		w.press("reverse")
		spin(w, 40.0, func() -> bool: return w.cycle == "")
		check(w.faults.jam == "free", "%s: reverse lets go of it" % kind)
	var k: Packer
	# Too much that is hard at once jams it. It must not jam for ever: each time it is cleared, more goes under.
	for kind: String in ["rearhog", "packmule", "sidekick", "overlord"]:
		for load_: Array in [["fridge", "fridge", "fridge"], ["fridge", "bookcase", "fridge", "fridge"], ["fridge", "fridge", "fridge", "armchair"], ["fridge", "bookcase", "fridge", "washer"], ["washer", "fridge", "washer", "sofa"]]:
			k = machine(kind)
			k.kg = float(k.spec.payload) * 0.5
			k.m3 = k.room() * 0.5
			k.press("pto")
			k.press("throttle")
			for q: String in load_:
				put(k, q)
			var jams := 0
			for n in 14:
				if k.hopper.is_empty():
					break
				k.press("pack")
				spin(k, 90.0, func() -> bool: return k.cycle == "")
				if k.faults.has("jam"):
					jams += 1
					k.press("reverse")
					spin(k, 90.0, func() -> bool: return k.cycle == "")
					k.unjam()
			check(k.hopper.is_empty() and jams < 4, "%s: %s goes in after %d jams, %d left" % [kind, ", ".join(load_), jams, k.hopper.size()])
	k = machine("rearhog")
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
	w.net = Streets.read(path.get_base_dir())
	w.info = Maps.read("res://maps/%s" % map_id)
	Maps.playing = map_id
	var ways: Dictionary = w.info.get("trash", {})
	var home := Vector3.ZERO
	for p: Dictionary in w.net.premises:
		if p.id == "dpw":
			home = Vector3(p.origin[0], 0, p.origin[2])
	check(home != Vector3.ZERO or not Maps.offers("sanitation"), "there is a works yard")
	# A district that is only there for the tools has neither yard nor station: its rounds begin at one side.
	if home == Vector3.ZERO:
		home = Vector3(600, 0, 600)
	var lot := TransferStation.lot(map_id)
	check(not Maps.offers("sanitation") or not lot.is_empty() and lot.edge < w.net.edges.size() and w.net.edges[lot.edge].name == lot.street, "the transfer station has its lot on %s" % lot.get("street", "?"))
	var seen := {}
	var many := int(GameState.args.get("many", 60))
	var alley := 0
	var yards := 0
	for kind: String in Sanitation.ROUNDS:
		if kind == "green" and not (ways.get("carts", []) as Array).has("green"):
			continue
		for type: String in {"recycling": ["side"], "green": ["rear", "side"], "dumpsters": ["front"], "trash": ["rear", "side"]}.get(kind, ["rear"]):
			var stops := 0
			var short := 0
			for n in many:
				var r := TrashRoute.new()
				if not r.plan(w, home, kind, Sanitation.SHAPE[kind][1], n * 131 + 7, type):
					short += 1
				for s in r.stops:
					stops += 1
					if s.has("yard"):
						yards += 1
						seen["dumpster take"] = true
						continue
					alley += int(w.net.edges[s.edge].cls == "alley")
					var no := r.in_the_way(s, type)
					check(no == "", "%s by %s, seed %d: %s is in the way at %s" % [kind, type, n * 131 + 7, no, s.address])
				r.free()
			check(short == 0, "%s by %s: %d of %d rounds came out too short" % [kind, type, short, many])
			print("  %s by %s: %d stops, all clear of poles, trees, drives, cars and hydrants" % [kind, type, stops])
		for n in 8:
			var r := TrashRoute.new()
			var type: String = {"recycling": "side", "dumpsters": "front"}.get(kind, "rear")
			var want: int = Sanitation.SHAPE[kind][1]
			check(r.plan(w, home, kind, want, n * 77 + 5, type), "%s %d: a round" % [kind, n])
			check(r.stops.size() >= want - 3, "%s %d: %d stops of %d" % [kind, n, r.stops.size(), want])
			for s in r.stops:
				if s.has("yard"):
					continue
				check(not s.elems.is_empty() and s.elems.any(func(e: Dictionary) -> bool: return e.want != "leave"), "%s: something to do at %s" % [kind, s.address])
				var far := absf(TrashRoute.beside(w.net.edges[s.edge], Vector2(s.at.x, s.at.z))[1])
				var kerb := r._kerb(s.edge)
				check(far > kerb and far < kerb + 1.2, "%s: %.1f m from the middle of the street" % [s.address, far])
				check((s.house - s.at).dot(s.r) > 2.0, "%s: on the side of its house" % s.address)
				for e: Dictionary in s.elems:
					seen["%s %s" % [e.what, e.want]] = true
			var again := TrashRoute.new()
			again.plan(w, home, kind, want, n * 77 + 5, type)
			check(again.stops.size() == r.stops.size() and again.start.at == r.start.at and str(again.stops[-1].elems) == str(r.stops[-1].elems), "%s %d: the same seed, the same round" % [kind, n])
			again.free()
			r.free()
	if ways.has("alleys") or ways.has("malls"):
		print("  %d stops in alleys, %d behind shops" % [alley, yards])
		check(alley > 0 or not ways.get("alleys", false), "some carts stand in an alley")
		check(yards > 0 or not ways.get("malls", false), "some dumpsters stand behind the shops")
	# Rounds this old were only ever begun in the first city.
	if Maps.here().get("id", "") == "merrimack":
		_old_rounds(w, home)
	for q: String in ["cart take", "cart tag", "cart leave", "bag take", "sofa take", "fridge tag", "dumpster take"]:
		check(seen.has(q), "in all those rounds there is a %s" % q)
	w.free()
