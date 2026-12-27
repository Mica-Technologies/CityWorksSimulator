extends Node
## How loud the sirens are, without a window. The sound is mixed as for a player, and its level is read off the buses:
##   godot --headless --path game res://scenes/siren_test.tscn -- --test
## Every siren is on the city's bus, clear but not painful when it goes by, faint two streets off, and silent when the
## city's sound is off. None goes on when what it belongs to is gone.

const FAR := [2.0, 5.0, 10.0, 50.0, 150.0, 300.0]

var fails := 0
var checks := 0
var ear := Camera3D.new()


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_go()


## The highest level of a bus over a while, in dB.
func level(bus: String, secs := 0.45) -> float:
	var i := AudioServer.get_bus_index(bus)
	await get_tree().create_timer(0.25).timeout
	var most := -200.0
	var by := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < by:
		await get_tree().process_frame
		most = maxf(most, maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0)))
	return most


func _go() -> void:
	AudioServer.set_bus_mute(0, false)
	add_child(ear)
	ear.current = true
	var fire := FireRuns.new()
	add_child(fire)
	fire.setup(null, null)
	fire.set_process(false)
	fire._node.visible = true
	var ems := EmsRuns.new()
	add_child(ems)
	ems.setup(null, null)
	ems.set_process(false)
	var traffic := Traffic.new()
	var crashes := Crashes.new()
	crashes.traffic = traffic
	add_child(crashes)
	crashes.set_process(false)
	crashes.set_physics_process(false)
	var e := {"bits": []}
	crashes._noise(e, "siren", Vector3.ZERO, -4.0)
	var car := PoliceCar.new()
	add_child(car)
	var engine := EngineTruck.new()
	add_child(engine)
	for t: Truck in [car, engine]:
		t.set_process(false)
		t.set_physics_process(false)
	var own := Truck.new()
	add_child(own)
	own.set_process(false)
	own.set_physics_process(false)
	var rig := AmbulanceRig.fit(own)
	rig.set_process(false)
	engine.set_siren("wail")
	var all := {"city engine": fire._siren, "city ambulance": ems._siren, "city patrol car": e.siren, "own patrol car": car._siren, "own engine": engine._voice, "own ambulance": rig._siren}
	var owns := {"own patrol car": car, "own engine": engine, "own ambulance": own}
	var who := Player.new()
	for name_: String in all:
		all[name_].stop()
	await get_tree().create_timer(0.3).timeout
	for name_: String in all:
		var a: AudioStreamPlayer3D = all[name_]
		var said := []
		a.play()
		var at := {}
		for d: float in FAR:
			ear.global_position = a.global_position + Vector3(d, 0, 0)
			at[d] = await level("City")
			said.append("%.0f m %.1f" % [d, at[d]])
		ok(a.bus == &"City", "%s: it is on the city's bus: %s" % [name_, a.bus])
		ok(at[2.0] < -14.0 and at[5.0] < -14.0, "%s: it doesn't hurt when it goes by: %.1f dB" % [name_, at[5.0]])
		ok(at[10.0] > -24.0 and at[50.0] > -34.0, "%s: it is well heard close by: %.1f dB at 10 m, %.1f at 50" % [name_, at[10.0], at[50.0]])
		ok(at[150.0] < -34.0 and at[300.0] < -50.0, "%s: it is faint two streets off: %.1f dB at 150 m, %.1f at 300" % [name_, at[150.0], at[300.0]])
		ear.global_position = a.global_position + Vector3(1.8, 0, 0)
		if owns.has(name_):
			(owns[name_] as Truck).driver = who
			var inside := await level("City")
			(owns[name_] as Truck).driver = null
			said.append("at the wheel %.1f" % inside)
			ok(inside < at[2.0] - 5.0, "%s: it is quieter at the wheel than beside it: %.1f dB, %.1f" % [name_, inside, at[2.0]])
		if name_ == "own ambulance":
			rig.lit = true
			var behind := await level("City")
			rig.lit = false
			ok(behind < at[2.0] - 5.0, "and in the back: %.1f dB" % behind)
		for db: float in [-20.0, -40.0]:
			GameState.city_db = db
			GameState.apply()
			var low := await level("City")
			said.append("the city at %.0f: %.1f" % [db, low])
			ok(low < at[2.0] + (db + 2.0 if db > -39.0 else -60.0), "%s: the slider for the city turns it down: %.1f dB at %.0f" % [name_, low, db])
		GameState.city_db = 0.0
		GameState.apply()
		print("  %s on %s: %s" % [name_, a.bus, ", ".join(said)])
		a.stop()
		await get_tree().create_timer(0.2).timeout
	_gone(crashes, traffic, fire)
	who.free()
	traffic.free()
	print("sirens: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A siren whose car is gone, or stuck for good.
func _gone(crashes: Crashes, traffic: Traffic, fire: FireRuns) -> void:
	var e := {"bits": [], "came": -1.0}
	var sirens := func() -> int: return e.bits.filter(func(n: Node) -> bool: return n is AudioStreamPlayer3D and n.playing).size()
	for i in 3:
		var c := Traffic.Car.new()
		c.dir = Vector3.FORWARD
		c.old_dir = c.dir
		traffic.cars.append(c)
		e.police = c
		crashes._noise(e, "siren", c.pos, -4.0)
		crashes._beacons(e)
		ok(sirens.call() == 1, "patrol car %d on its way to a crash: one siren is heard, %d" % [i + 1, sirens.call()])
		if i == 1:
			c.stopped = 60.0
			crashes._beacons(e)
			ok(sirens.call() == 0, "a patrol car that is stuck doesn't wail for good")
			c.stopped = 0.0
			crashes._beacons(e)
			ok(sirens.call() == 1, "and does again when it gets on")
		traffic.cars.clear()
		crashes._beacons(e)
		ok(sirens.call() == 0, "and none when it is gone from the street: %d" % sirens.call())
	var from := Node3D.new()
	add_child(from)
	fire.rolling = from
	fire.wail = true
	fire._process(0.01)
	ok(fire._siren.playing, "an engine that leaves its station has its siren on")
	fire.rolling = null
	fire._process(0.01)
	ok(not fire._siren.playing and not fire._node.visible, "and nothing goes on wailing when that engine is gone")
	var eng := Traffic.Car.new()
	eng.dir = Vector3.FORWARD
	eng.old_dir = eng.dir
	eng.pos = Vector3(0, 0, 500)
	eng.v = 5.0
	traffic.cars.append(eng)
	fire.traffic = traffic
	fire.signals = Signals.new()
	fire.engine = eng
	fire._process(0.01)
	ok(fire._siren.playing, "an engine on its way has its siren on")
	eng.v = 0.0
	eng.stopped = 60.0
	fire._process(0.01)
	ok(not fire._siren.playing, "one that is stuck in the street stops wailing")
	fire.signals.free()
