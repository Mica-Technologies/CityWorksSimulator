extends Node3D
## What the city's traffic costs, by itself and without a window:
##   godot --headless --path game res://scenes/flow_bench.tscn -- --test [--map=merrimack] [--minutes=2]
## The same drive through the middle of the city, along a main street and past a crowd every time, a step at a time. It
## prints microseconds for a step of each part, and a number made of where every car went. A change that is only meant
## to be faster leaves that number as it was.

const PARTS := ["plan", "go", "draw", "signals"]

var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()


func _ready() -> void:
	var id := GameState.map_id
	add_child(world)
	world.setup(Maps.find(id))
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(signals)
	signals.setup(world.net, 17.0 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic.hour = 17.0
	var minutes := float(GameState.args.get("minutes", 2.0))
	# The signal with the most others round it is the middle of the city; the one with the fewest is the edge of it.
	var by: Array = []
	for s: SignalSite in signals.corners:
		var n := 0
		for o: SignalSite in signals.corners:
			if o.at.distance_to(s.at) < 500.0:
				n += 1
		by.append([n, s.at])
	by.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or a[0] == b[0] and a[1].x < b[1].x)
	for q: Array in [["middle", by[0][1], 0.0, 0], ["a drive", by[1][1], 14.0, 0], ["a crowd", by[2][1], 0.0, 60], ["others", by[3][1], 8.0, 10], ["edge", by[-1][1], 0.0, 0]]:
		_drive(q[0], q[1], q[2], q[3], minutes)
	get_tree().quit()


func _drive(what: String, at: Vector3, speed: float, people: int, minutes: float) -> void:
	Dice.again(5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	traffic._rng.seed = 99
	traffic.riders._rng.seed = 99
	Traffic.Car.made = 0
	traffic.clear()
	traffic.focus = at
	signals.focus = at
	signals.refresh()
	for s in signals.awake:
		s.catch_up = 0
	traffic.foci.list.clear()
	if what == "others":
		var o := Foci.Other.new()
		o.at = at + Vector3(900, 0, 300)
		traffic.foci.list.append(o)
	traffic._find_near()
	traffic.populate()
	traffic.obstacles = []
	for i in people:
		traffic.obstacles.append([at + Vector3(rng.randf_range(-120, 120), 0.0, rng.randf_range(-120, 120)), 0.35, i % 4 == 0])
	var way := Vector3(1, 0, 0.3).normalized()
	var took := {}
	for k: String in PARTS:
		took[k] = PackedInt32Array()
	var sum := 0
	for i in int(minutes * 60.0 * 15.0):
		var focus := at + way * minf(speed * i / 15.0, 900.0)
		traffic.focus = focus
		traffic.facing = way
		signals.focus = focus
		if i % 15 == 0:
			traffic._find_near()
			traffic.riders.look()
			signals.refresh()
		var a := Time.get_ticks_usec()
		if i % 3 != 2:
			signals.step()
		var b := Time.get_ticks_usec()
		traffic._plan()
		var c := Time.get_ticks_usec()
		traffic._go()
		var d := Time.get_ticks_usec()
		for f in 4:
			traffic._draw(f / 4.0)
		var e := Time.get_ticks_usec()
		took.signals.append(b - a)
		took.plan.append(c - b)
		took.go.append(d - c)
		took.draw.append((e - d) / 4)
		if i % 50 == 49:
			for car: Traffic.Car in traffic.cars:
				sum = hash([sum, car.lane, car.s, car.v, car.lat, car.pos, car.dir])
	var said := ""
	var all := 0.0
	for k: String in PARTS:
		var t: PackedInt32Array = took[k]
		t.sort()
		# The median: whatever else the computer does meanwhile is in the slow half.
		all += t[t.size() / 2] * (1.0 if k != "draw" else 4.0)
		said += "  %s %d, 99%% %d" % [k, t[t.size() / 2], t[int(t.size() * 0.99)]]
	print("FLOW %s  %3d cars, %3d riders, %2d signals:%s,  %d for a fifteenth of a second   #%d" % [what.rpad(8), traffic.cars.size(), traffic.riders.list.size(), signals.awake.size(), said, all, sum])
