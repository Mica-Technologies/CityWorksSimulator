extends Node3D
## Tests of the ambulance crew's work, without a window:
##   godot --headless --path game res://scenes/medic_test.tscn -- --test
## Every condition left alone, treated by the orders, and treated wrongly; a heart that has stopped; the marks of a
## good call and of careless ones; the tables; the monitor's trace; and the ambulance's shape.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	GameState.automated = true
	_tables()
	_left_alone()
	_treated()
	_wrong()
	_heart()
	_marks()
	_missing()
	_trace()
	_shapes()
	await _poses()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _here(kind: String, seed_ := 1) -> Patient:
	var p := Patient.make(kind, seed_)
	p.waiting = false
	return p


func _tables() -> void:
	for k: String in MedicKit.KINDS:
		check(MedicKit.KINDS[k].size() == 6, "%s: a whole row" % k)
		if k == "rig":
			continue
		check(MedicKit.CONDITIONS.has(k) and MedicKit.TELLS.has(k) and MedicKit.SAYS.has(k), "%s: condition, tell and answers" % k)
		var c: Dictionary = MedicKit.CONDITIONS[k]
		check(int(c.age[0]) >= 18, "%s: adults only" % k)
		check(MedicKit.TEAMS.has(c.tell) and int(c.pri) in [1, 2, 3], "%s: team and hurry" % k)
		var bags := {}
		for g: Array in c.needs:
			for q: String in g:
				check(q == "cpr" or MedicKit.TREAT.has(q), "%s: %s is a treatment" % [k, q])
				if q != "cpr":
					bags[MedicKit.TREAT[q][2]] = true
		for q: String in c.okay + c.fx.keys() + c.harm.keys():
			check(MedicKit.TREAT.has(q), "%s: %s is a treatment" % [k, q])
		for q: String in c.exam:
			check(MedicKit.MEASURE.has(q) or q in ["look", "fast", "twelve", "breathing", "pulse"], "%s: %s can be checked" % [k, q])
		for b: String in bags:
			check(b == "" or b in c.gear or k == "sugar", "%s: the %s is on the list to bring" % [k, b])
		check("monitor" in c.gear, "%s: the monitor comes along" % k)
		var near := 0
		for g: Array in MedicKit.ALIKE:
			if k in g:
				near = maxi(near, g.size())
				check(g.all(func(o: String) -> bool: return MedicKit.CONDITIONS.has(o)), "%s: all alike exist" % k)
		check(near >= 3, "%s: there is something to mistake it for" % k)
		for text: String in MedicKit.KINDS[k][1]:
			for woman: bool in [true, false]:
				check("{" not in MedicKit.words(text, woman), "%s: words filled in: %s" % [k, text])
		for q: String in MedicKit.ASK:
			check("{" not in MedicKit.answer(q, k, true) and MedicKit.answer(q, k) != "", "%s: answers %s" % [k, q])
	for k: String in MedicKit.TREAT:
		check(MedicKit.TREAT[k][1] == "" or MedicKit.PARTS.has(MedicKit.TREAT[k][1]), "%s uses a part that exists" % k)
	var kept := {}
	for c: String in MedicKit.CUPBOARDS:
		for q: String in MedicKit.CUPBOARDS[c][1]:
			kept[q] = true
	check(kept.size() == MedicKit.PARTS.size(), "every part has a cupboard")


func _left_alone() -> void:
	for k: String in MedicKit.CONDITIONS:
		var p := _here(k)
		var s := p.s
		p.step(600.0)
		if float(p.c.worse) > 0.0:
			check(p.s > s, "%s: gets worse when nothing is done: %.2f to %.2f" % [k, s, p.s])
		elif not p.stopped:
			check(absf(p.s - s) < 0.01, "%s: stays as it is" % k)
		for q: String in ["hr", "sys", "spo2", "sugar", "temp", "rr"]:
			check(is_finite(p.now[q]) and p.now[q] >= 0.0 and p.now[q] < 400.0, "%s: %s is a number that can be: %s" % [k, q, p.now[q]])
		# While nobody is there it hardly changes: a long drive is marked by the clock, not by the patient.
		var far := Patient.make(k, 1)
		far.step(1800.0)
		check(far.s <= far.began + 0.081, "%s: waits for the crew: %.2f" % [k, far.s])
		# The same number is the same patient.
		check(Patient.make(k, 7).who() == Patient.make(k, 7).who(), "%s: the same person again" % k)


## Gives everything the orders ask for.
func _give(p: Patient) -> void:
	for g: Array in p.c.needs:
		p.give("dextrose" if "dextrose" in g and not p.can_swallow() else g[0])
	if p.least < 94.0:
		p.give("oxygen")


func _treated() -> void:
	for k: String in MedicKit.CONDITIONS:
		if k in ["arrest", "lift", "stroke"]:
			continue
		for seed_ in 4:
			var alone := _here(k, seed_)
			var p := _here(k, seed_)
			_give(p)
			alone.step(900.0)
			p.step(900.0)
			check(p.s < alone.s - 0.03 or p.kind == "standby" and p.s < alone.s, "%s: treatment helps: %.2f against %.2f" % [k, p.s, alone.s])
			if p.c.go[0] != "hot" or k == "allergy" or k == "heat":
				check(p.better(), "%s: better after a quarter of an hour: %.2f from %.2f" % [k, p.s, p.began])
	var p := _here("sugar", 3)
	_give(p)
	p.step(600.0)
	check(p.now.sugar > 70.0 and p.now.awake > 0.85, "sugar: awake and over 70: %s" % p.now)
	p = _here("overdose", 2)
	check(p.now.rr < 6.0 and p.now.spo2 < 82.0, "overdose: hardly breathes")
	p.give("bvm")
	p.step(90.0)
	check(p.now.spo2 > 90.0, "overdose: the bag brings the oxygen up: %.0f" % p.now.spo2)
	p.give("naloxone")
	p.step(300.0)
	check(p.now.rr > 9.0 and p.now.awake > 0.6, "overdose: breathes again: %s" % p.now)
	p = _here("stroke", 2)
	var s := p.s
	for q: String in ["oxygen", "iv", "sit_up"]:
		p.give(q)
	p.step(600.0)
	check(p.s >= s, "stroke: nothing in the box treats it")


func _wrong() -> void:
	for k: String in MedicKit.CONDITIONS:
		for q: String in MedicKit.CONDITIONS[k].harm:
			var p := _here(k)
			var s := p.s
			p.give(q)
			check(p.s > s, "%s: %s does harm" % [k, q])
	# What is not for it does not help.
	for q: Array in [["chest", "neb"], ["sugar", "naloxone"], ["asthma", "aspirin"], ["allergy", "aspirin"], ["fall", "neb"], ["heat", "aspirin"]]:
		var alone := _here(q[0])
		var p := _here(q[0])
		p.give(q[1])
		alone.step(600.0)
		p.step(600.0)
		check(p.s >= alone.s - 0.001, "%s: %s is no help" % q)


func _heart() -> void:
	for seed_ in 12:
		var p := _here("arrest", seed_)
		check(p.stopped and p.shockable(), "arrest: no pulse, and a rhythm to shock")
		check(not p.shock(), "arrest: a shock without compressions does not do it")
		p.pressing = true
		p.step(30.0)
		var n := 0
		while p.stopped and n < 4:
			n += 1
			p.pressing = false
			p.shock()
			if p.stopped:
				p.shock()
				check(p.stopped, "arrest: nor does a second one at once")
				p.pressing = true
				p.step(Patient.CPR_ROUND + 1.0)
		check(p.back and n <= 3, "arrest: it beats again after %d" % n)
		p.give("bvm")
		p.step(300.0)
		check(p.now.hr > 60.0 and p.now.sys > 80.0 and p.better(), "arrest: and goes on beating")
	var p := _here("arrest", 1)
	p.step(600.0)
	check(p.rhythm == "asystole" and not p.shockable(), "arrest: left alone the heart goes still")
	check(not p.shock() and p.stopped, "arrest: and a shock does nothing for it")


## A call as it stands when the report goes in.
func _call(kind: String, change := Callable()) -> Dictionary:
	var t := MedicTrade.new()
	t.patient = _here(kind)
	var p := t.patient
	var home: bool = p.c.go[0] == "release"
	t.active = {"kind": kind, "deeds": [], "limit": 40, "info": {"stage": "released" if home else "given", "scene": true, "gloves": true, "seen": {"airway": 1, "breathing": 1, "pulse": 1, "look": 1, "fast": 1, "twelve": 1, "temp": 1, "sugar": 1},
		"asked": {"what": "", "history": "", "medicines": ""}, "got": {}, "t_there": 6.0, "t_left": 18.0, "t_in": 26.0, "hot": p.c.go[0] == "hot", "told": p.c.tell, "dx": kind, "cot": "rig", "clean": true, "packed": true}}
	for m: String in MedicKit.FIRST:
		t.active.info.got[m] = [[7.0, ""], [15.0, ""]]
	_give(p)
	if kind == "arrest":
		p.shocks = 1
	t.minutes = 30.0
	if change.is_valid():
		change.call(t)
	var notes := []
	var out := t.score(t.active.info.dx, notes)
	out.total = 0
	for k: String in ["safety", "care", "cause", "time", "records"]:
		out.total += int(out[k])
	out.notes = notes
	t.free()
	return out


func _marks() -> void:
	for k: String in MedicKit.CONDITIONS:
		var r := _call(k)
		check(r.total == 100, "%s: a good call is a hundred: %s" % [k, r])
	var less := func(what: String, kind: String, part: String, change: Callable) -> void:
		var r := _call(kind, change)
		check(r.total < 100 and r[part] < {"safety": 35, "care": 20, "cause": 20, "time": 15, "records": 10}[part], "%s costs marks: %s" % [what, r])
	less.call("No gloves", "chest", "safety", func(t: MedicTrade) -> void: t.blame(10, "Touched the patient with no gloves on"))
	less.call("Not looking at the scene", "crash", "safety", func(t: MedicTrade) -> void: t.blame(8, "Walked in"))
	less.call("A siren for nothing", "fall", "safety", func(t: MedicTrade) -> void: t.active.info.hot = true)
	less.call("No siren for a stroke", "stroke", "care", func(t: MedicTrade) -> void: t.active.info.hot = false)
	less.call("No aspirin", "chest", "care", func(t: MedicTrade) -> void: t.patient.given.erase("aspirin"))
	less.call("Aspirin for a stroke", "stroke", "care", func(t: MedicTrade) -> void: t.patient.give("aspirin"))
	less.call("Needless naloxone", "sugar", "care", func(t: MedicTrade) -> void: t.patient.give("naloxone"))
	less.call("The wrong team", "stroke", "care", func(t: MedicTrade) -> void: t.active.info.told = "trauma")
	less.call("No shock", "arrest", "care", func(t: MedicTrade) -> void: t.patient.shocks = 0)
	less.call("The wrong diagnosis", "asthma", "cause", func(t: MedicTrade) -> void: t.active.info.dx = "chest")
	less.call("Coming late", "chest", "time", func(t: MedicTrade) -> void: t.active.info.t_there = 16.0)
	less.call("Staying too long", "crash", "time", func(t: MedicTrade) -> void: t.active.info.t_left = 60.0)
	less.call("No vital signs", "chest", "records", func(t: MedicTrade) -> void: t.active.info.got = {})
	less.call("No questions", "chest", "records", func(t: MedicTrade) -> void: t.active.info.asked = {})
	less.call("Nobody told", "chest", "records", func(t: MedicTrade) -> void: t.active.info.told = "")
	less.call("Questions before the bleeding", "worker", "care", func(t: MedicTrade) -> void: t.active.info.first_aid = 120.0)
	less.call("No second look after the treatment", "asthma", "records", func(t: MedicTrade) -> void: t.active.info.t_treat = 16.0)
	var dark := _call("chest", func(t: MedicTrade) -> void:
		t.active.info.t_there = 13.0
		t.active.info.slow_there = 5.0
		t.active.info.t_left = 25.0)
	check(dark.total == 100, "Dark signals on the way cost no marks: %s" % dark)
	var worst := _call("chest", func(t: MedicTrade) -> void:
		t.blame(35, "Gave a shock while somebody was touching the patient")
		t.patient.given.clear()
		t.active.info.dx = "asthma")
	check(worst.safety == 0 and worst.total <= 45, "A careless call is a bad one: %s" % worst)
	check(MedicTrade._stars(100) == 5 and MedicTrade._stars(54) == 1, "stars")


## What was not put back overnight costs time, and no call hangs on it.
func _missing() -> void:
	var t := MedicTrade.new()
	t.patient = _here("chest")
	t.active = {"kind": "chest", "deeds": [], "limit": 40, "info": {"stage": "scene"}}
	var parts := Kit.PARTS
	var stock := Kit.stock
	Kit.PARTS = MedicKit.PARTS
	Kit.stock = {"aspirin": 0}
	check(not t._use_up("aspirin") and t.minutes >= 2.0, "aspirin that is not there costs time: %.1f minutes" % t.minutes)
	check(t._use_up("aspirin"), "and somebody brings it, so that the call can go on")
	Kit.PARTS = parts
	Kit.stock = stock
	t.free()


func _trace() -> void:
	for r: String in ["sinus", "afib", "vf", "asystole"]:
		var top := -9.0
		var low := 9.0
		for i in 4000:
			var y := RhythmStrip.wave(r, i * 0.005, 80.0)
			top = maxf(top, y)
			low = minf(low, y)
		check(top < 1.4 and low > -1.2, "%s: stays on the glass: %.2f to %.2f" % [r, low, top])
		check(top < 0.1 if r == "asystole" else top > 0.5, "%s: as high as it should be: %.2f" % [r, top])


func _shapes() -> void:
	var m := Vehicles.mesh("ambulance")
	var b := m.get_aabb()
	check(m.get_surface_count() > 3 and absf(b.size.z - Vehicles.LENGTH.ambulance) < 0.5, "the ambulance is as long as it says: %s" % b)
	check(b.position.y > -0.05 and b.end.y < 3.3, "and stands on its wheels: %s" % b)
	check(Traffic.MIX[-1][0] == "ambulance" and Traffic.MIX[-1][1] == 0.0, "it is last in the mix, and never comes by itself")
	for what: String in ["airway", "monitor", "drugs", "splints", "cart", "seat"]:
		check(Ambulance.bag(what).get_surface_count() > 0, "%s has a shape" % what)
	check(Ambulance.cot(true).get_aabb().end.y < Ambulance.cot(false).get_aabb().end.y - 0.4, "the stretcher folds")
	var e := {"how": "rear", "wrecks": []}
	check(not MedicTrade.hurt(e) and MedicTrade.hurt({"how": "pole", "wrecks": []}), "who is hurt goes by how hard they hit")


## The parts that are pointed at are where those parts of the body really are, in every pose, and face up when lying.
func _poses() -> void:
	for seed_: int in [3, 40]:
		var b := PatientBody.make(_here("fall", seed_), seed_)
		add_child(b)
		var tries := 0
		while not b.who.ready_ and tries < 600:
			tries += 1
			await get_tree().process_frame
		check(b.who.ready_, "the patient is made")
		for pose: String in ["sit", "ground", "stand", "lie", "raised"]:
			b.raised = pose == "raised"
			b.set_pose("lie" if b.raised else pose)
			for i in 60:
				b._process(0.1)
			var sk := b.who.skel
			var bone := func(i: int) -> Vector3: return sk.global_transform * sk.get_bone_global_pose(i).origin
			var up: Vector3 = (sk.global_transform.basis * sk.get_bone_global_pose(Human.HEAD).basis).y
			var front: Vector3 = -(sk.global_transform.basis * sk.get_bone_global_pose(Human.CHEST).basis).z
			var at := func(z: String) -> Vector3: return (b.zones[z] as Usable).global_position
			var head: Vector3 = bone.call(Human.HEAD) + up * 0.10
			check(head.distance_to(at.call("head")) < 0.24, "%s: the head is where it is pointed at: %s, %s" % [pose, head, at.call("head")])
			var chest: Vector3 = bone.call(Human.CHEST) + front * 0.1
			check(chest.distance_to(at.call("chest")) < 0.30, "%s: and the chest: %s, %s" % [pose, chest, at.call("chest")])
			check(b.who.hand().distance_to(at.call("finger")) < 0.30, "%s: and the hand: %s, %s" % [pose, b.who.hand(), at.call("finger")])
			var foot: Vector3 = (bone.call(Human.SHIN_L) + bone.call(Human.SHIN_L + 1)) / 2.0      # half way from the knee to the ankle
			check(foot.distance_to(at.call("leg")) < 0.42, "%s: and the legs: %s, %s" % [pose, foot, at.call("leg")])
			check(minf(head.y, foot.y) > 0.02, "%s: nothing is under the floor" % pose)
			if pose == "lie":
				check(front.y > 0.9 and head.z > 0.66 and head.z < 0.92, "lying: face up, head on the pillow: %s, %s" % [front, head])
			if b.raised:
				check(head.distance_to(at.call("head")) < 0.16 and head.y > 0.36, "sitting up on the stretcher: %s, %s" % [head, at.call("head")])
		b.free()
