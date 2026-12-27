extends Node3D
## Tests of the engine company's work, without a window:
##   godot --headless --path game res://scenes/engine_company_test.tscn -- --test
## A room fire grows, a shut door holds it, sprinklers hold it too if their valve is open, and a hose puts it out;
## the pump gives what its pressure and its hose allow; a dead hydrant gives nothing; air runs out.

const DT := 0.25

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_growth()
	_doors()
	_sprinklers()
	_hose()
	_pump()
	_hydrants()
	_air()
	_car()
	_marks()
	_luck()
	_words()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Two rooms side by side with a corridor between them, which leads to the street.
func _house(door_open: bool, heads := false, water := true) -> FireSim:
	var s := FireSim.new(7)
	s.add_rooms([_room("Office", 0, 0, 5, 5), _room("Corridor", 5, 0, 8, 5), _room("Storage", 8, 0, 13, 5)])
	s.add_portal(0, 1, Vector3(5, 0, 2.5), 0.9, 2.1, true)
	s.add_portal(1, 2, Vector3(8, 0, 2.5), 0.9, 2.1, true)
	s.add_portal(1, -1, Vector3(6.5, 0, 0), 0.9, 2.1, true)
	for p: Dictionary in s.portals:
		p.open = door_open
	if heads:
		s.add_sprinkler(Vector3(1.8, 2.6, 2.5), 0)
		s.add_sprinkler(Vector3(3.8, 2.6, 2.5), 0)
	s.water_on = water
	return s


func _room(name_: String, x0: float, z0: float, x1: float, z1: float) -> Dictionary:
	return {"name": name_, "rect": [x0, z0, x1, z1], "floor_y": 0.0, "ceil_y": 2.7}


const SEAT := Vector3(2.5, 0.4, 2.5)


func _growth() -> void:
	var s := _house(true)
	check(s.ignite(SEAT), "it lights")
	s.advance(60.0)
	var early := s.total_q()
	s.advance(120.0)
	var later := s.total_q()
	check(early > 5.0 and later > early * 2.0, "it grows: %.0f kW, then %.0f" % [early, later])
	check(s.depth(s.rooms[0]) > 0.5, "smoke hangs under the ceiling, %.1f m deep" % s.depth(s.rooms[0]))
	var up := s.smoke_at(0, Vector3(1, 2.4, 1))
	var low := s.smoke_at(0, Vector3(1, 0.3, 1))
	check(up > low, "it is easier to see near the floor: %.3f over %.3f" % [up, low])
	check(s.temp_at(0, Vector3(1, 2.4, 1)) > s.temp_at(0, Vector3(1, 0.3, 1)) + 20.0, "and cooler")


func _doors() -> void:
	var open := _house(true)
	var shut := _house(false)
	for s: FireSim in [open, shut]:
		s.ignite(SEAT)
		s.advance(240.0)
	var a := open.density(open.rooms[1]) * open.depth(open.rooms[1])
	var b := shut.density(shut.rooms[1]) * shut.depth(shut.rooms[1])
	check(a > b * 3.0, "a shut door keeps the smoke in: %.4f open, %.4f shut" % [a, b])
	check(open.total_q() > shut.total_q(), "and the air out: %.0f kW open, %.0f shut" % [open.total_q(), shut.total_q()])


func _sprinklers() -> void:
	var good := _house(true, true, true)
	var off := _house(true, true, false)
	for s: FireSim in [good, off]:
		s.ignite(SEAT)
		s.advance(420.0)
	check(good.sprinklers.any(func(h: Dictionary) -> bool: return h.fused), "a sprinkler opens")
	check(good.total_q() < off.total_q() * 0.5, "with its valve open it holds the fire: %.0f kW, and %.0f with the valve shut" % [good.total_q(), off.total_q()])
	check(good.fire_damage() < off.fire_damage(), "and less burns")


## Sweeps from one burning cell to the next, as a nozzle does.
func _spray(s: FireSim, seconds: float, lps: float, strength := 1.0) -> void:
	for i in int(seconds / DT):
		var at := SEAT
		var top := 0.0
		for c: Dictionary in s.rooms[0].cells:
			if c.burning and c.q > top:
				top = c.q
				at = Vector3(c.x, 0.4, c.z)
		s.apply_agent(at, 1.4, "hose", DT, lps, strength)
		s.advance(DT)


func _hose() -> void:
	var s := _house(true)
	s.ignite(SEAT)
	s.advance(300.0)
	var before: float = s.rooms[0].q
	_spray(s, 60.0, 9.5, 1.6)
	check(before > 200.0 and s.rooms[0].q < before * 0.1, "a good line knocks a room of %.0f kW down to %.0f in a minute" % [before, s.rooms[0].q])
	check(s.burning(), "but what has spread through the open doors burns on: %.0f kW" % s.total_q())
	var weak := _house(true)
	var strong := _house(true)
	for q: FireSim in [weak, strong]:
		q.ignite(SEAT)
		q.advance(300.0)
	_spray(weak, 8.0, 0.6, 0.1)
	_spray(strong, 8.0, 9.5, 1.6)
	check(weak.total_q() > strong.total_q(), "a trickle does less: %.0f kW against %.0f" % [weak.total_q(), strong.total_q()])
	var t := _house(true)
	t.ignite(SEAT)
	t.advance(200.0)
	var hot := t.layer_temp(t.rooms[0])
	t.cool(Vector3(2.5, 1.0, 2.5), 3.0, 2.0)
	check(t.layer_temp(t.rooms[0]) < hot, "fog cools the smoke: %.0f to %.0f C" % [hot, t.layer_temp(t.rooms[0])])


func _run(p: EnginePump, seconds: float, open := true, heads := 0) -> void:
	for i in int(seconds / 0.1):
		p.step(0.1, open, heads)


func _pump() -> void:
	var p := EnginePump.new()
	p.line_gate = true
	p.tank_valve = true
	p.throttle = 0.48
	_run(p, 3.0)
	check(p.psi <= 0.0, "nothing before the pump is engaged")
	p.engaged = true
	_run(p, 5.0)
	check(absf(p.nozzle_gpm - 150.0) < 12.0, "120 psi gives about 150 gallons a minute: %.0f" % p.nozzle_gpm)
	check(absf(EnginePump.friction(150.0, 200.0, EnginePump.NOZZLE_C) - 70.0) < 5.0, "and the hose keeps 70 of them")
	check(p.psi > EnginePump.RIGHT[0] and p.psi < EnginePump.RIGHT[1], "that is in the right range")
	var before := p.tank
	_run(p, 60.0)
	check(absf(before - p.tank - 150.0) < 15.0, "a minute takes %.0f gallons from the tank" % (before - p.tank))
	_run(p, 400.0)
	check(p.tank < 1.0 and p.nozzle_gpm < 1.0, "the tank runs dry, and so does the nozzle")
	p.main_gpm = 1100.0
	p.main_psi = 60.0
	_run(p, 5.0)
	check(p.nozzle_gpm < 1.0, "a hydrant does nothing while the intake is shut")
	p.intake_open = true
	p.refill = true
	_run(p, 30.0)
	check(p.nozzle_gpm > 130.0 and p.tank > 50.0, "with it open the line runs and the tank fills: %.0f gpm, %.0f gallons" % [p.nozzle_gpm, p.tank])
	check(p.intake > 5.0 and p.intake <= 60.0, "intake reads %.0f" % p.intake)
	p.fdc_gate = true
	check(p.feeds_fdc(), "it feeds the sprinklers at %.0f psi" % p.psi)
	p.throttle = 0.2
	_run(p, 5.0)
	check(not p.feeds_fdc(), "but not at %.0f" % p.psi)
	check(EnginePump.through(120.0, 200.0, 15.5, 21.2) > EnginePump.through(120.0, 400.0, 15.5, 21.2), "longer hose, less water")


func _hydrants() -> void:
	var n := WaterNet.new()
	n.setup({"edges": [], "water": {"tower": {"pipe": 0, "top": 150.0},
		"pipes": [{"e": 0, "a": 0, "b": 1, "d": 12, "v": [-1, -1]}, {"e": 0, "a": 1, "b": 2, "d": 8, "v": [0, -1]}, {"e": 0, "a": 2, "b": 3, "d": 8, "v": [-1, -1]}],
		"valves": [[0, 60, 0, 1, 0]],
		"hydrants": [[0, 60, 0, 0, 1, 0, 0, 60, 0, 5], [50, 60, 0, 0, 1, 2, 50, 60, 0, 5]]}})
	check(n.flow(0) == 0.0, "a shut hydrant gives nothing")
	n.hyd_open[0] = 1.0
	check(n.flow(0) > 500.0, "an open one gives plenty: %.0f" % n.flow(0))
	n.hyd_shut[0] = true
	check(n.flow(0) == 0.0, "a dead one gives nothing, however far it is opened")
	n.hyd_open[1] = 1.0
	check(n.flow(1) > 200.0, "the next one works: %.0f" % n.flow(1))
	n.turn(0, 0.0)
	check(n.flow(1) == 0.0, "until its main is shut off")
	var p := EnginePump.new()
	p.engaged = true
	p.intake_open = true
	p.line_gate = true
	p.throttle = 0.48
	p.main_gpm = n.flow(1)
	_run(p, 5.0)
	check(p.nozzle_gpm < 1.0 and not p.has_water(), "and the pump has nothing to give")


func _air() -> void:
	var a := AirPack.new()
	a.breathe(60.0, 1.0)
	check(a.psi == AirPack.FULL and not a.good(), "no air is used off the back")
	a.worn = true
	a.mask = true
	check(a.good(), "mask on, air good")
	var bells := 0
	var t := 0.0
	while a.psi > 0.0 and t < 5000.0:
		bells += int(a.breathe(0.5, 1.0))
		t += 0.5
		if a.psi > AirPack.BELL + 5.0 and a.ringing():
			check(false, "the bell is early")
	check(bells == 1, "the bell starts once")
	check(t > 720.0 and t < 1200.0, "hard work empties it in %.0f minutes" % (t / 60.0))
	check(not a.good() and not a.ringing(), "empty")
	a.refill()
	check(a.minutes(0.0) > a.minutes(1.0), "rest makes it last")


func _car() -> void:
	var c := CarFire.new()
	for i in 240:
		c.step(0.25)
	check(c.q > 1200.0, "a car fire grows: %.0f kW" % c.q)
	for i in 1200:
		c.step(0.25)
		c.water(9.5, 0.25)
	check(c.burning() and c.q <= CarFire.UNDER + 20.0, "under a shut hood it goes on: %.0f kW" % c.q)
	c.hood = true
	for i in 200:
		c.step(0.25)
		c.water(9.5, 0.25)
	check(c.out, "with the hood open it goes out")
	for i in 500:
		c.step(0.25)
	check(c.burning(), "left warm, it lights again")


func _marks() -> void:
	var good := {"blames": [], "wrong": [], "cause": true, "true_cause": "X", "minutes": 10.0, "limit": 40, "records": 10, "why": ""}
	check(EngineMarks.sum(good).total == 100 and EngineMarks.sum(good).stars == 5, "a clean run is a hundred")
	var r := good.duplicate()
	r.cause = false
	check(EngineMarks.sum(r).total == 80, "the wrong cause costs 20")
	r = good.duplicate()
	r.cause = null
	check(EngineMarks.sum(r).total == 100, "nothing to find out costs nothing")
	r = good.duplicate()
	r.blames = [[15, "a"], [15, "b"], [20, "c"]]
	check(EngineMarks.sum(r).total == 65 and EngineMarks.sum(r).stars == 2, "safety is 35 at most, and without it two stars at most")
	r = good.duplicate()
	r.records = 5
	r.minutes = 80.0
	check(EngineMarks.sum(r).total == 80, "late and short: %d" % EngineMarks.sum(r).total)
	r = good.duplicate()
	r.wrong = [[15, "a"], [15, "b"]]
	check(EngineMarks.sum(r).total == 80, "the work is 20 at most")


## Marks are for what the crew did, not for how the place happened to be.
func _luck() -> void:
	var e := EngineCompany.new()
	var tank := func(more: Dictionary) -> bool:
		e.active = {"kind": "room_fire", "deeds": [], "info": {"near_hydrants": [4], "water_at": 200.0, "scene_at": 60.0}}
		e.active.info.merge(more, true)
		return e.wrongs().any(func(q: Array) -> bool: return "tank" in q[1])
	check(tank.call({}), "a fire fought on the tank with a hydrant close by costs marks")
	check(not tank.call({"near_hydrants": []}), "not where there is no hydrant")
	check(not tank.call({"dry": {4: true}}), "nor where the only one is dead")
	e.active.info.erase("water_at")
	check(e.wrongs().is_empty(), "nor where the sprinklers had it out first: %s" % [e.wrongs()])
	e.free()


func _words() -> void:
	for k: String in EngineData.KINDS:
		check(EngineData.CAUSES.has(k), "%s has its causes" % k)
		for q: String in EngineData.causes(k):
			check(EngineData.says(q) != "" and EngineData.clue(q) != "", "%s can be found and named" % q)
	for plan: String in ["midrise", "apartments"]:
		check(not EngineData.spots(plan).is_empty(), "%s has somewhere a fire can start" % plan)
	var s := _house(true)
	check(EngineCompany._around(s, 0) == [0, 1, 2], "a search takes in the rooms round it: %s" % [EngineCompany._around(s, 0)])
	for l: AudioStreamWAV in [EngineSounds.yelp(), EngineSounds.air_horn(), EngineSounds.tones(), EngineSounds.bell(), EngineSounds.breath()]:
		check(l.data.size() > 1000, "a sound is made")
