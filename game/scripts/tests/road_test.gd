extends Node3D
## Tests of the road crew's work, without a window:
##   godot --headless --path game res://scenes/road_test.tscn -- --test
## Holes fill and press as they should and refuse to when cold or thick, paint covers at a walk and strays when it is
## spilled, slots are worked in their order, templates keep paint in, and the numbers of the trade hang together.

const STEP := 1.0 / 60.0

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_holes()
	_by_the_marker()
	_other_holes()
	_lines()
	_slots()
	_panels()
	_tables()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Presses all over a patch for so long.
func _press(p: RoadPatch, seconds: float) -> void:
	for i in int(seconds / STEP):
		var u := fposmod(i * STEP * 0.45, 1.2) - 0.6
		p.tamp(p.global_transform * Vector3(0.22 * (i / 160 % 3 - 1), 0, u), 0.0, STEP)


func _holes() -> void:
	for seed_ in 12:
		var p := RoadPatch.make(self, Transform3D(Basis.IDENTITY, Vector3(seed_ * 3.0, 0, 0)), seed_ * 71)
		var n := "hole %d" % seed_
		check(p.volume > 0.005 and p.volume < 0.05, "%s: %.4f cubic metres" % [n, p.volume])
		check(p.clean() < 0.6 and p.tacked() < 0.05 and not p.done(), "%s: dirty and dry at first" % n)
		for i in 900:
			p.blow(p.worst(p.dirt, true), STEP)
		check(p.clean() > 0.95, "%s: blown clean, %.2f" % [n, p.clean()])
		for i in 900:
			p.spray(p.worst(p.tack, false), STEP)
		check(p.tacked() > 0.8, "%s: tacked, %.2f" % [n, p.tacked()])
		var shovels := 0
		while not p.done() and shovels < 60:
			if p.full() < 1.03 and p.layer() < 0.042:
				p.drop(p.lowest(), RoadCrew.SCOOP, 150.0)
				shovels += 1
			else:
				_press(p, 6.0)
				if p.layer() > 0.042 or p.full() >= 1.03 and p.pressed() < 0.94:
					_press(p, 12.0)
				if p.layer() > 0.042 or p.full() >= 1.03 and p.pressed() < 0.94:
					break
		check(p.done(), "%s: done with %d shovels, %.2f pressed, %s mm, full %.2f" % [n, shovels, p.pressed(), p.level(), p.full()])
		check(shovels >= 3 and shovels < 25, "%s: %d shovels" % [n, shovels])
		p.queue_free()
	# Cold asphalt stays loose.
	var c := RoadPatch.make(self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 9)), 5)
	for i in 4:
		c.drop(c.lowest(), RoadCrew.SCOOP, 60.0)
	_press(c, 25.0)
	check(c.pressed() < 0.94 and not c.done(), "cold asphalt does not press tight: %.2f" % c.pressed())


## Every shape of hole can be filled by doing what the walk-through says, with the plate where its marker is.
func _by_the_marker() -> void:
	var bad := []
	for seed_ in 80:
		var p := RoadPatch.make(self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 40)), seed_ * 37 + 3, 0.9 + 0.2 * (seed_ % 11) / 10.0)
		var turns := 0
		while not p.done() and turns < 120:
			turns += 1
			if p.full() < 1.03 and p.layer() <= 0.042:
				p.drop(p.lowest(), RoadCrew.SCOOP, 150.0)
			elif p.pressed() < 0.94 or p.layer() > 0.012:
				var at := p.unpressed()
				for u in range(-4, 5):
					for i in 9:
						p.tamp(p.to_global(Vector3(0.18 * (u % 2), 0, -u * 0.08)), 0.0, STEP)
				for i in 30:
					p.tamp(at, 0.0, STEP)
			else:
				p.drop(p.lowest(), RoadCrew.SCOOP, 150.0)
		if not p.done():
			bad.append("%d: %.2f pressed, %.0f mm loose, %s" % [seed_, p.pressed(), p.layer() * 1000.0, p.level()])
		p.queue_free()
	check(bad.is_empty(), "holes that cannot be finished: %s" % [bad])


## The other forms of a hole: they differ in what they take, and each can be finished.
func _other_holes() -> void:
	var took := {}
	for way: String in ["", "deep", "wide", "old"]:
		took[way] = 0
		for seed_ in 12:
			var p := RoadPatch.make(self, Transform3D(Basis.IDENTITY, Vector3(0, 0, 60)), seed_ * 53 + 7, 1.0, way)
			var n := "%s hole %d" % [way, seed_]
			check(p.clumps() == (way == "old"), "%s: lumps only in the old one" % n)
			for i in 900:
				p.blow(p.worst(p.dirt, true), STEP)
			check((p.clean() < 0.95) == (way == "old"), "%s: a blower does not move lumps: %.2f" % [n, p.clean()])
			var digs := 0
			while p.clumps() and digs < 60:
				p.dig(p.worst(p.dirt, true))
				digs += 1
			check(not p.clumps() and digs < 20 and (digs > 1) == (way == "old"), "%s: dug out in %d" % [n, digs])
			for i in 900:
				p.blow(p.worst(p.dirt, true), STEP)
			check(p.clean() > 0.95, "%s: then it blows clean, %.2f" % [n, p.clean()])
			for i in 900:
				p.spray(p.worst(p.tack, false), STEP)
			var turns := 0
			while not p.done() and turns < 160:
				turns += 1
				if p.full() < 1.03 and p.layer() <= 0.042 or p.pressed() >= 0.94 and p.layer() <= 0.012:
					p.drop(p.lowest(), RoadCrew.SCOOP, 150.0)
					took[way] += 1
				else:
					var at := p.unpressed()
					for u in range(-4, 5):
						for i in 9:
							p.tamp(p.to_global(Vector3(0.18 * (u % 2), 0, -u * 0.08)), 0.0, STEP)
					for i in 30:
						p.tamp(at, 0.0, STEP)
			check(p.done(), "%s: finished, %.2f pressed, %s mm, full %.2f" % [n, p.pressed(), p.level(), p.full()])
			p.queue_free()
	check(took.deep > took[""] and took.wide != took[""], "they take more or less: %s" % [took])


func _path(l: float, bend := 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in int(l) + 1:
		out.append(Vector3(bend * i * i, 0, -i))
	return out


func _walk(s: RoadStrip, speed: float, side := 0.0, always := true) -> void:
	var u := 0.0
	while u < s.length:
		var q := s.at(u)
		if always or s.wanted(clampi(int(u / RoadStrip.CELL), 0, s.thick.size() - 1)):
			s.spray(q[0] + (q[1] as Vector3).cross(Vector3.UP) * side, q[1], STEP)
		else:
			s.lift()
		u += speed * STEP
	s.lift()


func _lines() -> void:
	var a := RoadStrip.make(self, _path(26.0, 0.002), [-0.1, 0.1], Color.YELLOW)
	check(a.next_bare() >= 0.0 and a.next_bare() < 0.3 and not a.done(), "bare at first")
	_walk(a, 1.05)
	check(a.done() and a.covered() > 0.97, "one walk paints it: %.2f" % a.covered())
	check(a.wander() < 8.0 and a.uneven() < 0.1 and a.stray < 0.5, "straight and even: %.0f mm, %.2f, stray %.2f" % [a.wander(), a.uneven(), a.stray])
	check(a.wet > 50.0, "it is wet")
	for i in 70:
		a._process(1.0)
	check(a.wet <= 0.0, "and dries")
	var b := RoadStrip.make(self, _path(26.0), [0.0], Color.WHITE)
	_walk(b, 4.0)
	check(not b.done(), "a run leaves it thin: %.2f" % b.covered())
	var w := RoadStrip.make(self, _path(26.0), [0.0], Color.WHITE)
	_walk(w, 1.05, 0.06)
	check(w.wander() > 40.0, "off the old line is seen: %.0f mm" % w.wander())
	var d := RoadStrip.make(self, _path(27.0), [0.0], Color.WHITE, 0.10, 3.05, 9.15)
	d.phase = 1.0
	_walk(d, 1.05, 0.0, false)
	check(d.done() and d.stray < 0.8, "dashes only where they were: %.2f, stray %.2f" % [d.covered(), d.stray])
	var e := RoadStrip.make(self, _path(27.0), [0.0], Color.WHITE, 0.10, 3.05, 9.15)
	_walk(e, 1.05)
	check(e.stray > 8.0, "painted gaps are counted: %.1f m" % e.stray)


func _slots() -> void:
	for kind: Array in [RoadSlot.LOOP, RoadSlot.CRACK]:
		var s := RoadSlot.make(self, [_path(3.0), PackedVector3Array([Vector3(0, 0, -3), Vector3(2, 0, -3)])], kind)
		if kind == RoadSlot.LOOP:
			for i in 200:
				s.work("sealer", s.cells[0][0], STEP)
			check(s.through("sealer") == 0.0, "no sealant before the wire")
		var from := Vector3.ZERO
		var used := []
		for i in 30000:
			var n := s.next(from)
			if n.is_empty():
				break
			if used.is_empty() or used[-1] != n[0]:
				used.append(n[0])
			from = n[1]
			s.work(n[0], n[1], STEP)
		check(s.done(), "%s: worked through" % [kind])
		check(used == kind, "in the right order: %s" % [used])
		check(s.heaped() < 0.25, "level sealant: %.2f" % s.heaped())
		for i in 600:
			s.work("sealer", s.cells[3][0], STEP)
		check(s.bead[3] > 1.0, "and it can be heaped: %.2f" % s.bead[3])
	var o := RoadSlot.make(self, [_path(3.0)], RoadSlot.LOOP)
	for i in 300:
		o.work("saw", Vector3(0.4, 0, -1.0 - i * 0.004), STEP)
	check(o.stray > 0.3 and o.through("saw") < 0.1, "a cut beside the line is counted: %.2f" % o.stray)


func _panels() -> void:
	for shape: String in ["", "S", "T", "O", "P", "L", "W", "C", "H", "0", "2", "3", "4", "5"]:
		var p := RoadPanel.make(self, Transform3D.IDENTITY, Vector2(0.6, 3.0) if shape == "" else Vector2(0.5, 2.4), shape)
		var n := 0
		for v in p.mask:
			n += 1 if v > 0.5 else 0
		check(n > p.mask.size() / 6, "%s: has an opening, %d of %d" % [shape, n, p.mask.size()])
		p.lay(true)
		for i in 4000:
			p.spray(p.bare(), STEP)
			if p.done() or p.covered() > 0.97:
				break
		check(p.covered() > 0.965, "'%s': painted, %.2f" % [shape, p.covered()])
		check(p.loose < 0.01, "'%s': the template keeps it in, %.3f" % [shape, p.loose])
		p.lay(false)
		check(p.done(), "'%s': done when the template is off" % shape)
	var o := RoadPanel.make(self, Transform3D.IDENTITY, Vector2(0.6, 3.0))
	for i in 60:
		o.spray(Vector3(0.32, 0, 0), STEP)
	check(o.loose > 0.05, "with no template it goes beside: %.2f" % o.loose)
	var f := RoadPanel.make(self, Transform3D.IDENTITY, Vector2(0.6, 3.0))
	f.finish()
	check(f.covered() > 0.99 and f.wet == 0.0, "yesterday's half is dry")


func _tables() -> void:
	var c := RoadCrew.new()
	for k: String in RoadCrew.KINDS:
		var q: Array = RoadCrew.KINDS[k]
		check(q.size() == 6 and q[1].size() >= 2 and q[2] > 5 and q[3] > 100 and q[4] < c.levels.size(), "%s is described" % k)
		check(k == "signdown" or RoadCrew.LONG.has(k), "%s has a length" % k)
	for k: String in RoadCrew.FORMS:
		check(RoadCrew.KINDS.has(k), "forms of %s, which there is" % k)
		for f: String in RoadCrew.FORMS[k]:
			var q: Array = RoadCrew.FORMS[k][f]
			check(f != "" and q.size() == 4 and q[1].size() >= 2 and q[2] + RoadCrew.KINDS[k][2] > 5 and q[3] + RoadCrew.KINDS[k][3] > 100, "%s, %s is described" % [k, f])
	for f: String in RoadCrew.LITTER:
		check(f == "" or RoadCrew.FORMS.debris.has(f), "litter of a form there is: %s" % f)
	for k: String in RoadHands.SCRAP:
		check(RoadCoach.a(k) != k, "%s has a name" % k)
	_deals()
	var level := [0, 0, 0, 0]
	for k: String in RoadCrew.KINDS:
		level[RoadCrew.KINDS[k][4]] += 1
	check(level.all(func(n: int) -> bool: return n > 0), "every level brings something new: %s" % [level])
	for k: String in RoadCrew.NEEDS:
		check(RoadCrew.PARTS.has(RoadCrew.NEEDS[k]), "%s uses a part that can be bought" % k)
	for l: String in RoadCoach.LESSONS:
		check(RoadCrew.KINDS.has(RoadCoach.LESSONS[l][2]), "lesson %s is a job there is" % l)
	for k: String in RoadTruck.RACK:
		check(RoadCoach.a(k) != k or k == "scrap", "%s has a name" % k)
	for a: String in RoadTruck.RACK:
		for b: String in RoadTruck.RACK:
			if a < b:
				var over := RoadTruck.grip(a).intersection(RoadTruck.grip(b)).size
				check(minf(over.y, over.z) < 0.05, "%s and %s hang apart on the truck: %s" % [a, b, over])
	c.helper.free()
	c.free()


## No form twice in a row, all of them in the end, and a name nobody knows is the plain one.
func _deals() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var had := {}
	var seen := {}
	var last := "?"
	for i in 60:
		var j := {"kind": "pothole", "title": "Pothole", "text": "", "limit": 16, "pay": 260.0}
		Forms.deal(j, RoadCrew.FORMS, rng, had)
		var f := Forms.of(j, RoadCrew.FORMS)
		check(f != last and Forms.fits(j, RoadCrew.FORMS), "another form than the last: %s" % f)
		last = f
		seen[f] = true
	check(seen.size() == RoadCrew.FORMS.pothole.size() + 1, "all of them come: %s" % [seen.keys()])
	for f: Variant in ["nonsense", 7, null, "gone"]:
		check(Forms.of({"kind": "pothole", "form": f}, RoadCrew.FORMS) == "" and not Forms.fits({"kind": "pothole", "form": f}, RoadCrew.FORMS), "no such form: %s" % f)
	check(Forms.fits({"kind": "pothole"}, RoadCrew.FORMS), "a call from before there were forms")
