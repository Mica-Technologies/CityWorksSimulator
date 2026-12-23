extends Node3D
## Tests of the traffic detail, without a window:
##   godot --headless --path game res://scenes/police_test.tscn -- --test
## Drivers and walkers go by an officer's hand before the signal, two streets told to go together meet, and a junction
## that is run well costs drivers less than the same one left alone. --sweep prints the waits at many junctions.

const DT := Traffic.STEP

var fails := 0
var checks := 0
var net: Dictionary
var signals: Signals
var traffic: Traffic


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var map: Dictionary = Maps.find(GameState.map_id)
	net = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	signals = Signals.new()
	add_child(signals)
	signals.setup(net, 36000.0)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(net, signals)
	signals.set_process(false)
	traffic.set_process(false)
	if GameState.args.has("sweep"):
		_sweep()
	else:
		_words()
		_obey()
		_clash()
		_better()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Cars an hour through a junction at ten in the morning, reckoned as Storms does.
func volume(s: SignalSite) -> float:
	var v := 0.0
	for a: Dictionary in s.approaches:
		v += net.edges[int(net.nodes[int(s.d.node)].legs[int(a.leg)].e)].vol * 0.5
	return v * 0.075


func crossroads() -> Array:
	return signals.sites.filter(func(s: SignalSite) -> bool: return s.approaches.size() == 4 and s.rail.is_empty() and s.d.district in ["urban", "downtown"] and not s.d.crosswalks.is_empty())


## Fills the streets round a junction and puts out its lights.
func dark(s: SignalSite) -> Officer:
	traffic.officers.clear()
	traffic.focus = s.at
	traffic.hour = 10.0
	traffic._rng.seed = 7
	signals.awake.clear()
	for q in signals.sites:
		if q.at.distance_to(s.at) < 450.0:
			signals.awake.append(q)
	s.cab.utility = false
	s.cab.battery = {}
	traffic.populate()
	run(3.0)
	var o := Officer.at(traffic, s)
	o.start()
	return o


func run(seconds: float) -> void:
	for i in int(seconds / DT):
		if i % 2 == 0:
			signals.step()
		traffic._step()


func _words() -> void:
	var s: SignalSite = crossroads()[0]
	var o := Officer.at(traffic, s)
	check(o.groups().size() == 2, "a crossroads has two streets: %s" % [o.groups()])
	check(o.name_of(0).contains("bound"), "an approach has a name: %s" % o.name_of(0))
	for i in 4:
		var h: Array = s.approaches[i].heading
		check(o.facing(s.at, -Vector3(h[0], 0, h[1])) == i, "looking down approach %d picks it" % i)
	o.tell(0, Officer.GO)
	check(o.moving(0) and not o.crossed(0) or s.aspect(s.approaches[0]) != "", "one street alone does not cross anybody")
	o.all_stop()
	check(o.says.all(func(w: String) -> bool: return w == Officer.STOP), "everybody is stopped")
	o.night = true
	o.wand = false
	var l := traffic.lane(int(s.approaches[0].lanes[0].id))
	check(o.word(l, 40.0) == "" and o.word(l, 5.0) == Officer.STOP, "at night, with no light, drivers see the officer late")
	o.wand = true
	check(o.word(l, 40.0) == Officer.STOP, "and with the wand in good time")
	var n := o.wave(0)
	check(n == 0 or o.lets(s.d.crosswalks[o._legs.find(0)]), "people waved over may go")


func _obey() -> void:
	var s: SignalSite = crossroads()[0]
	var o := dark(s)
	o.all_stop()
	run(6.0)
	o.passed = 0
	run(30.0)
	check(o.passed == 0, "with a hand up to everybody nobody comes through (%d did)" % o.passed)
	check(o.queue.max() >= 1, "and the lines grow: %s" % [o.queue])
	var g: Array = o.groups()[0]
	for i: int in g:
		o.tell(i, Officer.GO)
	var from := {}
	for i in int(25.0 / DT):
		run(DT)
		for c: Traffic.Car in traffic._on_node.get(int(s.d.node), []):
			from[o.index(traffic.lane(c.link.from))] = true
	check(not from.is_empty() and from.keys().all(func(i: int) -> bool: return i in g), "only those waved on go: %s of %s" % [from.keys(), g])
	# The same with the signal running, and against it.
	s.cab.utility = true
	run(5.0)
	o.all_stop()
	run(8.0)
	o.passed = 0
	run(90.0)
	check(o.passed == 0, "a hand up goes before a green light (%d went)" % o.passed)
	# Left turns held back.
	for i: int in g:
		o.tell(i, Officer.HOLD)
	var lefts := 0
	for i in int(40.0 / DT):
		run(DT)
		for c: Traffic.Car in traffic._on_node.get(int(s.d.node), []):
			lefts += int(c.link.mv == "L" and c.s < 1.0)
	check(lefts == 0, "the left turns wait when they are held (%d)" % lefts)
	o.stop()
	check(traffic.officers.is_empty(), "the officer has gone")


func _clash() -> void:
	var worst := 0
	var hits := 0
	var good := 0
	for s: SignalSite in crossroads().slice(0, 4):
		var o := dark(s)
		o.all_stop()
		run(20.0)
		for i in 4:
			o.tell(i, Officer.GO)
		run(40.0)
		worst += o.scares
		hits += o.hits
		check(o.clash > 35.0, "two streets told to go together is noticed (%.0f s)" % o.clash)
		o = dark(s)
		o.brain = true
		run(120.0)
		good += o.near
		check(o.scares + o.hits == 0, "and nobody has a scare for it")
		check(o.clash == 0.0, "an officer who knows the work never does it")
	print("  told to go together: %d near misses, %d crashes. Run well: %d of either" % [worst, hits, good])
	check(worst + hits > 0, "and it brings near misses and crashes")
	check(good * 4 <= worst + hits, "far more than a junction run well (%d to %d)" % [worst + hits, good])


func _better() -> void:
	var with := 0.0
	var without := 0.0
	var list := crossroads()
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return volume(a) > volume(b))
	for s: SignalSite in list.slice(0, 4):
		var o := dark(s)
		run(240.0)
		without += o.average()
		var a := o.average()
		o = dark(s)
		o.brain = true
		run(240.0)
		with += o.average()
		print("  %s: %.0f cars an hour, %.1f s each alone, %.1f s with an officer" % [s.d.name, volume(s), a, o.average()])
	check(with < without, "an officer saves drivers time at a busy junction (%.1f s to %.1f s)" % [with / 4.0, without / 4.0])


func _sweep() -> void:
	var list := crossroads()
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return volume(a) < volume(b))
	for k in 12:
		var s: SignalSite = list[k * (list.size() - 1) / 11]
		var o := dark(s)
		run(180.0)
		var a := [o.average(), o.passed, o.longest, o.near, o.hits]
		o = dark(s)
		o.brain = true
		run(180.0)
		print("%5.0f/h  alone %5.1f s %3d cars line %2d near %d   officer %5.1f s %3d cars line %2d near %d hits %d  lanes %d" % [volume(s), a[0], a[1], a[2], a[3], o.average(), o.passed, o.longest, o.near, o.hits, o._of_lane.size()])
